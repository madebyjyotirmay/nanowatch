import SwiftUI

/// Asks a question and shows the answer as it streams.
public struct AnswerScreen: View {
    private enum Request: Equatable {
        case question(Question)
        case sample
    }

    private let source: @MainActor (Question) -> any ChunkSource
    @State private var session: WristSession?
    @State private var request: Request?
    @State private var runCount = 0
    @State private var draft = ""
    @State private var failure: String?
    @Environment(\.openURL) private var openURL

    /// - Parameter source: where answers come from: the model itself, or the paired iPhone.
    public init(source: @escaping @MainActor (Question) -> any ChunkSource) { self.source = source }

    public var body: some View {
        NavigationStack {
            Group {
                if let failure {
                    Text(failure).font(.footnote)
                } else if let session, request != nil {
                    WristCardView(session: session)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("New question", systemImage: "xmark") { request = nil; runCount += 1 }
                            }
                            ToolbarItem(placement: .primaryAction) {
                                Button("Try again", systemImage: "arrow.clockwise") { runCount += 1 }
                                    .disabled(session.isStreaming)
                            }
                        }
                } else {
                    start
                }
            }
            .navigationTitle("Wrist")
        }
        .task(id: runCount) { await run() }
    }

    private var start: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                TextField("What are you cooking?", text: $draft)
                    .onSubmit { ask(draft) }
                ForEach(["Fluffy scrambled eggs", "Dinner with 1 pan, 15 min", "Fix a salty soup"], id: \.self) { idea in
                    Button(idea) { ask(idea) }
                }
                Button("Play the sample") { begin(.sample) }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func ask(_ text: String, previous: Question.Exchange? = nil) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        begin(.question(Question(text, previous: previous)))
    }

    private func begin(_ new: Request) {
        do {
            if session == nil {
                let new = try WristSession()
                new.onEvent = handle
                session = new
            }
            request = new
            runCount += 1
        } catch {
            failure = "Wrist couldn't start. \(error.localizedDescription)"
        }
    }

    private func handle(_ event: WristEvent) {
        switch event {
        case .openURL(let url): openURL(url)
        case .ask(let text):
            var previous: Question.Exchange?
            if case .question(let question) = request, let session {
                previous = .init(question: question.text, answer: session.received)
            }
            ask(text, previous: previous)
        }
    }

    private func run() async {
        guard let session, let request else { return }
        switch request {
        case .question(let question): await session.run(source(question))
        case .sample:
            do { await session.run(try ReplaySource.pasta) } catch { failure = error.localizedDescription }
        }
    }
}
