import Foundation
import Observation
import OpenUILang
import os

/// Something the app around the renderer has to handle.
public enum WristEvent: Equatable, Sendable {
    /// Ask the model a follow-up (`@ToAssistant`, or a button with no action).
    case ask(String)
    case openURL(URL)
}

/// One streamed answer: its text so far, the card it draws and what the user changed.
@MainActor @Observable
public final class WristSession {
    public private(set) var root: WristNode?
    public private(set) var isStreaming = false
    /// Problems to show. Empty until the stream ends, because half an answer always looks broken.
    public private(set) var problems: [String] = []
    /// Sections on the card so far. The view taps the wrist when this grows.
    public var sectionCount: Int { root?.children.count ?? 0 }

    @ObservationIgnored public var onEvent: (WristEvent) -> Void = { _ in }

    private static let log = Logger(subsystem: "WristRenderer", category: "session")
    private let library: Library
    private var parser: StreamParser
    private var result: ParseResult?
    private var store = Store()
    /// The answer's text so far.
    public private(set) var received = ""
    /// Ticks not written to a `$variable`, by node id: the box has none, or its name is still arriving.
    private var localTicks: [String: Bool] = [:]
    private var bindings: [String: ReactiveAssign] = [:]
    private var actions: [String: ActionPlan] = [:]

    public init() throws {
        guard let url = Bundle.module.url(forResource: "library", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        library = try Library(json: LangText(String(contentsOf: url, encoding: .utf8)))
        parser = library.stream()
    }

    /// Clears the card and draws a new answer. Cancel the calling task to stop.
    public func run(_ source: some ChunkSource) async {
        begin()
        do {
            for try await chunk in source.chunks() { push(chunk) }
            if Task.isCancelled { return }
            finish()
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            finish()
            problems = [error.localizedDescription]
        }
    }

    func begin() {
        parser = library.stream()
        result = nil
        store = Store()
        received = ""
        localTicks = [:]
        problems = []
        isStreaming = true
        redraw()
    }

    func push(_ chunk: String) {
        received += chunk
        apply(parser.push(LangText(chunk)))
    }

    func finish() {
        let final = parser.finish()
        isStreaming = false
        apply(final)
        for error in final.meta.errors { Self.log.error("\(error.message, privacy: .public)") }
        if root == nil {
            problems = ["That didn't come back as a card. Try asking again."]
        } else if !final.meta.errors.isEmpty {
            problems = ["Part of this answer couldn't be shown."]
        }
    }

    // MARK: User input

    public func setChecked(_ id: String, _ isOn: Bool) {
        localTicks[id] = isOn
        redraw()
    }

    /// Runs a button's actions. Does nothing while the answer is still arriving.
    public func press(_ id: String) {
        guard !isStreaming, let result else { return }
        guard let plan = actions[id] else {
            if case .button(let label)? = root.flatMap({ find(id, in: $0) })?.content { onEvent(.ask(label)) }
            return
        }
        for step in plan.steps {
            switch step {
            case .set(let target, let value):
                store.set(target, result.evaluate(value, context))
            case .reset(let targets):
                for target in targets {
                    store.set(target, result.stateDeclarations[target] ?? .null, pristine: true)
                }
            case .continueConversation(let message, _):
                onEvent(.ask(message.string))
            case .openURL(let text):
                if let url = URL(string: text.string), ["http", "https"].contains(url.scheme?.lowercased()) {
                    onEvent(.openURL(url))
                }
            case .run, .custom, .unknown:
                continue // No tools or custom actions yet.
            }
        }
        redraw()
    }

    // MARK: Drawing

    private var context: EvaluationContext { EvaluationContext(state: store.snapshot) }

    private func apply(_ new: ParseResult) {
        result = new
        // Fills in defaults that just arrived. Never replaces a value the user set.
        store.initialize(defaults: new.stateDeclarations, persisted: .empty)
        redraw()
    }

    /// Moves ticks into the `$variables` their boxes are bound to. While `$salt` streams in, the
    /// parser reports `$s`, then `$sa`, so a name the text still ends with is not trusted yet.
    private func settleTicks() -> Bool {
        guard let result else { return false }
        var moved = false
        for (id, isOn) in localTicks {
            guard let binding = bindings[id], !isStreaming || !received.hasSuffix(binding.target) else { continue }
            store.set(binding.target, result.setValue(binding, to: .bool(isOn), context))
            localTicks[id] = nil
            moved = true
        }
        return moved
    }

    private func redraw() {
        var next = buildTree()
        if settleTicks() { next = buildTree() }
        if next != root { root = next }
    }

    private func buildTree() -> WristNode? {
        var builder = NodeBuilder(localTicks: localTicks)
        let state = store.snapshot
        let next = result?.evaluateRoot(context).flatMap { builder.build($0, state: state) }
        bindings = builder.bindings
        actions = builder.actions
        return next
    }

    private func find(_ id: String, in node: WristNode) -> WristNode? {
        if node.id == id { return node }
        for child in node.children { if let match = find(id, in: child) { return match } }
        return nil
    }
}
