import Foundation

/// Snow levels, and the Auto setting that drifts between them.
enum Snow {
    static let auto = -1.0      // stored in place of an amount
    static let menu: [(String, Double)] = [("None", 0), ("Auto", auto), ("Light", 0.3), ("Steady", 0.6), ("Heavy", 1)]

    /// Auto begins at steady, which is also what the still shows.
    private static let cycle: [Double] = [0.6, 1, 0.6, 0.3, 0, 0.3]
    static let hold = 240.0, ease = 60.0

    /// How much snow `t` seconds into the cycle: hold a level, then ease to the next.
    static func auto(at t: Double) -> Double {
        let phase = max(t, 0) / (hold + ease), i = Int(phase.rounded(.down))
        let from = cycle[i % cycle.count], to = cycle[(i + 1) % cycle.count]
        let into = (phase - Double(i)) * (hold + ease) - hold
        return from + (to - from) * Double(smooth(0, Float(ease), Float(into)))
    }

    /// Set on launch. Reading it first here would make it later than the current time.
    private static let launched = ProcessInfo.processInfo.systemUptime
    static func startClock() { _ = launched }

    /// The amount to show now. One clock for every display, so they all have the same weather.
    static func amount(for setting: Double) -> Float {
        Float(setting < 0 ? auto(at: ProcessInfo.processInfo.systemUptime - launched) : setting)
    }

    /// The amount the scene opens with and the still shows.
    static func opening(for setting: Double) -> Float { Float(setting < 0 ? cycle[0] : setting) }
}
