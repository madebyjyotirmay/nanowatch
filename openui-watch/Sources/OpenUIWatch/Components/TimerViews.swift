import SwiftUI

/// "1:05", or "1:02:05" from an hour up.
func clock(_ seconds: TimeInterval) -> String {
    let total = Int(seconds.rounded(.up))
    let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
    let tail = rest < 10 ? "0\(rest)" : "\(rest)"
    guard hours > 0 else { return "\(minutes):\(tail)" }
    return "\(hours):\(minutes < 10 ? "0" : "")\(minutes):\(tail)"
}

struct TimerView: View {
    let context: ComponentContext
    @Environment(\.rowTint) private var rowTint

    var body: some View {
        if case .countdown(let timer)? = context.state {
            let tint = rowTint ?? Palette.tint(for: "Timer")
            if context.isOnlyControl {
                BigCountdown(context: context, timer: timer, tint: tint)
            } else {
                CountdownPanel(context: context, timer: timer, tint: tint) { _ in
                    BlockHeader(text: context.node.string("label"), type: "Timer", tint: tint)
                } time: { clock($0) }
            }
        }
    }
}

/// The last ten seconds of a running timer turn red.
private func isUrgent(_ timer: Countdown, _ remaining: TimeInterval) -> Bool {
    timer.isRunning && remaining > 0 && remaining <= 10
}

/// A timer alone on its screen: a ring that drains, with the time inside.
private struct BigCountdown: View {
    let context: ComponentContext
    let timer: Countdown
    let tint: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !timer.isRunning)) { timeline in
            let remaining = timer.remaining(at: timeline.date)
            let isFinished = remaining <= 0
            let colour = isFinished ? Palette.done : isUrgent(timer, remaining) ? Palette.warning : tint
            VStack(spacing: 6) {
                ZStack {
                    Ring(fraction: timer.total > 0 ? remaining / timer.total : 0, color: colour, width: 9)
                        .animation(.linear(duration: 0.25), value: remaining)
                    VStack(spacing: 2) {
                        BlockHeader(text: context.node.string("label"), type: "Timer", tint: colour)
                        Text(isFinished ? "Done" : clock(remaining))
                            .font(.title2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(isFinished || isUrgent(timer, remaining) ? AnyShapeStyle(colour) : AnyShapeStyle(.primary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                    .padding(.horizontal, 12)
                }
                .frame(width: 104, height: 104)
                ControlButtons(context: context, timer: timer, remaining: remaining, tint: colour)
            }
            .frame(maxWidth: .infinity)
            .modifier(StopsWhenFinished(context: context, timer: timer, isFinished: isFinished))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(context.node.string("label"))
    }
}

/// Reset, and start or pause.
private struct ControlButtons: View {
    let context: ComponentContext
    let timer: Countdown
    let remaining: TimeInterval
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            RoundButton(symbol: "arrow.counterclockwise", label: "Reset", tint: tint) { context.perform(.reset) }
                .disabled(remaining == timer.total && !timer.isRunning)
            if timer.isRunning, remaining > 0 {
                RoundButton(symbol: "pause.fill", label: "Pause", tint: tint, filled: true) { context.perform(.pause) }
            } else {
                RoundButton(symbol: "play.fill", label: "Start", tint: tint, filled: true) { context.perform(.start) }
            }
        }
    }
}

/// A buzz when the time is up, and the timer stops.
private struct StopsWhenFinished: ViewModifier {
    let context: ComponentContext
    let timer: Countdown
    let isFinished: Bool

    func body(content: Content) -> some View {
        content.onChange(of: isFinished, initial: true) { wasFinished, isFinished in
            guard isFinished, timer.isRunning else { return }
            // No buzz when it ended earlier, while the app was away.
            if !wasFinished { Haptics.timeUp() }
            context.perform(.pause)
        }
    }
}

/// How long each part of an interval timer lasts.
struct IntervalPlan: Equatable {
    let work: TimeInterval, rest: TimeInterval, rounds: Int

    init(_ node: WatchNode) {
        work = node.number("work"); rest = node.number("rest"); rounds = node.integer("rounds")
    }

    /// The last round has no rest after it.
    var total: TimeInterval { Double(rounds) * (work + rest) - rest }

    func phase(remaining: TimeInterval) -> (isWork: Bool, round: Int, left: TimeInterval) {
        let elapsed = max(0, total - remaining)
        let round = min(Int(elapsed / (work + rest)), rounds - 1)
        let within = elapsed - Double(round) * (work + rest)
        return within < work ? (true, round + 1, work - within) : (false, round + 1, max(0, work + rest - within))
    }
}

struct IntervalTimerView: View {
    let context: ComponentContext

    var body: some View {
        if case .countdown(let timer)? = context.state {
            let plan = IntervalPlan(context.node)
            CountdownPanel(context: context, timer: timer, tint: Palette.tint(for: "IntervalTimer")) { remaining in
                let phase = plan.phase(remaining: remaining)
                BlockHeader(text: "\(phase.isWork ? "Work" : "Rest") · \(phase.round) of \(plan.rounds)", type: "IntervalTimer",
                            tint: phase.isWork ? .orange : .mint, symbol: phase.isWork ? "flame.fill" : "pause.circle")
                    .onChange(of: phase.isWork) { if timer.isRunning { Haptics.timeUp() } }
            } time: { remaining in
                clock(remaining > 0 ? plan.phase(remaining: remaining).left : 0)
            }
        }
    }
}

/// Time left, a bar that drains and start, pause and reset.
private struct CountdownPanel<Title: View>: View {
    let context: ComponentContext
    let timer: Countdown
    let tint: Color
    @ViewBuilder let title: (TimeInterval) -> Title
    let time: (TimeInterval) -> String

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !timer.isRunning)) { timeline in
            // A paused timeline keeps an old date, and a paused timer doesn't use it.
            let remaining = timer.remaining(at: timeline.date)
            let isFinished = remaining <= 0
            let colour = isFinished ? Palette.done : isUrgent(timer, remaining) ? Palette.warning : tint
            Panel(tint: tint) {
                VStack(alignment: .leading, spacing: 6) {
                    title(remaining)
                    HStack {
                        Text(isFinished ? "Done" : time(remaining))
                            .font(.title2.monospacedDigit())
                            .foregroundStyle(isFinished || isUrgent(timer, remaining) ? AnyShapeStyle(colour) : AnyShapeStyle(.primary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .accessibilityAddTraits(.updatesFrequently)
                        Spacer(minLength: 4)
                        ControlButtons(context: context, timer: timer, remaining: remaining, tint: tint)
                    }
                    ProgressView(value: max(remaining, 0), total: timer.total)
                        .tint(colour)
                        .accessibilityHidden(true)
                }
            }
            .modifier(StopsWhenFinished(context: context, timer: timer, isFinished: isFinished))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(context.node.string("label"))
    }
}

struct StopwatchView: View {
    let context: ComponentContext

    var body: some View {
        if case .elapsed(let watch)? = context.state {
            let tint = Palette.tint(for: "Stopwatch")
            TimelineView(.animation(minimumInterval: 0.25, paused: !watch.isRunning)) { timeline in
                Panel(tint: tint) {
                    VStack(alignment: .leading, spacing: 6) {
                        BlockHeader(text: context.node.string("label"), type: "Stopwatch", tint: tint)
                        HStack {
                            Text(clock(watch.value(at: timeline.date).rounded(.down)))
                                .font(.title2.monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Spacer(minLength: 4)
                            RoundButton(symbol: "arrow.counterclockwise", label: "Reset", tint: tint) { context.perform(.reset) }
                            RoundButton(symbol: watch.isRunning ? "pause.fill" : "play.fill", label: watch.isRunning ? "Pause" : "Start", tint: tint, filled: true) {
                                context.perform(watch.isRunning ? .pause : .start)
                            }
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(context.node.string("label"))
        }
    }
}

/// A round button in its block's colour. The main action is filled.
struct RoundButton: View {
    let symbol: String
    let label: String
    let tint: Color
    var filled = false
    let action: () -> Void

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(filled ? AnyShapeStyle(.black) : AnyShapeStyle(tint))
                .frame(width: 40, height: 40)
                .background(filled ? AnyShapeStyle(tint) : AnyShapeStyle(tint.opacity(0.25)), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
