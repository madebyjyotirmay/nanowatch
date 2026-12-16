import Foundation
import LlamaC
import OpenUIWatch

public enum NanoError: LocalizedError {
    case cannotLoad, badGrammar, requestTooLong, decodingFailed

    public var errorDescription: String? {
        switch self {
        case .cannotLoad: "The model couldn't be loaded."
        case .badGrammar: "The grammar couldn't be read."
        case .requestTooLong: "That request is too long."
        case .decodingFailed: "The model stopped unexpectedly."
        }
    }
}

/// What one generation cost.
public struct Measurements: Codable, Sendable {
    public var loadSeconds = 0.0
    public var promptTokens = 0
    public var promptSeconds = 0.0
    public var outputTokens = 0
    public var outputSeconds = 0.0
    public var wasCutOff = false
    public var peakMemoryMB = 0.0
    public var tokensPerSecond: Double { outputSeconds > 0 ? Double(outputTokens) / outputSeconds : 0 }
}

/// Runs the fine-tuned model on this device. An actor, so one request runs at a time.
public actor NanoModel {
    private static let contextLength = 512
    private static let maxOutput = 128

    private let handle: Handle
    private var context: OpaquePointer { handle.context }
    private var vocab: OpaquePointer { handle.vocab }
    private let grammar: String
    private let loadSeconds: Double
    public private(set) var last = Measurements()

    /// - Parameter usesGrammar: off only to measure what the grammar costs.
    public init(contentsOf url: URL, threads: Int32 = 2, usesGrammar: Bool = true) throws {
        guard let grammarURL = Bundle.module.url(forResource: "openui", withExtension: "gbnf") else { throw NanoError.badGrammar }
        grammar = usesGrammar ? try String(contentsOf: grammarURL, encoding: .utf8) : ""
        let start = ContinuousClock.now
        llama_log_set({ _, _, _ in }, nil)
        llama_backend_init()
        var modelParams = llama_model_default_params()
        modelParams.n_gpu_layers = 0
        guard let model = llama_model_load_from_file(url.path, modelParams) else { throw NanoError.cannotLoad }
        var params = llama_context_default_params()
        params.n_ctx = UInt32(Self.contextLength)
        params.n_batch = UInt32(Self.contextLength)
        params.n_ubatch = 64 // Smaller compute buffers; the Watch has little memory.
        params.n_threads = threads
        params.n_threads_batch = threads
        guard let context = llama_init_from_model(model, params) else {
            llama_model_free(model)
            throw NanoError.cannotLoad
        }
        handle = Handle(model: model, context: context)
        loadSeconds = start.duration(to: .now).seconds
    }

    /// Owns llama.cpp's objects. Only the actor uses them, one request at a time.
    private final class Handle: @unchecked Sendable {
        let model, context, vocab: OpaquePointer

        init(model: OpaquePointer, context: OpaquePointer) {
            self.model = model
            self.context = context
            vocab = llama_model_get_vocab(model)
        }
        deinit {
            llama_free(context)
            llama_model_free(model)
        }
    }

    /// Streams the program for a request. Stops when the consuming task is cancelled.
    public nonisolated func answer(_ request: String, changing program: String? = nil) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.generate(Prompt.text(request: request, changing: program)) { continuation.yield($0) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func generate(_ prompt: String, emit: (String) -> Void) throws {
        var tokens = tokenize(prompt)
        guard tokens.count + Self.maxOutput <= Self.contextLength else { throw NanoError.requestTooLong }
        var measured = Measurements(loadSeconds: loadSeconds, promptTokens: tokens.count)
        defer {
            measured.peakMemoryMB = peakMemoryMB()
            last = measured
        }

        var constraint: UnsafeMutablePointer<llama_sampler>?
        if !grammar.isEmpty {
            constraint = llama_sampler_init_grammar(vocab, grammar, "root")
            if constraint == nil { throw NanoError.badGrammar }
        }
        defer { if let constraint { llama_sampler_free(constraint) } }

        llama_memory_clear(llama_get_memory(context), true)
        let start = ContinuousClock.now
        // In pieces, so cancelling doesn't have to wait for the whole prompt.
        for offset in stride(from: 0, to: tokens.count, by: 64) {
            try Task.checkCancellation()
            var piece = Array(tokens[offset..<min(offset + 64, tokens.count)])
            try decode(&piece)
        }
        measured.promptSeconds = start.duration(to: .now).seconds

        let outputStart = ContinuousClock.now
        defer { measured.outputSeconds = outputStart.duration(to: .now).seconds }
        var bytes: [UInt8] = []
        while true {
            try Task.checkCancellation()
            let token = nextToken(constraint)
            if llama_vocab_is_eog(vocab, token) { return }
            if measured.outputTokens == Self.maxOutput {
                measured.wasCutOff = true
                return
            }
            if let constraint { llama_sampler_accept(constraint, token) }
            measured.outputTokens += 1
            // A character can be split over tokens, so only whole ones go out.
            bytes += piece(token)
            if let text = String(bytes: bytes, encoding: .utf8) {
                emit(text)
                bytes = []
            }
            tokens = [token]
            try decode(&tokens)
        }
    }

    /// The most likely token the grammar allows. Nearly always that is simply the most likely one,
    /// so the slow check of the whole vocabulary only runs when it isn't.
    private func nextToken(_ constraint: UnsafeMutablePointer<llama_sampler>?) -> llama_token {
        let count = Int(llama_vocab_n_tokens(vocab))
        guard let logits = llama_get_logits_ith(context, -1) else { return llama_vocab_eos(vocab) }
        var best = 0
        for i in 1..<count where logits[i] > logits[best] { best = i }
        guard let constraint else { return llama_token(best) }
        func allowed(_ candidates: inout [llama_token_data]) -> llama_token? {
            candidates.withUnsafeMutableBufferPointer { buffer in
                var array = llama_token_data_array(data: buffer.baseAddress, size: buffer.count, selected: -1, sorted: false)
                llama_sampler_apply(constraint, &array)
                let choice = (0..<array.size).map { array.data[$0] }.filter { $0.logit > -.infinity }.max { $0.logit < $1.logit }
                return choice?.id
            }
        }
        var first = [llama_token_data(id: llama_token(best), logit: logits[best], p: 0)]
        if let token = allowed(&first) { return token }
        var all = (0..<count).map { llama_token_data(id: llama_token($0), logit: logits[$0], p: 0) }
        return allowed(&all) ?? llama_vocab_eos(vocab)
    }

    private func decode(_ tokens: inout [llama_token]) throws {
        let status = tokens.withUnsafeMutableBufferPointer { llama_decode(context, llama_batch_get_one($0.baseAddress, Int32($0.count))) }
        if status != 0 { throw NanoError.decodingFailed }
    }

    private func tokenize(_ text: String) -> [llama_token] {
        let length = Int32(text.utf8.count)
        var tokens = [llama_token](repeating: 0, count: Int(length) + 8)
        let count = llama_tokenize(vocab, text, length, &tokens, Int32(tokens.count), false, true)
        return Array(tokens.prefix(Int(max(count, 0))))
    }

    private func piece(_ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 64)
        var count = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        if count < 0 {
            buffer = [CChar](repeating: 0, count: Int(-count))
            count = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        }
        return buffer.prefix(Int(max(count, 0))).map { UInt8(bitPattern: $0) }
    }
}

/// Lets a `WatchSession` draw the model's answer as it arrives.
public struct NanoSource: ChunkSource {
    let model: NanoModel, request: String, program: String?

    public init(model: NanoModel, request: String, changing program: String? = nil) {
        self.model = model
        self.request = request
        self.program = program
    }
    public func chunks() -> AsyncThrowingStream<String, Error> { model.answer(request, changing: program) }
}

extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}

/// The most memory this process has used, as the system counts it against the app's limit.
func peakMemoryMB() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
    }
    return result == KERN_SUCCESS ? Double(info.ledger_phys_footprint_peak) / 1_048_576 : 0
}
