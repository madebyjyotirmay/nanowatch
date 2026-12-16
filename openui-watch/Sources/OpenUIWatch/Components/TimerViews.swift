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

    var body: some View {
        if case .countdown(let timer)? = context.state {
            CountdownPanel(context: context, timer: timer) { _ in
                Text(context.node.string("label"))
            } time: { clock($0) }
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
            CountdownPanel(context: context, timer: timer) { remaining in
                let phase = plan.phase(remaining: remaining)
                Text("\(phase.isWork ? "Work" : "Rest") · \(phase.round) of \(plan.rounds)")
                    .foregroundStyle(phase.isWork ? .orange : .secondary)
                    .onChange(of: phase.isWork) { if timer.isRunning { Haptics.timeUp() } }
            } time: { remaining in
                clock(remaining > 0 ? plan.phase(remaining: remaining).left : 0)
            }
        }
    }
}

/// Time left, a progress bar and start, pause and reset.
private struct CountdownPanel<Title: View>: View {
    let context: ComponentContext
    let timer: Countdown
    @ViewBuilder let title: (TimeInterval) -> Title
    let time: (TimeInterval) -> String

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !timer.isRunning)) { timeline in
            // A paused timeline keeps an old date, and a paused timer doesn't use it.
            let remaining = timer.remaining(at: timeline.date)
            let isFinished = remaining <= 0
            Panel {
                VStack(alignment: .leading, spacing: 6) {
                    title(remaining).font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Text(isFinished ? "Done" : time(remaining))
                            .font(.title2.monospacedDigit())
                            .foregroundStyle(isFinished ? AnyShapeStyle(.green) : AnyShapeStyle(.primary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .accessibilityAddTraits(.updatesFrequently)
                        Spacer(minLength: 4)
                        RoundButton(symbol: "arrow.counterclockwise", label: "Reset") { context.perform(.reset) }
                            .disabled(timer.remaining(at: timeline.date) == timer.total && !timer.isRunning)
                        if timer.isRunning, !isFinished {
                            RoundButton(symbol: "pause.fill", label: "Pause") { context.perform(.pause) }
                        } else {
                            RoundButton(symbol: "play.fill", label: "Start") { context.perform(.start) }
                        }
                    }
                    ProgressView(value: timer.total - remaining, total: timer.total)
                        .accessibilityHidden(true)
                }
            }
            .onChange(of: isFinished, initial: true) { wasFinished, isFinished in
                guard isFinished, timer.isRunning else { return }
                // No tap when it ended earlier, while the app was away.
                if !wasFinished { Haptics.timeUp() }
                context.perform(.pause)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(context.node.string("label"))
    }
}

struct StopwatchView: View {
    let context: ComponentContext

    var body: some View {
        if case .elapsed(let watch)? = context.state {
            TimelineView(.animation(minimumInterval: 0.25, paused: !watch.isRunning)) { timeline in
                Panel {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.node.string("label")).font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Text(clock(watch.value(at: timeline.date).rounded(.down)))
                                .font(.title2.monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Spacer(minLength: 4)
                            RoundButton(symbol: "arrow.counterclockwise", label: "Reset") { context.perform(.reset) }
                            RoundButton(symbol: watch.isRunning ? "pause.fill" : "play.fill", label: watch.isRunning ? "Pause" : "Start") {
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

struct RoundButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 40, height: 40)
                .background(.quaternary, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
