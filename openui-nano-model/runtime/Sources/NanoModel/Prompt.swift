import Foundation

/// The text the model was trained on. Must match SYSTEM and user_message in scripts/common.py, and
/// prompt in scripts/evaluate.py.
enum Prompt {
    static let system = "Write OpenUI Lang for Apple Watch."

    /// - Parameter program: what is on screen, when the request changes it.
    static func text(request: String, changing program: String?) -> String {
        let user = program.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) + "\n\n" + request } ?? request
        return "<|im_start|>system\n\(system)<|im_end|>\n<|im_start|>user\n\(user)<|im_end|>\n<|im_start|>assistant\n"
    }
}
