import Foundation
import OpenUIWatchSchema
import SwiftUI
import Testing
#if os(macOS)
import AppKit
#endif
@testable import OpenUIWatch

private final class Alerts: TimerAlerts, @unchecked Sendable {
    var pending: [String: Date] = [:]
    func schedule(id: String, title: String, at date: Date) { pending[id] = date }
    func cancel(id: String) { pending[id] = nil }
    func cancelAll() { pending = [:] }
}

@MainActor
final class SessionTests {
    private var time = Date(timeIntervalSince1970: 1_000_000)
    private let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).json")
    private let alerts = Alerts()
    private let workout = "root = Stack([a, b, c])\na = Counter(\"Sets\", 0, 3)\nb = Timer(\"Rest\", 60)\nc = Checklist([\"Mat\", \"Water\"])\n"

    deinit { try? FileManager.default.removeItem(at: file) }

    private func session() throws -> WatchSession {
        try WatchSession(registry: .standard(), snapshots: SnapshotStore(url: file), alerts: alerts, now: { [unowned self] in time })
    }
    private func remaining(_ session: WatchSession, _ id: String) -> TimeInterval? {
        if case .countdown(let timer)? = session.state(of: id) { timer.remaining(at: time) } else { nil }
    }

    @Test func actionsChangeOnlyWhatAllowsThem() throws {
        let session = try session()
        session.load(workout)
        #expect(session.perform(.increment, on: "a"))
        #expect(session.state(of: "a") == .count(1))
        #expect(!session.perform(.increment, on: "b"))
        #expect(!session.perform(.start, on: "nope"))
        #expect(session.perform(.tick("Mat"), on: "c"))
        #expect(session.state(of: "c") == .ticks(["Mat"]))
        for _ in 0..<3 { session.perform(.decrement, on: "a") }
        #expect(session.state(of: "a") == .count(0))
        #expect(session.perform("timer.start"))
        #expect(alerts.pending["b"] == time.addingTimeInterval(60))
    }

    @Test func stateSurvivesBeingClosed() throws {
        let first = try session()
        first.load(workout)
        first.perform(.increment, on: "a")
        first.perform(.tick("Water"), on: "c")
        first.perform(.start, on: "b")
        time += 25

        let second = try session()
        #expect(second.restore())
        #expect(second.root == first.root)
        #expect(second.state(of: "a") == .count(1))
        #expect(second.state(of: "c") == .ticks(["Water"]))
        #expect(remaining(second, "b") == 35)
        second.perform(.pause, on: "b")
        #expect(alerts.pending.isEmpty)
        time += 1000
        #expect(remaining(second, "b") == 35)
        second.perform(.start, on: "b")
        time += 100
        #expect(remaining(second, "b") == 0)
        second.perform(.start, on: "b")
        #expect(remaining(second, "b") == 60)
    }

    @Test func partialProgramComesBack() throws {
        let first = try session()
        first.begin()
        first.push("root = Stack([a, b])\na = Counter(\"Sets\", 0, 3)\nb = Timer(\"Re")
        first.perform(.increment, on: "a")
        let second = try session()
        #expect(second.restore())
        #expect(second.root?.children.map(\.id) == ["a"])
        #expect(second.state(of: "a") == .count(1))
        #expect(second.diagnostics.map(\.code) == [.interrupted])
        #expect(!second.isStreaming)
    }

    @Test func regenerationKeepsWhatStillFits() throws {
        let session = try session()
        session.load(workout)
        session.perform(.increment, on: "a")
        session.perform(.start, on: "b")
        session.perform(.tick("Mat"), on: "c")
        time += 10
        // The counter moves to another name, the timer gets longer, the checklist goes.
        session.load("root = Stack([a, b, d])\na = Text(\"Push-ups\")\nb = Timer(\"Rest\", 90)\nd = Counter(\"Sets\", 0, 5)\n")
        #expect(session.state(of: "d") == .count(1))
        #expect(session.state(of: "b") == .countdown(Countdown(total: 90)))
        #expect(session.state(of: "a") == nil)
        #expect(session.state(of: "c") == nil)
        #expect(alerts.pending.isEmpty)
    }

    @Test func oldProgramStaysUsableUntilTheNewOneShows() throws {
        let session = try session()
        session.load(workout)
        session.begin()
        session.push("root = Stack([a")
        #expect(session.root?.children.count == 3)
        session.perform(.increment, on: "a")
        session.push("])\na = Counter(\"Sets\", 0, 3)\n")
        session.finish()
        #expect(session.state(of: "a") == .count(1))
    }

    /// Streams every example one character at a time, using each component the moment it appears.
    @Test func streamingNeverResetsOrShowsHalfADeclaration() throws {
        for (name, source) in try WatchSchema.examples() {
            let session = try session(), whole = try session.registry.read(source)
            let final = Dictionary(uniqueKeysWithValues: (whole.root?.flattened ?? []).map { ($0.id, $0) })
            var used: [String: ComponentState] = [:]
            session.begin()
            for character in source {
                session.push(String(character))
                for node in session.root?.flattened ?? [] {
                    if !["Stack", "Row"].contains(node.type) { #expect(node == final[node.id], "\(name)") }
                    if used[node.id] == nil {
                        for action in [NativeAction.increment, .start, .flip, .tick("Towel")] { session.perform(action, on: node.id) }
                        used[node.id] = session.state(of: node.id)
                    }
                    #expect(session.state(of: node.id) == used[node.id], "\(name)")
                }
            }
            session.finish()
            #expect(session.root == whole.root, "\(name)")
            #expect(session.diagnostics.isEmpty, "\(name)")
            for (id, state) in used { #expect(session.state(of: id) == state, "\(name)") }
        }
    }

    @Test func runReportsFailureAndKeepsWhatArrived() async throws {
        struct Broken: ChunkSource {
            func chunks() -> AsyncThrowingStream<String, Error> {
                AsyncThrowingStream { $0.yield("root = Stack([a])\na = Text(\"Hi\")\nb = Te"); $0.finish(throwing: URLError(.timedOut)) }
            }
        }
        let session = try session()
        await session.run(Broken())
        #expect(session.root?.children.map(\.id) == ["a"])
        #expect(session.diagnostics.map(\.code) == [.interrupted])
        await session.run(ReplaySource(workout, delay: .zero))
        #expect(session.root?.children.count == 3)
        #expect(session.diagnostics.isEmpty)
    }

    @Test func intervalPhases() {
        let plan = IntervalPlan(WatchNode(id: "x", type: "IntervalTimer", values: ["work": .number(30), "rest": .number(10), "rounds": .number(3)]))
        #expect(plan.total == 110)
        #expect(plan.phase(remaining: 110) == (true, 1, 30))
        #expect(plan.phase(remaining: 75) == (false, 1, 5))
        #expect(plan.phase(remaining: 70) == (true, 2, 30))
        #expect(plan.phase(remaining: 0) == (false, 3, 10) || plan.phase(remaining: 0).round == 3)
    }

    @Test func clockReadsWell() {
        #expect([0, 59.2, 60, 3600, 86400].map(clock) == ["0:00", "1:00", "1:00", "1:00:00", "24:00:00"])
    }

    /// Every component in the schema has a view that draws something.
    @Test func iconsComeFromLabelWords() {
        #expect(Symbols.symbol(for: "Push-ups") == "figure.strengthtraining.traditional")
        #expect(Symbols.symbol(for: "Green tea") == "cup.and.saucer")
        #expect(Symbols.symbol(for: "Hill sprints") == "figure.run")
        #expect(Symbols.symbol(for: "Shopping list") == "basket")
        #expect(Symbols.symbol(for: "Gym bag") == "dumbbell")
        #expect(Symbols.symbol(for: "Rest") == "pause.circle")
        // Short keywords match whole words only.
        #expect(Symbols.symbol(for: "Interest") == nil)
        #expect(Symbols.symbol(for: "Settings") == nil)
    }

    #if os(macOS)
    @Test func everyIconExists() {
        for symbol in Symbols.all {
            #expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil, "\(symbol)")
        }
    }
    #endif

    @Test func everyComponentRenders() throws {
        let examples = """
        root = Stack([r, t, m, c, l, u, s, p, k, i, g, b])
        r = Row([Text("In a row")])
        t = Text("Hi")
        m = Timer("Rest", 60)
        c = Counter("Sets", 0, 3)
        l = Checklist(["One", "Two"])
        u = Unsupported("No maps here")
        s = Stopwatch("Run")
        p = Progress("Week", 3, 5)
        k = Metric("Distance", 2.4, "km")
        i = IntervalTimer(30, 60, 6)
        g = Toggle("Warm-up", false)
        b = Button("Go", "timer.start m")
        """
        let session = try session()
        session.load(examples)
        #expect(session.diagnostics.isEmpty)
        let nodes = session.root?.flattened ?? []
        #expect(Set(nodes.map(\.type)) == Set(session.registry.schema.components.map(\.name)))
        for node in nodes {
            let image = ImageRenderer(content: NodeView(node: node, session: session).frame(width: 180)).cgImage
            #expect((image?.height ?? 0) > 8, "\(node.type)")
        }
    }
}
