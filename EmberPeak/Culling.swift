import Metal
import simd

/// The camera only sways a little, so most of the scene's triangles can never be seen: they are off screen or on the
/// far side of a mountain. Dropping them once, for each screen shape, saves drawing them on every frame.
enum Culling {
    /// The camera at the limits of its movement. `slides` are the places it stands in; a narrow screen also shows the middle
    /// of the scene, when it starts or ends over the lock screen video.
    private static func poses(_ kind: SceneKind, aspect: Float, slides: Set<Float>) -> [Camera] {
        let sim = Simulation(kind)
        var out: [Camera] = []
        for slide in slides {
            sim.slide = slide
            for x: Float in [-1.15, 0, 1.15] { for y: Float in [-1.15, 0, 1.15] { out.append(sim.camera(look: F2(x, y), aspect: aspect)) } }
        }
        return out
    }

    /// The triangles a screen of this shape can show, as a list of indices.
    static func visible(_ kind: SceneKind, vertices: MTLBuffer, stride: Int, indices: MTLBuffer, count: Int, aspect: Float, heightField: Bool, device: MTLDevice) -> (MTLBuffer, Int) {
        let parts = kept(vertices: vertices.contents(), stride: stride, indices: indices.contents().bindMemory(to: UInt32.self, capacity: count), count: count,
                         cams: poses(kind, aspect: aspect, slides: [0, Simulation.slide(for: aspect)]), heightField: heightField)
        let total = parts.reduce(0) { $0 + $1.count }, out = device.makeBuffer(length: max(total * 4, 4), options: .storageModeShared)!
        var at = 0
        for p in parts { memcpy(out.contents() + at, p.base, p.count * 4); at += p.count * 4 }
        return (out, total)
    }

    /// Drops what no screen can show, from 4.2 times as wide as it is tall to a rotated one of that kind, and stores
    /// corners that triangles share only once.
    static func trimmed<V>(_ kind: SceneKind, _ vertices: Pages<V>, _ indices: Pages<UInt32>, heightField: Bool, device: MTLDevice) -> (vertices: MTLBuffer, indices: MTLBuffer, count: Int) {
        let size = MemoryLayout<V>.stride
        let parts = kept(vertices: vertices.base, stride: size, indices: indices.base, count: indices.count,
                         cams: poses(kind, aspect: widest, slides: [0, Simulation.slide(for: 0.25)]), heightField: heightField)
        let total = parts.reduce(0) { $0 + $1.count }
        let vertexList = Pages<V>(capacity: min(total, vertices.count)), out = device.makeBuffer(length: max(total * 4, 4), options: .storageModeShared)!
        let idx = out.contents().bindMemory(to: UInt32.self, capacity: max(total, 1))
        // new numbers by contents: an open hash table holding number + 1, so its empty pages can stay zero
        var bits = 1
        while 1 << bits < total * 2 { bits += 1 }
        let table = Pages<UInt32>(capacity: 1 << bits), mask = (1 << bits) - 1
        var n = 0
        for part in parts { for k in 0..<part.count {
            let v = UnsafeRawPointer(vertices.base + Int(part[k]))
            var h: UInt64 = 0xcbf29ce484222325
            for o in Swift.stride(from: 0, to: size, by: 8) { h = (h ^ v.load(fromByteOffset: o, as: UInt64.self)) &* 0x9E3779B97F4A7C15; h ^= h >> 29 }
            var slot = Int(truncatingIfNeeded: h >> 7) & mask
            while true {
                let found = table[slot]
                if found == 0 {
                    vertexList.append(vertices[Int(part[k])]); table.base[slot] = UInt32(vertexList.count); idx[n] = UInt32(vertexList.count - 1); break
                }
                if memcmp(vertexList.base + Int(found - 1), v, size) == 0 { idx[n] = found - 1; break }
                slot = (slot + 1) & mask
            }
            n += 1
        } }
        return (device.makeBuffer(bytes: vertexList.base, length: max(vertexList.count * size, size), options: .storageModeShared)!, out, total)
    }
    static let widest: Float = 4.2

    /// `heightField` also drops slopes that face away; it needs every triangle to be part of one upward-facing surface.
    private static func kept(vertices v: UnsafeRawPointer, stride: Int, indices idx: UnsafePointer<UInt32>, count: Int, cams: [Camera], heightField: Bool) -> [Pages<UInt32>] {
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
        let parts = (0..<chunks).map { _ in Pages<UInt32>(capacity: (triangles / chunks + 1) * 3) }
        nonisolated(unsafe) let out = parts
        DispatchQueue.concurrentPerform(iterations: chunks) { n in
            for t in (triangles * n / chunks)..<(triangles * (n + 1) / chunks) where !hidden(point(t * 3), point(t * 3 + 1), point(t * 3 + 2)) {
                for k in 0..<3 { out[n].append(idx[t * 3 + k]) }
            }
        }
        return parts
    }
}
