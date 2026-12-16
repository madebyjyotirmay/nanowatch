import Foundation

/// Streams an answer from OpenUI Gateway, which checks the model's OpenUI Lang against our
/// components and repairs it on the way.
public struct GatewaySource: ChunkSource {
    /// Free to call, about 100 times a day. Requests to free models may be used for training.
    public static let defaultModel = "google/gemini-4-neon-free"

    let question: Question
    let apiKey: String
    let model: String
    let session: URLSession

    public init(question: Question, apiKey: String, model: String = defaultModel, session: URLSession = .shared) {
        self.question = question
        self.apiKey = apiKey
        self.model = model
        self.session = session
    }

    public func chunks() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await session.bytes(for: try request())
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard status == 200 else { throw Self.failure(status: status) }
                    for try await line in bytes.lines {
                        if line == "data: [DONE]" { break }
                        if let text = try Self.text(inLine: line) { continuation.yield(text) }
                    }
                    continuation.finish()
                } catch let error as URLError where error.code != .cancelled {
                    continuation.finish(throwing: AnswerError("Couldn't reach OpenUI. Check the iPhone's connection."))
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func request() throws -> URLRequest {
        var messages = [["role": "system", "content": try Self.instructions()]]
        if let previous = question.previous {
            messages.append(["role": "user", "content": previous.question])
            messages.append(["role": "assistant", "content": previous.answer])
        }
        messages.append(["role": "user", "content": question.text])

        var request = URLRequest(url: URL(string: "https://api.thesys.dev/v1/chat/completions")!, timeoutInterval: 40)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["model": model, "stream": true, "messages": messages])
        return request
    }

    /// The system message: the gateway's config block, as lang-core's `generateSystemPrompt({ cloud: true })`
    /// writes it, built from the same library the parser uses.
    static func instructions() throws -> String {
        guard let url = Bundle.module.url(forResource: "library", withExtension: "json"),
              var library = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        library["components"] = nil
        let config: [String: Any] = [
            "chatLibrary": library,
            "systemPromptOptions": [
                "preamble": "You guide someone who is cooking. They read you on an Apple Watch, with messy hands, at a glance.",
                "additionalRules": [
                    "Write root first, then the statements it refers to in reading order, so the card fills from the top.",
                    "Card title: at most 4 words.",
                    "Make every step or ingredient a Checkbox with a label of at most 9 words. Put amounts and times in the label.",
                    "Group checkboxes in at most 3 Lists of at most 5 rows, each with a one-word title such as Prep or Cook.",
                    "Use at most one Text of at most 12 words before the first List.",
                    "End with one or two Buttons that ask a useful follow-up with @ToAssistant, labelled in at most 3 words.",
                    "Say the safe internal temperature when cooking meat, poultry or fish.",
                ],
            ],
        ]
        let json = try JSONSerialization.data(withJSONObject: config, options: [.sortedKeys, .withoutEscapingSlashes])
        return "]]>openui:config\n" + String(decoding: json, as: UTF8.self)
    }

    /// The text in one server-sent event line, or nil for a line that carries none.
    static func text(inLine line: String) throws -> String? {
        guard line.hasPrefix("data:") else { return nil }
        struct Event: Decodable {
            struct Choice: Decodable {
                struct Delta: Decodable { let content: String? }
                let delta: Delta?
            }
            struct Failure: Decodable {}
            let choices: [Choice]?
            let error: Failure?
        }
        guard let event = try? JSONDecoder().decode(Event.self, from: Data(line.dropFirst(5).utf8)) else { return nil }
        if event.error != nil { throw AnswerError("The model stopped partway. Try again.") }
        return event.choices?.first?.delta?.content
    }

    static func failure(status: Int) -> AnswerError {
        switch status {
        case 401, 403: AnswerError("OpenUI didn't accept the key. Check it in the iPhone app.")
        case 429: AnswerError("You've reached OpenUI's usage limit. Try again later.")
        default: AnswerError("OpenUI had a problem (\(status)). Try again.")
        }
    }
}
