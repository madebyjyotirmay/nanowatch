import OpenUIWatchSchema
import SwiftUI

/// How one component behaves and draws. Its arguments and allowed actions come from the schema.
public struct ComponentDefinition: Sendable {
    let initialState: @Sendable (WatchNode) -> ComponentState?
    let stateKey: @Sendable (WatchNode) -> String
    let validate: @Sendable (WatchNode) -> String?
    let view: @MainActor @Sendable (ComponentContext) -> AnyView

    /// - Parameters:
    ///   - initialState: the state a new component starts with, or nil when it has none.
    ///   - stateKey: state carries over to a regenerated component only when this stays the same.
    ///   - validate: a check beyond the schema. Returns what is wrong, or nil.
    public init(
        initialState: @escaping @Sendable (WatchNode) -> ComponentState? = { _ in nil },
        stateKey: @escaping @Sendable (WatchNode) -> String = { "\($0.type)|\($0.string("label"))" },
        validate: @escaping @Sendable (WatchNode) -> String? = { _ in nil },
        @ViewBuilder view: @escaping @MainActor @Sendable (ComponentContext) -> some View
    ) {
        self.initialState = initialState
        self.stateKey = stateKey
        self.validate = validate
        self.view = { AnyView(view($0)) }
    }
}

/// What a component's view gets to work with.
@MainActor
public struct ComponentContext {
    public let node: WatchNode
    let session: WatchSession

    public var state: ComponentState? { session.state(of: node.id) }
    public func perform(_ action: NativeAction) { session.perform(action, on: node.id) }
    public func children() -> some View {
        ForEach(node.children) { NodeView(node: $0, session: session) }
    }
}

/// The components a program may use.
public struct ComponentRegistry: Sendable {
    public private(set) var schema: WatchSchema
    private var definitions: [String: ComponentDefinition]

    /// The bundled schema with its native components.
    public static func standard() throws -> ComponentRegistry {
        ComponentRegistry(schema: try .bundled(), definitions: standardDefinitions)
    }

    init(schema: WatchSchema, definitions: [String: ComponentDefinition]) {
        self.schema = schema
        self.definitions = definitions
    }

    func definition(for name: String) -> ComponentDefinition? { definitions[name] }

    /// Adds a component, or replaces the one with the same name.
    public mutating func register(_ component: WatchSchema.Component, _ definition: ComponentDefinition) {
        schema.components.removeAll { $0.name == component.name }
        schema.components.append(component)
        definitions[component.name] = definition
    }
}
