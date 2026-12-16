import Foundation

/// A countdown that survives suspension: a running one stores when it ends, not what is left.
public struct Countdown: Codable, Equatable, Sendable {
    public let total: TimeInterval
    public private(set) var deadline: Date?
    private var pausedRemaining: TimeInterval

    public init(total: TimeInterval) {
        self.total = total
        pausedRemaining = total
    }

    public var isRunning: Bool { deadline != nil }
    public func remaining(at now: Date) -> TimeInterval {
        // Clamped at both ends, so moving the clock back can't add time.
        min(total, max(0, deadline.map { $0.timeIntervalSince(now) } ?? pausedRemaining))
    }
    public func isFinished(at now: Date) -> Bool { remaining(at: now) <= 0 }

    public mutating func start(at now: Date) {
        guard deadline == nil || isFinished(at: now) else { return }
        if isFinished(at: now) { pausedRemaining = total }
        deadline = now.addingTimeInterval(pausedRemaining)
    }
    public mutating func pause(at now: Date) {
        pausedRemaining = remaining(at: now)
        deadline = nil
    }
    public mutating func reset() { self = Countdown(total: total) }
}

public struct Elapsed: Codable, Equatable, Sendable {
    public private(set) var startedAt: Date?
    private var accumulated: TimeInterval = 0

    public init() {}
    public var isRunning: Bool { startedAt != nil }
    public func value(at now: Date) -> TimeInterval {
        accumulated + max(0, startedAt.map { now.timeIntervalSince($0) } ?? 0)
    }
    public mutating func start(at now: Date) { if startedAt == nil { startedAt = now } }
    public mutating func pause(at now: Date) { accumulated = value(at: now); startedAt = nil }
    public mutating func reset() { self = Elapsed() }
}

/// What the user changed in one component. Kept apart from the program's text.
public enum ComponentState: Codable, Equatable, Sendable {
    case count(Int)
    case countdown(Countdown)
    case elapsed(Elapsed)
    /// The ticked items, by `Checklist` item key.
    case ticks(Set<String>)
    case toggle(Bool)
}

/// All component state of one program, matched to components as the program changes.
struct StateStore: Codable, Equatable, Sendable {
    struct Entry: Codable, Equatable, Sendable {
        /// Says which component this state fits, such as "Timer|Rest|60.0".
        let key: String
        var state: ComponentState
    }
    private(set) var entries: [String: Entry] = [:]
    /// State of the previous program that no component has claimed yet.
    private var unclaimed: [String: Entry] = [:]

    /// Falls back to the program before, which stays on screen until the next one has something to show.
    subscript(id: String) -> ComponentState? { (entries[id] ?? unclaimed[id])?.state }

    mutating func set(_ id: String, _ state: ComponentState) {
        if entries[id] != nil { entries[id]?.state = state } else { unclaimed[id]?.state = state }
    }

    /// Call before a regenerated program arrives.
    mutating func beginRegeneration() {
        unclaimed.merge(entries) { $1 }
        entries = [:]
    }

    /// Gives every component its state: what it has, else what fits from the program before, else a fresh start.
    mutating func reconcile(_ root: WatchNode?, registry: ComponentRegistry) {
        guard let root else { return }
        for node in root.flattened {
            guard let definition = registry.definition(for: node.type), let initial = definition.initialState(node) else { continue }
            let key = definition.stateKey(node)
            if entries[node.id]?.key == key { continue }
            if let old = unclaimed[node.id], old.key == key {
                entries[node.id] = old
                unclaimed[node.id] = nil
            } else if let match = unclaimed.first(where: { $0.value.key == key }) {
                // The same component under another name.
                entries[node.id] = match.value
                unclaimed[match.key] = nil
            } else {
                entries[node.id] = Entry(key: key, state: initial)
            }
        }
    }

    /// Call when the program is complete: whatever is unclaimed belongs to components that are gone.
    mutating func endRegeneration() { unclaimed = [:] }
}
