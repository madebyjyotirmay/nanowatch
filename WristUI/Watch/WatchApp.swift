import SwiftUI
import WristRenderer

@main
struct WatchApp: App {
    init() { PhoneLink.shared.start() }

    var body: some Scene {
        WindowGroup {
            AnswerScreen { PhoneLink.shared.source(for: $0) }
        }
    }
}
