import Foundation
import simd

// Everything static in the scene is generated here, once, at launch.
// World units are metres. The ledge sits at y = 0 and the camera looks towards -z.

typealias F2 = SIMD2<Float>
typealias F3 = SIMD3<Float>
typealias F4 = SIMD4<Float>

/// Distant terrain. p.w = baked sun visibility, n.w = curvature (0.5 = flat, 1 = ridge, 0 = gully)
struct TerrainVertex { var p: F4; var n: F4 }
/// Ledge and props. p.w = material, n.w = ambient occlusion, c = material parameters (c.w = sway weight)
struct PropVertex { var p: F4; var n: F4; var c: F4 }

enum Mat {
    static let ledge: Float = 0, rock: Float = 1, bark: Float = 2, woodEnd: Float = 3
    static let pine: Float = 4, coal: Float = 5
    static let glow: Float = 6, cloth: Float = 7, plank: Float = 8, cave: Float = 9
}

// MARK: Noise

@inline(__always) func hash(_ x: Int32, _ y: Int32) -> UInt32 {
    var h = UInt32(bitPattern: x) &* 0x8da6b343 ^ UInt32(bitPattern: y) &* 0xd8163841
    h = (h ^ (h >> 13)) &* 0x5bd1e995
    h = (h ^ (h >> 15)) &* 0x27d4eb2d
    return h ^ (h >> 16)
}

@inline(__always) func gradDot(_ h: UInt32, _ x: Float, _ y: Float) -> Float {
    switch h & 7 {
    case 0: return x + y
    case 1: return x - y
    case 2: return -x + y
    case 3: return -x - y
    case 4: return 1.414 * x
    case 5: return -1.414 * x
    case 6: return 1.414 * y
    default: return -1.414 * y
    }
}

/// Gradient noise, roughly -1...1. `period` > 0 makes it tile.
@inline(__always) func noise(_ x: Float, _ y: Float, period: Int32 = 0, seed: Int32 = 0) -> Float {
    let fx = x.rounded(.down), fy = y.rounded(.down)
    let ix = Int32(fx), iy = Int32(fy)
    let u = x - fx, v = y - fy
    @inline(__always) func h(_ a: Int32, _ b: Int32) -> UInt32 {
        if period > 0 {
            let pa = ((a % period) + period) % period, pb = ((b % period) + period) % period
            return hash(pa &+ seed &* 977, pb &+ seed &* 1361)
        }
        return hash(a &+ seed &* 977, b &+ seed &* 1361)
    }
    let su = u * u * u * (u * (u * 6 - 15) + 10), sv = v * v * v * (v * (v * 6 - 15) + 10)
    let a = gradDot(h(ix, iy), u, v), b = gradDot(h(ix &+ 1, iy), u - 1, v)
    let c = gradDot(h(ix, iy &+ 1), u, v - 1), d = gradDot(h(ix &+ 1, iy &+ 1), u - 1, v - 1)
    return (a + (b - a) * su) + ((c + (d - c) * su) - (a + (b - a) * su)) * sv
}

func ridged(_ x: Float, _ y: Float, octaves: Int) -> Float {
    var sum: Float = 0, amp: Float = 0.5, prev: Float = 1, px = x, py = y
    for _ in 0..<octaves {
        var n = 1 - abs(noise(px, py))
        n *= n
        sum += n * amp * prev
        prev = n
        let rx = px * 1.62 - py * 1.22, ry = px * 1.22 + py * 1.62   // rotate and scale by about 2
        px = rx + 3.7; py = ry - 1.9
        amp *= 0.5
    }
    return sum
}

@inline(__always) func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
    let t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)
}

struct RNG: RandomNumberGenerator {
    var s: UInt64
    init(_ seed: UInt64) { s = seed }
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func f(_ a: Float, _ b: Float) -> Float { Float.random(in: a...b, using: &self) }
}

// MARK: Scene

final class SceneData {
    static let fire = F3(-1.45, 0, -0.55)

    private static let terrainCols = 2000, terrainRows = 560
    let terrain = Pages<TerrainVertex>(capacity: terrainCols * terrainRows)
    let terrainIndices = Pages<UInt32>(capacity: terrainCols * terrainRows * 6)
    let props = Pages<PropVertex>(capacity: 1 << 24), propIndices = Pages<UInt32>(capacity: 1 << 25)
    /// Spheres that block firelight, so stones throw long flickering shadows.
    var occluders: [F4] = []
    /// Things too far from the fire for that. They only darken the snow at their feet.
    var contacts: [F4] = []
    /// A lantern that lights what is around it, in the cave.
    var lamp: F3?
    func lampLight(_ p: F3, _ n: F3) -> Float {
        guard let lamp else { return 0 }
        let to = lamp - p, d = simd_length(to)
        return max(simd_dot(to / d, n) * 0.7 + 0.3, 0) / (1 + d * d * 0.55)
    }
    /// Trees that throw a shadow in the sun.
    var shades: [Shade] = []

    /// Set while filling the sides that only wide screens show.
    var beside = false

    func stands(_ o: F4) {
        let far = simd_length(F2(o.x, o.z) - F2(Self.fire.x, Self.fire.z)) > 8 + o.w
        // the renderer takes at most 32 that block the firelight, and what fills the sides is out of its reach
        if beside || (far && kind != .dusk) { contacts.append(o) } else { occluders.append(o) }
    }

    let kind: SceneKind
    private let peaks: [Peak]

    init(_ kind: SceneKind) {
        self.kind = kind
        peaks = kind.peaks
        placeProps()
        buildLedge()
        buildTerrain()
        plantForest()
    }

    // MARK: Distant terrain

    /// The river that winds down from the mountains and leaves behind the woods, for the scene that has one. `shore` is how
    /// many metres it is to the water, below 0 on it, and `level` the height of the water nearby.
    private func water(_ x: Float, _ z: Float) -> (shore: Float, level: Float)? {
        guard kind == .morning, z < -900, z > -4300, abs(x) < 1800 else { return nil }
        let up = -z - 2250          // above and below the foot of the mountains
        func course(_ up: Float) -> Float { 420 + (up > 0 ? 210 * sin(up / 270) - up * 0.10 : 270 * sin(up / 350)) + 14 * noise(up / 120, 3.5) }
        let slant = (course(up + 10) - course(up - 10)) / 20
        let shore = abs(x - course(up)) / (1 + slant * slant).squareRoot() - (up > 0 ? 34 - up * 0.008 : 34 - up * 0.006)
        return (shore + max(z + 1120, 0) * 2.5, -172 + max(up - 270, 0) * 0.13 + min(up - 270, 0) * 0.015)
    }

    func height(_ x: Float, _ z: Float) -> Float {
        let wx = x + 150 * noise(x / 620, z / 620) + 40 * noise(x / 170, z / 170, seed: 3)
        let wz = z + 150 * noise(x / 620, z / 620, seed: 1) + 40 * noise(x / 170, z / 170, seed: 4)
        let far = smooth(700, 1900, (x * x + z * z).squareRoot())
        var sum: Float = 0
        for p in peaks {
            let sx = p.round ? x : wx, sz = p.round ? z : wz
            let d = ((sx - p.x) * (sx - p.x) + (sz - p.z) * (sz - p.z)).squareRoot() / p.r
            let e = p.h * (p.round ? exp(-d * d) : exp(-d))
            sum += e * e * e
        }
        var env = cbrt(sum)
        if !kind.spurs.isEmpty, x * x + z * z < 900 * 900 {
            let sx = x + 22 * noise(x / 75, z / 75, seed: 11), sz = z + 22 * noise(x / 75, z / 75, seed: 12)
            // gullies run down the sides and get deeper on the way
            let gully = ridged(x / 105 + 3.7, z / 105 + 8.2, octaves: 5) - 0.45
            for p in kind.spurs {
                let d = ((sx - p.x) * (sx - p.x) + (sz - p.z) * (sz - p.z)).squareRoot()
                let down = max((d * d + p.r * p.r * 0.12).squareRoot() - p.r * 0.35, 0)
                let side = p.h - 0.74 * down + gully * min(14 + down * 0.45, 52), k: Float = 16      // blended where two meet
                let m = max(k - abs(env - side), 0) / k
                env = max(env, side) + m * m * k * 0.25
            }
        }
        var h = kind.valley + env
        h += (ridged(x / 980 + 11.3, z / 980 + 4.1, octaves: 9) - 0.42) * (70 + min(env, 900) * 0.62) * far * kind.roughness
        if far < 1 {
            let near = 1 - far
            h += near * (noise(x / 46, z / 46) * 15 + noise(x / 17, z / 17) * 6 + (ridged(x / 60, z / 60, octaves: 6) - 0.4) * 44) * kind.nearRoughness
        }
        if let (shore, level) = water(x, z), shore < 340 {      // flat on the water, then banks that rise into the landscape
            h = shore < 0 ? level : simd_mix(level + shore * 0.05, max(h, level + 3), smooth(0, 340, shore))
        }
        return h
    }

    private func buildTerrain() {
        // Polar grid around the viewer, so triangles stay about the same size on screen at any distance.
        let cols = Self.terrainCols, rows = Self.terrainRows
        let r0: Float = 45, r1: Float = 12500, half: Float = 62 * .pi / 180
        let sun = kind.sunDir
        let sunFlat = simd_length(F2(sun.x, sun.z))
        do {
            nonisolated(unsafe) let out = terrain.base
            DispatchQueue.concurrentPerform(iterations: rows) { i in
                let r = r0 * pow(r1 / r0, Float(i) / Float(rows - 1))
                let e = max(0.5, r * 0.0022)
                for j in 0..<cols {
                    let a = -half + 2 * half * Float(j) / Float(cols - 1)
                    let x = r * sin(a), z = -r * cos(a)
                    let h = height(x, z)
                    let hx0 = height(x - e, z), hx1 = height(x + e, z)
                    let hz0 = height(x, z - e), hz1 = height(x, z + e)
                    let normal = simd_normalize(F3(hx0 - hx1, 2 * e, hz0 - hz1))
                    // broad curvature: ridges catch light, gullies stay dark
                    let w = e * 7
                    let avg = (height(x - w, z) + height(x + w, z) + height(x, z - w) + height(x, z + w)) / 4
                    let curv = min(max(0.5 + (h - avg) / (w * 1.4), 0), 1)
                    var vis: Float = 1, t = max(3, r * 0.006)
                    for _ in 0..<26 {
                        let y = h + sun.y / sunFlat * t
                        let g = height(x + sun.x / sunFlat * t, z + sun.z / sunFlat * t)
                        vis = min(vis, 0.5 + (y - g) / (t * 0.09))
                        if vis <= 0 { vis = 0; break }
                        t *= 1.24
                    }
                    if kind == .morning, r < 1300 {      // the snow in a wood lies in the shade of its trees, which reaches a little out of it
                        vis *= 1 - 0.95 * max(wooded(x, z), wooded(x + sun.x / sunFlat * 9, z + sun.z / sunFlat * 9)) * (1 - smooth(850, 1300, r))
                    }
                    let shore = water(x, z)?.shore ?? 200       // the length of the normal says how far the water is: 2 at its edge, more on it, 1 far away
                    out[i * cols + j] = TerrainVertex(p: F4(x, h, z, max(vis, 0)), n: F4(normal * (2 - min(max(shore / 200, -1), 1)), curv))
                }
            }
            terrain.count = cols * rows
        }
        for i in 0..<(rows - 1) {
            for j in 0..<(cols - 1) {
                let a = UInt32(i * cols + j), b = a + 1, c = a + UInt32(cols), d = c + 1
                for k in [a, c, b, b, c, d] { terrainIndices.append(k) }
            }
        }
    }

    /// 0...1: how much of a wood this is, for the scene with woods instead of scattered trees.
    private func wooded(_ x: Float, _ z: Float) -> Float {
        smooth(-0.05, 0.13, noise(x / 120, z / 62, seed: 9) + 0.42 * noise(x / 31, z / 27, seed: 10) + 0.18 * noise(x / 11, z / 11, seed: 11) - 0.10)
    }

    /// Dense stands with ragged edges and clearings: the trees keep a distance from each other instead of an even spread over
    /// the picture, get smaller towards the edge of a wood, and a few stand outside it.
    private func plantWoods() {
        var rng = RNG(78), planted = 0, taken: [SIMD2<Int32>: F2] = [:]
        let cell: Float = 5
        for _ in 0..<90000 where planted < kind.trees {
            let r = (rng.f(0, 1) * (950 * 950 - 75 * 75) + 75 * 75).squareRoot(), a = rng.f(-1.05, 1.05)
            let x = r * sin(a), z = -r * cos(a), wood = wooded(x, z), alone = rng.f(0, 1), size = rng.f(0, 1), shape = rng.f(0, 1)
            if wood < 0.12 && alone > 0.012 || wood >= 0.12 && alone > 0.25 + wood { continue }
            let room = simd_mix(5.2, 9.5, smooth(150, 800, r)), at = F2(x, z), n = Int32((room / cell).rounded(.up)), home = SIMD2(Int32((x / cell).rounded(.down)), Int32((z / cell).rounded(.down)))
            var free = true
            for i in -n...n { for j in -n...n where free { if let other = taken[home &+ SIMD2(i, j)], simd_length(other - at) < room { free = false } } }
            guard free else { continue }
            let h = height(x, z)
            if simd_normalize(F3(height(x - 2, z) - height(x + 2, z), 4, height(x, z - 2) - height(x, z + 2))).y < 0.50 { continue }
            taken[home] = at
            let tall = (6 + 9 * wood * (0.55 + 0.45 * size) + 3 * size) * simd_mix(1, 1.25, smooth(300, 900, r)), wide: Float = shape < 0.35 ? 0.72 : shape > 0.80 ? 1.2 : 1
            pine(at: F3(x, h - 0.6, z), height: tall * (wide < 1 ? 1.15 : wide > 1 ? 0.85 : 1), tiers: r < 230 ? 7 : r < 450 ? 5 : 4, segments: r < 230 ? 14 : r < 450 ? 10 : 7, wide: wide, rng: &rng)
            planted += 1
        }
    }

    private func plantForest() {
        if kind == .morning { plantWoods(); return }
        var rng = RNG(77)
        var planted = 0
        for _ in 0..<60000 where planted < kind.trees {
            let r = 70 * pow(16, rng.f(0, 1)), a = rng.f(-1.05, 1.05)
            let x = r * sin(a), z = -r * cos(a)
            let h = height(x, z)
            if h < kind.treeLine { continue }
            let slope = simd_normalize(F3(height(x - 2, z) - height(x + 2, z), 4, height(x, z - 2) - height(x, z + 2))).y
            if slope < 0.42 || noise(x / 40, z / 40, seed: 9) < -0.15 { continue }
            let tall = rng.f(6, 12.5) * kind.treeSize
            // from here a tree is only its outline: some slender, some broad
            let shape = kind == .dusk ? 0.5 : rng.f(0, 1), wide: Float = shape < 0.45 ? 0.55 : shape > 0.85 ? 1.25 : 1
            pine(at: F3(x, h - 0.6, z), height: tall * (wide < 1 ? 1.2 : wide > 1 ? 0.7 : 1), tiers: (r < 260 ? 7 : 5) + (wide < 1 ? 2 : 0), segments: r < 260 ? 18 : 10, wide: wide, rng: &rng)
            planted += 1
        }
    }

    // MARK: The ledge

    /// Where the ground drops away.
    func edgeZ(_ x: Float) -> Float {
        switch kind {
        case .dusk, .cave: break
        case .sunrise:      // runs from far on the left to beside the camera on the right
            return max(-15.5, -15.5 + 0.92 * (x + 9.5)) + 1.4 * noise(x * 0.23, 2.2) + 0.4 * noise(x * 1.1, 7.7) + 0.10 * noise(x * 4.1, 1.7)
        case .starlight: return -14 + 0.8 * noise(x * 0.2, 2.2) + 0.2 * noise(x * 1.1, 7.7)
        case .morning: return -11 + 2.2 * noise(x * 0.17, 5.2) + 0.5 * noise(x * 0.9, 7.7) + 0.10 * noise(x * 4.1, 1.7)
        }
        return -5.4 + 1.0 * noise(x * 0.33, 2.2) + 0.32 * noise(x * 1.25, 7.7) + 0.10 * noise(x * 4.1, 1.7)
            + 2.6 * smooth(1.2, 7.5, x) - 1.6 * smooth(-1.5, -7, x)
    }

    /// How deep the snow is pressed in here, on the path someone took to the fire.
    private func footprint(_ x: Float, _ z: Float) -> Float {
        guard kind == .sunrise || kind == .morning, z > 0.7, z < 13.5 else { return 0 }
        let step: Float = 0.36, n = ((z - 0.8) / step).rounded(), pz = 0.8 + n * step, t = pz - 0.8
        let middle = kind == .sunrise ? -1.2 + 0.21 * t + 0.55 * sin(t * 0.5) : -1.3 - 0.20 * t + 0.85 * sin(t * 0.42)
        let px = middle + (Int(n) & 1 == 0 ? 0.13 : -0.13) + 0.04 * noise(n * 3.1, 4.4)
        let a = (x - px) / 0.095, b = (z - pz) / 0.165, d = a * a + b * b
        return d > 6 ? 0 : (kind == .sunrise ? 0.5 : 1) * (0.085 * exp(-d * d) - 0.018 * exp(-(d - 2.4) * (d - 2.4) * 1.5))     // with a little rim
    }

    /// 0...1: how much sun reaches the snow, past the trees and stones.
    private func sunlight(_ p: F3) -> Float {
        let sun = kind.sunDir, flat = simd_length(F2(sun.x, sun.z)), s = F2(sun.x, sun.z) / flat, rise = sun.y / flat
        var lit: Float = 1
        for t in shades {
            let to = F2(t.at.x - p.x, t.at.z - p.z), along = simd_dot(to, s), high = t.height * t.wide
            guard along > -high else { continue }
            let miss = abs(to.x * s.y - to.y * s.x), up = (p.y + max(along, 0) * rise - t.at.y) / t.height
            guard up < 1, miss < high * 1.3 else { continue }
            let k = max((up - t.from - 0.02) / (0.90 - t.from), 0), tier = up * 12
            let r = up < t.from ? t.height * 0.022 : high * pow(1 - min(k, 1), 0.82) * (1.12 - 0.36 * (tier - tier.rounded(.down)))
            let soft = 0.02 + along * 0.008
            lit = min(lit, smooth(r - soft, r + soft, miss))
        }
        for o in occluders + contacts where o.w > 0.09 {
            let to = F3(o.x, o.y, o.z) - p, along = simd_dot(to, sun)
            if along > 0 { lit = min(lit, smooth(o.w * 0.9, o.w * 1.12, (max(simd_length_squared(to) - along * along, 0)).squareRoot())) }
        }
        return lit
    }

    func ledgeHeight(_ x: Float, _ z: Float) -> Float {
        var h = 0.16 * noise(x * 0.42, z * 0.42) + 0.05 * noise(x * 1.3, z * 1.3, seed: 5) + 0.012 * noise(x * 4, z * 4, seed: 6)
        switch kind {
        case .dusk: h += 1.5 * smooth(-3.9, -9.5, x) + 0.5 * smooth(4.5, 9, x)
        case .sunrise:
            let side = x + 1.45
            h += -0.15 * side * smooth(1.2, 6, abs(side)) + 0.11 * max(z - 2.5, 0) + 0.35 * noise(x * 0.19, z * 0.19, seed: 8) * smooth(3, 7, abs(side))
        case .cave: h += 1.3 * smooth(-4.6, -10, x) + 0.6 * smooth(5, 10, x) + 0.95 * smooth(3, 11, z) + 0.30 * abs(noise(x * 0.7, z * 0.7, seed: 8)) * smooth(2, 8, z)
        case .starlight: h += 0.42 * noise(x * 0.16, z * 0.16, seed: 8) * smooth(3, 9, simd_length(F2(x + 2, z - 1))) + 0.9 * smooth(-16, -30, x) + 0.7 * smooth(14, 28, x)
        case .morning:
            h += 5.0 * smooth(5, 15, z - 0.12 * (x + 5)) + 0.33 * (x + 5) * smooth(8, 13, z) + 1.6 * smooth(9, 22, abs(x + 2))
            h += 0.45 * noise(x * 0.21, z * 0.21, seed: 8) * smooth(3, 7, simd_length(F2(x + 1.45, z + 0.55)))
        }
        h -= footprint(x, z)
        let df = simd_length(F2(x, z) - F2(Self.fire.x, Self.fire.z))
        h = h * smooth(0.5, 1.9, df) - 0.10 * (1 - smooth(0.55, 1.15, df))   // flattened and melted around the fire
        let over = edgeZ(x) - z
        h += 0.13 * exp(-(over + 0.45) * (over + 0.45) / 0.16)                // wind-packed lip
        if over > 0 { h -= 5.5 * pow(over, 0.75) + 0.5 * abs(noise(x * 1.1, z * 2.3)) * min(over, 1) }
        if kind != .dusk, over > 1.5 { h -= 3.5 * (over - 1.5) }      // seen from higher up, so keep it steep
        return h
    }

    private func buildLedge() {
        let plot = kind.plot, cols = plot.cols, rows = plot.rows, sunny = kind == .sunrise || kind == .morning
        let start = UInt32(props.count)
        let x0 = plot.x.lowerBound, x1 = plot.x.upperBound, z0 = plot.z.upperBound, z1 = plot.z.lowerBound
        let blockers = occluders + contacts
        do {
            nonisolated(unsafe) let out = props.base + props.count
            DispatchQueue.concurrentPerform(iterations: rows) { i in
                let z = z0 + (z1 - z0) * Float(i) / Float(rows - 1)
                for j in 0..<cols {
                    let x = x0 + (x1 - x0) * Float(j) / Float(cols - 1), e: Float = 0.025
                    let h = ledgeHeight(x, z)
                    let n = simd_normalize(F3(ledgeHeight(x - e, z) - ledgeHeight(x + e, z), 2 * e,
                                              ledgeHeight(x, z - e) - ledgeHeight(x, z + e)))
                    var ao: Float = 1
                    for o in blockers {
                        let d = simd_length(F2(x, z) - F2(o.x, o.z)) / max(o.w, 0.01)
                        ao *= 1 - 0.55 * exp(-max(d - 0.8, 0) * 3.2)
                    }
                    let df = simd_length(F2(x, z) - F2(Self.fire.x, Self.fire.z))
                    out[i * cols + j] = PropVertex(p: F4(x, h, z, Mat.ledge), n: F4(n, ao), c: F4(df, sunny ? sunlight(F3(x, h, z)) : 0, lampLight(F3(x, h, z), n), 0))
                }
            }
        }
        props.count += cols * rows
        for i in 0..<(rows - 1) {
            for j in 0..<(cols - 1) {
                let a = start + UInt32(i * cols + j), b = a + 1, c = a + UInt32(cols), d = c + 1
                for k in [a, c, b, b, c, d] { propIndices.append(k) }
            }
        }
    }

    // MARK: Props

    private func placeProps() {
        var rng = RNG(5)
        let f = Self.fire

        // ring of stones
        for i in 0..<10 {
            let a = Float(i) / 10 * 2 * .pi + rng.f(-0.1, 0.1), r = rng.f(0.50, 0.57), s = rng.f(0.115, 0.165)
            rock(at: F3(f.x + cos(a) * r, 0.0, f.z + sin(a) * r), size: F3(s * 1.15, s * 0.9, s), snowless: true, rng: &rng)
        }
        // firewood leaning together
        for i in 0..<6 {
            let a = Float(i) / 6 * 2 * .pi + 0.35, r: Float = 0.36
            log(from: F3(f.x + cos(a) * r, -0.08, f.z + sin(a) * r),
                to: F3(f.x - cos(a) * 0.07, 0.40 + rng.f(-0.05, 0.07), f.z - sin(a) * 0.07),
                radius: rng.f(0.038, 0.052), char: 1, rng: &rng)
        }
        // glowing coals
        for _ in 0..<26 {
            let a = rng.f(0, 2 * .pi), r = 0.33 * rng.f(0, 1).squareRoot()
            let s = rng.f(0.03, 0.06)
            rock(at: F3(f.x + cos(a) * r, -0.07, f.z + sin(a) * r), size: F3(repeating: s), material: Mat.coal, blocksLight: false, cuts: 8, rng: &rng)
        }
        guard kind == .dusk else { return surroundings(rng: &rng) }
        // seat log and a small stack of spare wood
        log(from: F3(-3.75, 0.19, -0.75), to: F3(-2.75, 0.17, -2.05), radius: 0.21, char: 0, rng: &rng)
        for k in 0..<4 { occluders.append(F4(-3.75 + 0.33 * Float(k), 0.17, -0.75 - 0.43 * Float(k), 0.2)) }
        for (dx, dy) in [(Float(0), Float(0)), (0.15, 0), (0.30, 0), (0.075, 0.125), (0.225, 0.125)] {
            log(from: F3(0.02 + dx, 0.08 + dy + ground(0.2, -1.6), -1.45 + rng.f(-0.05, 0.05)),
                to: F3(0.34 + dx, 0.08 + dy + ground(0.4, -2.2), -2.1 + rng.f(-0.05, 0.05)), radius: 0.068, char: 0, rng: &rng)
        }
        occluders.append(F4(0.32, 0.12, -1.75, 0.22))

        surroundings(rng: &rng)
    }

    func ground(_ x: Float, _ z: Float) -> Float { ledgeHeight(x, z) }

    func add(_ v: PropVertex) { propIndices.append(UInt32(props.count)); props.append(v) }

    /// A boulder cut from random planes: a true convex polyhedron, so every facet edge is a straight line.
    func rock(at c: F3, size: F3, material: Float = Mat.rock, snowless: Bool = false, blocksLight: Bool = true, cuts: Int = 24, rng: inout RNG) {
        var planes: [(n: F3, d: Float)] = [F3(1, 0, 0), F3(-1, 0, 0), F3(0, 1, 0), F3(0, -1, 0), F3(0, 0, 1), F3(0, 0, -1)].map { ($0, 1.05) }
        for i in 0..<cuts {
            // evenly spread directions with some disorder, so no side is left as one huge face
            let y = 1 - 2 * (Float(i) + 0.5) / Float(cuts), a = Float(i) * 2.39996 + rng.f(-0.35, 0.35), s = (1 - y * y).squareRoot()
            planes.append((simd_normalize(F3(s * cos(a), y + rng.f(-0.12, 0.12), s * sin(a))), rng.f(0.78, 1.0)))
        }
        let tint = rng.f(0, 1)
        for (i, pl) in planes.enumerated() {
            let u = simd_normalize(simd_cross(pl.n, abs(pl.n.y) > 0.9 ? F3(1, 0, 0) : F3(0, 1, 0))), v = simd_cross(pl.n, u)
            var poly = [F2(-3, -3), F2(3, -3), F2(3, 3), F2(-3, 3)].map { pl.n * pl.d + u * $0.x + v * $0.y }
            for (j, cut) in planes.enumerated() where j != i && !poly.isEmpty {
                var next: [F3] = []
                for k in poly.indices {
                    let a = poly[k], b = poly[(k + 1) % poly.count]
                    let da = simd_dot(a, cut.n) - cut.d, db = simd_dot(b, cut.n) - cut.d
                    if da <= 0 { next.append(a) }
                    if (da < 0) != (db < 0) { next.append(a + (b - a) * (da / (da - db))) }
                }
                poly = next
            }
            guard poly.count >= 3 else { continue }
            let n = simd_normalize(pl.n / size)
            for k in 1..<(poly.count - 1) {
                for p in [poly[0], poly[k], poly[k + 1]] {
                    add(PropVertex(p: F4(c + p * size, material), n: F4(n, smooth(-0.9, 0.5, p.y) * 0.6 + 0.4), c: F4(tint, snowless ? 0 : 1, p.y, 0)))
                }
            }
        }
        if blocksLight { stands(F4(c, (size.x + size.y + size.z) / 3 * 0.86)) }
    }

    func log(from a: F3, to b: F3, radius: Float, char: Float, rng: inout RNG) {
        let axis = simd_normalize(b - a)
        let u = simd_normalize(simd_cross(axis, abs(axis.y) > 0.9 ? F3(1, 0, 0) : F3(0, 1, 0))), v = simd_cross(axis, u)
        let sides = 20, rings = 10, seed = rng.f(0, 50)
        func pt(_ i: Int, _ j: Int) -> PropVertex {
            let t = Float(i) / Float(rings), k = Float(j % sides) / Float(sides) * 2 * .pi
            let r = radius * (1 + 0.09 * noise(Float(j % sides) * 0.9 + seed, t * 5) + 0.04 * noise(t * 9, seed))
            let n = cos(k) * u + sin(k) * v
            return PropVertex(p: F4(a + (b - a) * t + n * r, Mat.bark), n: F4(n, 1), c: F4(char, t, Float(j) / Float(sides), 0))
        }
        for i in 0..<rings { for j in 0..<sides {
            let q = [pt(i, j), pt(i + 1, j), pt(i, j + 1), pt(i, j + 1), pt(i + 1, j), pt(i + 1, j + 1)]
            q.forEach(add)
        } }
        for (i, c, n) in [(0, a, -axis), (rings, b, axis)] {
            for j in 0..<sides {
                var p = pt(i, j), q = pt(i, j + 1)
                p.p.w = Mat.woodEnd; q.p.w = Mat.woodEnd
                p.n = F4(n, 1); q.n = F4(n, 1)
                p.c = F4(char, 1, 0, 0); q.c = F4(char, 1, 0, 0)
                add(PropVertex(p: F4(c, Mat.woodEnd), n: F4(n, 1), c: F4(char, 0, 0, 0))); add(p); add(q)
            }
        }
    }

    /// Stacked skirts with a zig-zag hem. c.x = 0 at the trunk, 1 at the hem; c.y = the c.x at which a skirt comes out from
    /// under the one above; n.w = how much snow lies there (the shader works out the occlusion itself).
    func pine(at o: F3, height: Float, tiers: Int, segments: Int, wide: Float = 1, rng: inout RNG) {
        let phase = rng.f(0, 6.28)
        _ = rng.f(0, 1)         // keeps the trees where they were
        let lean = F3(rng.f(-0.03, 0.03), 0, rng.f(-0.03, 0.03)) * height
        // trunk
        for j in 0..<8 {
            func q(_ k: Int, _ y: Float) -> PropVertex {
                let a = Float(k) / 8 * 2 * .pi, n = F3(cos(a), 0, sin(a))
                return PropVertex(p: F4(o + n * height * 0.022 + F3(0, y, 0), Mat.bark), n: F4(n, 0.6), c: F4(0.35, y, Float(k) / 8, 0))
            }
            let y = height * 0.3
            [q(j, -0.3), q(j, y), q(j + 1, -0.3), q(j + 1, -0.3), q(j, y), q(j + 1, y)].forEach(add)
        }
        for t in 0..<tiers {
            let k = Float(t) / Float(tiers)
            let hem = height * (0.12 + 0.80 * k), top = min(hem + height * (0.24 - 0.10 * k), height)
            let radius = height * 0.235 * pow(1 - k, 0.82) * wide + height * 0.018
            let spin = rng.f(0, 6.28)
            var jag: [Float] = []
            for s in 0..<segments { jag.append((s % 2 == 0 ? 1.0 : 0.74) * rng.f(0.86, 1.1)) }
            let ctr = o + lean * k
            // where this skirt is as high as the hem of the next: 0.62 m + 0.38 m² = drop
            let drop = t == tiers - 1 ? 0 : max(0, (top - hem - height * 0.80 / Float(tiers)) / (top - hem))
            let covered = ((0.62 * 0.62 + 4 * 0.38 * drop).squareRoot() - 0.62) / 0.76
            // every branch carries its own load: heavy clumps across several, short and long tongues, and some it slid off
            let snow = (0..<segments).map { i -> Float in
                func chance(_ n: Int32) -> Float { Float(hash(Int32(i) &+ n, Int32(t) &+ Int32(phase * 1000)) & 0xffff) / 65535 }
                let a = Float(i) / Float(segments) * 2 * .pi + spin
                let clump = noise(cos(a) * 2.3 + phase * 5, sin(a) * 2.3 + Float(t) * 0.9) * 1.1
                let own = i % 2 == 0 ? (chance(0) < 0.16 ? -0.35 : 0.30 + 0.75 * chance(500)) : -0.10 + 0.75 * chance(900) * chance(1300)
                return min(max(own + clump, -0.5), 1.4)
            }
            func p(_ s: Int, _ m: Float) -> PropVertex {
                let i = s % segments
                let a = Float(i) / Float(segments) * 2 * .pi + spin
                let r = radius * (m >= 1 ? jag[i] : m)
                let bend = m * m                      // branches swoop down, then flick up at the tip
                let y = top + (hem - top) * (m * 0.62 + bend * 0.38) + (m >= 1 && i % 2 == 0 ? -radius * 0.10 : 0)
                let n = simd_normalize(F3(cos(a), 0.75, sin(a)))
                return PropVertex(p: F4(ctr + F3(cos(a) * r, y, sin(a) * r), Mat.pine), n: F4(n, snow[i]),
                                  c: F4(m, covered, phase, (hem / height) * (hem / height) * height * 0.012 + 0.006 * height * 0.2 * m))
            }
            let steps: [Float] = segments > 20 ? [0.02, 0.35, 0.68, 1] : [0.02, 0.6, 1]
            for m in 0..<(steps.count - 1) { for s in 0..<segments {
                [p(s, steps[m]), p(s, steps[m + 1]), p(s + 1, steps[m]),
                 p(s + 1, steps[m]), p(s, steps[m + 1]), p(s + 1, steps[m + 1])].forEach(add)
            } }
        }
    }

    /// Four independent channels of tiling gradient noise, 32 cells across.
    static func noiseTexture(size: Int) -> [Float16] {
        var out = [Float16](repeating: 0, count: size * size * 4)
        out.withUnsafeMutableBufferPointer { buf in
            nonisolated(unsafe) let o = buf.baseAddress!
            DispatchQueue.concurrentPerform(iterations: size) { y in
                for x in 0..<size {
                    let u = Float(x) / Float(size) * 32, v = Float(y) / Float(size) * 32
                    for c in 0..<4 { o[(y * size + x) * 4 + c] = Float16(noise(u, v, period: 32, seed: Int32(c + 20)) * 0.5 + 0.5) }
                }
            }
        }
        return out
    }
}
