import Foundation
import Testing
@testable import WristRenderer

private struct Fixed: ChunkSource {
    var pieces: [String]
    var failure: AnswerError?
    func chunks() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { c in
            for piece in pieces { c.yield(piece) }
            c.finish(throwing: failure)
        }
    }
}

private func collect(_ stream: AsyncThrowingStream<String, Error>) async throws -> String {
    var text = ""
    for try await piece in stream { text += piece }
    return text
}

struct RelayTests {
    @Test func answerArrivesWholeOverALinkThatDropsAndRepeats() async throws {
        let pieces = (0..<200).map { "\($0) " }
        let inbox = RelayInbox(), id = UUID()
        let answer = await inbox.open(id)
        let tries = Counter()
        try await relay(Fixed(pieces: pieces), id: id, retryDelay: .milliseconds(1)) { packet in
            let n = await tries.next()
            if n % 3 == 0 { throw URLError(.timedOut) }            // never arrived
            await inbox.receive(packet)
            if n % 3 == 1 { throw URLError(.timedOut) }            // arrived, confirmation lost
        }
        #expect(try await collect(answer) == pieces.joined())
    }

    @Test func failureReachesTheWatchInWords() async throws {
        let inbox = RelayInbox(), id = UUID()
        let answer = await inbox.open(id)
        try await relay(Fixed(pieces: ["a"], failure: AnswerError("No key")), id: id) { await inbox.receive($0) }
        await #expect(throws: AnswerError("No key")) { try await collect(answer) }
    }

    @Test func packetsOfAnEarlierAnswerAreIgnored() async throws {
        let inbox = RelayInbox(), old = UUID(), new = UUID()
        _ = await inbox.open(old)
        let answer = await inbox.open(new)
        await inbox.receive(RelayPacket(id: old, number: 0, text: "old", isLast: true, failure: nil))
        await inbox.receive(RelayPacket(id: new, number: 0, text: "new", isLast: true, failure: nil))
        #expect(try await collect(answer) == "new")
    }

    @Test func silenceEndsWithAMessage() async throws {
        let answer = await RelayInbox(timeout: .milliseconds(20)).open(UUID())
        await #expect(throws: AnswerError.self) { try await collect(answer) }
    }

    private actor Counter { var n = -1; func next() -> Int { n += 1; return n } }
}

/// Answers requests without a network.
private final class StubServer: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var body = ""
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(Self.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@Suite(.serialized)
struct GatewayTests {
    private func source(status: Int, body: String) -> GatewaySource {
        StubServer.status = status
        StubServer.body = body
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubServer.self]
        return GatewaySource(question: Question("Eggs"), apiKey: "test", session: URLSession(configuration: config))
    }

    @Test func readsTheStream() async throws {
        let body = """
        : keep-alive

        data: {"choices":[{"delta":{"role":"assistant"}}]}

        data: {"choices":[{"delta":{"content":"root = Card(\\"Eggs\\","}}]}

        data: {"choices":[{"delta":{"content":" [])\\n"}}]}

        data: {"choices":[]}

        data: [DONE]

        """
        #expect(try await collect(source(status: 200, body: body).chunks()) == "root = Card(\"Eggs\", [])\n")
    }

    @Test(arguments: [(401, "key"), (429, "limit"), (500, "500")])
    func explainsRefusals(status: Int, word: String) async {
        let error = await #expect(throws: AnswerError.self) { try await collect(source(status: status, body: "{}").chunks()) }
        #expect(error?.errorDescription?.contains(word) == true)
    }

    @Test func reportsAnErrorInsideTheStream() async {
        await #expect(throws: AnswerError.self) {
            try await collect(source(status: 200, body: "data: {\"error\":{\"message\":\"x\"}}\n\n").chunks())
        }
    }

    @Test func followUpCarriesTheEarlierCard() throws {
        let question = Question("Swap basil", previous: .init(question: "Pasta", answer: "root = Card(\"P\")"))
        let body = try #require(try GatewaySource(question: question, apiKey: "k").request().httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let messages = try #require(json["messages"] as? [[String: String]])
        #expect(messages.map { $0["role"] } == ["system", "user", "assistant", "user"])
        #expect(messages[0]["content"]?.hasPrefix("]]>openui:config\n{\"chatLibrary\":") == true)
        #expect(messages[3]["content"] == "Swap basil")
    }
}
