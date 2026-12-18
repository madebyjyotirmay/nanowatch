import SwiftUI

extension ComponentRegistry {
    static let standardDefinitions: [String: ComponentDefinition] = [
        "Stack": ComponentDefinition { context in
            VStack(alignment: .leading, spacing: 10) { context.children() }
                .frame(maxWidth: .infinity, alignment: .leading)
        },
        "Row": ComponentDefinition { RowView(context: $0) },
        "Text": ComponentDefinition { TextBlock(context: $0) },
        "Unsupported": ComponentDefinition { UnsupportedBlock(context: $0) },
        "Counter": ComponentDefinition(
            initialState: { .count($0.integer("initial")) },
            stateKey: { "Counter|\($0.string("label"))|\($0.integer("initial"))" }
        ) { CounterView(context: $0) },
        "Timer": ComponentDefinition(
            initialState: { .countdown(Countdown(total: $0.number("seconds"))) },
            stateKey: { "Timer|\($0.string("label"))|\($0.integer("seconds"))" }
        ) { TimerView(context: $0) },
        "Checklist": ComponentDefinition(
            initialState: { _ in .ticks([]) },
            stateKey: { "Checklist|\($0.strings("items").joined(separator: "|"))" }
        ) { ChecklistView(context: $0) },
        "Stopwatch": ComponentDefinition(initialState: { _ in .elapsed(Elapsed()) }) { StopwatchView(context: $0) },
        "IntervalTimer": ComponentDefinition(
            initialState: { .countdown(Countdown(total: IntervalPlan($0).total)) },
            stateKey: { "IntervalTimer|\($0.integer("work"))|\($0.integer("rest"))|\($0.integer("rounds"))" }
        ) { IntervalTimerView(context: $0) },
        "Toggle": ComponentDefinition(
            initialState: { .toggle($0.bool("initial")) },
            stateKey: { "Toggle|\($0.string("label"))" }
        ) { ToggleView(context: $0) },
        "Progress": ComponentDefinition { context in
            let value = context.node.number("value"), max = context.node.number("max")
            let tint = Palette.tint(for: "Progress")
            Panel(tint: tint) {
                ProgressView(value: min(value, max), total: max) {
                    BlockHeader(text: context.node.string("label"), type: "Progress", tint: tint)
                } currentValueLabel: {
                    Text("\(value.formatted()) of \(max.formatted())")
                }
                .tint(value >= max ? Palette.done : tint)
            }
        },
        "Metric": ComponentDefinition { context in
            let tint = Palette.tint(for: "Metric")
            Panel(tint: tint) {
                VStack(alignment: .leading, spacing: 0) {
                    BlockHeader(text: context.node.string("label"), type: "Metric", tint: tint)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(context.node.number("value").formatted()).font(.title2.monospacedDigit()).foregroundStyle(tint)
                        Text(context.node.string("unit")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        },
        "Button": ComponentDefinition { context in
            Button(context.node.string("label")) { context.session.perform(context.node.string("action")) }
                .buttonStyle(.borderedProminent)
                .tint(Palette.tint(for: "Timer"))
                .disabled(context.session.isStreaming)
        },
    ]
}
