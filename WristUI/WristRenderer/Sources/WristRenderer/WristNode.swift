import OpenUILang

/// One component ready to draw. `id` stays the same while the answer grows.
public struct WristNode: Identifiable, Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case card(title: String, children: [WristNode])
        case text(String, style: TextStyle)
        case list(title: String?, children: [WristNode])
        case checkbox(label: String, isOn: Bool)
        case button(label: String)
    }
    public enum TextStyle: String, Sendable { case body, title, note }

    public let id: String
    public let content: Content

    public var children: [WristNode] {
        switch content {
        case .card(_, let children), .list(_, let children): children
        case .text, .checkbox, .button: []
        }
    }
}

/// Turns the parser's evaluated tree into `WristNode`s, and remembers what each control writes to.
struct NodeBuilder {
    /// Ticks not held in a `$variable`, by node id.
    let localTicks: [String: Bool]
    private(set) var bindings: [String: ReactiveAssign] = [:]
    private(set) var actions: [String: ActionPlan] = [:]
    private var uses: [String: Int] = [:]

    init(localTicks: [String: Bool]) { self.localTicks = localTicks }

    mutating func build(_ element: ElementNode, state: PropObject) -> WristNode? {
        let id = uniqueID(element)
        let props = element.props
        switch element.typeName {
        case "Card":
            return WristNode(id: id, content: .card(title: props.text("title") ?? "", children: children(of: element, state)))
        case "List":
            return WristNode(id: id, content: .list(title: props.text("title"), children: children(of: element, state)))
        case "Text":
            let style = props.text("style").flatMap(WristNode.TextStyle.init) ?? .body
            return WristNode(id: id, content: .text(props.text("text") ?? "", style: style))
        case "Checkbox":
            var isOn = false
            switch props["checked"]?.kind {
            case .binding(let binding):
                bindings[id] = binding
                if case .bool(let value)? = state[binding.target]?.kind { isOn = value }
                isOn = localTicks[id] ?? isOn
            case .bool(let value): isOn = localTicks[id] ?? value
            default: isOn = localTicks[id] ?? false
            }
            return WristNode(id: id, content: .checkbox(label: props.text("label") ?? "", isOn: isOn))
        case "Button":
            if case .action(let plan)? = props["action"]?.kind { actions[id] = plan }
            return WristNode(id: id, content: .button(label: props.text("label") ?? ""))
        default:
            return nil
        }
    }

    private mutating func children(of element: ElementNode, _ state: PropObject) -> [WristNode] {
        guard case .array(let items)? = element.props["children"]?.kind else { return [] }
        return items.items.compactMap { item in
            guard case .element(let child) = item.kind else { return nil }
            return build(child, state: state)
        }
    }

    /// A statement can be drawn more than once (`[a, a]`, `@Each`), so later uses get a suffix.
    private mutating func uniqueID(_ element: ElementNode) -> String {
        let base = element.componentId ?? element.statementId ?? element.typeName
        let count = uses[base, default: 0]
        uses[base] = count + 1
        return count == 0 ? base : "\(base)#\(count)"
    }
}

private extension PropObject {
    func text(_ key: String) -> String? {
        switch self[key]?.kind {
        case .string(let value): value.string
        case .number, .bool: self[key]?.description
        default: nil
        }
    }
}
