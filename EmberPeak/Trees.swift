import Foundation
import simd

/// The kinds of tree. `cone` is the layered pine in Scene.swift, the only one on the original ledge.
enum Tree {
    /// `wide` is relative to the usual cone.
    case cone(wide: Float = 1)
    /// Separate drooping branches with gaps in between, heavy with snow.
    case laden
    /// A tall, narrow mountain fir.
    case spire
    /// A bare, crooked trunk with flat pads of needles. `lean` is how far its top hangs over, as a share of its height.
    case old(lean: F2)
    /// Dead: a broken trunk with stubs of branches.
    case snag
}

/// What a tree's shadow is worked out from: a cone that begins `from` of the way up.
struct Shade { var at: F3; var height, wide, from: Float }

extension SceneData {
    func plant(_ tree: Tree, _ x: Float, _ z: Float, _ height: Float, rng: inout RNG) {
        let o = F3(x, ground(x, z) - 0.05, z)
        switch tree {
        case .cone(let wide):
            pine(at: o, height: height, tiers: height > 6 ? 14 : height > 3 ? 11 : 7, segments: height > 6 ? 72 : 48, wide: wide, rng: &rng)
            shades.append(Shade(at: o, height: height, wide: 0.235 * wide, from: 0.10))
        case .laden:
            boughs(at: o, height: height, levels: height > 5 ? 19 : height > 2.5 ? 14 : 9, around: height > 2.5 ? 12 : 9, wide: 0.31, droop: 0.60, ragged: 0.28, rng: &rng)
            shades.append(Shade(at: o, height: height, wide: 0.24, from: 0.08))
        case .spire:
            boughs(at: o, height: height, levels: height > 5 ? 27 : 18, around: 9, wide: 0.125, droop: 0.95, ragged: 0.24, rng: &rng)
            shades.append(Shade(at: o, height: height, wide: 0.115, from: 0.05))
        case .old(let lean):
            oldPine(at: o, height: height, lean: lean, rng: &rng)
            shades.append(Shade(at: o + F3(lean.x, 0, lean.y) * height * 0.5, height: height, wide: 0.30, from: 0.5))
        case .snag:
            snag(at: o, height: height, rng: &rng)
            shades.append(Shade(at: o, height: height, wide: 0.02, from: 0))
        }
        stands(F4(x, o.y + 0.25, z, height * 0.07))
    }

    /// Branches on a straight trunk. Vertices mean the same as in pine(): c.x runs from the trunk to the tip.
    private func boughs(at o: F3, height: Float, levels: Int, around: Int, wide: Float, droop: Float, ragged: Float, rng: inout RNG) {
        let phase = rng.f(0, 6.28), lean = F3(rng.f(-0.03, 0.03), 0, rng.f(-0.03, 0.03)) * height
        func core(_ t: Float) -> F3 { o + lean * t + F3(0, height * t, 0) }
        limb((0...6).map { core(Float($0) / 6 * 0.97) - F3(0, $0 == 0 ? 0.3 : 0, 0) }, (0...6).map { height * 0.021 * (1.04 - Float($0) / 6) }, sides: 8, dark: 0.35)
        var turn = rng.f(0, 6.28)
        for l in 0..<levels {
            let k = (Float(l) + 0.4) / Float(levels), t = 0.09 + 0.88 * k
            // a full skirt low down, thinning to a point, and never quite even
            let reach = height * wide * pow(1 - k, 0.80) * smooth(-0.25, 0.10, k) + height * 0.018
            let count = max(4, Int(Float(around) * (1 - 0.35 * k)))
            turn += 2.39996 / 2
            for b in 0..<count {
                let a = turn + (Float(b) + rng.f(-0.28, 0.28)) / Float(count) * 2 * .pi
                let length = reach * rng.f(1 - ragged * 1.5, 1 + ragged * 0.6)
                bough(from: core(min(t + rng.f(-0.4, 0.4) * 0.88 / Float(levels), 0.985)), towards: a, length: length,
                      width: min(length * 0.27, height * 0.055) + height * 0.007, droop: droop * rng.f(0.75, 1.25), snow: rng.f(0.15, 1.35),
                      phase: phase, sway: (t * t) * height * 0.011, rng: &rng)
            }
        }
        // the tip: one thin shoot with a few short twigs
        stick(from: core(0.95), to: core(1.02), height * 0.006, 0.003, sides: 5, dark: 0.35)
        for b in 0..<5 { bough(from: core(0.965 + 0.01 * Float(b)), towards: Float(b) * 2.4 + phase, length: height * (0.034 - 0.005 * Float(b)), width: height * 0.007, droop: 0.9, snow: 1.2, phase: phase, sway: height * 0.011, rng: &rng) }
    }

    /// One branch: a jagged leaf shape, arched along its length and across it.
    private func bough(from o: F3, towards a: Float, length: Float, width: Float, droop: Float, snow: Float, phase: Float, sway: Float, rng: inout RNG) {
        let out = F3(cos(a), 0, sin(a)), side = F3(-sin(a), 0, cos(a)), steps = length > 0.5 ? 11 : 7
        let teeth = (0...steps * 2).map { _ in rng.f(0.78, 1.15) }
        func spine(_ m: Float) -> F3 {          // leaves the trunk rising a little, sags under the snow, and lifts its tip
            o + out * length * m * (1 - 0.16 * max(droop, 0) * m) + F3(0, length * (0.16 * m - droop * m * m * 0.95 + 0.20 * max(droop, 0) * m * m * m * m), 0)
        }
        func point(_ i: Int, _ s: Int) -> F3 {
            let m = Float(i) / Float(steps), tooth: Float = i % 2 == 0 ? 0.46 : 1
            let w = width * (0.22 + 1.15 * sin(min(m * 1.05 + 0.10, 1) * .pi * 0.86)) * tooth * teeth[i * 2 + (s > 0 ? 1 : 0) - (i == steps ? 1 : 0)] * (i == steps ? 0 : 1)
            return spine(min(m - (s != 0 ? 0.05 : 0), 1)) + side * Float(s) * w - F3(0, abs(Float(s)) * w * 0.55, 0)
        }
        func v(_ i: Int, _ s: Int) -> PropVertex {
            let m = Float(i) / Float(steps), along = spine(min(m + 0.08, 1)) - spine(max(m - 0.08, 0))
            var n = simd_normalize(simd_cross(side, along)); if n.y < 0 { n = -n }
            n = simd_normalize(n + side * Float(s) * 0.55 + out * 0.25)
            return PropVertex(p: F4(point(i, s), Mat.pine), n: F4(n, snow - abs(Float(s)) * 0.30), c: F4(max(m, 0.02), 0.001, phase, sway * (0.5 + 0.5 * m)))
        }
        for i in 0..<steps { for s in [-1, 0] { [v(i, s), v(i + 1, s), v(i, s + 1), v(i, s + 1), v(i + 1, s), v(i + 1, s + 1)].forEach(add) } }
    }

    private func oldPine(at o: F3, height: Float, lean: F2, rng: inout RNG) {
        let phase = rng.f(0, 6.28), parts = 14, thick = height * 0.034
        // the trunk swings one way and back, further out the higher it gets
        var path: [F3] = []
        for i in 0...parts {
            let t = Float(i) / Float(parts), swing = height * 0.045 * sin(t * 6.5 + phase) * t
            path.append(o + F3(lean.x * height * t * t + swing, height * 0.93 * t - (i == 0 ? 0.3 : 0), lean.y * height * t * t + swing * 0.6))
        }
        limb(path, (0...parts).map { thick * (1.05 - 0.80 * Float($0) / Float(parts)) }, sides: 10, dark: 0.04)
        func pad(_ c: F3, _ r: Float) {          // a flat cushion of needles with a jagged, drooping rim
            let segments = 26, rings: [Float] = [0.02, 0.45, 0.80, 1]
            let long = rng.f(0, 3.14), jag = (0..<segments).map { i in (i % 2 == 0 ? 1.0 : 0.80) * rng.f(0.86, 1.12) }, load = (0..<segments).map { _ in rng.f(0.15, 1.1) }
            func p(_ s: Int, _ k: Int, _ under: Bool) -> PropVertex {
                let i = s % segments, a = Float(i) / Float(segments) * 2 * .pi, m = rings[k]
                let q = r * m * (k == 3 ? jag[i] : 1) * (1 + 0.28 * cos(2 * (a - long)))
                let y = under ? -r * (0.10 + 0.10 * m) : r * (0.34 * (1 - m * m) - 0.20 * m * m * m)
                let n = under ? F3(cos(a) * 0.3, -1, sin(a) * 0.3) : F3(cos(a) * m * 0.9, 0.95 - 0.35 * m, sin(a) * m * 0.9)
                return PropVertex(p: F4(c + F3(cos(a) * q, y, sin(a) * q), Mat.pine), n: F4(simd_normalize(n), under ? -2 : load[i]), c: F4(m, 0.001, phase, height * 0.006))
            }
            for k in 0..<3 { for s in 0..<segments { for under in [false, true] {
                [p(s, k, under), p(s, k + 1, under), p(s + 1, k, under), p(s + 1, k, under), p(s, k + 1, under), p(s + 1, k + 1, under)].forEach(add)
            } } }
        }
        var a = phase
        for i in 0..<9 {
            let t = 0.46 + 0.50 * Float(i) / 8, at = t * Float(parts), j = min(Int(at), parts - 1), from = path[j] + (path[j + 1] - path[j]) * (at - Float(j))
            a += 2.39996 + rng.f(-0.4, 0.4)
            let reach = height * 0.30 * (1.12 - t) / 0.66 * rng.f(0.75, 1.2) + height * 0.05, d = F3(cos(a), 0, sin(a))
            let elbow = from + d * reach * 0.55 + F3(0, reach * 0.05, 0), tip = from + d * reach + F3(0, reach * 0.26, 0)
            limb([from, elbow, tip], [thick * 0.34 * (1.2 - t), thick * 0.24 * (1.2 - t), thick * 0.12], sides: 6, dark: 0.10)
            pad(tip + F3(0, height * 0.01, 0), height * rng.f(0.105, 0.145) * (1.18 - 0.35 * t))
            if i % 2 == 0 { pad(elbow + F3(rng.f(-0.03, 0.03), 0.035, rng.f(-0.03, 0.03)) * height, height * rng.f(0.075, 0.10)) }
        }
        pad(path[parts] + F3(0, height * 0.015, 0), height * 0.12)
        for _ in 0..<3 {         // dead stubs below the crown
            let j = Int(rng.f(3, 6)), b = rng.f(0, 6.28), d = F3(cos(b), 0.25, sin(b))
            stick(from: path[j], to: path[j] + d * height * rng.f(0.03, 0.08), thick * 0.22, thick * 0.06, sides: 5, dark: 0.15)
        }
    }

    private func snag(at o: F3, height: Float, rng: inout RNG) {
        let thick = height * 0.036, top = o + F3(rng.f(-0.05, 0.05), 1, rng.f(-0.05, 0.05)) * height
        limb([o - F3(0, 0.3, 0), o + (top - o) * 0.6, top], [thick, thick * 0.62, thick * 0.12], sides: 9, dark: 0.12)
        for i in 0..<9 {
            let t = 0.28 + 0.62 * Float(i) / 8, a = Float(i) * 2.39996 + rng.f(-0.4, 0.4), long = height * rng.f(0.10, 0.26) * (1.2 - t)
            let from = o + (top - o) * t, mid = from + F3(cos(a), rng.f(-0.1, 0.25), sin(a)) * long
            stick(from: from, to: mid, thick * 0.26 * (1.2 - t), thick * 0.14 * (1.2 - t), sides: 5, dark: 0.12)
            if i % 2 == 0 { stick(from: mid, to: mid + F3(cos(a + 0.5), 0.5, sin(a + 0.5)) * long * 0.7, thick * 0.14 * (1.2 - t), 0.004, sides: 5, dark: 0.12) }
        }
    }

    // MARK: Undergrowth

    /// Not in the camp, in front of the camera, or inside something else.
    private func open(_ x: Float, _ z: Float, _ room: Float) -> Bool {
        let cam = kind.view.pos
        return simd_length(F2(x, z) - F2(Self.fire.x, Self.fire.z)) > 2.6 + room && simd_length(F2(x, z) - F2(cam.x, cam.z)) > 4
            && !(occluders + contacts).contains { simd_length(F2($0.x - x, $0.z - z)) < $0.w + room }
    }

    /// Where on the ground something stands that is `away` metres from the camera and this far across a 16:9 picture:
    /// -1 is its left edge, 1 its right one, and beyond those only wider screens can see it.
    func beside16by9(_ across: Float, _ away: Float) -> F2 {
        F2(kind.view.pos.x + across * tan(kind.view.angle * .pi / 180) * 16 / 9 * away, kind.view.pos.z - away)
    }

    /// Fills the parts of the scene that only ultrawide screens show, up to 4.2 times as wide as high.
    func sides() {
        guard kind != .cave else { return }
        beside = true; defer { beside = false }
        var rng = RNG(41)
        let reach: ClosedRange<Float> = switch kind { case .dusk: 6.5...12.5; case .sunrise: 6.5...24; case .morning: 11...27; default: 7...18 }
        let tall: ClosedRange<Float> = switch kind { case .dusk: 2.2...7; case .sunrise: 3.5...8.5; case .morning: 3.5...9; default: 3.5...10 }
        for side: Float in [-1, 1] {
            let count = kind == .dusk ? 9 : 12
            for i in 0..<count {
                for _ in 0..<30 {        // until it finds room
                    let across = 1.10 + 1.35 * (Float(i) + rng.f(0, 1)) / Float(count), away = rng.f(reach.lowerBound, reach.upperBound), at = beside16by9(side * across, away)
                    let height = rng.f(tall.lowerBound, tall.upperBound) * (0.7 + 0.3 * smooth(6, 14, away)), pick = rng.f(0, 1)
                    let tree: Tree = kind == .dusk ? (pick < 0.6 ? .cone(wide: rng.f(0.7, 1.1)) : .laden) : pick < 0.42 ? .laden : pick < 0.80 ? .spire : pick < 0.92 ? .cone(wide: rng.f(0.7, 1.1)) : .snag
                    // its branches stay out of a 16:9 picture too, also when the camera sways
                    let margin = height * 0.30 / (tan(kind.view.angle * .pi / 180) * 16 / 9 * away) + 0.06
                    guard across - margin > 1, at.y > edgeZ(at.x) + 0.5, abs(at.x) < kind.plot.x.upperBound - 1, open(at.x, at.y, height * 0.10) else { continue }
                    plant(tree, at.x, at.y, height, rng: &rng)
                    // something at its foot
                    for _ in 0..<2 {
                        let x = at.x + side * rng.f(-0.2, 1.8), z = at.y + rng.f(0.6, 1.8), what = rng.f(0, 1)
                        guard z > edgeZ(x) + 0.3, open(x, z, 0.35), abs(x - kind.view.pos.x) > 1.06 * abs(beside16by9(1, kind.view.pos.z - z).x - kind.view.pos.x) + 0.5 else { continue }
                        if what < 0.45 {
                            let s = rng.f(0.25, 0.75)
                            rock(at: F3(x, ground(x, z) + s * 0.15, z), size: F3(s * 1.25, s * 0.8, s), blocksLight: false, rng: &rng)
                            contacts.append(F4(x, ground(x, z), z, s * 0.85))
                        } else if what < 0.75 { plant(.laden, x, z, rng.f(0.7, 1.6), rng: &rng) }
                        else { shrub(at: F3(x, ground(x, z) - 0.05, z), height: rng.f(0.4, 0.8), rng: &rng) }
                    }
                    break
                }
            }
        }
    }

    /// Breaks up the line where the ground drops away, and the open snow: rocks in the lip, saplings, shrubs and dry grass.
    func undergrowth(rng: inout RNG) {
        var x: Float = -26
        while x < 26 {
            x += rng.f(0.25, 1.0)
            let clump = noise(x * 0.35, 3.7, seed: 31)
            if clump < -0.22 { continue }       // some stretches stay clear, so it doesn't look like a hedge
            let lip = edgeZ(x), what = rng.f(0, 1)
            if what < 0.42 {        // bedrock showing in the lip, part of it hanging over
                let s = rng.f(0.22, 0.62) * (1 + clump), z = lip + rng.f(-0.10, 0.45)
                guard open(x, z, s) else { continue }
                rock(at: F3(x, ground(x, lip + 0.35) - s * 0.12, z), size: F3(s * rng.f(1.0, 1.5), s * rng.f(0.5, 0.8), s), blocksLight: false, rng: &rng)
                if s > 0.35 { contacts.append(F4(x, ground(x, z), z, s * 0.8)) }
            } else {
                let z = lip + rng.f(0.35, 1.9)
                guard open(x, z, 0.3) else { continue }
                if what < 0.62, kind != .cave { plant(rng.f(0, 1) < 0.6 ? .laden : .spire, x, z, rng.f(0.6, 1.9), rng: &rng) }
                else if what < 0.78 { shrub(at: F3(x, ground(x, z) - 0.05, z), height: rng.f(0.35, 0.85), rng: &rng) }
                else { grass(at: x, z, size: rng.f(0.7, 1.3), rng: &rng) }
            }
        }
        // tufts and stones over the open ground, in patches
        for _ in 0..<260 {
            let x = rng.f(-16, 16), z = rng.f(edgeZ(0), kind.view.pos.z - 3)
            guard z > edgeZ(x) + 0.6, noise(x * 0.28, z * 0.28, seed: 33) > 0.16, open(x, z, 0.25) else { continue }
            if kind == .cave, z > 3 { continue }
            if rng.f(0, 1) < 0.80 { grass(at: x, z, size: rng.f(0.6, 1.1), rng: &rng) }
            else { let s = rng.f(0.08, 0.20); rock(at: F3(x, ground(x, z), z), size: F3(s * 1.3, s * 0.7, s), blocksLight: false, rng: &rng) }
        }
        if kind == .starlight {         // stalks right in front of you, to look past
            for (x, z, size) in [(Float(-5.35), Float(3.3), Float(1.0)), (-5.05, 3.1, 0.8), (-1.75, 3.3, 1.1), (-1.45, 3.0, 0.9), (-1.2, 3.35, 1.0), (-3.95, 2.7, 0.55)] { grass(at: x, z, size: size, rng: &rng) }
        }
    }

    private func grass(at x: Float, _ z: Float, size: Float, rng: inout RNG) {
        for _ in 0..<Int(rng.f(8, 15)) {
            let a = rng.f(0, 6.28), r = 0.09 * size * rng.f(0, 1), from = F3(x + cos(a) * r, 0, z + sin(a) * r)
            let foot = F3(from.x, ground(from.x, from.z) - 0.03, from.z), tall = rng.f(0.18, 0.46) * size, out = F3(cos(a), 0, sin(a)) * tall
            let bend = foot + out * 0.16 + F3(0, tall * 0.68, 0), tip = foot + out * rng.f(0.40, 0.75) + F3(0, tall * rng.f(0.80, 1.05), 0)
            stick(from: foot, to: bend, 0.0085 * size, 0.0065 * size, sides: 3, dark: 0.32)
            stick(from: bend, to: tip, 0.0065 * size, 0.0015, sides: 3, dark: 0.32)
        }
    }

    private func shrub(at o: F3, height: Float, rng: inout RNG) {
        for _ in 0..<Int(rng.f(5, 9)) {
            let a = rng.f(0, 6.28), d = simd_normalize(F3(cos(a) * 0.7, 1, sin(a) * 0.7)), mid = o + d * height * rng.f(0.40, 0.60)
            stick(from: o, to: mid, height * 0.020, height * 0.013, sides: 5, dark: 0.10)
            for _ in 0..<3 {
                let b = a + rng.f(-1.0, 1.0), tip = mid + simd_normalize(F3(cos(b) * 0.8, rng.f(0.5, 1.1), sin(b) * 0.8)) * height * rng.f(0.25, 0.50)
                stick(from: mid, to: tip, height * 0.012, 0.002, sides: 4, dark: 0.10)
            }
        }
    }
}
