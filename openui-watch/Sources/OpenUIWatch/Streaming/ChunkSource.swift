import Foundation

/// Where a program's text comes from: a local model, a server, a file. The renderer knows nothing else about it.
public protocol ChunkSource: Sendable {
    func chunks() -> AsyncThrowingStream<String, Error>
}

/// Plays a finished program back in small pieces, the way a model sends it.
public struct ReplaySource: ChunkSource {
    private let text: String
    private let delay: Duration

    public init(_ text: String, delay: Duration = .milliseconds(80)) {
        self.text = text
        self.delay = delay
    }

    public func chunks() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var rest = text[...]
                    while !rest.isEmpty {
                        let piece = rest.prefix(4)
                        rest = rest.dropFirst(piece.count)
                        continuation.yield(String(piece))
                        try await Task.sleep(for: delay)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
