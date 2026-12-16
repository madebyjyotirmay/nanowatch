/// One validated component, ready to draw.
public struct WatchNode: Identifiable, Equatable, Sendable {
    public enum Value: Equatable, Sendable {
        case string(String)
        case number(Double)
        case bool(Bool)
        case strings([String])
    }

    /// The declaration's name, stable across streaming and regeneration.
    public let id: String
    public let type: String
    public let values: [String: Value]
    public let children: [WatchNode]

    public init(id: String, type: String, values: [String: Value] = [:], children: [WatchNode] = []) {
        self.id = id; self.type = type; self.values = values; self.children = children
    }

    public func string(_ name: String) -> String { if case .string(let v)? = values[name] { v } else { "" } }
    public func number(_ name: String) -> Double { if case .number(let v)? = values[name] { v } else { 0 } }
    public func integer(_ name: String) -> Int { Int(exactly: number(name)) ?? 0 }
    public func bool(_ name: String) -> Bool { if case .bool(let v)? = values[name] { v } else { false } }
    public func strings(_ name: String) -> [String] { if case .strings(let v)? = values[name] { v } else { [] } }

    /// This node and everything below it, parents first.
    public var flattened: [WatchNode] { [self] + children.flatMap(\.flattened) }
}
