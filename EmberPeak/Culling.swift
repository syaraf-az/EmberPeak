import Metal
import simd

/// The camera only sways a little, so most of the scene's triangles can never be seen: they are off screen or on the
/// far side of a mountain. Dropping them once, for each screen shape, saves drawing them on every frame.
enum Culling {
    /// The camera at the limits of its movement.
    static func poses(aspect: Float) -> [Camera] {
        let sim = Simulation()
        var out: [Camera] = []
        // a narrow screen also shows the middle of the scene, when it starts or ends over the lock screen video
        for slide in Set([0, Simulation.slide(for: aspect)]) { sim.slide = slide; for x: Float in [-1.15, 0, 1.15] { for y: Float in [-1.15, 0, 1.15] { out.append(sim.camera(look: F2(x, y), aspect: aspect)) } } }
        return out
    }

    /// `heightField` also drops slopes that face away; it needs every triangle to be part of one upward-facing surface.
    static func visible(vertices: MTLBuffer, stride: Int, indices: MTLBuffer, count: Int, aspect: Float, heightField: Bool, device: MTLDevice) -> (MTLBuffer, Int) {
        let cams = poses(aspect: aspect), v = vertices.contents(), idx = indices.contents().bindMemory(to: UInt32.self, capacity: count)
        // left, right, bottom, top; pushed out by 4% of the view so nothing pops in at the edges
        let planes: [[F3]] = cams.map { c in
            let tx = c.tanX * 1.04, ty = c.tanY * 1.04
            return [c.right + c.fwd * tx, -c.right + c.fwd * tx, c.up + c.fwd * ty, -c.up + c.fwd * ty]
        }
        func point(_ i: Int) -> F3 { let p = v.loadUnaligned(fromByteOffset: Int(idx[i]) * stride, as: F4.self); return F3(p.x, p.y, p.z) }
        func hidden(_ a: F3, _ b: F3, _ c: F3) -> Bool {
            var n = simd_cross(b - a, c - a)
            if n.y < 0 { n = -n }
            n = simd_normalize(n)
            var side = 0
            // it must be hidden from every pose, and for the same reason
            search: while side < (heightField ? 5 : 4) {
                for (k, cam) in cams.enumerated() {
                    let out: Bool
                    if side < 4 {
                        let p = planes[k][side]
                        out = simd_dot(a - cam.pos, p) < 0 && simd_dot(b - cam.pos, p) < 0 && simd_dot(c - cam.pos, p) < 0
                    } else { out = simd_dot(simd_normalize(cam.pos - a), n) < -0.01 }
                    if !out { side += 1; continue search }
                }
                return true
            }
            return false
        }
        let triangles = count / 3, chunks = 16
        var parts = [[UInt32]](repeating: [], count: chunks)
        parts.withUnsafeMutableBufferPointer { parts in
            let parts = UncheckedBox(parts)
            DispatchQueue.concurrentPerform(iterations: chunks) { n in
                var keep: [UInt32] = []
                for t in (triangles * n / chunks)..<(triangles * (n + 1) / chunks) where !hidden(point(t * 3), point(t * 3 + 1), point(t * 3 + 2)) {
                    keep.append(idx[t * 3]); keep.append(idx[t * 3 + 1]); keep.append(idx[t * 3 + 2])
                }
                parts.value[n] = keep
            }
        }
        let all = Array(parts.joined())
        return (all.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: max($0.count, 4), options: .storageModeShared)! }, all.count)
    }

    private struct UncheckedBox<T>: @unchecked Sendable { let value: T; init(_ v: T) { value = v } }
}
