import Foundation
import Metal
import simd

struct Uniforms {
    var viewProj = matrix_identity_float4x4
    var camPos = F4.zero, camRight = F4.zero, camUp = F4.zero, camFwd = F4.zero
    var sunDir = F4.zero, firePos = F4.zero, wind = F4.zero, misc = F4.zero
}

/// Pipelines and static geometry, shared by every display.
final class SharedResources {
    let device: MTLDevice, queue: MTLCommandQueue
    let terrainVB, terrainIB, propVB, propIB, occluderVB: MTLBuffer
    let terrainCount: Int, propCount: Int
    private let occluders: [F4]
    let noise: MTLTexture
    /// The brush strokes in the snow, which of them can touch each patch of it, and the first patch of the large and the
    /// small ones. Only in the scenes that have them.
    let strokes: MTLTexture?, strokeList: MTLBuffer?
    var strokeCorner = SIMD4<Int32>.zero
    let sky, terrain, prop, flame, particle, bright, down, up, composite, mix: MTLRenderPipelineState
    let writeDepth, testDepth: MTLDepthStencilState

    let governor = Governor()
    typealias Mesh = (indices: MTLBuffer, count: Int)
    private var meshes: [Int: (terrain: Mesh, prop: Mesh)] = [:]

    /// For each of 64 directions around the fire, a bit for every object that could cast a shadow that way. Checking all of
    /// them for every pixel took over a quarter of the drawing time.
    func fireShadows(from fire: F3) -> [UInt32] {
        var sectors = [UInt32](repeating: 0, count: 64)
        for (i, o) in occluders.enumerated() {
            let x = o.x - fire.x, z = o.z - fire.z, far = (x * x + z * z).squareRoot()
            let r = o.w * 1.9        // its soft edge at 9 m, where firelight() stops looking
            guard r < far else { for s in 0..<64 { sectors[s] |= 1 << i }; continue }
            let middle = atan2(z, x), half = asin(r / far) + 0.01
            func sector(_ a: Float) -> Int { Int(((a / .pi + 1) * 32).rounded(.down)) }
            for s in sector(middle - half)...sector(middle + half) { sectors[s & 63] |= 1 << i }
        }
        return sectors
    }

    /// The triangles that can be seen on a screen of this shape.
    func visible(aspect: Float) -> (terrain: Mesh, prop: Mesh) {
        let key = Int((aspect * 100).rounded(.up))
        if let m = meshes[key] { return m }
        let a = Float(key) / 100
        let m = (terrain: Culling.visible(kind, vertices: terrainVB, stride: MemoryLayout<TerrainVertex>.stride, indices: terrainIB, count: terrainCount, aspect: a, heightField: true, device: device) as Mesh,
                 prop: Culling.visible(kind, vertices: propVB, stride: MemoryLayout<PropVertex>.stride, indices: propIB, count: propCount, aspect: a, heightField: false, device: device) as Mesh)
        meshes[key] = m
        return m
    }

    // Half the size of rgba16Float, and still finer than the screen's 256 steps. The scene needs no alpha.
    static let hdr = MTLPixelFormat.rgb9e5Float, output = MTLPixelFormat.bgra8Unorm, samples = 4

    let kind: SceneKind

    init(shaderURL: URL, kind: SceneKind) throws {
        self.kind = kind
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw NSError(domain: "EmberPeak", code: 1, userInfo: [NSLocalizedDescriptionKey: "This Mac has no Metal GPU."])
        }
        self.device = device; self.queue = queue
        let scene = SceneData(kind)
        func buffer<T>(_ a: [T]) -> MTLBuffer {
            a.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared)! }
        }
        (terrainVB, terrainIB, terrainCount) = Culling.trimmed(kind, scene.terrain, scene.terrainIndices, heightField: true, device: device)
        (propVB, propIB, propCount) = Culling.trimmed(kind, scene.props, scene.propIndices, heightField: false, device: device)
        occluderVB = buffer(scene.occluders); occluders = scene.occluders
        precondition(occluders.count <= 32, "fireShadows has one bit for each")

        let size = 512
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: size, height: size, mipmapped: true)
        td.usage = .shaderRead
        let noiseTex = device.makeTexture(descriptor: td)!
        SceneData.noiseTexture(size: size).withUnsafeBytes {
            noiseTex.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: size * 8)
        }
        let cb = queue.makeCommandBuffer()!, blit = cb.makeBlitCommandEncoder()!
        blit.generateMipmaps(for: noiseTex); blit.endEncoding(); cb.commit()
        noise = noiseTex

        // every scene is its own build of the shaders, so its colours cost nothing while drawing
        let options = MTLCompileOptions()
        options.preprocessorMacros = ["SCENE": NSNumber(value: kind.rawValue)]
        let lib = try device.makeLibrary(source: String(contentsOf: shaderURL, encoding: .utf8), options: options)
        func pipe(_ v: String, _ f: String, format: MTLPixelFormat = SharedResources.hdr, scene: Bool = true, blend: Bool = false, add: Bool = false) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = lib.makeFunction(name: v); d.fragmentFunction = lib.makeFunction(name: f)
            let c = d.colorAttachments[0]!
            c.pixelFormat = format
            if scene { d.depthAttachmentPixelFormat = .depth32Float; d.rasterSampleCount = SharedResources.samples }
            if blend {
                c.isBlendingEnabled = true
                c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one
                c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            if add { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .one; c.destinationRGBBlendFactor = .one }
            return try device.makeRenderPipelineState(descriptor: d)
        }
        sky = try pipe("fullscreenVS", "skyFS")
        terrain = try pipe("terrainVS", "terrainFS")
        prop = try pipe("propVS", "propFS")
        flame = try pipe("flameVS", "flameFS", blend: true)
        particle = try pipe("particleVS", "particleFS", blend: true)
        bright = try pipe("fullscreenVS", "brightFS", scene: false)
        down = try pipe("fullscreenVS", "downFS", scene: false)
        up = try pipe("fullscreenVS", "upFS", scene: false, add: true)
        mix = try pipe("fullscreenVS", "mixFS", format: SharedResources.output, scene: false)
        composite = try pipe("fullscreenVS", "compositeFS", format: SharedResources.output, scene: false)

        if let list = lib.makeFunction(name: "strokeList"), let map = lib.makeFunction(name: "strokeMap") {
            let n = 640, cells = n / 8 + 2          // 8 patches to a cell of 1.05 or 0.46 m
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Uint, width: n, height: n, mipmapped: false)
            d.textureType = .type2DArray; d.arrayLength = 2; d.usage = [.shaderRead, .shaderWrite]; d.storageMode = .private
            // around a spot a little in front of the camera
            let at = F2(kind.view.pos.x, kind.view.pos.z - 4)
            func corner(_ grid: Float) -> SIMD2<Int32> { SIMD2(Int32((at.x / grid).rounded()), Int32((at.y / grid).rounded())) &* 8 &- Int32(n / 2) }
            strokeCorner = SIMD4(lowHalf: corner(1.05), highHalf: corner(0.46))
            let texture = device.makeTexture(descriptor: d)!, buffer = device.makeBuffer(length: cells * cells * 2 * 40, options: .storageModePrivate)!
            let cb = queue.makeCommandBuffer()!, e = cb.makeComputeCommandEncoder()!
            e.setBytes(&strokeCorner, length: 16, index: 0)
            e.setBuffer(buffer, offset: 0, index: 1)
            e.setTexture(texture, index: 0)
            for (f, size) in [(list, cells), (map, n)] {
                e.setComputePipelineState(try device.makeComputePipelineState(function: f))
                e.dispatchThreads(MTLSize(width: size, height: size, depth: 2), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
            }
            e.endEncoding(); cb.commit()
            (strokes, strokeList) = (texture, buffer)
        } else { (strokes, strokeList) = (nil, nil) }

        func depth(write: Bool) -> MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor()
            d.depthCompareFunction = .greaterEqual; d.isDepthWriteEnabled = write
            return device.makeDepthStencilState(descriptor: d)!
        }
        writeDepth = depth(write: true); testDepth = depth(write: false)
    }
}

/// Draws one display's view of the scene.
final class Renderer {
    let shared: SharedResources
    let sim: Simulation
    /// Fraction of native resolution the 3D scene is drawn at.
    var renderScale: Float = 1

    private var msaa, depth, resolved: MTLTexture!
    private var bloom: [MTLTexture] = []
    private var sizeKey = SIMD2<Int>(0, 0)
    private var particleBuffers: [MTLBuffer] = []
    private var frame = 0
    private let inFlight = DispatchSemaphore(value: 3)

    init(shared: SharedResources, sim: Simulation) {
        self.shared = shared
        self.sim = sim
        let len = MemoryLayout<Particle>.stride * (Simulation.maxFlakes + Simulation.maxEmbers) * 2     // twice, for the ending
        particleBuffers = (0..<3).map { _ in shared.device.makeBuffer(length: len, options: .storageModeShared)! }
    }

    private func resize(_ w: Int, _ h: Int) {
        guard sizeKey != SIMD2(w, h) else { return }
        sizeKey = SIMD2(w, h)
        func tex(_ f: MTLPixelFormat, _ w: Int, _ h: Int, ms: Bool = false) -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: max(w, 1), height: max(h, 1), mipmapped: false)
            d.usage = ms ? .renderTarget : [.renderTarget, .shaderRead]
            d.storageMode = ms ? .memoryless : .private
            if ms { d.textureType = .type2DMultisample; d.sampleCount = SharedResources.samples }
            return shared.device.makeTexture(descriptor: d)!
        }
        msaa = tex(SharedResources.hdr, w, h, ms: true)
        depth = tex(.depth32Float, w, h, ms: true)
        resolved = tex(SharedResources.hdr, w, h)
        bloom = (2...7).map { tex(SharedResources.hdr, w >> $0, h >> $0) }
    }

    func draw(to target: MTLTexture, commandBuffer cb: MTLCommandBuffer) {
        inFlight.wait()
        let sem = inFlight
        cb.addCompletedHandler { _ in sem.signal() }

        let w = Int(Float(target.width) * renderScale), h = Int(Float(target.height) * renderScale)
        resize(w, h)
        frame = (frame + 1) % 3
        let particles = particleBuffers[frame]
        let count = sim.write(to: particles.contents().assumingMemoryBound(to: Particle.self))

        let cam = sim.camera, mesh = shared.visible(aspect: Float(target.width) / Float(target.height))
        var u = Uniforms()
        u.viewProj = cam.viewProj
        u.camPos = F4(cam.pos, sim.time)
        u.camRight = F4(cam.right, cam.tanX); u.camUp = F4(cam.up, cam.tanY); u.camFwd = F4(cam.fwd, Float(h))
        u.sunDir = F4(shared.kind.sunDir, 0)
        u.firePos = F4(sim.firePos, sim.fireIntensity)
        u.wind = F4(sim.wind, sim.stoke)
        u.misc = F4(0, sim.ending?.blend ?? 0, sim.ending?.time ?? 0, 0)

        let rp = MTLRenderPassDescriptor()
        rp.colorAttachments[0].texture = msaa
        rp.colorAttachments[0].resolveTexture = resolved
        rp.colorAttachments[0].loadAction = .dontCare
        rp.colorAttachments[0].storeAction = .multisampleResolve
        rp.depthAttachment.texture = depth
        rp.depthAttachment.clearDepth = 0
        rp.depthAttachment.loadAction = .clear
        rp.depthAttachment.storeAction = .dontCare
        let e = cb.makeRenderCommandEncoder(descriptor: rp)!
        let len = MemoryLayout<Uniforms>.stride
        e.setVertexBytes(&u, length: len, index: 0)
        e.setFragmentBytes(&u, length: len, index: 0)
        e.setFragmentTexture(shared.noise, index: 0)
        e.setDepthStencilState(shared.writeDepth)

        e.setRenderPipelineState(shared.prop)
        e.setVertexBuffer(shared.propVB, offset: 0, index: 1)
        e.setFragmentBuffer(shared.occluderVB, offset: 0, index: 2)
        if let strokes = shared.strokes {
            var corner = shared.strokeCorner
            e.setFragmentTexture(strokes, index: 1)
            e.setFragmentBytes(&corner, length: 16, index: 4)
            e.setFragmentBuffer(shared.strokeList, offset: 0, index: 5)
        }
        let sectors = shared.fireShadows(from: sim.firePos)
        e.setFragmentBytes(sectors, length: sectors.count * 4, index: 3)
        e.drawIndexedPrimitives(type: .triangle, indexCount: mesh.prop.count, indexType: .uint32, indexBuffer: mesh.prop.indices, indexBufferOffset: 0)

        e.setRenderPipelineState(shared.terrain)
        e.setVertexBuffer(shared.terrainVB, offset: 0, index: 1)
        e.drawIndexedPrimitives(type: .triangle, indexCount: mesh.terrain.count, indexType: .uint32, indexBuffer: mesh.terrain.indices, indexBufferOffset: 0)

        e.setDepthStencilState(shared.testDepth)
        e.setRenderPipelineState(shared.sky)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        e.setRenderPipelineState(shared.flame)
        var base = SceneData.fire
        e.setVertexBytes(&base, length: MemoryLayout<F3>.stride, index: 1)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)

        e.setRenderPipelineState(shared.particle)
        e.setVertexBuffer(particles, offset: 0, index: 1)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count)
        e.endEncoding()

        pass(cb, shared.bright, [resolved], bloom[0])
        for i in 1..<bloom.count { pass(cb, shared.down, [bloom[i - 1]], bloom[i]) }
        // walk back up, adding each blurred level to the sharper one below it
        var src = bloom[bloom.count - 1]
        for i in stride(from: bloom.count - 2, through: 0, by: -1) {
            pass(cb, shared.up, [src], bloom[i], add: true)
            src = bloom[i]
        }
        pass(cb, shared.composite, [resolved, src], target)
    }

    private func pass(_ cb: MTLCommandBuffer, _ p: MTLRenderPipelineState, _ src: [MTLTexture], _ dst: MTLTexture, add: Bool = false) {
        let rp = MTLRenderPassDescriptor()
        rp.colorAttachments[0].texture = dst
        rp.colorAttachments[0].loadAction = add ? .load : .dontCare
        rp.colorAttachments[0].storeAction = .store
        let e = cb.makeRenderCommandEncoder(descriptor: rp)!
        e.setRenderPipelineState(p)
        for (i, t) in src.enumerated() { e.setFragmentTexture(t, index: i) }
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        e.endEncoding()
    }
}
