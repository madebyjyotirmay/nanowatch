import SwiftUI

/// Draws a session's program and follows it while it streams.
public struct ProgramView: View {
    private let session: WatchSession

    public init(session: WatchSession) { self.session = session }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let root = session.root {
                    NodeView(node: root, session: session)
                }
                if session.isStreaming {
                    ProgressView().frame(maxWidth: .infinity)
                } else if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.default, value: session.root?.flattened.count)
        }
    }

    /// One plain sentence; the details are in `session.diagnostics`.
    private var problem: String? {
        guard let first = session.diagnostics.first else { return nil }
        if first.code == .interrupted { return first.message }
        return session.root == nil ? "This couldn't be shown." : "Part of this couldn't be shown."
    }
}

/// Draws one component through the registry.
struct NodeView: View {
    let node: WatchNode
    let session: WatchSession

    var body: some View {
        if let definition = session.registry.definition(for: node.type) {
            definition.view(ComponentContext(node: node, session: session))
        }
    }
}
