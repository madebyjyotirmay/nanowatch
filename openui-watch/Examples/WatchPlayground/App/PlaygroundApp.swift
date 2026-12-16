import OpenUIWatch
import OpenUIWatchSchema
import SwiftUI

/// Draws the bundled programs without any model, streaming them as a model would.
@main
struct PlaygroundApp: App {
    @State private var model = Result { try Playground() }

    var body: some Scene {
        WindowGroup {
            switch model {
            case .success(let playground): PlaygroundView(playground: playground)
            case .failure(let error): Text(error.localizedDescription)
            }
        }
    }
}

@MainActor
struct Playground {
    let session: WatchSession
    let examples: [(name: String, source: String)]

    init() throws {
        session = try WatchSession(registry: .standard(), snapshots: .standard(), alerts: NotificationAlerts())
        examples = try WatchSchema.examples().sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
}

private struct PlaygroundView: View {
    let playground: Playground
    @State private var isShowing = false
    @State private var chosen: String?
    /// `-example tea` at launch opens an example, for screenshots.
    private let launchExample = UserDefaults.standard.string(forKey: "example")

    var body: some View {
        NavigationStack {
            List(playground.examples, id: \.name) { example in
                Button(example.name.capitalized) { chosen = example.source; isShowing = true }
            }
            .navigationTitle("Playground")
            .navigationDestination(isPresented: $isShowing) {
                ProgramView(session: playground.session)
                    .task(id: chosen) {
                        guard let chosen else { return }
                        await playground.session.run(ReplaySource(chosen))
                    }
            }
        }
        .onAppear {
            if let example = playground.examples.first(where: { $0.name == launchExample }) {
                chosen = example.source
                isShowing = true
            } else {
                isShowing = playground.session.restore()
            }
        }
    }
}
