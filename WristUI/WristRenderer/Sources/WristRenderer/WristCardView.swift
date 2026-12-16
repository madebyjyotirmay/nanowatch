import SwiftUI
#if os(watchOS)
import WatchKit
#endif

/// Draws a session's card and follows it while it streams.
public struct WristCardView: View {
    let session: WristSession
    /// Set once the user scrolls, so new sections stop pulling the card away from them.
    @State private var userScrolled = false

    public init(session: WristSession) { self.session = session }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let root = session.root {
                        NodeView(node: root, session: session)
                    } else if session.isStreaming {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                    ForEach(session.problems, id: \.self) { problem in
                        Label(problem, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting { userScrolled = true }
            }
            .onChange(of: session.sectionCount) { old, new in
                guard new > old else {
                    if new == 0 { userScrolled = false }
                    return
                }
                guard session.isStreaming else { return }
                #if os(watchOS)
                WKInterfaceDevice.current().play(.click)
                #endif
                if !userScrolled, let last = session.root?.children.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }
}

private struct NodeView: View {
    let node: WristNode
    let session: WristSession

    var body: some View {
        switch node.content {
        case .card(let title, let children):
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(children) { NodeView(node: $0, session: session).id($0.id) }
            }
        case .text(let text, let style):
            Text(text)
                .font(style == .title ? .headline : style == .note ? .footnote : .body)
                .foregroundStyle(style == .note ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
        case .list(let title, let children):
            VStack(alignment: .leading, spacing: 6) {
                if let title {
                    Text(title).font(.caption).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
                }
                ForEach(children) { NodeView(node: $0, session: session) }
            }
        case .checkbox(let label, let isOn):
            // A whole-row target: the system switch is too small to hit while cooking.
            Toggle(isOn: Binding(get: { isOn }, set: { session.setChecked(node.id, $0) })) {
                Text(label)
            }
            .toggleStyle(TickStyle())
        case .button(let label):
            Button(label) { session.press(node.id) }
                .buttonStyle(.borderedProminent)
                .disabled(session.isStreaming)
        }
    }
}

private struct TickStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                configuration.label
                    .foregroundStyle(configuration.isOn ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(.quaternary, in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
