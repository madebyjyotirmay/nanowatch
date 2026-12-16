import NanoModel
import OpenUIWatch
import SwiftUI
import WatchKit

/// Measures what the plan asks for on the real Watch. Results are also printed as JSON, for Xcode's console.
struct BenchmarkView: View {
    let model: NanoModel?
    @State private var rows: [(name: String, value: String)] = []
    @State private var isRunning = false

    private let prompts = ["Track three sets of push-ups with one minute rest", "Tea timer for 4 minutes", "Checklist: passport, charger, sunglasses, swimsuit",
                           "Bench press 4 sets of 8 with 90 seconds rest", "Score for home and away up to 21"]

    var body: some View {
        List {
            Button(isRunning ? "Running…" : "Run") { Task { await run() } }.disabled(isRunning)
            ForEach(rows, id: \.name) { LabeledContent($0.name, value: $0.value).font(.footnote) }
        }
        .navigationTitle("Benchmark")
    }

    private struct Result: Codable {
        let prompt: String, firstUI: Double, total: Double, valid: Bool, measurements: Measurements
    }

    private func run() async {
        isRunning = true
        defer { isRunning = false }
        do {
            guard let url = Bundle.main.url(forResource: "nano", withExtension: "gguf") else { throw CocoaError(.fileNoSuchFile) }
            // A fresh copy would double the memory, so an app that already loaded the model reports that load.
            let model = if let model { model } else { try await Task.detached { try NanoModel(contentsOf: url) }.value }
            let registry = try ComponentRegistry.standard()
            var results: [Result] = []
            for prompt in prompts {
                let session = try WatchSession(registry: registry), start = ContinuousClock.now
                let run = Task { await session.run(NanoSource(model: model, request: prompt)) }
                var first: Duration?
                while session.isStreaming || first == nil {
                    if first == nil, session.root?.children.isEmpty == false { first = start.duration(to: .now) }
                    if first == nil, !session.diagnostics.isEmpty { break }
                    try await Task.sleep(for: .milliseconds(20))
                }
                await run.value
                let total = start.duration(to: .now)
                results.append(Result(prompt: prompt, firstUI: (first ?? total) / .seconds(1), total: total / .seconds(1),
                                      valid: session.diagnostics.isEmpty, measurements: await model.last))
                show(results)
            }
            print(String(decoding: try JSONEncoder().encode(results), as: UTF8.self))
        } catch {
            rows = [("Failed", error.localizedDescription)]
        }
    }

    private func show(_ results: [Result]) {
        let mean = { (value: (Result) -> Double) in results.map(value).reduce(0, +) / Double(results.count) }
        let number = { (value: Double) in value.formatted(.number.precision(.fractionLength(1))) }
        rows = [
            ("Load", number(results[0].measurements.loadSeconds) + " s"),
            ("Prompt", number(mean { $0.measurements.promptSeconds }) + " s"),
            ("Speed", number(mean { $0.measurements.tokensPerSecond }) + " tok/s"),
            ("First UI", number(mean(\.firstUI)) + " s"),
            ("Complete", number(mean(\.total)) + " s"),
            ("Peak memory", number(results.map(\.measurements.peakMemoryMB).max() ?? 0) + " MB"),
            ("Valid", "\(results.filter(\.valid).count) of \(results.count)"),
        ]
    }
}
