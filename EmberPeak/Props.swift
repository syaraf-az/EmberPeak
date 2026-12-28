import Foundation
import simd

/// What stands around the fire in each scene.
extension SceneData {
    func surroundings(rng: inout RNG) {
        let common: [(Float, Float, F3)] = [
            (3.5, -2.55, F3(0.62, 0.48, 0.5)), (4.45, -2.0, F3(0.85, 0.80, 0.75)), (5.9, -1.3, F3(1.15, 1.10, 1.0)),
            (2.75, -2.75, F3(0.27, 0.2, 0.25)), (1.9, 0.5, F3(0.17, 0.11, 0.14)), (-0.3, -4.1, F3(0.3, 0.2, 0.26)),
            (-4.5, 0.5, F3(0.42, 0.33, 0.4)),
        ]
        switch kind {
        case .dusk:
            boulders([(-4.7, -3.3, F3(0.80, 0.70, 0.7)), (-6.2, -2.7, F3(1.15, 1.15, 1.0)), (-3.75, -3.9, F3(0.5, 0.38, 0.45))] + common, rng: &rng)
            pines([(-6.9, -3.6, 7.4), (-9.6, -5.2, 9.5), (-5.35, -5.0, 3.7), (6.6, -2.3, 4.6), (4.95, -2.95, 1.9)], rng: &rng)
        case .sunrise:
            seat(F2(-3.2, -0.2), F2(-2.7, -1.8), rng: &rng)
            seat(F2(-1.9, -2.5), F2(-0.4, -2.3), rng: &rng)
            spareWood(at: F2(0.5, -0.9), turn: 0.5, rng: &rng)
            boulders([(-5.6, -3.4, F3(0.6, 0.45, 0.5)), (0.6, -5.0, F3(0.5, 0.3, 0.42)), (1.5, -4.6, F3(0.28, 0.18, 0.25)), (4.3, -1.2, F3(0.55, 0.36, 0.5)),
                      (5.6, 5.6, F3(0.55, 0.34, 0.46)), (6.5, 5.2, F3(0.3, 0.2, 0.26))], rng: &rng)
            // one tree close enough to look past, then a line of them receding along the slope
            trees([(.laden, -5.0, 4.4, 8.8), (.spire, -7.2, -2.4, 7.6), (.laden, -5.9, -6.4, 3.4), (.cone(wide: 1.1), -9.4, -5.6, 6.6), (.spire, -7.7, -9.4, 6.4),
                   (.snag, -5.2, -9.6, 3.6), (.spire, -11.4, -10.0, 9.2), (.laden, -9.0, -13.2, 5.6), (.laden, -15.0, -4.0, 9.0), (.spire, -15.5, -12.0, 9.5),
                   (.laden, 7.2, 3.3, 2.5), (.spire, 8.9, 4.2, 5.2), (.laden, 12.0, 7.4, 5.2), (.laden, -4.4, -3.3, 1.1)], rng: &rng)
        case .cave:
            seat(F2(-3.3, -1.0), F2(-2.5, -2.3), rng: &rng)
            spareWood(at: F2(-0.1, -1.9), turn: 0.2, rng: &rng)
            let shelf = beside16by9(-1.52, 5.6)
            rock(at: F3(shelf.x, ground(shelf.x, shelf.y) + 0.10, shelf.y), size: F3(0.55, 0.42, 0.45), blocksLight: false, rng: &rng)
            lantern(at: F3(shelf.x, ground(shelf.x, shelf.y) + 0.47, shelf.y))
            lamp = F3(shelf.x, ground(shelf.x, shelf.y) + 0.66, shelf.y)
            // dark shapes close by, then the camp, then nothing
            boulders([(-3.6, 8.3, F3(1.35, 0.95, 1.1)), (-1.6, 9.3, F3(0.85, 0.50, 0.7)), (-5.9, 6.2, F3(1.7, 1.7, 1.4)), (-5.4, 1.6, F3(1.0, 0.75, 0.9)),
                      (4.4, 8.9, F3(1.05, 0.62, 0.9)), (6.5, 7.4, F3(1.5, 1.25, 1.2)), (7.4, 2.4, F3(1.2, 0.8, 1.0)), (2.9, 9.9, F3(0.42, 0.22, 0.36)),
                      (-5.6, -3.2, F3(0.9, 0.55, 0.75)), (5.6, -2.0, F3(0.7, 0.36, 0.6)), (0.4, -5.0, F3(0.3, 0.17, 0.26)), (0.6, 4.2, F3(0.3, 0.17, 0.25))], rng: &rng)
            tent(at: F3(2.7, ground(2.7, -2.7), -2.7), radius: 1.25, height: 1.95, facing: 1.9)
            // the wind has bent these over the edge
            trees([(.old(lean: F2(0.34, 0.05)), -6.9, -4.4, 3.5), (.old(lean: F2(-0.20, 0)), 7.9, -3.2, 2.7), (.snag, 6.4, -4.0, 1.5)], rng: &rng)
            cave()
        case .starlight:
            seat(F2(-3.4, -1.6), F2(-2.3, -2.6), rng: &rng)
            spareWood(at: F2(0.0, -0.4), turn: 0.7, rng: &rng)
            boulders([(-6.6, 0.4, F3(0.5, 0.3, 0.42)), (0.9, 1.3, F3(0.34, 0.2, 0.3)), (4.6, -4.6, F3(0.8, 0.5, 0.7))], rng: &rng)
            // the old pine hangs over the fire, black against the stars
            trees([(.old(lean: F2(-0.20, 0.05)), 2.7, -2.9, 7.6), (.spire, 5.4, -6.4, 10.5), (.laden, 3.9, -10.6, 5.6), (.spire, 7.6, -11.0, 9), (.laden, -8.9, 0.0, 6.8),
                   (.spire, -14.0, -6.5, 10.5), (.laden, -13.4, -11.5, 6.0), (.spire, -3.7, -12.6, 5.4), (.cone(wide: 0.9), -1.7, -13.2, 3.8), (.spire, 0.4, -12.4, 6.4),
                   (.laden, 1.7, -11.4, 1.7), (.laden, 15, -6, 9), (.cone(), -21, -8, 10), (.snag, -5.6, -12.2, 3.2)], rng: &rng)
            cabin(at: F2(-8.8, -9.8), turn: 1.28, rng: &rng)
            lantern(at: F3(-4.95, ground(-4.95, 1.5), 1.5))
        case .morning:
            seat(F2(-3.3, -0.4), F2(-2.8, -1.9), rng: &rng)
            seat(F2(-0.2, -2.0), F2(0.8, -0.8), rng: &rng)
            spareWood(at: F2(-3.6, 1.6), turn: -0.4, rng: &rng)
            boulders([(3.6, -3.6, F3(0.95, 0.75, 0.8)), (4.9, -3.0, F3(0.6, 0.4, 0.5)), (-7.4, -6.6, F3(0.9, 0.65, 0.8)), (2.9, 3.4, F3(0.42, 0.26, 0.36)),
                      (-8.6, 4.4, F3(0.5, 0.32, 0.45))], rng: &rng)
            // tall trees lower down the slope, so you look into their tops, and the edge of the wood around the clearing
            trees([(.laden, -10.4, 7.2, 6.4), (.spire, -12.6, 3.6, 9.0), (.laden, 1.2, 7.9, 3.6), (.spire, 4.0, 5.0, 7.4), (.cone(wide: 1.05), 7.6, 1.6, 7.0), (.spire, -11.2, -2.4, 7.4),
                   (.laden, -9.4, -6.6, 4.6), (.laden, -13.8, -6.6, 7.0), (.old(lean: F2(-0.16, 0.08)), 5.4, -5.6, 5.6), (.spire, 9.8, -4.0, 8.6), (.laden, 2.6, -8.0, 2.6),
                   (.spire, -5.4, -9.0, 5.2), (.laden, -4.2, -8.4, 1.5), (.laden, -8.2, 2.6, 1.3), (.laden, 11.5, 3.0, 7.5), (.spire, -17, 1, 10), (.cone(), -19, -6, 8), (.laden, 15, -3, 8)], rng: &rng)
            bareTree(at: F3(-7.9, ground(-7.9, 0.6) - 0.1, 0.6), height: 3.8, lean: F3(0.14, 1, 0.05), rng: &rng)
            bareTree(at: F3(1.9, ground(1.9, -5.4) - 0.1, -5.4), height: 3.4, lean: F3(-0.16, 1, 0), rng: &rng)
        }
        if kind != .dusk { undergrowth(rng: &rng) }
        sides()
    }

    private func seat(_ a: F2, _ b: F2, rng: inout RNG) {
        let from = F3(a.x, ground(a.x, a.y) + 0.17, a.y), to = F3(b.x, ground(b.x, b.y) + 0.17, b.y)
        log(from: from, to: to, radius: 0.21, char: 0, rng: &rng)
        for k in 0..<3 { stands(F4(from + (to - from) * (Float(k) + 0.5) / 3, 0.22)) }
    }

    private func spareWood(at p: F2, turn: Float, rng: inout RNG) {
        let u = F3(cos(turn), 0, -sin(turn)), w = F3(sin(turn), 0, cos(turn)), o = F3(p.x, ground(p.x, p.y) + 0.07, p.y)
        for (dx, dy) in [(Float(-0.15), Float(0)), (0, 0), (0.15, 0), (-0.075, 0.125), (0.075, 0.125)] {
            let c = o + u * dx + F3(0, dy, 0) + w * rng.f(-0.05, 0.05)
            log(from: c + w * 0.36, to: c - w * 0.36, radius: 0.068, char: 0, rng: &rng)
        }
        stands(F4(o + F3(0, 0.05, 0), 0.22))
    }

    private func boulders(_ list: [(Float, Float, F3)], rng: inout RNG) {
        for (x, z, s) in list { rock(at: F3(x, ground(x, z) + s.y * 0.32, z), size: s, rng: &rng) }
    }

    private func pines(_ list: [(Float, Float, Float)], rng: inout RNG) { for (x, z, h) in list { plant(.cone(), x, z, h, rng: &rng) } }

    private func trees(_ list: [(Tree, Float, Float, Float)], rng: inout RNG) { for (tree, x, z, h) in list { plant(tree, x, z, h, rng: &rng) } }

    // MARK: Building blocks

    private func quad(_ a: F3, _ b: F3, _ c: F3, _ d: F3, _ mat: Float, param: (F3) -> F4) {
        let n = simd_normalize(simd_cross(b - a, d - a))
        for p in [a, b, c, c, d, a] { add(PropVertex(p: F4(p, mat), n: F4(n, 1), c: param(p))) }
    }

    /// A box around `c`, turned by `turn` about the vertical. c.y = height in it, which the planks follow.
    private func box(_ c: F3, _ half: F3, turn: Float, mat: Float, color: F3 = .zero, dark: Bool = false) {
        let u = F3(cos(turn), 0, -sin(turn)) * half.x, w = F3(sin(turn), 0, cos(turn)) * half.z, v = F3(0, half.y, 0)
        for (n, a, b) in [(u, w, v), (-u, -w, v), (w, -u, v), (-w, u, v), (v, u, w), (-v, u, -w)] {
            // corners in an order that makes the normal point out
            let flip: Float = simd_dot(simd_cross(a, b), n) > 0 ? 1 : -1, a = a * flip
            quad(c + n - a - b, c + n + a - b, c + n + a + b, c + n - a + b, mat) { p in
                mat == Mat.glow ? F4(color, 0) : F4(dark ? -1 : 0, p.y - c.y, simd_dot(p - c, a / simd_length(a)), 0)
            }
        }
    }

    private func bulb(_ c: F3, _ r: Float, _ color: F3) { box(c, F3(repeating: r), turn: 0.6, mat: Mat.glow, color: color) }

    // MARK: Tent

    /// A pyramid tent. c.x = 1 at the seams, c.y = 0...1 up the side, c.z = the side it is on.
    private func tent(at o: F3, radius: Float, height: Float, facing: Float) {
        let sides = 8, rows = 14, across = 6, top = o + F3(0, height, 0)
        func pt(_ s: Int, _ i: Int, _ j: Int) -> F3 {
            func corner(_ k: Int) -> F3 { let a = facing + Float(k) / Float(sides) * 2 * .pi; return o + F3(cos(a) * radius, -0.04, sin(a) * radius) }
            let t = Float(i) / Float(rows), k = Float(j) / Float(across)
            let edge = corner(s) + (corner(s + 1) - corner(s)) * k
            var p = edge + (top - edge) * t
            // the cloth sags between the seams and along the side
            let sag = 0.055 * sin(k * .pi) * sin(min(t * 1.15, 1) * .pi) + 0.05 * sin(t * .pi)
            let out = simd_normalize(F3(edge.x - o.x, 0, edge.z - o.z))
            p -= out * sag * radius
            return p
        }
        for s in 0..<sides { for i in 0..<rows { for j in 0..<across {
            func v(_ i: Int, _ j: Int) -> PropVertex {
                let e = 1, a = pt(s, max(i - e, 0), j), b = pt(s, min(i + e, rows), j), c = pt(s, min(i, rows - 1), max(j - e, 0)), d = pt(s, min(i, rows - 1), min(j + e, across))
                var n = simd_normalize(simd_cross(b - a, d - c))
                let p = pt(s, i, j)
                if simd_dot(n, F3(p.x - o.x, 0.2, p.z - o.z)) < 0 { n = -n }
                let k = Float(j) / Float(across), t = Float(i) / Float(rows)
                return PropVertex(p: F4(p, Mat.cloth), n: F4(n, 0.45 + 0.55 * smooth(0, 0.16, t)), c: F4(abs(k * 2 - 1), t, Float(s), 0))
            }
            [v(i, j), v(i + 1, j), v(i, j + 1), v(i, j + 1), v(i + 1, j), v(i + 1, j + 1)].forEach(add)
        } } }
        for s in stride(from: 0, to: sides, by: 2) {        // guy lines
            let a = facing + Float(s) / Float(sides) * 2 * .pi, d = F3(cos(a), 0, sin(a))
            let foot = o + d * radius * 1.45
            stick(from: o + d * radius * 0.42 + F3(0, height * 0.56, 0), to: F3(foot.x, ground(foot.x, foot.z), foot.z), 0.007, 0.007, sides: 4, dark: 0.3)
        }
        stands(F4(o + F3(0, 0.5, 0), radius * 0.7))
    }

    // MARK: Cave

    /// The mouth of a cave around the view: its edge is a rough curve in front of the camera, and the walls widen from
    /// there towards and past the camera, so every screen shape sees rock out to its corners.
    private func cave() {
        // the edge as it lies in the picture of a 16:9 screen, from -1 to 1, and how far away it is
        let away: Float = 7.6, view = kind.view, tall = tan(view.angle * .pi / 180) * away
        func placed(_ x: Float, _ y: Float) -> F2 { F2(view.pos.x + x * tall * 16 / 9, view.pos.y + tan(view.pitch) * away + y * tall) }
        let rim = [placed(-1.34, -2.0), placed(-1.17, -1.1), placed(-1.04, -0.30), placed(-0.86, 0.14), placed(-0.62, 0.40), placed(-0.30, 0.58), placed(0.03, 0.70),
                   placed(0.37, 0.76), placed(0.71, 0.84), placed(1.05, 0.83), placed(1.38, 0.72), placed(1.68, 0.44), placed(1.92, -0.05), placed(2.10, -0.8), placed(2.22, -2.0)]
        let cols = 760, rows = 84, middle = placed(0.25, -0.35)
        func edge(_ s: Float) -> F2 {
            let x = min(max(s, 0), 0.99999) * Float(rim.count - 1), i = Int(x), t = x - Float(i)
            func r(_ k: Int) -> F2 { rim[min(max(k, 0), rim.count - 1)] }
            let a = r(i - 1), b = r(i), c = r(i + 1), d = r(i + 2)
            return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t)
        }
        func at(_ s: Float, _ t: Float) -> F3 {
            let e = edge(s), out = e - middle, len = simd_length(out), dir = out / len
            // slabs: long layers that follow the arch, broken up by cracks across them
            let slab = ridged(s * 13 + t * 2.0, t * 5.5 + s * 3, octaves: 5) - 0.45
            let chip = noise(s * 90, t * 7, seed: 2) * 0.055 + noise(s * 210, t * 16, seed: 7) * 0.02
            let grow = pow(t, 1.15) * 2.9
            let r = len * (1 + grow) + (slab * 0.75 + chip) * (0.35 + min(t * 5, 1)) * 0.95
            return F3(middle.x + dir.x * r, middle.y + dir.y * r, view.pos.z - away + 3.6 * t + slab * 0.8 * min(t * 6, 1))
        }
        let start = UInt32(props.count)
        for i in 0..<rows { for j in 0..<cols {
            let s = Float(j) / Float(cols - 1), t = pow(Float(i) / Float(rows - 1), 1.5), e: Float = 0.0016
            let p = at(s, t)
            var n = simd_normalize(simd_cross(at(s + e, t) - at(s - e, t), at(s, t + e * 3) - at(s, max(t - e * 3, 0))))
            if simd_dot(n, F3(middle.x, middle.y, view.pos.z - 1) - p) < 0 { n = -n }
            props.append(PropVertex(p: F4(p, Mat.cave), n: F4(n, 1), c: F4(t, s, lampLight(p, n), 0)))
        } }
        for i in 0..<(rows - 1) { for j in 0..<(cols - 1) {
            let a = start + UInt32(i * cols + j), b = a + 1, c = a + UInt32(cols), d = c + 1
            for k in [a, c, b, b, c, d] { propIndices.append(k) }
        } }
    }

    // MARK: Cabin

    /// Two slopes with a thick, rounded load of snow. `top` is the middle of the ridge, `u` runs along it and `w` across.
    private func roof(_ top: F3, _ u: F3, _ w: F3, along: Float, across: Float, drop: Float, eave: Float, sides: [Float] = [-1, 1], thick: Float = 1) {
        let up = F3(0, 1, 0)
        for side in sides {
            let slope = simd_normalize(w * side * across - up * drop), n = simd_normalize(up * across + w * side * drop)
            let run = simd_length(F2(across, drop)) + eave, cols = 26, rows = 14
            func p(_ i: Int, _ j: Int, _ lift: Float) -> F3 {
                let k = Float(i) / Float(cols) * 2 - 1, t = Float(j) / Float(rows)
                let end = 1 - pow(abs(k), 14), eaves = 1 - pow(t, 9)
                let lump = (0.17 + 0.05 * noise(k * 2.6 + side * 9, t * 2.2) + 0.03 * noise(k * 7, t * 5 + side)) * thick
                let droop = lift * 0.07 * (0.5 + noise(k * 4.5, side * 3)) * smooth(0.8, 1, t)
                return top + u * k * along * (1 + 0.02 * lift) + slope * (t * run + droop) + n * (0.02 + lift * lump * max(end, 0).squareRoot() * max(eaves, 0).squareRoot())
            }
            for i in 0..<cols { for j in 0..<rows {
                func v(_ i: Int, _ j: Int) -> PropVertex {
                    let a = p(max(i - 1, 0), j, 1), b = p(min(i + 1, cols), j, 1), c = p(i, max(j - 1, 0), 1), d = p(i, min(j + 1, rows), 1)
                    var m = simd_normalize(simd_cross(b - a, d - c)); if simd_dot(m, n) < 0 { m = -m }
                    return PropVertex(p: F4(p(i, j, 1), Mat.plank), n: F4(m, 1), c: F4(1, 0, 0, 0))
                }
                [v(i, j), v(i + 1, j), v(i, j + 1), v(i, j + 1), v(i + 1, j), v(i + 1, j + 1)].forEach(add)
            } }
            quad(p(0, 0, 0) - n * 0.07, p(cols, 0, 0) - n * 0.07, p(cols, rows, 0) - n * 0.07, p(0, rows, 0) - n * 0.07, Mat.plank) { _ in F4(0, 0.05, 0, 0) }
            // the boards along the edge of the roof
            for k: Float in [-1, 1] {
                let a = top + u * k * along * 0.985 - n * 0.05
                stick(from: a - slope * 0.02, to: a + slope * run, 0.055, 0.055, sides: 4, dark: 0.30)
            }
        }
    }

    /// The triangle of wall under a roof. `o` is the middle of its lower edge.
    private func gable(_ o: F3, out: F3, across: F3, rise: Float) {
        let a = o - across, b = o + across, t = o + F3(0, rise, 0), flip = simd_dot(simd_cross(b - a, t - a), out) > 0
        for p in flip ? [a, b, t] : [b, a, t] { add(PropVertex(p: F4(p, Mat.plank), n: F4(out, 1), c: F4(0, p.y - o.y, simd_dot(p - o, simd_normalize(across)), 0))) }
    }

    /// A lit window with a frame and a cross. `c` is on the wall, `out` points away from it.
    private func window(_ c: F3, out: F3, _ wide: Float, _ tall: Float, bars: (Int, Int) = (2, 2)) {
        let warm = F3(1.35, 0.80, 0.30), r = simd_cross(F3(0, 1, 0), out), up = F3(0, 1, 0), f: Float = 0.045
        func pane(_ x0: Float, _ x1: Float, _ y0: Float, _ y1: Float) {
            let q = c + out * 0.03
            quad(q + r * x0 + up * y0, q + r * x1 + up * y0, q + r * x1 + up * y1, q + r * x0 + up * y1, Mat.glow) { p in
                F4(warm * (1.12 - 0.35 * ((p.y - c.y) / tall * 0.5 + 0.5)), 0) }
        }
        for i in 0..<bars.0 { for j in 0..<bars.1 {
            let w = 2 * wide / Float(bars.0), h = 2 * tall / Float(bars.1), x = -wide + Float(i) * w, y = -tall + Float(j) * h
            pane(x + 0.018, x + w - 0.018, y + 0.018, y + h - 0.018)
        } }
        let q = c + out * 0.02
        for s: Float in [-1, 1] {
            stick(from: q + r * s * (wide + f * 0.6) - up * (tall + f), to: q + r * s * (wide + f * 0.6) + up * (tall + f), f, f, sides: 4, dark: 0.45)
            stick(from: q - r * (wide + f) + up * s * (tall + f * 0.6), to: q + r * (wide + f) + up * s * (tall + f * 0.6), f, f, sides: 4, dark: 0.45)
        }
        for i in 1..<max(bars.0, 2) where bars.0 > 1 { let x = -wide + Float(i) * 2 * wide / Float(bars.0); stick(from: q + r * x - up * tall, to: q + r * x + up * tall, 0.022, 0.022, sides: 4, dark: 0.45) }
        for j in 1..<max(bars.1, 2) where bars.1 > 1 { let y = -tall + Float(j) * 2 * tall / Float(bars.1); stick(from: q - r * wide + up * y, to: q + r * wide + up * y, 0.022, 0.022, sides: 4, dark: 0.45) }
    }

    /// A chimney of rough stones with a cap of snow.
    private func chimney(from o: F3, height: Float, wide: Float, rng: inout RNG) {
        let rows = Int(height / 0.17)
        for i in 0...rows { for k in 0..<4 {
            let a = Float(k) * .pi / 2 + (i % 2 == 0 ? 0.35 : 1.1), t = Float(i) / Float(rows), r = wide * (1.12 - 0.28 * t)
            rock(at: o + F3(cos(a) * r * 0.55, t * height, sin(a) * r * 0.55), size: F3(r * 0.66, 0.12, r * 0.66) * rng.f(0.9, 1.1), snowless: i < rows, blocksLight: false, cuts: 10, rng: &rng)
        } }
    }

    private func toPole(_ from: F3, _ by: F2) {
        let foot = F3(by.x, ground(by.x, by.y), by.y), tip = foot + F3(0, 2.15, 0)
        stick(from: foot - F3(0, 0.1, 0), to: tip, 0.045, 0.035, sides: 8, dark: 0.35)
        lights(from: tip - F3(0, 0.05, 0), to: from, sag: 0.42, count: 8)
    }

    /// A log cabin seen from one end, with a deep porch along the side that faces the fire.
    private func cabin(at spot: F2, turn: Float, rng: inout RNG) {
        let o = F3(spot.x, ground(spot.x, spot.y) - 0.10, spot.y), up = F3(0, 1, 0)
        let u = F3(-cos(turn), 0, sin(turn)), w = F3(sin(turn), 0, cos(turn))       // to the end we see, and to the porch
        let half = F3(1.95, 0.92, 1.15), wall = o + up * (half.y + 0.12), ridge: Float = 1.25, r: Float = 0.108
        box(wall, half, turn: turn, mat: Mat.plank, dark: true)
        let count = Int(2 * half.y / (r * 1.82))
        for i in 0...count {                // logs, crossing at the corners
            let y = -half.y + r * 0.9 + Float(i) * r * 1.82, tone = 0.10 + 0.14 * rng.f(0, 1)
            for s: Float in [-1, 1] {
                stick(from: wall + up * y + w * s * half.z - u * (half.x + 0.24), to: wall + up * y + w * s * half.z + u * (half.x + 0.24), r, r, sides: 9, dark: tone)
                if i < count { stick(from: wall + up * (y + r * 0.9) + u * s * half.x - w * (half.z + 0.24), to: wall + up * (y + r * 0.9) + u * s * half.x + w * (half.z + 0.24), r, r, sides: 9, dark: tone) }
            }
        }
        for s: Float in [-1, 1] {
            gable(wall + up * half.y + u * s * (half.x + 0.02), out: u * s, across: w * half.z, rise: ridge)
        }
        roof(wall + up * (half.y + ridge + 0.05), u, w, along: half.x + 0.38, across: half.z, drop: ridge, eave: 0.30)
        // the porch: its roof carries on from the eaves, less steep
        let deep: Float = 1.25, front = wall + w * (half.z + 0.10)
        roof(front + up * (half.y + 0.10), u, w, along: half.x + 0.30, across: deep, drop: 0.42, eave: 0.12, sides: [1], thick: 0.8)
        box(o + up * 0.06 + w * (half.z + deep * 0.5), F3(half.x + 0.15, 0.10, deep * 0.5 + 0.08), turn: turn, mat: Mat.plank)
        let line = front + w * (deep - 0.12)
        for k: Float in [-1, -0.01, 0.47, 1] {
            let p = line + u * k * (half.x + 0.05)
            stick(from: p - up * (half.y + 0.05), to: p + up * (half.y - 0.36), 0.065, 0.06, sides: 7, dark: 0.12)
        }
        stick(from: line - u * (half.x + 0.2) + up * (half.y - 0.36), to: line + u * (half.x + 0.2) + up * (half.y - 0.36), 0.065, 0.065, sides: 7, dark: 0.12)
        for s: Float in [-1, 1] {
            let a = line + u * s * (half.x + 0.05) - up * (half.y - 0.10), b = line + u * (s < 0 ? -0.01 : 0.47) * (half.x + 0.05) - up * (half.y - 0.10)
            for k in 1...5 { let p = a + (b - a) * Float(k) / 6; stick(from: p, to: p + up * 0.42, 0.022, 0.022, sides: 5, dark: 0.25) }
            stick(from: a + up * 0.44, to: b + up * 0.44, 0.035, 0.035, sides: 6, dark: 0.12)
        }
        let skin = wall + w * (half.z + r)
        for at: Float in [-1.27, 0.74] { window(skin + u * at + up * 0.02, out: w, 0.34, 0.30, bars: (3, 2)) }
        box(skin - u * 0.35 - up * 0.18, F3(0.33, 0.70, 0.04), turn: turn, mat: Mat.plank, dark: true)
        window(skin - u * 0.35 + w * 0.04 + up * 0.20, out: w, 0.15, 0.15)
        window(wall + u * (half.x + r) + up * 0.02 + w * 0.45, out: u, 0.24, 0.28)
        window(wall + u * (half.x + 0.03) + up * (half.y + 0.42) + w * 0.02, out: u, 0.17, 0.17)
        chimney(from: wall - up * half.y - u * (half.x + 0.24) - w * 0.42, height: 2 * half.y + ridge + 0.62, wide: 0.36, rng: &rng)
        let a = line - u * (half.x + 0.18) + up * (half.y - 0.44), b = line + u * (half.x + 0.18) + up * (half.y - 0.44)
        lights(from: a, to: b, sag: 0.13, count: 12)
        toPole(a, F2(-4.25, -7.6))
        stands(F4(o + up * 0.9, 2.1))
    }

    private func lights(from a: F3, to b: F3, sag: Float, count: Int) {
        func p(_ t: Float) -> F3 { a + (b - a) * t - F3(0, sag * 4 * t * (1 - t), 0) }
        for i in 0..<16 { stick(from: p(Float(i) / 16), to: p(Float(i + 1) / 16), 0.009, 0.009, sides: 4, dark: 0.6) }
        for i in 0..<count { bulb(p((Float(i) + 0.5) / Float(count)) - F3(0, 0.055, 0), 0.042, F3(1.45, 1.05, 0.48)) }
    }

    func lantern(at o: F3) {
        stands(F4(o + F3(0, 0.05, 0), 0.13))
        for y: Float in [0.03, 0.31] { box(o + F3(0, y, 0), F3(0.085, 0.025, 0.085), turn: 0.4, mat: Mat.plank) }
        box(o + F3(0, 0.17, 0), F3(0.055, 0.11, 0.055), turn: 0.4, mat: Mat.glow, color: F3(1.5, 1.12, 0.62))
        for a in 0..<4 {
            let d = F3(cos(0.4 + .pi / 4 + Float(a) * .pi / 2), 0, -sin(0.4 + .pi / 4 + Float(a) * .pi / 2)) * 0.105
            stick(from: o + d, to: o + d + F3(0, 0.32, 0), 0.008, 0.008, sides: 4, dark: 0.6)
        }
        stick(from: o + F3(-0.06, 0.33, 0), to: o + F3(0, 0.42, 0), 0.007, 0.007, sides: 4, dark: 0.6)
        stick(from: o + F3(0, 0.42, 0), to: o + F3(0.06, 0.33, 0), 0.007, 0.007, sides: 4, dark: 0.6)
    }

    // MARK: Bare trees

    /// A thin tapering branch. `dark` is how far its bark is towards black, and above 0.3 no snow lies on it.
    func stick(from a: F3, to b: F3, _ ra: Float, _ rb: Float, sides: Int, dark: Float) {
        let axis = simd_normalize(b - a), len = simd_length(b - a)
        let u = simd_normalize(simd_cross(axis, abs(axis.y) > 0.9 ? F3(1, 0, 0) : F3(0, 1, 0))), v = simd_cross(axis, u)
        func pt(_ end: Int, _ j: Int) -> PropVertex {
            let k = Float(j % sides) / Float(sides) * 2 * .pi, n = cos(k) * u + sin(k) * v
            return PropVertex(p: F4((end == 0 ? a : b) + n * (end == 0 ? ra : rb), Mat.bark), n: F4(n, 1), c: F4(dark, Float(end) * len, Float(j) / Float(sides), 0))
        }
        for j in 0..<sides { [pt(0, j), pt(1, j), pt(0, j + 1), pt(0, j + 1), pt(1, j), pt(1, j + 1)].forEach(add) }
    }

    /// One unbroken tube through all the points, for anything made of several pieces: its bark runs on from piece to piece,
    /// and the line where the pattern closes is on the side we never see.
    func limb(_ path: [F3], _ radii: [Float], sides: Int, dark: Float) {
        var rings: [[PropVertex]] = [], along: Float = 0
        let eye = kind.view.pos; var u = F3(path[0].x - eye.x, 0, path[0].z - eye.z)
        for i in path.indices {
            let axis = simd_normalize(path[min(i + 1, path.count - 1)] - path[max(i - 1, 0)])
            u -= axis * simd_dot(u, axis)
            u = simd_length(u) > 1e-3 ? simd_normalize(u) : simd_normalize(simd_cross(axis, F3(0.3, 0.2, 1)))
            let v = simd_cross(axis, u)
            if i > 0 { along += simd_length(path[i] - path[i - 1]) }
            rings.append((0...sides).map { j in
                let k = Float(j % sides) / Float(sides) * 2 * .pi, n = cos(k) * u + sin(k) * v
                return PropVertex(p: F4(path[i] + n * radii[i], Mat.bark), n: F4(n, 1), c: F4(dark, along, Float(j) / Float(sides), 0))
            })
        }
        for (a, b) in zip(rings, rings.dropFirst()) { for j in 0..<sides { [a[j], b[j], a[j + 1], a[j + 1], b[j], b[j + 1]].forEach(add) } }
    }

    private func bareTree(at o: F3, height: Float, lean: F3, rng: inout RNG) {
        func grow(_ from: F3, _ dir: F3, _ length: Float, _ radius: Float, _ depth: Int) {
            var p = from, d = simd_normalize(dir), r = radius, path = [from], radii = [radius]
            defer { limb(path, radii, sides: depth == 0 ? 10 : 6, dark: 0.08) }
            let parts = depth == 0 ? 9 : 5, bend: Float = depth == 0 ? 0.11 : 0.20
            for i in 0..<parts {
                // crooked, and bending back up towards the light
                d = simd_normalize(d + F3(rng.f(-bend, bend), 0.07 + rng.f(-0.06, 0.08), rng.f(-bend, bend)))
                let q = p + d * length / Float(parts), thinner = radius * (1 - 0.86 * Float(i + 1) / Float(parts))
                p = q; r = max(thinner, 0.004)
                path.append(p); radii.append(r)
                guard depth < 3, i >= (depth == 0 ? 3 : 0), i < parts - 1 else { continue }
                for _ in 0..<(depth == 0 ? 2 : 1) {
                    let a = rng.f(0, 2 * .pi), side = simd_normalize(simd_cross(d, F3(cos(a), 0.3, sin(a))))
                    grow(p, d * 0.62 + side * rng.f(0.65, 1.0), length * rng.f(0.40, 0.58), r * 0.68, depth + 1)
                }
            }
        }
        grow(o, lean, height, height * 0.030, 0)
    }
}
