import NanoModel
import OpenUIWatch
import SwiftUI

/// Turns a spoken or typed request into a working screen, entirely on the Watch.
@main
struct NanoApp: App {
    @State private var session = Result { try WatchSession(registry: .standard(), snapshots: .standard(), alerts: NotificationAlerts()) }

    var body: some Scene {
        WindowGroup {
            switch session {
            case .success(let session): HomeView(session: session)
            case .failure(let error): Text(error.localizedDescription)
            }
        }
    }
}

/// What to ask the model: something new, or a change to what is on screen.
struct Request: Equatable {
    let id = UUID()
    let text: String
    let program: String?
}

struct HomeView: View {
    let session: WatchSession
    @State private var model: NanoModel?
    @State private var failure: String?
    @State private var draft = ""
    @State private var request: Request?
    @State private var isShowing = false

    private let ideas = ["3 sets of push-ups with 1 minute rest", "Tea timer for 4 minutes", "Checklist: keys, wallet, phone", "Me and you up to 11"]

    var body: some View {
        NavigationStack {
            List {
                TextField("What do you need?", text: $draft).onSubmit { ask(draft) }
                if session.root != nil { Button("Continue", systemImage: "arrow.uturn.forward") { isShowing = true } }
                ForEach(ideas, id: \.self) { idea in Button(idea) { ask(idea) } }
                NavigationLink("Benchmark") { BenchmarkView(model: model) }
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Nano")
            .navigationDestination(isPresented: $isShowing) { ProgramScreen(session: session, failure: failure, request: $request) }
        }
        .task {
            if session.restore() { isShowing = true }
            #if DEBUG
            // `-ask "tea for 4 minutes"` at launch, for screenshots.
            if let text = UserDefaults.standard.string(forKey: "ask") { ask(text) }
            #endif
        }
        .task(id: request) {
            guard let request else { return }
            do {
                let model = try await loadModel()
                await session.run(NanoSource(model: model, request: request.text, changing: request.program))
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    private func ask(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        failure = nil
        request = Request(text: text, program: nil)
        isShowing = true
    }

    private func loadModel() async throws -> NanoModel {
        if let model { return model }
        let loaded = try await Self.load()
        model = loaded
        return loaded
    }

    /// Off the main thread: reading 100 MB takes a while.
    private nonisolated static func load() async throws -> NanoModel {
        guard let url = Bundle.main.url(forResource: "nano", withExtension: "gguf") else { throw CocoaError(.fileNoSuchFile) }
        return try NanoModel(contentsOf: url)
    }
}

private struct ProgramScreen: View {
    let session: WatchSession
    let failure: String?
    @Binding var request: Request?
    @State private var change = ""
    @State private var isChanging = false

    var body: some View {
        Group {
            if let failure {
                Text(failure).font(.footnote)
            } else {
                // Room to scroll the last block clear of the Change and Try again buttons.
                ProgramView(session: session).contentMargins(.bottom, 56, for: .scrollContent)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                Button("Change", systemImage: "pencil") { isChanging = true }
                Spacer()
                Button("Try again", systemImage: "arrow.clockwise") {
                    if let last = request { request = Request(text: last.text, program: last.program) }
                }
                .disabled(request == nil)
            }
        }
        .toolbar(session.isStreaming ? .hidden : .automatic, for: .bottomBar)
        .sheet(isPresented: $isChanging) {
            TextField("What should change?", text: $change).onSubmit {
                let text = change.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { request = Request(text: text, program: session.source) }
                change = ""
                isChanging = false
            }
        }
    }
}
