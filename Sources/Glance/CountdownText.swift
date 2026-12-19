import SwiftUI

/// Countdown digits that blur and roll upward when they change.
struct CountdownText: View {
    let seconds: Int
    var size: CGFloat
    var weight: Font.Weight = .semibold
    /// Show "20" instead of "0:20" when under a minute.
    var compact = false

    var body: some View {
        Text(Self.format(seconds, compact: compact))
            .font(.system(size: size, weight: weight, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText(countsDown: false))
            .animation(.smooth(duration: 0.4), value: seconds)
    }

    static func format(_ total: Int, compact: Bool = false) -> String {
        let s = max(0, total)
        if compact && s < 60 { return "\(s)" }
        if s >= 3600 {
            return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
        }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
