import Foundation

/// How every quit plays out: the moments of the scene that lead up to the still, slowing until they stop on it.
/// The live scene blends into this wherever it happens to be, so the last frame is always the still itself.
final class Ending {
    /// Seconds: the whole sequence, how long the live scene takes to join it, and when it begins to slow down.
    static let length = 2.0
    private static let join = 1.2, brake = 0.5

    private static let lastTick = Int(Simulation.openingTime * 60)
    private let track: Simulation, aspect: Float
    private var tick: Int, before: Simulation.Pose
    private var played = 0.0
    private let frozen: Bool

    /// 0...1: how far the live scene has turned into this one.
    private(set) var blend: Float = 0
    /// The track moves in the same fixed steps the still was made with. This is how far behind the latest step to draw.
    private var lag: Float = 0

    /// `frozen` leaves out the movement, for quitting while paused.
    init(_ kind: SceneKind, snow: Float, aspect: Float, frozen: Bool) {
        let lead = frozen ? 0 : Int((Self.travelled(Self.length) * 60).rounded())
        track = .opening(kind, snow: snow, aspect: aspect, ticksBefore: lead)
        tick = Self.lastTick - lead
        before = track.pose
        self.aspect = aspect; self.frozen = frozen
    }

    /// Scene time that has passed `t` seconds in: full speed at first, then easing to a stop.
    private static func travelled(_ t: Double) -> Double {
        let t = min(max(t, 0), length)
        if t < brake { return t }
        let u = (t - brake) / (length - brake)
        return brake + (length - brake) * (u - u * u * u + u * u * u * u / 2)
    }

    func play(to t: Double) {
        blend = smooth(0, Float(Self.join), Float(t))
        if frozen { return }
        let now = Self.travelled(t), left = (Self.travelled(Self.length) - now) * 60     // steps still to go
        let wanted = Self.lastTick - Int(left + 1e-6)
        while tick < wanted { before = track.pose; track.step(1.0 / 60, aspect: aspect); tick += 1 }
        lag = Float(max(left - Double(Self.lastTick - tick), 0)) / 60
        track.shutter = Float(now - played) * 0.5
        played = now
    }

    var time: Float { track.time - lag }
    var pose: Simulation.Pose { track.pose.mixed(with: before, lag * 60) }
    func write(to out: UnsafeMutablePointer<Particle>) -> Int { track.write(to: out, opacity: blend, lag: lag) }
}
