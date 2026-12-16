import Foundation

/// The versioned component specification. `components.json` is the single source of truth for this
/// renderer, the dataset generator, the grammar and the evaluation.
public struct WatchSchema: Codable, Sendable, Equatable {
    public struct Limits: Codable, Sendable, Equatable {
        public var components: Int
        public var depth: Int
        public var textLength: Int
    }

    public struct Prop: Codable, Sendable, Equatable {
        public enum Kind: String, Codable, Sendable { case string, integer, number, boolean, strings, components, action }
        public var name: String
        public var type: Kind
        public var minimum: Double?
        public var maximum: Double?
        public var minItems: Int?
        public var maxItems: Int?

        public init(_ name: String, _ type: Kind, minimum: Double? = nil, maximum: Double? = nil,
                    minItems: Int? = nil, maxItems: Int? = nil) {
            self.name = name; self.type = type
            self.minimum = minimum; self.maximum = maximum
            self.minItems = minItems; self.maxItems = maxItems
        }
    }

    public struct Component: Codable, Sendable, Equatable {
        public var name: String
        public var priority: String?
        /// Whether the on-device model is trained to write it.
        public var model: Bool?
        public var description: String
        /// In positional order. All are required.
        public var props: [Prop]
        /// The native actions this component accepts.
        public var actions: [String]?

        public init(name: String, description: String, props: [Prop], actions: [String]? = nil) {
            self.name = name; self.description = description; self.props = props; self.actions = actions
        }
    }

    public var id: String
    public var version: String
    public var root: String
    public var limits: Limits
    public var components: [Component]

    public subscript(name: String) -> Component? { components.first { $0.name == name } }

    public static func bundled() throws -> WatchSchema {
        guard let url = Bundle.module.url(forResource: "components", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(WatchSchema.self, from: Data(contentsOf: url))
    }

    /// The bundled example programs, by name.
    public static func examples() throws -> [String: String] {
        guard let folder = Bundle.module.url(forResource: "examples", withExtension: nil) else {
            throw CocoaError(.fileNoSuchFile)
        }
        var result: [String: String] = [:]
        for url in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        where url.pathExtension == "oui" {
            result[url.deletingPathExtension().lastPathComponent] = try String(contentsOf: url, encoding: .utf8)
        }
        return result
    }

    /// The same specification in the form the OpenUI Lang parser reads. Written by hand because the
    /// parser takes positional order from key order, which JSONEncoder doesn't keep.
    public var libraryJSON: String {
        func quoted(_ text: String) -> String {
            String(decoding: (try? JSONEncoder().encode(text)) ?? Data("\"\"".utf8), as: UTF8.self)
        }
        func type(_ prop: Prop) -> String {
            switch prop.type {
            case .string, .action: #"{"type":"string"}"#
            case .integer: #"{"type":"integer"}"#
            case .number: #"{"type":"number"}"#
            case .boolean: #"{"type":"boolean"}"#
            case .strings: #"{"type":"array","items":{"type":"string"}}"#
            case .components: #"{"type":"array"}"#
            }
        }
        let defs = components.map { component in
            let props = component.props.map { "\(quoted($0.name)):\(type($0))" }.joined(separator: ",")
            let required = component.props.map { quoted($0.name) }.joined(separator: ",")
            return "\(quoted(component.name)):{\"type\":\"object\",\"properties\":{\(props)},\"required\":[\(required)]}"
        }.joined(separator: ",")
        let refs = components.map { "\(quoted($0.name)):{\"$ref\":\(quoted("#/$defs/" + $0.name))}" }.joined(separator: ",")
        return "{\"root\":\(quoted(root)),\"schema\":{\"$defs\":{\(defs)},\"properties\":{\(refs)}}}"
    }
}
