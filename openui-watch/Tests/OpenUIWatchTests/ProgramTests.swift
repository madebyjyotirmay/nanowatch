import OpenUIWatchSchema
import Testing
@testable import OpenUIWatch

struct ProgramTests {
    let registry: ComponentRegistry
    init() throws { registry = try .standard() }

    private func codes(_ source: String) throws -> [Diagnostic.Code] { try registry.read(source).diagnostics.map(\.code) }

    @Test func readsThePlansExample() throws {
        let program = try registry.read("""
        root = Stack([a, b, c])
        a = Text("Push-ups")
        b = Counter("Sets", 0, 3)
        c = Timer("Rest", 60)
        """)
        #expect(program.isValid)
        #expect(program.root?.children.map(\.id) == ["a", "b", "c"])
        #expect(program.root?.children[1].integer("target") == 3)
        #expect(program.root?.children[2].number("seconds") == 60)
    }

    @Test func bundledExamplesAreValid() throws {
        let examples = try WatchSchema.examples()
        #expect(examples.count >= 4)
        for (name, source) in examples { #expect(try registry.read(source).diagnostics == [], "\(name)") }
    }

    @Test func nestedComponentsCanBeInline() throws {
        let program = try registry.read("root = Stack([Row([Text(\"A\"), Timer(\"B\", 5)]), Checklist([\"x\"])])")
        #expect(program.isValid)
        #expect(Set(program.root?.flattened.map(\.id) ?? []).count == 5)
    }

    @Test(arguments: [
        ("root = Stack([a, b])\na = Text(\"A\")", Diagnostic.Code.missingReference),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Stack([b])\nb = Stack([a])", .cycle),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = PieChart([1])", .unknownComponent),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Timer(\"Rest\")", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Timer(\"Rest\", \"60\")", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Timer(\"Rest\", 1.5)", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Timer(\"Rest\", 0)", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Timer(\"Rest\", 86401)", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Timer(\"Rest\", 99999999999999999999)", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Text(\"\")", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Checklist([])", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Checklist([\"x\", 2])", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Button(\"Go\", \"timer.start\")", .invalidArgument),
        ("root = Stack([a, t])\nt = Text(\"T\")\na = Counter(\"Sets\", 0,", .truncated),
    ])
    func reportsWhatIsWrongAndKeepsTheRest(source: String, code: Diagnostic.Code) throws {
        let program = try registry.read(source)
        #expect(program.diagnostics.map(\.code).contains(code), "\(program.diagnostics)")
        if code != .missingReference { #expect(program.root?.flattened.contains { $0.id == "t" } == true) }
    }

    @Test func proseHasNoRoot() throws {
        #expect(try codes("Sorry, I can't do that.").contains(.noRoot))
        #expect(try codes("").contains(.noRoot))
    }

    @Test func limitsHold() throws {
        let names = (0..<20).map { "t\($0)" }
        let many = "root = Stack([s1, s2])\ns1 = Stack([\(names.prefix(10).joined(separator: ", "))])\ns2 = Stack([\(names.suffix(10).joined(separator: ", "))])\n"
            + names.map { "\($0) = Text(\"x\")" }.joined(separator: "\n")
        let program = try registry.read(many)
        #expect(program.root?.flattened.count == 16)
        #expect(program.diagnostics.contains { $0.code == .tooManyComponents })

        #expect(try registry.read("root = Stack([Stack([Stack([Text(\"4\")])])])").isValid)
        #expect(try codes("root = Stack([Stack([Stack([Stack([Text(\"5\")])])])])") == [.tooDeep])

        let items = { (n: Int) in (0..<n).map { "\"i\($0)\"" }.joined(separator: ", ") }
        #expect(try registry.read("root = Stack([Checklist([\(items(12))])])").isValid)
        #expect(try codes("root = Stack([Checklist([\(items(13))])])") == [.invalidArgument])

        #expect(try registry.read("root = Stack([Text(\"\(String(repeating: "é", count: 120))\")])").isValid)
        #expect(try codes("root = Stack([Text(\"\(String(repeating: "x", count: 121))\")])") == [.invalidArgument])
    }

    @Test func buttonsOnlyNameAllowedActions() throws {
        let source = { (action: String) in "root = Stack([t, c, go])\nt = Timer(\"Rest\", 5)\nc = Counter(\"Sets\", 0, 3)\ngo = Button(\"Go\", \"\(action)\")" }
        for action in ["timer.start", "timer.start t", "counter.increment c"] { #expect(try registry.read(source(action)).isValid) }
        for action in ["timer.start c", "timer.start nope", "shell.run", "checklist.toggle", ""] {
            #expect(try registry.read(source(action)).diagnostics.map(\.code) == [.invalidArgument], "\(action)")
        }
    }

    @Test func dynamicExpressionsAreNotRun() throws {
        let program = try registry.read("$n = 5\nroot = Stack([a])\na = Timer(\"Rest\", $n)")
        #expect(!program.isValid)
    }

    @Test func aRegisteredComponentWorks() throws {
        var registry = registry
        registry.register(.init(name: "Pace", description: "x", props: [.init("minutes", .number, minimum: 1)]),
                          ComponentDefinition { _ in })
        #expect(try registry.read("root = Stack([Pace(5.5)])").isValid)
        #expect(!(try registry.read("root = Stack([Pace(0)])").isValid))
    }
}
