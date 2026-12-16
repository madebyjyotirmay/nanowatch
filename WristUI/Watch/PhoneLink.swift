import Foundation
import WatchConnectivity
import WristRenderer

/// The Watch's end: sends questions to the iPhone and collects the answer.
final class PhoneLink: NSObject, WCSessionDelegate, Sendable {
    static let shared = PhoneLink()
    private let inbox = RelayInbox()

    func start() {
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func source(for question: Question) -> any ChunkSource { PhoneSource(question: question, inbox: inbox) }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {}

    func session(_ session: WCSession, didReceiveMessageData data: Data, replyHandler: @escaping (Data) -> Void) {
        replyHandler(Data())
        guard let packet = try? JSONDecoder().decode(RelayPacket.self, from: data) else { return }
        Task { await inbox.receive(packet) }
    }
}

private struct PhoneSource: ChunkSource {
    let question: Question
    let inbox: RelayInbox

    func chunks() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let request = RelayRequest(question: question)
                    let data = try JSONEncoder().encode(request)
                    let answer = await inbox.open(request.id)
                    WCSession.default.sendMessageData(data, replyHandler: { _ in }) { [inbox] _ in
                        Task { await inbox.fail(request.id, AnswerError("Can't reach your iPhone. Keep it close, then try again.")) }
                    }
                    for try await chunk in answer { continuation.yield(chunk) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
