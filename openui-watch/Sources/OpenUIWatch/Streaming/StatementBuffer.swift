/// Holds back the statement that is still arriving, so half a label or half a number never reaches
/// the screen. Only whole declarations are released.
struct StatementBuffer {
    private var pending = ""
    private var depth = 0
    private var inString = false
    private var escaped = false

    /// Adds text and returns the statements it completed, if any.
    mutating func push(_ chunk: String) -> String? {
        var ready = ""
        for character in chunk {
            pending.append(character)
            if inString {
                if escaped { escaped = false }
                else if character == "\\" { escaped = true }
                else if character == "\"" { inString = false }
                continue
            }
            switch character {
            case "\"": inString = true
            case "(", "[", "{": depth += 1
            case ")", "]", "}": depth -= 1
            case "\n", "\r\n":
                if depth <= 0 { ready += pending; pending = ""; depth = 0 }
            default: break
            }
        }
        return ready.isEmpty ? nil : ready
    }

    /// What is left when the stream ends, and whether it stops in the middle of a declaration.
    mutating func finish() -> (rest: String, isTruncated: Bool) {
        defer { self = StatementBuffer() }
        return (pending, inString || depth > 0)
    }
}
