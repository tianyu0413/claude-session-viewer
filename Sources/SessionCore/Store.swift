import Foundation

public actor SessionStore {
    private struct Index {
        var time = -Double.infinity, title = "", archived = false, accounts = [String]()
    }
    private var cache = [URL: Session]()
    public init() {}

    private func children(_ url: URL, directories: Bool) throws -> [URL] {
        let keys: Set<URLResourceKey> = [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey]
        return try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: Array(keys)).filter {
            guard let v = try? $0.resourceValues(forKeys: keys), v.isSymbolicLink == false else { return false }
            return directories ? v.isDirectory == true : v.isRegularFile == true
        }
    }

    private func index(_ url: URL) throws -> [String: Index] {
        var result = [String: Index]()
        for parent in (try? children(url, directories: true)) ?? [] {
            for folder in (try? children(parent, directories: true)) ?? [] {
                for file in (try? children(folder, directories: false)) ?? [] {
                    try Task.checkCancellation()
                    guard file.lastPathComponent.hasPrefix("local_"), file.pathExtension == "json",
                          let row = try? JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? JSON,
                          let id = row["cliSessionId"] as? String else { continue }
                    var meta = result[id] ?? Index()
                    let account = parent.lastPathComponent.prefix(8) + "/" + folder.lastPathComponent.prefix(8)
                    if !meta.accounts.contains(String(account)) { meta.accounts.append(String(account)) }
                    let time = row["lastActivityAt"] as? Double ?? 0
                    if time > meta.time {
                        meta.time = time
                        if !row.string("title").isEmpty { meta.title = row.string("title") }
                        meta.archived = row.flag("isArchived")
                    }
                    result[id] = meta
                }
            }
        }
        return result
    }

    private func summarize(_ file: URL) throws -> Session {
        let attrs = try file.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        let date = attrs.contentModificationDate ?? .distantPast
        let size = attrs.fileSize ?? 0
        if let hit = cache[file], hit.modified == date, hit.byteCount == size { return hit }
        var s = Session(id:file)
        var hasRecord = false
        try read(file) { e in
            hasRecord = true
            let ts = e.string("timestamp")
            if !ts.isEmpty {
                if s.start.isEmpty { s.start = ts }
                s.end = ts
            }
            if e.type == "custom-title", !e.string("customTitle").isEmpty { s.title = e.string("customTitle") }
            guard !e.flag("isSidechain") else { return }
            if e.type == "user" {
                if s.cwd.isEmpty { s.cwd = e.string("cwd") }
                let prompt = e.prompt
                if !prompt.isEmpty {
                    if s.turns == 0 { s.firstPrompt = String(prompt.prefix(200)) }
                    s.turns += 1
                }
            } else if e.type == "assistant", !e.message.string("model").isEmpty {
                s.model = e.message.string("model")
            }
        }
        if !hasRecord && size > 0 { throw CocoaError(.fileReadCorruptFile) }
        s.modified = date
        s.byteCount = size
        return s
    }

    public struct ScanResult: Sendable {
        public let sessions: [Session]
        public let skipped: [URL]
    }

    public func list(_ source: Source) throws -> [Session] {
        try scan(source).sessions
    }

    public func scan(_ source: Source) throws -> ScanResult {
        let desktop = try index(source.index)
        var sessions = [Session]()
        var skipped = [URL]()
        var next = [URL: Session]()
        // A missing root is a source error. Individual unreadable projects/files are recoverable.
        for folder in try children(source.projects, directories: true) {
            try Task.checkCancellation()
            let files: [URL]
            do { files = try children(folder, directories: false) }
            catch {
                try Task.checkCancellation()
                skipped.append(folder)
                continue
            }
            for file in files where file.pathExtension == "jsonl" && !file.lastPathComponent.hasPrefix("agent-") {
                try Task.checkCancellation()
                let summary: Session
                do { summary = try summarize(file) }
                catch {
                    try Task.checkCancellation()
                    skipped.append(file)
                    continue
                }
                next[file] = summary
                var s = summary
                guard s.turns > 0 else { continue }
                if let meta = desktop[file.deletingPathExtension().lastPathComponent] {
                    if !meta.title.isEmpty { s.title = meta.title }
                    s.archived = meta.archived
                    s.accounts = meta.accounts
                }
                if s.title.isEmpty { s.title = String(s.firstPrompt.prefix(60)) }
                sessions.append(s)
            }
        }
        try Task.checkCancellation()
        cache = next
        return ScanResult(sessions:sessions.sorted { $0.end > $1.end }, skipped:skipped)
    }

    public func load(_ session: Session) throws -> [Message] {
        var entries = [JSON]()
        try read(session.id) { entries.append($0) }
        return try Claude.messages(entries)
    }

    private func read(_ file: URL, visit: (JSON) -> Void) throws {
        let values = try file.resourceValues(forKeys: [.isRegularFileKey,.isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { throw CocoaError(.fileReadNoPermission) }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var buffer = Data()
        func parse(_ line: Data) {
            if let row = try? JSONSerialization.jsonObject(with: line) as? JSON { visit(row) }
        }
        while let chunk = try handle.read(upToCount: 131072), !chunk.isEmpty {
            try Task.checkCancellation()
            let offset = buffer.endIndex
            buffer.append(chunk)
            var start = buffer.startIndex
            for i in offset..<buffer.endIndex where buffer[i] == 10 {
                parse(buffer[start..<i])
                start = i + 1
            }
            if start > buffer.startIndex { buffer = Data(buffer[start...]) }
        }
        if !buffer.isEmpty { parse(buffer) }
    }
}
