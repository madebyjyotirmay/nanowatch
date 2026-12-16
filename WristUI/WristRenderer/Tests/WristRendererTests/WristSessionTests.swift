import Foundation
import Testing
@testable import WristRenderer

@MainActor
struct WristSessionTests {
    private func all(_ node: WristNode?) -> [WristNode] {
        guard let node else { return [] }
        return [node] + node.children.flatMap { all($0) }
    }
    private func isOn(_ id: String, _ session: WristSession) -> Bool? {
        if case .checkbox(_, let isOn)? = all(session.root).first(where: { $0.id == id })?.content { return isOn }
        return nil
    }
    private func streamed(_ text: String) throws -> WristSession {
        let session = try WristSession()
        session.begin()
        for character in text { session.push(String(character)) }
        session.finish()
        return session
    }

    @Test func cardAppearsBeforeTheStreamEnds() throws {
        let session = try WristSession()
        session.begin()
        session.push("root = Card(\"Pasta\", [intro, later])\nintro = Text(\"Ten min")
        #expect(session.isStreaming)
        // The unfinished text shows, and the unresolved `later` is left out (spec section 4).
        #expect(session.root?.children.map(\.content) == [.text("Ten min", style: .body)])
        #expect(session.problems.isEmpty)
    }

    /// Ticks each kind of checkbox the moment it appears, then streams the rest one character at a time.
    @Test(arguments: ["garlic", "prep.0", "simmer"])
    func tickSurvivesTheRestOfTheStream(id: String) throws {
        let text = try ReplaySource.pasta.text
        let session = try WristSession()
        session.begin()
        var ticked = false
        for character in text {
            session.push(String(character))
            if !ticked, isOn(id, session) != nil { session.setChecked(id, true); ticked = true }
            if ticked { #expect(isOn(id, session) == true) }
        }
        session.finish()
        #expect(ticked)
        #expect(isOn(id, session) == true)
        #expect(all(session.root).filter { if case .checkbox(_, true) = $0.content { true } else { false } }.count == 1)
    }

    @Test func tickBeatsADefaultThatArrivesLater() throws {
        let session = try WristSession()
        session.begin()
        session.push("root = Card(\"A\", [box])\nbox = Checkbox(\"Salt\", $salt)\n")
        session.setChecked("box", true)
        session.push("$salt = false\n")
        session.finish()
        #expect(isOn("box", session) == true)
    }

    /// `$pan` is a prefix of `$panLid`: a tick made while the name arrives must not land on `$pan`.
    @Test func tickNeverLandsOnAVariableWithASimilarName() throws {
        let session = try WristSession()
        session.begin()
        session.push("$pan = false\nroot = Card(\"A\", [pan, lid])\npan = Checkbox(\"Pan\", $pan)\nlid = Checkbox(\"Lid\", $pan")
        session.setChecked("lid", true)
        session.push("Lid)\n$panLid = false\n")
        session.finish()
        #expect(isOn("lid", session) == true)
        #expect(isOn("pan", session) == false)
    }

    @Test func streamingMatchesOnePush() throws {
        let text = try ReplaySource.pasta.text
        let whole = try WristSession()
        whole.begin(); whole.push(text); whole.finish()
        let session = try streamed(text)
        #expect(session.root == whole.root)
        #expect(session.problems.isEmpty)
        #expect(session.sectionCount == 5)
    }

    @Test func idsAreUniqueWhenAStatementIsReused() throws {
        let session = try streamed("root = Card(\"A\", [a, a])\na = Checkbox(\"Stir\")\n")
        let ids = all(session.root).map(\.id)
        #expect(ids.count == 3)
        #expect(Set(ids).count == ids.count)
    }

    @Test func buttonWaitsForTheEndThenResets() throws {
        let session = try WristSession()
        session.begin()
        session.push(try ReplaySource.pasta.text)
        session.setChecked("garlic", true)
        session.press("again")
        #expect(isOn("garlic", session) == true)
        session.finish()
        session.press("again")
        #expect(isOn("garlic", session) == false)
    }

    @Test func buttonEventsReachTheApp() throws {
        let session = try streamed("""
        root = Card("A", [plain, ask, web, bad])
        plain = Button("More")
        ask = Button("Ask", @ToAssistant("Swap basil"))
        web = Button("Web", @OpenUrl("https://example.com"))
        bad = Button("Bad", @OpenUrl("javascript:alert(1)"))
        """)
        var events: [WristEvent] = []
        session.onEvent = { events.append($0) }
        for id in ["plain", "ask", "web", "bad"] { session.press(id) }
        #expect(events == [.ask("More"), .ask("Swap basil"), .openURL(URL(string: "https://example.com")!)])
    }

    @Test func unknownComponentIsReportedAndTheRestStillDraws() throws {
        let session = try streamed("root = Card(\"A\", [chart, ok])\nchart = PieChart([1, 2])\nok = Text(\"Still here\")\n")
        #expect(session.root?.children.map(\.id) == ["ok"])
        #expect(!session.problems.isEmpty)
    }

    @Test func proseInsteadOfACardIsExplained() throws {
        let session = try streamed("Sorry, I can't help with that.")
        #expect(session.root == nil)
        #expect(!session.problems.isEmpty)
    }

    @Test func replaySourceDeliversTheWholeText() async throws {
        let text = try ReplaySource.pasta.text
        let session = try WristSession()
        await session.run(ReplaySource(text: text, delay: 0...1))
        #expect(!session.isStreaming)
        #expect(session.root == (try streamed(text)).root)
    }
}
