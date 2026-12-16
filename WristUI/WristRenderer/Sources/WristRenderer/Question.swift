import Foundation

/// What the user asked, with the card it follows up on, if any.
public struct Question: Codable, Equatable, Sendable {
    public struct Exchange: Codable, Equatable, Sendable {
        public let question: String
        public let answer: String
        public init(question: String, answer: String) {
            self.question = question
            self.answer = answer
        }
    }
    public let text: String
    public let previous: Exchange?

    public init(_ text: String, previous: Exchange? = nil) {
        self.text = text
        self.previous = previous
    }
}

/// An error whose description is written for the person wearing the Watch.
public struct AnswerError: LocalizedError, Equatable, Sendable {
    public let errorDescription: String?
    public init(_ message: String) { errorDescription = message }
}
