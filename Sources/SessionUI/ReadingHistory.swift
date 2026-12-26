import Foundation

// Store positions and disclosure identifiers only. Never persist message bodies or tool output.
package struct ReadingPosition: Codable, Equatable {
    package var messageID: String?
    package var offset: CGFloat = 0
    package var y: CGFloat = 0
    package var expanded = Set<String>()
    package init() {}
}

@MainActor package final class ReadingHistory {
    private struct Entry: Codable {
        let path: String
        let position: ReadingPosition
    }
    private let defaults: UserDefaults
    private let key = "sessionReadingHistory.v1"
    private var entries: [Entry]

    package init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        entries = defaults.data(forKey:key).flatMap { try? JSONDecoder().decode([Entry].self, from:$0) } ?? []
    }

    package subscript(path: String) -> ReadingPosition {
        get { entries.first { $0.path == path }?.position ?? ReadingPosition() }
        set {
            if entries.first?.path == path && entries.first?.position == newValue { return }
            entries.removeAll { $0.path == path }
            entries.insert(Entry(path:path, position:newValue), at:0)
            if entries.count > 100 { entries.removeLast(entries.count - 100) }
            if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey:key) }
        }
    }
}
