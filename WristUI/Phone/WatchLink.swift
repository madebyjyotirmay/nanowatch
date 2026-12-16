import UIKit
import WatchConnectivity
import WristRenderer

/// The iPhone's end: answers the Watch's questions. iOS wakes the app for this when it is closed.
@MainActor
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()
    private var current: Task<Void, Never>?

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private func answer(_ request: RelayRequest) {
        current?.cancel()
        let background = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.current?.cancel() }
        }
        current = Task {
            // Cancelled, or the Watch stayed out of reach: it shows its own message.
            try? await relay(modelSource(for: request.question), id: request.id) { packet in
                let data = try JSONEncoder().encode(packet)
                try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
                    WCSession.default.sendMessageData(data, replyHandler: { _ in done.resume() },
                                                      errorHandler: { done.resume(throwing: $0) })
                }
            }
            UIApplication.shared.endBackgroundTask(background)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessageData data: Data, replyHandler: @escaping (Data) -> Void) {
        replyHandler(Data())
        guard let request = try? JSONDecoder().decode(RelayRequest.self, from: data) else { return }
        Task { await self.answer(request) }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}

/// The model if a key is saved, otherwise an explanation.
func modelSource(for question: Question) -> any ChunkSource {
    guard let key = KeyStore.read() else { return MissingKey() }
    return GatewaySource(question: question, apiKey: key)
}

private struct MissingKey: ChunkSource {
    func chunks() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish(throwing: AnswerError("Add your OpenUI key in the iPhone app first.")) }
    }
}
