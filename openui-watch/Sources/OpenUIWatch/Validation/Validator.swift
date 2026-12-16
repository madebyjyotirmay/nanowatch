import OpenUILang
import Foundation
import OpenUIWatchSchema

/// Checks parsed elements against the schema and its limits. Invalid components are dropped, and
/// their valid siblings stay.
struct Validator {
    let registry: ComponentRegistry
    private(set) var diagnostics: [Diagnostic] = []
    private var count = 0
    private var uses: [String: Int] = [:]

    init(registry: ComponentRegistry) { self.registry = registry }

    mutating func node(from element: ElementNode, depth: Int) -> WatchNode? {
        let schema = registry.schema
        let id = uniqueID(element)
        guard let spec = schema[element.typeName], registry.definition(for: element.typeName) != nil else {
            report(.unknownComponent, "\(element.typeName) isn't a component.", id)
            return nil
        }
        guard depth <= schema.limits.depth else {
            report(.tooDeep, "Nested more than \(schema.limits.depth) levels deep.", id)
            return nil
        }
        guard count < schema.limits.components else {
            report(.tooManyComponents, "More than \(schema.limits.components) components.", id)
            return nil
        }
        count += 1

        var values: [String: WatchNode.Value] = [:]
        var children: [WatchNode] = []
        for prop in spec.props {
            let value = element.props[prop.name]?.kind ?? .null
            if prop.type == .components {
                guard case .array(let array) = value else {
                    report(.invalidArgument, "\(spec.name).\(prop.name) must be a list of components.", id)
                    return nil
                }
                if let max = prop.maxItems, array.count > max {
                    report(.invalidArgument, "\(spec.name).\(prop.name) has more than \(max) items.", id)
                }
                for item in array.items.prefix(prop.maxItems ?? .max) {
                    switch item.kind {
                    case .element(let child): if let child = node(from: child, depth: depth + 1) { children.append(child) }
                    case .null: continue // Unresolved, or unknown: reported by the parser.
                    default: report(.invalidArgument, "\(spec.name).\(prop.name) can only hold components.", id)
                    }
                }
            } else {
                do { values[prop.name] = try check(value, against: prop) } catch {
                    report(.invalidArgument, "\(spec.name).\(prop.name) \(error.reason).", id)
                    return nil
                }
            }
        }
        let node = WatchNode(id: id, type: spec.name, values: values, children: children)
        if let problem = registry.definition(for: spec.name)?.validate(node) {
            report(.invalidArgument, problem, id)
            return nil
        }
        return node
    }

    /// Buttons may only point at components that exist and accept the action.
    mutating func checkActionTargets(in root: WatchNode?) {
        guard let root else { return }
        for node in root.flattened {
            for prop in registry.schema[node.type]?.props ?? [] where prop.type == .action {
                if registry.resolve(node.string(prop.name), in: root) == nil {
                    report(.invalidArgument, "\"\(node.string(prop.name))\" has no component to act on.", node.id)
                }
            }
        }
    }

    private struct Invalid: Error { let reason: String }

    private func check(_ value: PropValue.Kind, against prop: WatchSchema.Prop) throws(Invalid) -> WatchNode.Value {
        switch prop.type {
        case .string, .action:
            guard case .string(let text) = value else { throw Invalid(reason: "must be text") }
            return .string(try checkText(text.string))
        case .integer, .number:
            guard case .number(let number) = value, number.isFinite else { throw Invalid(reason: "must be a number") }
            if prop.type == .integer, Int32(exactly: number) == nil { throw Invalid(reason: "must be a whole number") }
            if let minimum = prop.minimum, number < minimum { throw Invalid(reason: "must be at least \(minimum.formatted())") }
            if let maximum = prop.maximum, number > maximum { throw Invalid(reason: "must be at most \(maximum.formatted())") }
            return .number(number)
        case .boolean:
            guard case .bool(let flag) = value else { throw Invalid(reason: "must be true or false") }
            return .bool(flag)
        case .strings:
            guard case .array(let array) = value else { throw Invalid(reason: "must be a list of texts") }
            var items: [String] = []
            for item in array.items {
                guard case .string(let text) = item.kind else { throw Invalid(reason: "must hold only text") }
                items.append(try checkText(text.string))
            }
            if items.count < prop.minItems ?? 0 { throw Invalid(reason: "needs at least \(prop.minItems ?? 0) items") }
            if items.count > prop.maxItems ?? .max { throw Invalid(reason: "has more than \(prop.maxItems ?? 0) items") }
            return .strings(items)
        case .components:
            throw Invalid(reason: "must be a list of components")
        }
    }

    private func checkText(_ text: String) throws(Invalid) -> String {
        guard text.contains(where: { !$0.isWhitespace }) else { throw Invalid(reason: "is empty") }
        let limit = registry.schema.limits.textLength
        guard text.count <= limit else { throw Invalid(reason: "is longer than \(limit) characters") }
        return text
    }

    private mutating func report(_ code: Diagnostic.Code, _ message: String, _ id: String) {
        diagnostics.append(Diagnostic(code, message, id: id))
    }

    /// A declaration can be drawn more than once (`[a, a]`), so later uses get a suffix.
    private mutating func uniqueID(_ element: ElementNode) -> String {
        let base = element.componentId ?? element.statementId ?? element.typeName
        let count = uses[base, default: 0]
        uses[base] = count + 1
        return count == 0 ? base : "\(base)#\(count)"
    }
}
