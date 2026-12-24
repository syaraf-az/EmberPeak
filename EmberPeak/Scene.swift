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
    static let sunDir = simd_normalize(F3(-0.80, 0.40, 0.30))
    static let fire = F3(-1.45, 0, -0.55)

    private static let terrainCols = 2000, terrainRows = 560
    let terrain = Pages<TerrainVertex>(capacity: terrainCols * terrainRows)
    let terrainIndices = Pages<UInt32>(capacity: terrainCols * terrainRows * 6)
    let props = Pages<PropVertex>(capacity: 1 << 22), propIndices = Pages<UInt32>(capacity: 1 << 23)
    /// Spheres that block firelight, so stones throw long flickering shadows.
    var occluders: [F4] = []

    init() {
        placeProps()
        buildLedge()
        buildTerrain()
        plantForest()
    }

    // MARK: Distant terrain

    private struct Peak { var x, z, h, r: Float; var round = false }
    private static let base: Float = -430
    private static let peaks: [Peak] = [
        Peak(x: 700, z: -3400, h: 1180, r: 880),            // the hero peak
        Peak(x: 1330, z: -3750, h: 830, r: 640),
        Peak(x: 160, z: -3800, h: 740, r: 560),
        Peak(x: -2350, z: -5200, h: 1040, r: 900),
        Peak(x: -1500, z: -5900, h: 860, r: 800),
        Peak(x: -700, z: -8600, h: 1230, r: 1200),
        Peak(x: 2900, z: -6900, h: 1120, r: 1000),
        Peak(x: 4400, z: -6000, h: 1120, r: 900),
        Peak(x: -5200, z: -7800, h: 1400, r: 1250),
        Peak(x: 6900, z: -4800, h: 1150, r: 1000),
        Peak(x: -6500, z: -4300, h: 1050, r: 950),
        // wooded spurs close to the ledge
        Peak(x: -88, z: -150, h: 442, r: 92, round: true),
        Peak(x: 122, z: -250, h: 402, r: 135, round: true),
        Peak(x: 190, z: -680, h: 352, r: 230, round: true),
        Peak(x: -330, z: -900, h: 345, r: 260, round: true),
    ]

    static func height(_ x: Float, _ z: Float) -> Float {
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
        let env = cbrt(sum)
        var h = base + env
        h += (ridged(x / 980 + 11.3, z / 980 + 4.1, octaves: 9) - 0.42) * (70 + min(env, 900) * 0.62) * far
        if far < 1 {
            let near = 1 - far
            h += near * (noise(x / 46, z / 46) * 15 + noise(x / 17, z / 17) * 6 + (ridged(x / 60, z / 60, octaves: 6) - 0.4) * 44)
        }
        return h
    }

    private func buildTerrain() {
        // Polar grid around the viewer, so triangles stay about the same size on screen at any distance.
        let cols = Self.terrainCols, rows = Self.terrainRows
        let r0: Float = 45, r1: Float = 12500, half: Float = 62 * .pi / 180
        let sun = Self.sunDir
        let sunFlat = simd_length(F2(sun.x, sun.z))
        do {
            nonisolated(unsafe) let out = terrain.base
            DispatchQueue.concurrentPerform(iterations: rows) { i in
                let r = r0 * pow(r1 / r0, Float(i) / Float(rows - 1))
                let e = max(0.5, r * 0.0022)
                for j in 0..<cols {
                    let a = -half + 2 * half * Float(j) / Float(cols - 1)
                    let x = r * sin(a), z = -r * cos(a)
                    let h = Self.height(x, z)
                    let hx0 = Self.height(x - e, z), hx1 = Self.height(x + e, z)
                    let hz0 = Self.height(x, z - e), hz1 = Self.height(x, z + e)
                    let normal = simd_normalize(F3(hx0 - hx1, 2 * e, hz0 - hz1))
                    // broad curvature: ridges catch light, gullies stay dark
                    let w = e * 7
                    let avg = (Self.height(x - w, z) + Self.height(x + w, z) + Self.height(x, z - w) + Self.height(x, z + w)) / 4
                    let curv = min(max(0.5 + (h - avg) / (w * 1.4), 0), 1)
                    var vis: Float = 1, t = max(3, r * 0.006)
                    for _ in 0..<26 {
                        let y = h + sun.y / sunFlat * t
                        let g = Self.height(x + sun.x / sunFlat * t, z + sun.z / sunFlat * t)
                        vis = min(vis, 0.5 + (y - g) / (t * 0.09))
                        if vis <= 0 { vis = 0; break }
                        t *= 1.24
                    }
                    out[i * cols + j] = TerrainVertex(p: F4(x, h, z, max(vis, 0)), n: F4(normal, curv))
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

    private func plantForest() {
        var rng = RNG(77)
        var planted = 0
        for _ in 0..<60000 where planted < 1100 {
            let r = 70 * pow(16, rng.f(0, 1)), a = rng.f(-1.05, 1.05)
            let x = r * sin(a), z = -r * cos(a)
            let h = Self.height(x, z)
            if h < -215 { continue }
            let slope = simd_normalize(F3(Self.height(x - 2, z) - Self.height(x + 2, z), 4, Self.height(x, z - 2) - Self.height(x, z + 2))).y
            if slope < 0.42 || noise(x / 40, z / 40, seed: 9) < -0.15 { continue }
            pine(at: F3(x, h - 0.6, z), height: rng.f(6, 12.5), tiers: r < 260 ? 7 : 5, segments: r < 260 ? 18 : 10, rng: &rng)
            planted += 1
        }
    }

    // MARK: The ledge

    static func edgeZ(_ x: Float) -> Float {
        -5.4 + 1.0 * noise(x * 0.33, 2.2) + 0.32 * noise(x * 1.25, 7.7) + 0.10 * noise(x * 4.1, 1.7)
            + 2.6 * smooth(1.2, 7.5, x) - 1.6 * smooth(-1.5, -7, x)
    }

    static func ledgeHeight(_ x: Float, _ z: Float) -> Float {
        var h = 0.16 * noise(x * 0.42, z * 0.42) + 0.05 * noise(x * 1.3, z * 1.3, seed: 5) + 0.012 * noise(x * 4, z * 4, seed: 6)
        h += 1.5 * smooth(-3.9, -9.5, x) + 0.5 * smooth(4.5, 9, x)
        let df = simd_length(F2(x, z) - F2(fire.x, fire.z))
        h = h * smooth(0.5, 1.9, df) - 0.10 * (1 - smooth(0.55, 1.15, df))   // flattened and melted around the fire
        let over = edgeZ(x) - z
        h += 0.13 * exp(-(over + 0.45) * (over + 0.45) / 0.16)                // wind-packed lip
        if over > 0 { h -= 5.5 * pow(over, 0.75) + 0.5 * abs(noise(x * 1.1, z * 2.3)) * min(over, 1) }
        return h
    }

    private func buildLedge() {
        let cols = 560, rows = 330
        let start = UInt32(props.count)
        let x0: Float = -17, x1: Float = 17, z0: Float = 6, z1: Float = -9
        let blockers = occluders
        do {
            nonisolated(unsafe) let out = props.base + props.count
            DispatchQueue.concurrentPerform(iterations: rows) { i in
                let z = z0 + (z1 - z0) * Float(i) / Float(rows - 1)
                for j in 0..<cols {
                    let x = x0 + (x1 - x0) * Float(j) / Float(cols - 1), e: Float = 0.025
                    let h = Self.ledgeHeight(x, z)
                    let n = simd_normalize(F3(Self.ledgeHeight(x - e, z) - Self.ledgeHeight(x + e, z), 2 * e,
                                              Self.ledgeHeight(x, z - e) - Self.ledgeHeight(x, z + e)))
                    var ao: Float = 1
                    for o in blockers {
                        let d = simd_length(F2(x, z) - F2(o.x, o.z)) / max(o.w, 0.01)
                        ao *= 1 - 0.55 * exp(-max(d - 0.8, 0) * 3.2)
                    }
                    let df = simd_length(F2(x, z) - F2(Self.fire.x, Self.fire.z))
                    out[i * cols + j] = PropVertex(p: F4(x, h, z, Mat.ledge), n: F4(n, ao), c: F4(df, 0, 0, 0))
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
        func ground(_ x: Float, _ z: Float) -> Float { Self.ledgeHeight(x, z) }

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
        // seat log and a small stack of spare wood
        log(from: F3(-3.75, 0.19, -0.75), to: F3(-2.75, 0.17, -2.05), radius: 0.21, char: 0, rng: &rng)
        for k in 0..<4 { occluders.append(F4(-3.75 + 0.33 * Float(k), 0.17, -0.75 - 0.43 * Float(k), 0.2)) }
        for (dx, dy) in [(Float(0), Float(0)), (0.15, 0), (0.30, 0), (0.075, 0.125), (0.225, 0.125)] {
            log(from: F3(0.02 + dx, 0.08 + dy + ground(0.2, -1.6), -1.45 + rng.f(-0.05, 0.05)),
                to: F3(0.34 + dx, 0.08 + dy + ground(0.4, -2.2), -2.1 + rng.f(-0.05, 0.05)), radius: 0.068, char: 0, rng: &rng)
        }
        occluders.append(F4(0.32, 0.12, -1.75, 0.22))

        // boulders framing the view
        let boulders: [(Float, Float, F3)] = [
            (-4.7, -3.3, F3(0.80, 0.70, 0.7)), (-6.2, -2.7, F3(1.15, 1.15, 1.0)), (-3.75, -3.9, F3(0.5, 0.38, 0.45)),
            (3.5, -2.55, F3(0.62, 0.48, 0.5)), (4.45, -2.0, F3(0.85, 0.80, 0.75)), (5.9, -1.3, F3(1.15, 1.10, 1.0)),
            (2.75, -2.75, F3(0.27, 0.2, 0.25)), (1.9, 0.5, F3(0.17, 0.11, 0.14)), (-0.3, -4.1, F3(0.3, 0.2, 0.26)),
            (-4.5, 0.5, F3(0.42, 0.33, 0.4)),
        ]
        for (x, z, s) in boulders { rock(at: F3(x, ground(x, z) + s.y * 0.32, z), size: s, rng: &rng) }

        // near pines
        for (x, z, h) in [(Float(-6.9), Float(-3.6), Float(7.4)), (-9.6, -5.2, 9.5), (-5.35, -5.0, 3.7), (6.6, -2.3, 4.6), (4.95, -2.95, 1.9)] {
            pine(at: F3(x, ground(x, z) - 0.05, z), height: h, tiers: h > 6 ? 14 : h > 3 ? 11 : 7, segments: h > 6 ? 72 : 48, rng: &rng)
            occluders.append(F4(x, ground(x, z) + 0.2, z, h * 0.07))
        }
    }

    private func add(_ v: PropVertex) { propIndices.append(UInt32(props.count)); props.append(v) }

    /// A boulder cut from random planes: a true convex polyhedron, so every facet edge is a straight line.
    private func rock(at c: F3, size: F3, material: Float = Mat.rock, snowless: Bool = false, blocksLight: Bool = true, cuts: Int = 24, rng: inout RNG) {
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
        if blocksLight { occluders.append(F4(c, (size.x + size.y + size.z) / 3 * 0.86)) }
    }

    private func log(from a: F3, to b: F3, radius: Float, char: Float, rng: inout RNG) {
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
    private func pine(at o: F3, height: Float, tiers: Int, segments: Int, rng: inout RNG) {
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
            let radius = height * 0.235 * pow(1 - k, 0.82) + height * 0.018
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
