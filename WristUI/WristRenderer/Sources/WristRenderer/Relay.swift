import Foundation

/// The Watch's request to the iPhone.
public struct RelayRequest: Codable, Equatable, Sendable {
    public let id: UUID
    public let question: Question
    public init(id: UUID = UUID(), question: Question) {
        self.id = id
        self.question = question
    }
}

/// One piece of the answer on its way to the Watch.
public struct RelayPacket: Codable, Equatable, Sendable {
    public let id: UUID
    public let number: Int
    public let text: String
    public let isLast: Bool
    public let failure: String?
}

/// Sends an answer packet by packet, waiting for the Watch to confirm each one. Text that arrives
/// meanwhile goes out together in the next packet, so order is kept and a slow link only makes
/// packets bigger.
public func relay(_ source: some ChunkSource, id: UUID, retryDelay: Duration = .seconds(1),
                  send: @escaping @Sendable (RelayPacket) async throws -> Void) async throws {
    let outbox = Outbox()
    let reader = Task {
        do {
            for try await chunk in source.chunks() { await outbox.add(chunk) }
            await outbox.close(failure: nil)
        } catch {
            await outbox.close(failure: error.localizedDescription)
        }
    }
    defer { reader.cancel() }

    var number = 0
    while true {
        let (text, isLast, failure) = await outbox.next()
        try Task.checkCancellation()
        let packet = RelayPacket(id: id, number: number, text: text, isLast: isLast, failure: failure)
        var attempt = 1
        while true {
            do { try await send(packet); break } catch {
                // The Watch drops out briefly when the wrist goes down.
                if attempt == 10 { throw error }
                attempt += 1
                try await Task.sleep(for: retryDelay)
            }
        }
        if isLast { return }
        number += 1
    }
}

private actor Outbox {
    private var text = ""
    private var isClosed = false
    private var failure: String?
    private var waiting: CheckedContinuation<Void, Never>?

    func add(_ chunk: String) { text += chunk; wake() }
    func close(failure: String?) { isClosed = true; self.failure = failure; wake() }

    /// Everything since the last call, once there is something to send.
    func next() async -> (text: String, isLast: Bool, failure: String?) {
        if text.isEmpty, !isClosed { await withCheckedContinuation { waiting = $0 } }
        defer { text = "" }
        return (text, isClosed, failure)
    }
    private func wake() { waiting?.resume(); waiting = nil }
}

/// Turns arriving packets back into one answer on the Watch.
public actor RelayInbox {
    private var id: UUID?
    private var nextNumber = 0
    private var continuation: AsyncThrowingStream<String, Error>.Continuation?
    private var watchdog: Task<Void, Never>?
    private let timeout: Duration

    public init(timeout: Duration = .seconds(45)) { self.timeout = timeout }

    /// Starts listening for one answer. Packets of earlier answers are ignored from here on.
    public func open(_ id: UUID) -> AsyncThrowingStream<String, Error> {
        continuation?.finish()
        let (stream, continuation) = AsyncThrowingStream<String, Error>.makeStream()
        self.id = id
        self.continuation = continuation
        nextNumber = 0
        restartWatchdog()
        return stream
    }

    public func receive(_ packet: RelayPacket) {
        // A lost confirmation makes the iPhone send the same packet twice.
        guard packet.id == id, packet.number == nextNumber else { return }
        nextNumber += 1
        if !packet.text.isEmpty { continuation?.yield(packet.text) }
        if packet.isLast { end(packet.failure.map(AnswerError.init)) } else { restartWatchdog() }
    }

    public func fail(_ id: UUID, _ error: Error) {
        if id == self.id { end(error) }
    }

    private func end(_ error: Error?) {
        watchdog?.cancel()
        continuation?.finish(throwing: error)
        continuation = nil
        id = nil
    }

    private func restartWatchdog() {
        watchdog?.cancel()
        guard let id else { return }
        watchdog = Task { [timeout] in
            guard (try? await Task.sleep(for: timeout)) != nil else { return }
            fail(id, AnswerError("Lost touch with your iPhone. Keep it close and try again."))
        }
    }
}
