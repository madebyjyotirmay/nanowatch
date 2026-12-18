import SwiftUI

/// Counts with two buttons, or with the Digital Crown once tapped.
struct CounterView: View {
    let context: ComponentContext
    @Environment(\.rowTint) private var rowTint
    @FocusState private var isFocused: Bool
    @State private var crown = 0.0

    private var value: Int { if case .count(let value)? = context.state { value } else { context.node.integer("initial") } }
    private var target: Int { context.node.integer("target") }
    private var isDone: Bool { value >= target }
    private var tint: Color { rowTint ?? Palette.tint(for: "Counter") }

    var body: some View {
        Panel(tint: tint) {
            VStack(alignment: .leading, spacing: 6) {
                BlockHeader(text: context.node.string("label"), type: "Counter", tint: tint)
                HStack {
                    button("minus", .decrement, filled: false).disabled(value == 0)
                    Spacer(minLength: 4)
                    ZStack {
                        Ring(fraction: target > 0 ? Double(value) / Double(target) : 0, color: isDone ? Palette.done : tint, width: 5)
                        VStack(spacing: 0) {
                            Text("\(value)").font(.title3.monospacedDigit().weight(.semibold)).contentTransition(.numericText())
                            Text(isDone ? "done" : "of \(target)").font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                    }
                    .frame(width: 56, height: 56)
                    .animation(.spring, value: value)
                    Spacer(minLength: 4)
                    button("plus", .increment, filled: true)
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

    private func button(_ symbol: String, _ action: NativeAction, filled: Bool) -> some View {
        Button {
            let wasDone = isDone
            withAnimation { context.perform(action) }
            if isDone, !wasDone { Haptics.success() } else { Haptics.tap() }
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(filled ? AnyShapeStyle(.black) : AnyShapeStyle(tint))
                .frame(width: 40, height: 40)
                .background(filled ? AnyShapeStyle(tint) : AnyShapeStyle(tint.opacity(0.25)), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
    }
}
