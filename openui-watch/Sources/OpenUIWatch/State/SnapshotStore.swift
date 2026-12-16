import Foundation

/// Everything needed to bring a program back after the app was closed.
public struct SessionSnapshot: Codable, Equatable, Sendable {
    let schemaVersion: String
    /// The program's text, also when it only arrived in part.
    public let source: String
    public let isComplete: Bool
    let store: StateStore
}

/// Keeps one snapshot in a file.
public struct SnapshotStore: Sendable {
    private let url: URL

    public init(url: URL) { self.url = url }

    /// A file in the app's Application Support folder.
    public static func standard() throws -> SnapshotStore {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return SnapshotStore(url: folder.appending(path: "openui-watch.json"))
    }

    func load() -> SessionSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SessionSnapshot.self, from: data)
    }
    func save(_ snapshot: SessionSnapshot) throws { try JSONEncoder().encode(snapshot).write(to: url, options: .atomic) }
}
