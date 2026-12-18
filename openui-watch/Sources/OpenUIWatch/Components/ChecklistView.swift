import SwiftUI

struct ChecklistView: View {
    let context: ComponentContext

    /// Two items can read the same, so a repeat gets a number.
    private var items: [(key: String, label: String)] {
        var uses: [String: Int] = [:]
        return context.node.strings("items").map { label in
            uses[label, default: 0] += 1
            return (uses[label] == 1 ? label : "\(label)#\(uses[label] ?? 0)", label)
        }
    }
    private var ticked: Set<String> { if case .ticks(let items)? = context.state { items } else { [] } }
    private let tint = Palette.tint(for: "Checklist")

    var body: some View {
        let done = items.filter { ticked.contains($0.key) }.count
        let allDone = done == items.count && !items.isEmpty
        VStack(alignment: .leading, spacing: 6) {
            BlockHeader(text: allDone ? "All done" : "\(done) of \(items.count) done", type: "Checklist",
                        tint: allDone ? Palette.done : tint, symbol: allDone ? "checkmark.seal.fill" : nil)
                .contentTransition(.numericText())
                .animation(.default, value: done)
            ForEach(items, id: \.key) { item in
                let isOn = ticked.contains(item.key)
                // A whole-row target: the system switch is too small to hit on the move.
                Button {
                    context.perform(.tick(item.key))
                    if ticked.count == items.count { Haptics.success() } else { Haptics.tap() }
                } label: {
                    Panel(tint: isOn ? Palette.done : tint) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isOn ? Palette.done : tint)
                            Text(item.label)
                                .foregroundStyle(isOn ? .secondary : .primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

struct ToggleView: View {
    let context: ComponentContext

    var body: some View {
        if case .toggle(let isOn)? = context.state {
            Toggle(context.node.string("label"), isOn: Binding(get: { isOn }, set: { if $0 != isOn { context.perform(.flip) } }))
                .tint(Palette.tint(for: "Toggle"))
        }
    }
}
