import Foundation

/// Keeps the wallpaper smooth on slower Macs and with several displays: when frames reach the screen late because the
/// GPU is busy, every display drops to a lower resolution. It climbs back once there is room, more cautiously each time.
final class Governor {
    static let scales: [Float] = [1, 0.85, 0.72, 0.6, 0.5]
    private(set) var level = 0
    var scale: Float { Self.scales[level] }
    /// Even the lowest resolution was not enough: lower the frame rate too, and let motion blur hide it.
    private(set) var lowRate = false

    private struct Seen { var frames = 0, late = 0, ours = 0, wanted = 0.0 }
    private var seen: [ObjectIdentifier: Seen] = [:]
    private var busy = 0.0, busyUntil = 0.0
    private var wasBad = false
    private var ignoreUntil = 0.0       // frames already queued when something changed say nothing about the new setting
    private var since = 0.0, calmSince = 0.0, patience = 20.0, raisedAt = -1e9
    var changed: () -> Void = {}

    /// Cost follows the pixel count, but only for about two thirds of the work.
    private static func cost(_ level: Int, from: Int) -> Double {
        0.35 + 0.65 * Double(scales[level] * scales[level]) / Double(scales[from] * scales[from])
    }

    func start(level: Int) { self.level = min(max(level, 0), Self.scales.count - 1) }

    /// GPU time spent on one frame. Work for two displays can overlap, so only count time not counted already.
    func worked(from start: Double, to end: Double) {
        busy += max(0, end - max(start, busyUntil))
        busyUntil = max(busyUntil, end)
    }

    /// One frame reached the screen after `gap` seconds instead of `wanted`. `ours` is false when it was ready in time and
    /// macOS was slow to show it. Drawing less would not help then, so those only count while the GPU has no time to spare.
    func shown(on display: ObjectIdentifier, gap: Double, wanted: Double, ours: Bool, now: Double) {
        guard now > ignoreUntil else { since = ignoreUntil; busy = 0; return }
        seen[display, default: Seen()].frames += 1
        if gap > wanted * 1.4 { seen[display]!.late += 1; if ours { seen[display]!.ours += 1 } }
        seen[display]!.wanted += wanted
        if since == 0 || now - since > 5 { since = now; calmSince = now; seen = [:]; busy = 0; return }      // just started or resumed
        let span = now - since
        guard span > 1.5 else { return }
        let lateShare = seen.values.map { Double(busy / span > 0.9 ? $0.late : $0.ours) / Double(max($0.frames, 1)) }.max() ?? 0
        // the share of the GPU we would need to show every frame, which can be more than all of it
        let share = seen.values.map { min($0.wanted / span, 1) }.min() ?? 1
        let load = busy / span / max(share, 0.1)
        seen = [:]; since = now; busy = 0

        // Something else, like a window animation, may have held the GPU for a moment. Wait for a second bad stretch in a
        // row before giving up quality, unless this one is hopeless.
        let bad = lateShare > 0.06 && load > 0.35
        defer { wasBad = bad }
        if bad, !wasBad, lateShare < 0.3 { calmSince = now; return }
        if bad {
            calmSince = now
            if now - raisedAt < 30 { patience = min(patience * 3, 1800) }
            if level < Self.scales.count - 1 {
                let from = level, justRaised = now - raisedAt < 30
                level += 1
                while !justRaised, level < Self.scales.count - 1, load * Self.cost(level, from: from) > 0.75 { level += 1 }
            } else if !lowRate, load > 0.6 { lowRate = true } else { return }     // nothing left to give
            ignoreUntil = now + 1.5
            changed()
        } else if lateShare > 0.02 { calmSince = now
        } else if now - calmSince > patience, lowRate ? load < 0.55 : level > 0 && load * Self.cost(level - 1, from: level) < 0.85 {
            calmSince = now; raisedAt = now
            if lowRate { lowRate = false } else { level -= 1 }
            ignoreUntil = now + 1.5
            changed()
        }
    }
}
