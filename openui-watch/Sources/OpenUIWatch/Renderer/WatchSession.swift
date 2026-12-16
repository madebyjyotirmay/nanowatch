import Foundation
import Observation
import os

/// One program on screen: its text so far, the components it draws and what the user changed.
@MainActor @Observable
public final class WatchSession {
    public private(set) var root: WatchNode?
    public private(set) var isStreaming = false
    /// Empty until the stream ends, because half a program always looks broken.
    public private(set) var diagnostics: [Diagnostic] = []
    /// The text received so far.
    public private(set) var source = ""
    private var store = StateStore()

    @ObservationIgnored public let registry: ComponentRegistry
    @ObservationIgnored private var reader: ProgramReader
    @ObservationIgnored private var buffer = StatementBuffer()
    @ObservationIgnored private let snapshots: SnapshotStore?
    @ObservationIgnored private let alerts: (any TimerAlerts)?
    @ObservationIgnored private let now: () -> Date
    private static let log = Logger(subsystem: "OpenUIWatch", category: "session")

    /// - Parameters:
    ///   - snapshots: where to keep the program and its state between launches, if anywhere.
    ///   - alerts: how to announce timers that end in the background, if at all.
    ///   - now: the clock, for tests.
    public init(registry: ComponentRegistry, snapshots: SnapshotStore? = nil, alerts: (any TimerAlerts)? = nil,
                now: @escaping () -> Date = { Date() }) throws {
        self.registry = registry
        self.snapshots = snapshots
        self.alerts = alerts
        self.now = now
        reader = try ProgramReader(registry: registry)
    }

    // MARK: Programs

    /// Draws a program as it arrives. State carries over to components that stay the same.
    /// Cancel the calling task to stop; what arrived stays in `source`.
    public func run(_ source: some ChunkSource) async {
        begin()
        do {
            for try await chunk in source.chunks() {
                try Task.checkCancellation()
                push(chunk)
            }
            try Task.checkCancellation()
            finish()
        } catch {
            interrupt(error is CancellationError || Task.isCancelled ? "Stopped before the end." : error.localizedDescription)
        }
    }

    /// Draws a complete program.
    public func load(_ text: String) {
        begin()
        push(text)
        finish()
    }

    /// Brings back the program and state of the last launch. Returns whether there was one.
    @discardableResult
    public func restore() -> Bool {
        guard let saved = snapshots?.load(), saved.schemaVersion == registry.schema.version else { return false }
        begin()
        store = saved.store
        if saved.isComplete { push(saved.source); finish() } else {
            store.beginRegeneration()
            push(saved.source)
            interrupt("Stopped before the end.")
        }
        return root != nil
    }

    func begin() {
        reader.reset()
        buffer = StatementBuffer()
        source = ""
        diagnostics = []
        isStreaming = true
        store.beginRegeneration()
        // The last program stays on screen until the new one has something to show.
    }

    func push(_ chunk: String) {
        source += chunk
        guard let statements = buffer.push(chunk) else { return }
        show(reader.push(statements))
        save()
    }

    func finish() {
        let end = buffer.finish()
        complete(reader.finish(rest: end.rest, isTruncated: end.isTruncated))
    }

    private func interrupt(_ reason: String) {
        // Drops the half-written declaration and keeps the whole ones.
        _ = buffer.finish()
        let program = reader.finish(rest: "", isTruncated: false)
        complete(Program(root: program.root, diagnostics: [Diagnostic(.interrupted, reason)]))
    }

    private func complete(_ program: Program) {
        isStreaming = false
        root = program.root
        diagnostics = program.diagnostics
        for diagnostic in diagnostics { Self.log.notice("\(diagnostic.description, privacy: .public)") }
        store.reconcile(root, registry: registry)
        store.endRegeneration()
        rescheduleAlerts()
        save()
    }

    private func show(_ program: Program) {
        guard let new = program.root else { return }
        store.reconcile(new, registry: registry)
        if new != root { root = new }
    }

    // MARK: State

    public func state(of id: String) -> ComponentState? { store[id] }

    /// Runs an allowed action on a component. Returns whether anything changed.
    @discardableResult
    public func perform(_ action: NativeAction, on id: String) -> Bool {
        guard let node = root?.flattened.first(where: { $0.id == id }),
              registry.schema[node.type]?.actions?.contains(action.name) == true,
              let old = store[id], let new = action.applied(to: old, at: now()), new != old else { return false }
        store.set(id, new)
        if case .countdown(let timer) = new { schedule(timer, for: node) }
        save()
        return true
    }

    /// Runs an action written in a program, such as "timer.start rest".
    @discardableResult
    public func perform(_ text: String) -> Bool {
        guard let root, let (action, target) = registry.resolve(text, in: root) else { return false }
        return perform(action, on: target)
    }

    private func schedule(_ timer: Countdown, for node: WatchNode) {
        if let deadline = timer.deadline, deadline > now() {
            let label = node.string("label")
            alerts?.schedule(id: node.id, title: label.isEmpty ? "Workout" : label, at: deadline)
        } else {
            alerts?.cancel(id: node.id)
        }
    }

    /// Timers of the program before may be gone or have new names.
    private func rescheduleAlerts() {
        guard let alerts else { return }
        alerts.cancelAll()
        for node in root?.flattened ?? [] {
            if case .countdown(let timer)? = store[node.id], timer.isRunning { schedule(timer, for: node) }
        }
    }

    private func save() {
        guard let snapshots else { return }
        let isComplete = !isStreaming && !diagnostics.contains { $0.code == .interrupted }
        do {
            try snapshots.save(SessionSnapshot(schemaVersion: registry.schema.version, source: source, isComplete: isComplete, store: store))
        } catch {
            Self.log.error("Couldn't save: \(error.localizedDescription, privacy: .public)")
        }
    }
}
