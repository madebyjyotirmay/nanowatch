import SwiftUI
import WristRenderer

@main
struct PhoneApp: App {
    init() { WatchLink.shared.start() }

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("Ask", systemImage: "frying.pan") {
                    AnswerScreen { modelSource(for: $0) }.scenePadding(.horizontal)
                }
                Tab("Key", systemImage: "key") { KeyScreen() }
            }
        }
    }
}

private struct KeyScreen: View {
    @State private var key = ""
    @State private var isSaved = KeyStore.read() != nil
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField(isSaved ? "Paste a new key to replace it" : "Paste your key", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save key") { save(key.trimmingCharacters(in: .whitespacesAndNewlines)) }
                        .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } header: {
                    Text(isSaved ? "Key saved" : "OpenUI key")
                } footer: {
                    Text(failed ? "The Keychain didn't accept the change. Try again."
                         : "Kept in this iPhone's Keychain. Questions go to OpenUI's free model, which may use them for training.")
                }
                Link("Create a key", destination: URL(string: "https://console.thesys.dev/keys")!)
                if isSaved { Button("Remove key", role: .destructive) { save("") } }
            }
            .navigationTitle("OpenUI")
        }
    }

    private func save(_ value: String) {
        failed = !KeyStore.save(value)
        isSaved = KeyStore.read() != nil
        if !failed { key = "" }
    }
}
