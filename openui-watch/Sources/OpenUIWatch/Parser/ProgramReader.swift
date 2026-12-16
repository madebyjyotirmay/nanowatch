import OpenUILang

/// A program after parsing and validation. `root` holds only what is valid.
public struct Program: Equatable, Sendable {
    public let root: WatchNode?
    public let diagnostics: [Diagnostic]
    public var isValid: Bool { root != nil && diagnostics.isEmpty }
}

/// Turns OpenUI Lang text into validated programs, all at once or as it grows.
struct ProgramReader {
    private let library: Library
    private let registry: ComponentRegistry
    private var parser: StreamParser
    private var source = ""

    init(registry: ComponentRegistry) throws {
        self.registry = registry
        library = try Library(json: LangText(registry.schema.libraryJSON))
        parser = library.stream()
    }

    mutating func reset() {
        parser = library.stream()
        source = ""
    }

    /// Adds whole statements. References that haven't arrived yet are left out without complaint.
    mutating func push(_ statements: String) -> Program {
        source += statements
        return build(parser.push(LangText(statements)), isFinal: false, isTruncated: false)
    }

    mutating func finish(rest: String, isTruncated: Bool) -> Program {
        source += rest
        _ = parser.push(LangText(rest))
        return build(parser.finish(), isFinal: true, isTruncated: isTruncated)
    }

    private func build(_ result: ParseResult, isFinal: Bool, isTruncated: Bool) -> Program {
        var validator = Validator(registry: registry)
        let root = result.root.flatMap { validator.node(from: $0, depth: 1) }
        validator.checkActionTargets(in: root)
        // While streaming, every program is missing something.
        guard isFinal else { return Program(root: root, diagnostics: []) }

        var found = validator.diagnostics
        if isTruncated || result.meta.incomplete {
            found.insert(Diagnostic(.truncated, "The program stops in the middle of a declaration."), at: 0)
        }
        let declared = declaredNames(in: source)
        for name in result.meta.unresolved {
            found.append(declared.contains(name)
                ? Diagnostic(.cycle, "\(name) contains itself.", id: name)
                : Diagnostic(.missingReference, "\(name) is used but never declared.", id: name))
        }
        for error in result.meta.errors {
            let code: Diagnostic.Code
            switch error.code {
            case .unknownComponent, .inlineReserved, .unknownFunction: code = .unknownComponent
            case .noRoot: code = .noRoot
            case .depthLimit: code = .tooDeep
            default: code = .invalidArgument
            }
            found.append(Diagnostic(code, error.message, id: error.statementId))
        }
        if root == nil, !found.contains(where: { $0.code == .noRoot }) {
            found.append(Diagnostic(.noRoot, "There is nothing to show."))
        }
        var seen = Set<Diagnostic>()
        return Program(root: root, diagnostics: found.filter { seen.insert($0).inserted })
    }

    /// Names on the left of `=` at the start of a line. The parser reports a cycle as an unresolved
    /// name, and this tells the two apart.
    private func declaredNames(in source: String) -> Set<String> {
        Set(source.split(whereSeparator: \.isNewline).compactMap { line in
            let parts = line.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            let name = parts[0].filter { !$0.isWhitespace }
            return name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" } ? String(name) : nil
        })
    }
}

public extension ComponentRegistry {
    /// Parses and validates a complete program.
    func read(_ source: String) throws -> Program {
        var buffer = StatementBuffer(), reader = try ProgramReader(registry: self)
        if let ready = buffer.push(source) { _ = reader.push(ready) }
        let end = buffer.finish()
        return reader.finish(rest: end.rest, isTruncated: end.isTruncated)
    }
}
