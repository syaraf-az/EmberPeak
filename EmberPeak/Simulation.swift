import Foundation
import simd

struct Particle { var p: F4; var c: F4; var smear: F4 }

struct Camera {
    var pos = F3(0, 2.35, 6.3), right = F3(1, 0, 0), up = F3(0, 1, 0), fwd = F3(0, 0, -1)
    var tanX: Float = 0.5, tanY: Float = 0.35

    func ray(_ ndc: F2) -> F3 { simd_normalize(fwd + right * ndc.x * tanX + up * ndc.y * tanY) }

    func project(_ p: F3) -> F2 {
        let v = p - pos, d = max(simd_dot(v, fwd), 0.01)
        return F2(simd_dot(v, right) / d / tanX, simd_dot(v, up) / d / tanY)
    }

    /// Reversed depth with an infinite far plane: near snow and mountains 12 km away share one depth buffer.
    var viewProj: simd_float4x4 {
        let view = simd_float4x4(rows: [
            F4(right, -simd_dot(right, pos)), F4(up, -simd_dot(up, pos)), F4(-fwd, simd_dot(fwd, pos)), F4(0, 0, 0, 1),
        ])
        let proj = simd_float4x4(rows: [F4(1 / tanX, 0, 0, 0), F4(0, 1 / tanY, 0, 0), F4(0, 0, 0, 0.1), F4(0, 0, -1, 0)])
        return proj * view
    }
}

/// Everything that moves: camera, wind, fire, snow and embers. One per display.
final class Simulation {
    static let maxFlakes = 3400, maxEmbers = 420

    private(set) var time: Float = 0
    private(set) var camera = Camera()
    private(set) var wind = F3(0.35, 0, 0.05)
    private(set) var stoke: Float = 0
    private(set) var fireIntensity: Float = 1
    private(set) var firePos = SceneData.fire + F3(0, 0.55, 0)
    /// 0...1. The snow follows this gradually, so changes never pop.
    var snowTarget: Float = 0.6
    private var snowAmount: Float = 0.6
    /// The last few flakes are partly faded, so flakes appear and disappear softly as the amount changes.
    private static let fading: Float = 200
    private var flakeEdge: Float { snowAmount * (Float(Self.maxFlakes) + Self.fading) }
    private var flakeCount: Int { min(Int(flakeEdge.rounded(.up)), Self.maxFlakes) }

    /// Cursor in -1...1 on this display, or nil when it is on another one.
    var cursor: F2?
    /// Where the camera keeps looking without a cursor: the middle at first, then the edge where the cursor left the screen.
    var restingLook = F2(0, 0)

    /// What the camera, wind and fire are doing at one moment.
    struct Pose {
        var look = F2(0, 0), breathe = F2(0, 0), wind = F3(0, 0, 0), firePos = F3(0, 0, 0)
        var stoke: Float = 0, fire: Float = 1

        func mixed(with b: Pose, _ k: Float) -> Pose {
            Pose(look: look + (b.look - look) * k, breathe: breathe + (b.breathe - breathe) * k, wind: wind + (b.wind - wind) * k,
                 firePos: firePos + (b.firePos - firePos) * k, stoke: stoke + (b.stoke - stoke) * k, fire: fire + (b.fire - fire) * k)
        }
    }
    private(set) var pose: Pose {
        get { Pose(look: look, breathe: breathe, wind: wind, firePos: firePos, stoke: stoke, fire: fireIntensity) }
        set { (look, breathe, wind, firePos, stoke, fireIntensity) = (newValue.look, newValue.breathe, newValue.wind, newValue.firePos, newValue.stoke, newValue.fire) }
    }
    private var breathe = F2(0, 0)
    /// Locks the camera to the opening pose, for recording.
    var pinned = false
    /// Below 1 narrows the view, to line up with a wallpaper that is cropped to fill the screen.
    var zoom: Float = 1
    /// How far the camera has moved, usually to the left, so that a tall, narrow screen shows both the fire and the peak: 0 on wide
    /// screens, 1 on a rotated 16:9 one. Moving sideways shifts the fire but hardly the mountain.
    static func slide(for aspect: Float) -> Float { max(0, (1.1 - aspect) / (1.1 - 0.5625)) }
    /// Replaces the slide for this screen's shape, to line up with a video recorded for another one.
    var slide: Float?
    /// Set while quitting. The scene turns into it as it plays.
    var ending: Ending?
    /// The scene's own pose, kept apart from the blended one that is shown while quitting.
    private var own: Pose?

    private var look = F2(0, 0), lookVel = F2(0, 0), lastCursor: F2?, sinceReturn: Float = 0, cursorVel = F2(0, 0), gust = F3(0, 0, 0)
    private var flakes: [Flake] = [], embers: [Ember] = []
    private var emberDebt: Float = 0
    private var rng = RNG(2024)

    private struct Flake { var p, v: F3; var r, a, phase, fall: Float }
    private struct Ember { var p, v: F3; var life, span, r, phase: Float }

    private static let lo = F3(-13, -5, -24), hi = F3(13, 8, 5.4)

    let kind: SceneKind
    private let view: SceneKind.View
    /// The box of falling snow goes with the camera.
    private let lo, hi: F3

    init(_ kind: SceneKind) {
        self.kind = kind
        view = kind.view
        let moved = kind == .dusk ? .zero : view.pos - SceneKind.dusk.view.pos + F3(0, view.snow, 0)
        lo = Self.lo + moved; hi = Self.hi + moved
        for _ in 0..<Self.maxFlakes {
            let p = F3(rng.f(lo.x, hi.x), rng.f(lo.y, hi.y), rng.f(lo.z, hi.z))
            let big = rng.f(0, 1)
            flakes.append(Flake(p: p, v: .zero, r: 0.009 + 0.017 * big * big, a: rng.f(0.55, 0.95), phase: rng.f(0, 6.28), fall: 0.45 + 0.55 * big))
        }
    }

    static let openingTime: Float = 5

    /// The scene always opens on this exact moment, which is also what the still wallpaper shows.
    /// `ticksBefore` stops that many steps short of it.
    static func opening(_ kind: SceneKind, snow: Float, aspect: Float, ticksBefore: Int = 0) -> Simulation {
        let s = Simulation(kind)
        s.snowTarget = snow; s.snowAmount = snow
        for _ in 0..<(Int(openingTime * 60) - ticksBefore) { s.step(1.0 / 60, aspect: aspect) }
        s.shutter = 0       // the still is sharp, and so is the first live frame
        return s
    }

    // MARK: Input

    func click(at ndc: F2) {
        let d = (ndc - camera.project(SceneData.fire + F3(0, 0.30, 0))) * F2(camera.tanX / camera.tanY, 1)
        // easy to hit, however far away it is
        let near = SceneKind.dusk.view, size = kind == .dusk ? 1 : simd_length(near.pos - SceneData.fire) / simd_length(camera.pos - SceneData.fire)
        if simd_length(d) < max(0.24 * size, 0.12) { stokeFire() } else { blast(at: ndc) }
    }

    func stokeFire() {
        stoke = 1
        for _ in 0..<110 { spawnEmber(burst: true) }
    }

    /// A puff of wind outwards from the clicked point.
    private func blast(at ndc: F2) {
        let ray = camera.ray(ndc)
        for i in flakes.indices {
            let v = flakes[i].p - camera.pos, along = simd_dot(v, ray)
            if along < 0 { continue }
            let off = v - ray * along, d = simd_length(off), reach = 0.5 + along * 0.16
            let k = exp(-(d * d) / (reach * reach))
            if k > 0.01 { flakes[i].v += (off / max(d, 0.05)) * k * (2.5 + along * 0.55) }
        }
        let away: Float = ndc.x < camera.project(SceneData.fire).x ? 1 : -1
        gust += F3(away * 1.7, 0, -0.3)
        for _ in 0..<14 { spawnEmber(burst: false) }
    }

    // MARK: Step

    /// How long the "shutter" stays open: half a frame, so snow and embers blur more at lower frame rates and look fluid.
    var shutter: Float = 0

    /// `pace` eases the world from frozen (0) to full speed (1); the cursor's influence fades in with it.
    func step(_ real: Float, aspect: Float, pace: Float = 1) {
        if let own { pose = own }
        let dt = real * pace
        shutter = dt * 0.5
        snowAmount += max(-dt * 0.2, min(dt * 0.2, snowTarget - snowAmount))
        time += dt
        updateCamera(real, aspect: aspect, pace: pace)

        let slow = noise(time * 0.11, 3.3) * 0.75 + noise(time * 0.43, 8.8) * 0.3
        gust *= exp(-dt * 0.85)
        gust = simd_clamp(gust, F3(repeating: -3.5), F3(repeating: 3.5))
        let target = F3(0.42 + slow, 0, 0.06) + gust
        wind += (target - wind) * (1 - exp(-dt * 4))
        stoke *= exp(-dt * 0.55)

        let flick = 0.76 + 0.14 * noise(time * 2.7, 0.5) + 0.12 * noise(time * 6.1, 4.5) + 0.05 * noise(time * 13, 9.5)
        fireIntensity = flick * (1 + 0.75 * stoke)
        firePos = SceneData.fire + F3(0.05 * noise(time * 3.1, 1.5) + wind.x * 0.05, 0.46 + 0.05 * noise(time * 3.7, 6.5) + 0.12 * stoke, 0.05 * noise(time * 2.9, 2.5))

        if let ending {
            own = pose
            pose = pose.mixed(with: ending.pose, ending.blend)
            aim(aspect: aspect)
        }

        stepFlakes(dt)
        stepEmbers(dt)
    }

    private func updateCamera(_ dt: Float, aspect: Float, pace: Float) {
        let c = cursor.map { simd_clamp($0, F2(-1, -1), F2(1, 1)) }
        // a critically damped spring: starts and stops gently, never overshoots
        // When the cursor comes back it can be far from where the camera looks, so catch up slowly at first.
        sinceReturn = c != nil && lastCursor == nil ? 0 : sinceReturn + dt
        let ease = 0.8 + 1.6 * smooth(0, 3, sinceReturn)
        lookVel += (((c ?? restingLook) * pace - look) * ease * ease - lookVel * 2 * ease) * dt
        look += lookVel * dt
        if let c, let last = lastCursor, dt > 0 {
            cursorVel += ((c - last) / dt - cursorVel) * (1 - exp(-dt * 18))
        } else { cursorVel *= exp(-dt * 8) }
        lastCursor = c
        // sweeping the cursor stirs the air
        gust.x += max(-14, min(14, cursorVel.x)) * dt * pace * 0.6

        let t = pinned ? Self.openingTime : time
        breathe = F2(noise(t * 0.09, 12.5), noise(t * 0.12, 17.5))
        aim(aspect: aspect)
    }

    /// Where the camera would be for this cursor position, with its slow drift at the limit in the same direction.
    func camera(look: F2, aspect: Float) -> Camera {
        self.look = look; breathe = look
        aim(aspect: aspect)
        return camera
    }

    private func aim(aspect: Float) {
        let slide = slide ?? Self.slide(for: aspect)
        let far = view.sway
        camera.pos = F3(view.pos.x - slide * view.slide + look.x * 0.25 * far + breathe.x * 0.07 * far, view.pos.y + look.y * 0.11 * far + breathe.y * 0.04 * far, view.pos.z)
        let yaw = view.yaw + slide * view.turn + look.x * 0.012 + breathe.x * 0.004, pitch = view.pitch + look.y * 0.009 + breathe.y * 0.003
        camera.fwd = simd_normalize(F3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)))
        camera.right = simd_normalize(simd_cross(camera.fwd, F3(0, 1, 0)))
        camera.up = simd_cross(camera.right, camera.fwd)
        camera.tanY = tan(view.angle * .pi / 180) * zoom
        camera.tanX = camera.tanY * aspect
    }

    private func stepFlakes(_ dt: Float) {
        let lo = lo, size = hi - lo
        let ray = cursor.map { camera.ray($0) }
        // cursor velocity as a world-space direction, per metre of depth
        let push = camera.right * cursorVel.x * camera.tanX + camera.up * cursorVel.y * camera.tanY
        let speed = simd_length(push), drag = 1 - exp(-dt * 1.7), fire = SceneData.fire
        let count = flakeCount
        for i in 0..<count {
            var f = flakes[i]
            let s = f.phase + time * (0.8 + f.fall)
            let goal = wind * 1.15 + F3(sin(s) * 0.30, -f.fall, cos(s * 0.83) * 0.25)
            f.v += (goal - f.v) * drag
            if let ray, speed > 0.05 {
                let v = f.p - camera.pos, along = simd_dot(v, ray)
                if along > 0.3 {
                    let off = v - ray * along, reach = 0.18 + along * 0.075
                    let k = exp(-simd_length_squared(off) / (reach * reach))
                    if k > 0.02 {
                        let swirl = simd_cross(ray, off) / reach
                        f.v += (push * min(along, 9) * 0.55 + swirl * speed * 0.8) * k * min(dt * 9, 1)
                    }
                }
            }
            // rising heat lifts flakes near the fire
            let h = f.p - fire, hd = h.x * h.x + h.z * h.z
            if hd < 1.4, h.y > 0, h.y < 3 { f.v.y += (1.4 - hd) * 3.2 * dt }
            let sp = simd_length(f.v)
            if sp > 14 { f.v *= 14 / sp }
            f.p += f.v * dt
            // wrap, so the box always stays full
            let u = (f.p - lo) / size
            f.p = lo + (u - u.rounded(.down)) * size
            flakes[i] = f
        }
    }

    private func spawnEmber(burst: Bool) {
        guard embers.count < Self.maxEmbers else { return }
        let a = rng.f(0, 6.28), r = 0.24 * rng.f(0, 1).squareRoot()
        let out = F3(cos(a), 0, sin(a))
        let up = burst ? rng.f(1.4, 4.2) : rng.f(0.7, 1.7)
        embers.append(Ember(p: SceneData.fire + out * r + F3(0, rng.f(0.15, 0.55), 0),
                            v: out * rng.f(0, burst ? 1.1 : 0.25) + F3(0, up, 0),
                            life: 0, span: rng.f(1.3, burst ? 4.2 : 3.4), r: rng.f(0.006, 0.0135), phase: rng.f(0, 6.28)))
    }

    private func stepEmbers(_ dt: Float) {
        emberDebt += dt * (11 + 45 * stoke + simd_length(gust) * 9)
        while emberDebt > 1 { emberDebt -= 1; spawnEmber(burst: false) }
        let drag = 1 - exp(-dt * 1.5)
        for i in embers.indices {
            var e = embers[i]
            e.life += dt
            let s = e.phase + time * 3.1
            let goal = wind * F3(1.0, 0, 1.0) + F3(sin(s) * 0.55, 0.95 * (1 - 0.6 * e.life / e.span), cos(s * 1.3) * 0.45)
            e.v += (goal - e.v) * drag
            e.p += e.v * dt
            embers[i] = e
        }
        embers.removeAll { $0.life >= $0.span }
    }

    /// Writes draw data and returns the particle count. While quitting, the ending's snow and embers fade in over these.
    func write(to out: UnsafeMutablePointer<Particle>) -> Int {
        guard let ending else { return write(to: out, opacity: 1, lag: 0) }
        let n = ending.blend < 1 ? write(to: out, opacity: 1 - ending.blend, lag: 0) : 0
        return n + ending.write(to: out + n)
    }

    /// `lag` draws everything that many seconds behind the latest step.
    func write(to out: UnsafeMutablePointer<Particle>, opacity: Float, lag: Float) -> Int {
        var n = 0
        let edge = flakeEdge, time = time - lag
        for i in 0..<flakeCount {
            let f = flakes[i], a = f.a * min(1, (edge - Float(i)) / Self.fading) * opacity
            out[n] = Particle(p: F4(f.p - f.v * lag, f.r), c: F4(0.90, 0.93, 1.0, a), smear: F4(f.v * shutter, 0)); n += 1
        }
        for e in embers {
            let k = e.life / e.span, fade = min(1, (1 - k) * 2.2) * (0.75 + 0.25 * sin(e.phase + time * 11))
            let hot = F3(2.4, 1.5, 0.62), cool = F3(1.7, 0.42, 0.12)
            out[n] = Particle(p: F4(e.p - e.v * lag, e.r * (1 - 0.4 * k)), c: F4(hot + (cool - hot) * min(1, k * 1.6), -max(fade * opacity, 0.001)), smear: F4(e.v * shutter, 0)); n += 1
        }
        return n
    }
}
