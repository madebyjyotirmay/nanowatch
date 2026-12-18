import SwiftUI

/// Colours come from the kind of block and its state, never from the model, so every screen looks
/// consistent and a model mistake can't make one unreadable.
enum Palette {
    static func tint(for type: String) -> Color {
        switch type {
        case "Timer", "IntervalTimer": .orange
        case "Counter", "Toggle": .green
        case "Checklist": .blue
        case "Stopwatch", "Unsupported": .yellow
        case "Progress": .teal
        case "Metric": .purple
        default: .orange
        }
    }

    /// Blocks of one kind side by side, such as two players' scores, each get their own colour.
    static let row: [Color] = [.red, .blue, .green, .purple]
    static let warning = Color.red
    static let done = Color.green
}

/// An icon for a label, picked from its words: "Push-ups" gets a figure, "Tea" a cup.
enum Symbols {
    /// First match wins. A keyword of four letters or more also matches longer words ("sprint" in "sprints").
    static let table: [(words: [String], symbol: String)] = [
        (["gym", "workout", "deadlift", "deadlifts", "bench", "press", "curl", "curls"], "dumbbell"),
        (["push", "pushup", "pushups", "squat", "lunge", "plank", "burpee", "crunch", "dips", "pull", "pullup", "pullups", "chin", "situp", "situps"], "figure.strengthtraining.traditional"),
        (["run", "runs", "sprint", "jog", "jogging", "race"], "figure.run"),
        (["walk", "steps", "hike"], "figure.walk"),
        (["swim", "laps", "pool"], "figure.pool.swim"),
        (["yoga", "stretch", "mobility"], "figure.yoga"),
        (["bike", "cycle", "cycling", "ride"], "figure.outdoor.cycle"),
        (["meditate", "meditation", "breathe", "breath", "calm", "relax"], "leaf"),
        (["rest", "break", "recover", "recovery", "pause"], "pause.circle"),
        (["tea", "coffee", "coffees", "steep", "brew", "espresso"], "cup.and.saucer"),
        (["water", "drink", "glass", "glasses", "hydrate"], "drop"),
        (["egg", "eggs", "pasta", "rice", "pizza", "cook", "oven", "roast", "bake", "chicken", "dinner", "lunch", "breakfast", "kitchen"], "fork.knife"),
        (["shopping", "grocery", "groceries", "buy", "market", "store"], "basket"),
        (["pack", "packing", "trip", "travel", "holiday", "beach", "flight", "gate", "passport"], "suitcase"),
        (["sleep", "nap", "bed", "bedtime"], "bed.double"),
        (["read", "reading", "book", "books", "pages"], "book"),
        (["study", "homework", "exam", "words", "spanish", "french", "learn"], "graduationcap"),
        (["work", "meeting", "email", "emails", "inbox", "office", "focus"], "briefcase"),
        (["score", "match", "game", "goals", "points", "tennis", "football"], "sportscourt"),
        (["medicine", "pill", "pills", "meds", "vitamin", "vitamins"], "pills"),
        (["parking", "parked", "car", "drive"], "car"),
        (["sets", "set", "rounds", "round"], "repeat"),
        (["reps", "rep"], "number"),
    ]

    static func symbol(for text: String) -> String? {
        let words = text.lowercased().split { !$0.isLetter }
        for entry in table where words.contains(where: { word in entry.words.contains { word == $0 || ($0.count >= 4 && word.hasPrefix($0)) } }) {
            return entry.symbol
        }
        return nil
    }

    static func fallback(for type: String) -> String {
        switch type {
        case "Timer", "IntervalTimer": "timer"
        case "Counter": "number"
        case "Checklist": "checklist"
        case "Stopwatch": "stopwatch"
        case "Progress": "chart.bar"
        case "Metric": "gauge.medium"
        default: "sparkles"
        }
    }

    /// Every symbol this file can show, so a test can check that each one exists.
    static var all: [String] {
        table.map(\.symbol) + ["Timer", "Counter", "Checklist", "Stopwatch", "Progress", "Metric", ""].map(fallback)
            + ["questionmark.bubble", "checkmark.seal.fill"]
    }
}

private struct RowTintKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

extension EnvironmentValues {
    /// Set on the children of a Row whose blocks are all of one kind.
    var rowTint: Color? {
        get { self[RowTintKey.self] }
        set { self[RowTintKey.self] = newValue }
    }
}

extension ComponentContext {
    private var screen: [WatchNode] { session.root?.children ?? [] }

    /// The first line of a screen with more on it.
    var isTitle: Bool { node.type == "Text" && screen.count > 1 && screen.first?.id == node.id }

    /// The only control on the screen gets drawn large.
    var isOnlyControl: Bool {
        let controls = screen.filter { $0.type != "Text" }
        return controls.count == 1 && controls.first?.id == node.id
    }

    /// The colour of the screen's first control, for its title.
    var screenTint: Color {
        let first = screen.flatMap(\.flattened).first { !["Stack", "Row", "Text"].contains($0.type) }
        return first.map { Palette.tint(for: $0.type) } ?? .orange
    }

    func child(_ node: WatchNode) -> some View { NodeView(node: node, session: session) }
}

/// The background of everything that can be touched, tinted with its block's colour.
struct Panel<Content: View>: View {
    let tint: Color?
    let content: Content

    init(tint: Color? = nil, @ViewBuilder content: () -> Content) {
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        content
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: 14)
                if let tint {
                    shape.fill(LinearGradient(colors: [tint.opacity(0.32), tint.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(shape.strokeBorder(tint.opacity(0.35), lineWidth: 1))
                } else {
                    shape.fill(.quaternary)
                }
            }
    }
}

/// A block's icon and label.
struct BlockHeader: View {
    let text: String
    let type: String
    let tint: Color
    var symbol: String?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol ?? Symbols.symbol(for: text) ?? Symbols.fallback(for: type))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(text).foregroundStyle(.secondary).lineLimit(2)
        }
        .font(.caption)
    }
}

/// A progress ring. `fraction` runs from 0 to 1.
struct Ring: View {
    let fraction: Double
    let color: Color
    let width: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.25), lineWidth: width)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .accessibilityHidden(true)
    }
}

struct RowView: View {
    let context: ComponentContext

    var body: some View {
        let children = context.node.children
        // Only blocks of one kind take turns at colour: two scores, not a metric beside a switch.
        let colours = Set(children.map(\.type)).count == 1 && children.count > 1
        let tinted = ForEach(Array(children.enumerated()), id: \.element.id) { index, child in
            context.child(child).environment(\.rowTint, colours ? Palette.row[index % Palette.row.count] : nil)
        }
        // Side by side when everything fits, otherwise stacked.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { tinted }
            VStack(alignment: .leading, spacing: 8) { tinted }
        }
    }
}

struct TextBlock: View {
    let context: ComponentContext

    var body: some View {
        let content = context.node.string("content")
        if context.isTitle {
            HStack(spacing: 6) {
                if let symbol = Symbols.symbol(for: content) {
                    Image(systemName: symbol).foregroundStyle(context.screenTint).accessibilityHidden(true)
                }
                Text(content).fixedSize(horizontal: false, vertical: true)
            }
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
        } else {
            Text(content).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct UnsupportedBlock: View {
    let context: ComponentContext

    var body: some View {
        Panel(tint: Palette.tint(for: "Unsupported")) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "questionmark.bubble").foregroundStyle(Palette.tint(for: "Unsupported")).accessibilityHidden(true)
                Text(context.node.string("message")).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
