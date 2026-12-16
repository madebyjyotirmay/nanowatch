import Foundation
import OpenUIWatch

// Reads one JSON string per line (a program) and writes one JSON object per line: whether it is
// valid, what is wrong, and the components it draws. Other tools use it to check programs with the
// same parser and schema as the Watch.

struct Report: Encodable {
    struct Node: Encodable {
        let type: String
        let values: [String: WatchNode.Value]
        let children: [Node]

        init(_ node: WatchNode) {
            type = node.type
            values = node.values
            children = node.children.map(Node.init)
        }
    }
    let valid: Bool
    let errors: [String]
    let root: Node?
}

extension WatchNode.Value: Encodable {
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .strings(let value): try container.encode(value)
        }
    }
}

let registry = try ComponentRegistry.standard()
let encoder = JSONEncoder()
encoder.outputFormatting = .sortedKeys
while let line = readLine() {
    let source = try JSONDecoder().decode(String.self, from: Data(line.utf8))
    let program = try registry.read(source)
    let report = Report(valid: program.isValid, errors: program.diagnostics.map(\.code.rawValue), root: program.root.map(Report.Node.init))
    print(String(decoding: try encoder.encode(report), as: UTF8.self))
}
