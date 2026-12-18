import SwiftUI

struct TimerModeIcon: View {
    let mode: SessionTimerMode

    private var glyph: some View {
        Image(mode == .stopwatch ? "StopwatchIslandIcon" : "TimerIslandIcon")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(.orange)
    }

    var body: some View {
        ZStack {
            glyph
            glyph.offset(x: -0.35)
            glyph.offset(x: 0.35)
            glyph.offset(y: -0.35)
            glyph.offset(y: 0.35)
        }
        .frame(width: 20, height: 20)
        .scaleEffect(mode == .timer ? 0.9 * 1.15 : 0.9)
        .frame(width: 20, height: 20)
        .offset(y: mode == .stopwatch ? 1.5 : 0)
        .accessibilityHidden(true)
    }
}
