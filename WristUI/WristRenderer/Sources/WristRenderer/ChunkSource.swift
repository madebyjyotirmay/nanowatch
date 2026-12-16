import Foundation

/// Where an answer comes from. Yields pieces of OpenUI Lang text in order.
public protocol ChunkSource: Sendable {
    func chunks() -> AsyncThrowingStream<String, Error>
}

/// Plays a finished answer back in uneven pieces, the way a model sends it.
public struct ReplaySource: ChunkSource {
    let text: String
    let delay: ClosedRange<Int>

    /// - Parameter delay: milliseconds between pieces.
    public init(text: String, delay: ClosedRange<Int> = 40...140) {
        self.text = text
        self.delay = delay
    }

    /// The bundled cooking sample.
    public static var pasta: ReplaySource {
        get throws {
            guard let url = Bundle.module.url(forResource: "pasta", withExtension: "oui") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return ReplaySource(text: try String(contentsOf: url, encoding: .utf8))
        }
    }

    public func chunks() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var rest = text[...]
                    while !rest.isEmpty {
                        let piece = rest.prefix(Int.random(in: 3...12))
                        rest = rest.dropFirst(piece.count)
                        continuation.yield(String(piece))
                        try await Task.sleep(for: .milliseconds(Int.random(in: delay)))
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
