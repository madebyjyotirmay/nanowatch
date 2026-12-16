import Foundation
import NanoModel

// nano-bench model.gguf [--free] "request"...: runs the Watch's own engine on this Mac.
var arguments = Array(CommandLine.arguments.dropFirst())
let usesGrammar = !arguments.contains("--free")
arguments.removeAll { $0 == "--free" }
guard arguments.count >= 2 else { fatalError("Usage: nano-bench model.gguf [--free] \"request\"...") }
let model = try NanoModel(contentsOf: URL(fileURLWithPath: arguments[0]), usesGrammar: usesGrammar)
for request in arguments.dropFirst() {
    var text = ""
    for try await piece in model.answer(request) { text += piece }
    let m = await model.last
    print("> \(request)\n\(text)")
    print(String(format: "load %.2f s, prompt %d tokens in %.2f s, output %d tokens at %.0f/s, peak %.0f MB\n",
                 m.loadSeconds, m.promptTokens, m.promptSeconds, m.outputTokens, m.tokensPerSecond, m.peakMemoryMB))
}
