import AVFoundation
import AppKit
import Metal
import VideoToolbox

/// Records a seamless loop of the scene for the lock screen.
/// The loop starts on the opening moment; its last seconds crossfade into the moments that led up to it.
enum Recorder {
    static func runCommandLine(_ args: [String], shaderURL: URL) -> Int32 {
        func value(_ k: String) -> String? { args.firstIndex(of: k).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
        guard let out = value("--record") else { print("--record needs a file name"); return 2 }
        let main = NSScreen.main.map { ($0.frame.width * $0.backingScaleFactor, $0.frame.height * $0.backingScaleFactor) } ?? (3840, 2160)
        let parts = value("--size")?.split(separator: "x").compactMap { Int($0) } ?? []
        let w = parts.count == 2 ? parts[0] : Int(main.0), h = parts.count == 2 ? parts[1] : Int(main.1)
        do {
            try record(to: URL(fileURLWithPath: out), shaderURL: shaderURL, width: w, height: h,
                       seconds: Double(value("--seconds") ?? "24") ?? 24, fps: Int(value("--fps") ?? "240") ?? 240)
            return 0
        } catch { print("failed: \(error)"); return 1 }
    }

    private static func record(to url: URL, shaderURL: URL, width w: Int, height h: Int, seconds: Double, fps: Int) throws {
        let start = Date(), shared = try SharedResources(shaderURL: shaderURL), device = shared.device
        let aspect = Float(w) / Float(h), dt = 1 / Float(fps), fade = 2.5
        let frames = Int(seconds * Double(fps)), fadeFrames = Int(fade * Double(fps))

        func simulation(upTo t: Double) -> Simulation {
            let s = Simulation()
            s.pinned = true
            for _ in 0..<Int((t * Double(fps)).rounded()) { s.step(dt, aspect: aspect) }
            return s
        }
        let main = Renderer(shared: shared, sim: simulation(upTo: Double(Simulation.openingTime)))
        let lead = Renderer(shared: shared, sim: simulation(upTo: Double(Simulation.openingTime) - fade))

        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc, AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_IEC_sRGB,       // same tone curve as the live scene
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: w * h * 5, AVVideoExpectedSourceFrameRateKey: fps, AVVideoMaxKeyFrameIntervalKey: fps * 5,
                AVVideoProfileLevelKey: kVTProfileLevel_HEVC_Main10_AutoLevel as String,
                // Apple's player slows a video to a stop by dropping whole temporal layers. Without them it fails with
                // VideoSampleReadingErrors 4 and stays black, so match the five layers of Apple's own aerials.
                "NumberOfTemporalLayers": 5, kVTCompressionPropertyKey_BaseLayerFrameRate as String: fps / 16,
                AVVideoAllowFrameReorderingKey: true, kVTCompressionPropertyKey_AllowOpenGOP as String: false,
            ],
        ])
        input.expectsMediaDataInRealTime = false
        input.mediaTimeScale = CMTimeScale(fps * 1000)
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
            kCVPixelBufferMetalCompatibilityKey as String: true, kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: SharedResources.output, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        let a = device.makeTexture(descriptor: d)!, b = device.makeTexture(descriptor: d)!

        for i in 0..<frames {
            try autoreleasepool {
                while !input.isReadyForMoreMediaData {
                    if writer.status == .failed { throw writer.error ?? CocoaError(.fileWriteUnknown) }
                    usleep(500)
                }
                var pb: CVPixelBuffer?, ref: CVMetalTexture?
                CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
                guard let pb else { throw CocoaError(.fileWriteUnknown) }
                CVBufferSetAttachment(pb, kCVImageBufferCGColorSpaceKey, CGColorSpace(name: CGColorSpace.sRGB)!, .shouldPropagate)
                CVMetalTextureCacheCreateTextureFromImage(nil, cache!, pb, nil, SharedResources.output, w, h, 0, &ref)
                guard let ref, let target = CVMetalTextureGetTexture(ref), let cb = shared.queue.makeCommandBuffer() else { throw CocoaError(.fileWriteUnknown) }

                let into = i - (frames - fadeFrames)
                if into < 0 {
                    main.draw(to: target, commandBuffer: cb)
                } else {
                    main.draw(to: a, commandBuffer: cb)
                    lead.draw(to: b, commandBuffer: cb)
                    var k = smooth(0, 1, Float(into) / Float(fadeFrames))
                    let rp = MTLRenderPassDescriptor()
                    rp.colorAttachments[0].texture = target
                    rp.colorAttachments[0].loadAction = .dontCare
                    rp.colorAttachments[0].storeAction = .store
                    let e = cb.makeRenderCommandEncoder(descriptor: rp)!
                    e.setRenderPipelineState(shared.mix)
                    e.setFragmentTexture(a, index: 0); e.setFragmentTexture(b, index: 1)
                    e.setFragmentBytes(&k, length: 4, index: 0)
                    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                    e.endEncoding()
                    lead.sim.step(dt, aspect: aspect)
                }
                cb.commit(); cb.waitUntilCompleted()
                if let err = cb.error { throw err }
                if !adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(i * 1000), timescale: CMTimeScale(fps * 1000))) {
                    throw writer.error ?? CocoaError(.fileWriteUnknown)
                }
                main.sim.step(dt, aspect: aspect)
            }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frames * 1000), timescale: CMTimeScale(fps * 1000)))
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        print(String(format: "recorded %d frames at %dx%d in %.0fs", frames, w, h, Date().timeIntervalSince(start)))
    }
}
