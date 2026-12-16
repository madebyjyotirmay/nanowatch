import SwiftUI

/// Counts with two buttons, or with the Digital Crown once tapped.
struct CounterView: View {
    let context: ComponentContext
    @FocusState private var isFocused: Bool
    @State private var crown = 0.0

    private var value: Int { if case .count(let value)? = context.state { value } else { context.node.integer("initial") } }
    private var target: Int { context.node.integer("target") }
    private var isDone: Bool { value >= target }

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 6) {
                Text(context.node.string("label")).font(.caption).foregroundStyle(.secondary)
                HStack {
                    button("minus", .decrement).disabled(value == 0)
                    Spacer(minLength: 4)
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(value)").font(.title2.monospacedDigit()).contentTransition(.numericText())
                        Text("/\(target)").font(.footnote).foregroundStyle(.secondary)
                    }
                    .foregroundStyle(isDone ? AnyShapeStyle(.green) : AnyShapeStyle(.primary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    button("plus", .increment)
                }
            }
        }
        #if os(watchOS)
        .focusable()
        .focused($isFocused)
        .digitalCrownRotation($crown, from: -10_000, through: 10_000, by: 1, sensitivity: .low,
                              isContinuous: true, isHapticFeedbackEnabled: true)
        .onChange(of: crown.rounded()) { old, new in
            // Jumps of more than a few steps are the range wrapping round.
            let steps = Int(new - old)
            guard isFocused, abs(steps) < 100 else { return }
            for _ in 0..<abs(steps) { context.perform(steps > 0 ? .increment : .decrement) }
        }
        #endif
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(context.node.string("label"))
        .accessibilityValue("\(value) of \(target)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: context.perform(.increment)
            case .decrement: context.perform(.decrement)
            @unknown default: break
            }
        }
    }

    private func button(_ symbol: String, _ action: NativeAction) -> some View {
        Button {
            let wasDone = isDone
            withAnimation { context.perform(action) }
            if isDone, !wasDone { Haptics.success() } else { Haptics.tap() }
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 40, height: 40)
                .background(.quaternary, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
    }
}
