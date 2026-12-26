import Foundation

public struct Source: Sendable {
    public let projects, index: URL

    public init(root: URL) {
        projects = root.lastPathComponent == "projects" ? root : root.appendingPathComponent("projects")
        index = projects.deletingLastPathComponent().appendingPathComponent("claude-code-sessions")
    }

    public static var official: Source {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let config = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"] ?? ""
        return Source(projects: (config.isEmpty ? home.appendingPathComponent(".claude") :
            URL(fileURLWithPath: (config as NSString).expandingTildeInPath)).appendingPathComponent("projects"),
            index: home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions"))
    }

    private init(projects: URL, index: URL) {
        self.projects = projects
        self.index = index
    }
}

public struct Session: Identifiable, Sendable {
    public let id: URL
    public internal(set) var title = "", firstPrompt = "", cwd = "", start = "", end = "", model = ""
    public internal(set) var turns = 0, archived = false, accounts: [String] = []
    package var modified = Date.distantPast
    package var byteCount = 0
    public var projectID: String {
        if cwd.contains("/scratch-workspaces/") { return "scratch" }
        if cwd.isEmpty { return "project:" + id.deletingLastPathComponent().path }
        return "cwd:" + cwd
    }
    public var folder: String {
        if cwd.contains("/scratch-workspaces/") { return "没有项目文件夹" }
        return cwd.isEmpty ? id.deletingLastPathComponent().lastPathComponent : (cwd as NSString).lastPathComponent
    }
}

public struct Block: Sendable {
    public enum Kind: String, Sendable { case user, text, thinking, tool, system, compact }
    public let kind: Kind
    public var text = "", label = "", input = "", language = "", images: [String] = []
    public var failed = false
}
public struct Message: Sendable {
    package let id: String
    public let kind, ts, model, cwd: String
    public var blocks: [Block]
}

package typealias JSON = [String: Any]
extension Dictionary where Key == String, Value == Any {
    func string(_ key: String) -> String { self[key] as? String ?? "" }
    func flag(_ key: String) -> Bool { self[key] as? Bool == true }
    func object(_ key: String) -> JSON { self[key] as? JSON ?? [:] }
    var message: JSON { object("message") }
    var type: String { string("type") }
    var content: [JSON] { self["content"] as? [JSON] ?? [] }
    var raw: String {
        self["content"] as? String ?? content.filter { $0.type == "text" }.map { $0.string("text") }.joined(separator: "\n\n")
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    func tags(_ tag: String) -> [String] {
        guard contains("<" + tag + ">") else { return [] }
        let re = try! NSRegularExpression(pattern: "(?s)<" + tag + ">(.*?)</" + tag + ">")
        return re.matches(in: self, range: NSRange(startIndex..., in: self)).map {
            (self as NSString).substring(with: $0.range(at: 1))
        }
    }
    var clean: String {
        if let cmd = tags("command-name").first {
            return (cmd.trimmed + " " + (tags("command-args").first ?? "").trimmed).trimmed
        }
        return replacingOccurrences(of: "(?s)<system-reminder>.*?</system-reminder>", with: "", options: .regularExpression).trimmed
    }
}

extension Dictionary where Key == String, Value == Any {
    var prompt: String {
        if flag("isMeta") || flag("isCompactSummary") { return "" }
        if let text = message["content"] as? String { return text.clean }
        return message.content.filter { $0.type == "text" }.map { $0.string("text").clean }
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
}
