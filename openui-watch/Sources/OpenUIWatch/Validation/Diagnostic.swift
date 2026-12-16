/// Something wrong with a program.
public struct Diagnostic: Error, Equatable, Hashable, Sendable, CustomStringConvertible {
    public enum Code: String, Sendable {
        case noRoot, truncated, cycle, missingReference, unknownComponent, invalidArgument, tooManyComponents, tooDeep, interrupted
    }
    public let code: Code
    public let message: String
    /// The declaration it concerns, when there is one.
    public let id: String?

    public init(_ code: Code, _ message: String, id: String? = nil) {
        self.code = code
        self.message = message
        self.id = id
    }
    public var description: String { "\(code.rawValue)\(id.map { " (\($0))" } ?? ""): \(message)" }
}
