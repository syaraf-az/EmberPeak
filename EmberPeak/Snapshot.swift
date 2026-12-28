import AppKit
import Metal

/// Renders frames without a window: the still wallpaper, look checks and GPU timing.
enum Snapshot {
    static func image(shared: SharedResources, width: Int, height: Int, seconds: Float = 8, scale: Float = 1,
                      sim: Simulation? = nil, frames: Int = 12,
                      events: (Simulation, Float) -> Void = { _, _ in }) -> (CGImage, gpuMs: Double)? {
        let r = Renderer(shared: shared, sim: sim ?? Simulation(shared.kind))
        r.renderScale = scale
        let dt: Float = 1.0 / 60, aspect = Float(width) / Float(height)
        for i in 0..<Int(seconds * 60) { events(r.sim, seconds - Float(i) * dt); r.sim.step(dt, aspect: aspect) }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: SharedResources.output, width: width, height: height, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
        guard let target = shared.device.makeTexture(descriptor: d) else { return nil }
        var total = 0.0
        for i in 0..<frames {
            guard let cb = shared.queue.makeCommandBuffer() else { return nil }
            r.draw(to: target, commandBuffer: cb)
            cb.commit(); cb.waitUntilCompleted()
            if let e = cb.error { print("GPU error: \(e)"); return nil }
            if i >= 2 { total += (cb.gpuEndTime - cb.gpuStartTime) * 1000 }
        }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        target.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let img = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info, provider: provider,
                                decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return nil }
        return (img, total / Double(max(frames - 2, 1)))
    }

    static func write(_ img: CGImage, to url: URL) throws {
        guard let png = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: url)
    }

    /// EmberPeak --check-start: compares the still with the live scene as it starts and as it ends when quitting.
    /// Checks every scene unless --scene names one. Fails if either is off.
    static func checkStart(_ args: [String], shaderURL: URL) -> Int32 {
        let kinds = args.contains("--scene") ? [SceneKind.named(args)] : SceneKind.allCases
        return kinds.map { checkStart($0, shaderURL: shaderURL) }.max() ?? 0
    }

    private static func checkStart(_ kind: SceneKind, shaderURL: URL) -> Int32 {
        print("\(kind.title):")
        guard let shared = try? SharedResources(shaderURL: shaderURL, kind: kind) else { print("setup failed"); return 1 }
        let w = 1728, h = 1117, aspect = Float(w) / Float(h)
        func pixels(_ s: Simulation, _ scale: Float) -> [UInt8] {
            [UInt8](image(shared: shared, width: w, height: h, seconds: 0, scale: scale, sim: s, frames: 1)!.0.dataProvider!.data! as Data)
        }
        func diff(_ a: [UInt8], _ b: [UInt8]) -> Double {
            var t = 0; for i in a.indices { t += abs(Int(a[i]) - Int(b[i])) }; return Double(t) / Double(a.count)
        }
        let still = pixels(.opening(kind, snow: 0.6, aspect: aspect), 1)
        let live = Simulation.opening(kind, snow: 0.6, aspect: aspect)
        live.cursor = F2(0.7, 0.4)
        live.step(1.0 / 60, aspect: aspect, pace: 0)
        let starts = diff(still, pixels(live, 1))
        print(String(format: "still vs first live frame: %.4f of 255 (at battery resolution %.4f)", starts, diff(still, pixels(live, 0.8))))
        var last = still
        for i in 0..<240 {
            live.step(1.0 / 60, aspect: aspect, pace: WallpaperView.pace(after: Double(i) / 60))
            if i % 24 == 23 || i % 24 == 22 {
                let p = pixels(live, 1)
                if i % 24 == 23 { print(String(format: "%.1fs change per frame %.3f", Double(i + 1) / 60, diff(last, p))) }
                last = p
            }
        }
        // quit straight after stoking the fire, with the cursor far to one side
        live.stokeFire()
        for _ in 0..<20 { live.step(1.0 / 60, aspect: aspect) }
        live.cursor = nil
        last = pixels(live, 1)
        print(String(format: "quitting: %.2f away from the still", diff(still, last)))
        live.ending = Ending(kind, snow: 0.6, aspect: aspect, frozen: false)
        let n = Int(Ending.length * 60)
        for i in 1...n {
            live.ending?.play(to: Double(i) / 60)
            live.step(1.0 / 60, aspect: aspect)
            if i <= 2 || i % 17 == 0 || i % 17 == 16 {
                let p = pixels(live, 1)
                if i <= 2 || i % 17 == 0 { print(String(format: "%.2fs change per frame %.3f, from still %.2f", Double(i) / 60, diff(last, p), diff(still, p))) }
                last = p
            }
        }
        if let out = CommandLine.arguments.last, out.hasSuffix(".png") {
            try? write(image(shared: shared, width: w, height: h, seconds: 0, sim: live, frames: 1)!.0, to: URL(fileURLWithPath: out))
        }
        let ends = diff(still, pixels(live, 1))
        let good = starts < 0.05 && ends < 0.05
        print(good ? "ok" : String(format: "FAILED: starts %.4f and ends %.4f away from the still", starts, ends))
        return good ? 0 : 1
    }

    /// EmberPeak --snapshot out.png [--scene name] [--size WxH] [--cursor x,y] [--click x,y] [--sweep] [--seconds n] [--scale s]
    static func runCommandLine(_ args: [String], shaderURL: URL) -> Int32 {
        func value(_ k: String) -> String? { args.firstIndex(of: k).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
        func pair(_ k: String, _ sep: Character) -> F2? {
            let p = value(k)?.split(separator: sep).compactMap { Float($0) } ?? []
            return p.count == 2 ? F2(p[0], p[1]) : nil
        }
        guard let out = value("--snapshot") else { print("--snapshot needs a file name"); return 2 }
        let size = pair("--size", "x") ?? F2(1728, 1117), cursor = pair("--cursor", ","), click = pair("--click", ",")
        let sweep = args.contains("--sweep")
        do {
            let t0 = Date()
            let shared = try SharedResources(shaderURL: shaderURL, kind: .named(args))
            print(String(format: "setup %.2fs, %d terrain and %d prop triangles", Date().timeIntervalSince(t0), shared.terrainCount / 3, shared.propCount / 3))
            var clicked = false
            guard let (img, ms) = image(shared: shared, width: Int(size.x), height: Int(size.y), seconds: Float(value("--seconds") ?? "8") ?? 8,
                                        scale: Float(value("--scale") ?? "1") ?? 1, events: { sim, left in
                sim.cursor = cursor
                if sweep, left < 0.6 { sim.cursor = F2(-0.8 + 1.6 * (0.6 - left) / 0.6, 0.25) }
                if let click, left < 0.45, !clicked { clicked = true; sim.click(at: click) }
            }) else { return 1 }
            try write(img, to: URL(fileURLWithPath: out))
            print(String(format: "gpu %.2f ms per frame at %dx%d", ms, Int(size.x), Int(size.y)))
            return 0
        } catch { print("failed: \(error)"); return 1 }
    }
}
