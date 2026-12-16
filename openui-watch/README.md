# OpenUI Watch

Draws [OpenUI Lang](https://www.openui.com/docs/openui-lang/specification) programs as native SwiftUI on Apple Watch,
while they stream in. It works with text from any source and includes no model.

```
root = Stack([a, b, c])
a = Text("Push-ups")
b = Counter("Sets", 0, 3)
c = Timer("Rest", 60)
```

## Install

Add the package in Xcode (watchOS 10 or later), then:

```swift
import OpenUIWatch

let session = try WatchSession(registry: .standard(), snapshots: .standard(), alerts: NotificationAlerts())

ProgramView(session: session)          // in a view
session.load(program)                  // a complete program
await session.run(ReplaySource(text))  // or a stream: any ChunkSource
session.restore()                      // at launch: the last program and its state
```

`Examples/WatchPlayground` is a standalone Watch app that plays the programs in `Schema/examples`.

## Components

| Component | Notes |
|---|---|
| `Stack(children[])`, `Row(children[])` | A row stacks its items when they don't fit side by side |
| `Text(content)` | |
| `Timer(label, seconds)` | 1 second to 24 hours |
| `Counter(label, initial, target)` | Buttons, or tap it and turn the Digital Crown |
| `Checklist(items[])` | 1 to 12 items |
| `Unsupported(message)` | For requests that can't be shown, or need a detail |
| `Stopwatch(label)`, `IntervalTimer(work, rest, rounds)` | |
| `Progress(label, value, max)`, `Metric(label, value, unit)` | |
| `Toggle(label, initial)`, `Button(label, action)` | An action is written `"timer.start rest"` |

`Schema/components.json` defines them all, with their limits: 16 components, 4 levels deep, 120 characters per text.

## How it behaves

- **Checked first.** Every component is checked against the schema. Invalid ones are left out, the rest still draws, and
  `session.diagnostics` says what was wrong.
- **Streaming.** Only whole declarations are drawn, so a half-written label or number never shows.
- **State.** Kept apart from the program. A regenerated component keeps its state when it is still the same one, even under
  another name. Timers store when they end, so they stay right after the app was suspended or closed.
- **Actions.** Programs can only name the built-in actions. Nothing they contain is run as code, and `$state` and `@` functions
  of OpenUI Lang are refused.

## Add a component

```swift
var registry = try ComponentRegistry.standard()
registry.register(
    .init(name: "Pace", description: "Minutes per kilometre.", props: [.init("minutes", .number, minimum: 1)]),
    ComponentDefinition { context in Text("\(context.node.number("minutes").formatted()) min/km") }
)
```

## Test

    swift test

`openui-watch-check` validates programs outside an app. It reads one JSON string per line and prints one report per line.

## Known limits

- Not yet run on a physical Watch. Tested on a Mac and in the watchOS 26.2 simulator.
- Notifications, haptics, the Digital Crown and VoiceOver haven't been tested on a device.
- `Card`, `Divider`, `Slider` and `Chart` aren't built.

`Sources/OpenUILang` is an unmodified copy of the parser in [thesysdev/openui](https://github.com/thesysdev/openui), MIT licensed.
See `VENDORED.md` there.
