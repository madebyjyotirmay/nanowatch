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

    var body: some View {
        VStack(spacing: 6) {
            ForEach(items, id: \.key) { item in
                let isOn = ticked.contains(item.key)
                // A whole-row target: the system switch is too small to hit on the move.
                Button {
                    context.perform(.tick(item.key))
                    if ticked.count == items.count { Haptics.success() } else { Haptics.tap() }
                } label: {
                    Panel {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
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
        }
    }
}
