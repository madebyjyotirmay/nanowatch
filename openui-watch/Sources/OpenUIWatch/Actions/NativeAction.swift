import Foundation

/// The only things a program can make the app do. Nothing a model writes is ever run as code.
public enum NativeAction: Equatable, Sendable {
    case increment, decrement
    case start, pause, reset
    case tick(String)
    case flip

    /// An action a program can name in a Button. Ticking needs an item, so only the user can do it.
    init?(name: String) {
        switch name {
        case "counter.increment": self = .increment
        case "counter.decrement": self = .decrement
        case "timer.start": self = .start
        case "timer.pause": self = .pause
        case "timer.reset": self = .reset
        case "toggle.flip": self = .flip
        default: return nil
        }
    }

    public var name: String {
        switch self {
        case .increment: "counter.increment"
        case .decrement: "counter.decrement"
        case .start: "timer.start"
        case .pause: "timer.pause"
        case .reset: "timer.reset"
        case .tick: "checklist.toggle"
        case .flip: "toggle.flip"
        }
    }

    /// The state after this action, or nil when it doesn't apply.
    func applied(to state: ComponentState, at now: Date) -> ComponentState? {
        switch (self, state) {
        case (.increment, .count(let value)): return .count(min(value + 1, 9999))
        case (.decrement, .count(let value)): return .count(max(value - 1, 0))
        case (.start, .countdown(var timer)): timer.start(at: now); return .countdown(timer)
        case (.pause, .countdown(var timer)): timer.pause(at: now); return .countdown(timer)
        case (.reset, .countdown(var timer)): timer.reset(); return .countdown(timer)
        case (.start, .elapsed(var watch)): watch.start(at: now); return .elapsed(watch)
        case (.pause, .elapsed(var watch)): watch.pause(at: now); return .elapsed(watch)
        case (.reset, .elapsed(var watch)): watch.reset(); return .elapsed(watch)
        case (.tick(let item), .ticks(var items)):
            if items.remove(item) == nil { items.insert(item) }
            return .ticks(items)
        case (.flip, .toggle(let isOn)): return .toggle(!isOn)
        default: return nil
        }
    }
}

extension ComponentRegistry {
    /// Reads "timer.start rest", or "timer.start" when only one component accepts it.
    func resolve(_ text: String, in root: WatchNode) -> (action: NativeAction, target: String)? {
        let parts = text.split(separator: " ").map(String.init)
        guard (1...2).contains(parts.count), let action = NativeAction(name: parts[0]) else { return nil }
        let candidates = root.flattened.filter { schema[$0.type]?.actions?.contains(action.name) == true }
        if parts.count == 2 { return candidates.contains { $0.id == parts[1] } ? (action, parts[1]) : nil }
        return candidates.count == 1 ? (action, candidates[0].id) : nil
    }
}
