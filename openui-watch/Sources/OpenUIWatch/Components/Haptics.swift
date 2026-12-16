#if os(watchOS)
import WatchKit
#endif

@MainActor
enum Haptics {
    static func tap() {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.click)
        #endif
    }
    static func success() {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.success)
        #endif
    }
    static func timeUp() {
        #if os(watchOS)
        WKInterfaceDevice.current().play(.notification)
        #endif
    }
}
