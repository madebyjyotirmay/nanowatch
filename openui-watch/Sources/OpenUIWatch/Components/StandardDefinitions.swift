import SwiftUI

extension ComponentRegistry {
    static let standardDefinitions: [String: ComponentDefinition] = [
        "Stack": ComponentDefinition { context in
            VStack(alignment: .leading, spacing: 10) { context.children() }
                .frame(maxWidth: .infinity, alignment: .leading)
        },
        "Row": ComponentDefinition { context in
            // Side by side when everything fits, otherwise stacked.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { context.children() }
                VStack(alignment: .leading, spacing: 8) { context.children() }
            }
        },
        "Text": ComponentDefinition { context in
            Text(context.node.string("content")).fixedSize(horizontal: false, vertical: true)
        },
        "Unsupported": ComponentDefinition { context in
            Label(context.node.string("message"), systemImage: "questionmark.circle")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        },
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
            ProgressView(value: min(value, max), total: max) {
                Text(context.node.string("label"))
            } currentValueLabel: {
                Text("\(value.formatted()) of \(max.formatted())")
            }
        },
        "Metric": ComponentDefinition { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(context.node.string("label")).font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(context.node.number("value").formatted()).font(.title2.monospacedDigit())
                    Text(context.node.string("unit")).font(.caption).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        },
        "Button": ComponentDefinition { context in
            Button(context.node.string("label")) { context.session.perform(context.node.string("action")) }
                .buttonStyle(.borderedProminent)
                .disabled(context.session.isStreaming)
        },
    ]
}

/// The common background of everything that can be touched.
struct Panel<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary, in: .rect(cornerRadius: 14))
    }
}
