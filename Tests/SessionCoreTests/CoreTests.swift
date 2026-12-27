import AppKit

import Foundation
import SessionCore
import SessionUI

func branches() throws {
    let entries: [JSON] = [
        ["type":"user","uuid":"1","message":["content":"ask"]],
        ["type":"assistant","uuid":"2","parentUuid":"1","message":["id":"old","content":[["type":"text","text":"deleted"]]]],
        ["type":"assistant","uuid":"3","logicalParentUuid":"1","message":["id":"x","content":[["type":"tool_use","id":"t","name":"Read"]]]],
        ["type":"assistant","uuid":"4","parentUuid":"1","message":["id":"x","content":[["type":"text","text":"parallel"]]]],
        ["type":"user","uuid":"5","parentUuid":"4","message":["content":[["type":"tool_result","tool_use_id":"t","content":"ok"]]]]
    ]
    let items = try Claude.messages(entries)
    precondition(items.map(\.kind) == ["user","assistant"])
    precondition(items.last?.blocks.map(\.text) == ["ok","parallel"])
}

@MainActor func scan() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let project = root.appendingPathComponent("projects/project")
    let fm = FileManager.default
    try fm.createDirectory(at: project, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: root) }
    let file = project.appendingPathComponent("test.jsonl")
    let sample = #"{"uuid":"1","type":"user","message":{"content":"<system-reminder>hidden</system-reminder>hello"}}"#
    try Data((sample + "\n{").utf8).write(to: file)
    try fm.createSymbolicLink(at: project.appendingPathComponent("link.jsonl"), withDestinationURL: file)
    let store = SessionStore()
    let list = try await store.list(Source(root: root))
    precondition(list.map(\.title) == ["hello"])
    let messages = try await store.load(list[0])
    precondition(messages.map(\.kind) == ["system","user"])
    let transcript = Transcript()
    for message in messages {
        transcript.render(message, system: true, base: list[0].cwd)
    }
    let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 720, height: 600))
    view.textStorage?.setAttributedString(transcript.output)
    guard let container = view.textContainer, let layout = view.layoutManager else {
        preconditionFailure("Missing text layout")
    }
    layout.ensureLayout(for: container)
    precondition(view.string.contains("hello") && layout.usedRect(for: container).height > 0)
    try Data(sample.replacingOccurrences(of:"hello",with:"edited").utf8).write(to: file)
    let updated = try await store.list(Source(root: root))
    precondition(updated.map(\.title) == ["edited"])
}

@MainActor func conversation() throws {
    let parts: [JSON] = [
        ["type":"thinking","thinking":"internal"],
        ["type":"tool_use","name":"Read","input":["file_path":"main.swift"]],
        ["type":"tool_use","name":"Read","input":["file_path":"main.swift"]],
        ["type":"tool_use","name":"Bash","input":["command":"ls"]],
        ["type":"text","text":"## Title\\n\\nHello **world**"]
    ]
    let entries: [JSON] = [
        ["type":"user","uuid":"a","message":["content":"Question"]],
        ["type":"assistant","uuid":"b","parentUuid":"a","message":["content":parts]]
    ]
    let messages = try Claude.messages(entries)
    func render(_ open: Set<String>) -> String {
        let t = Transcript()
        t.expanded = open
        for m in messages { t.render(m,system:false,base:"") }
        return t.output.string
    }
    let closed = render([])
    precondition(closed.contains("查看了 1 个文件，运行了 1 条命令"))
    precondition(!closed.contains("internal") && closed.contains("Hello world"))
    let expanded = render(["groupb:assistant-0","b:assistant-0","b:assistant-1"])
    precondition(expanded.contains("internal") && expanded.contains("main.swift"))
}

@MainActor func fileLinkAppearance() throws {
    let table = """
    | 文件 |
    | --- |
    | [menubar/build.sh](menubar/build.sh) |
    | `windows/` |
    | [网站](https://example.com) |
    """
    let parts: [JSON] = [["type":"text","text":table]]
    let rows = try Claude.messages([["uuid":"m","type":"assistant","message":["content":parts]]])
    let t = Transcript()
    t.render(rows[0], system:false, base:"/demo")
    func attrs(_ label: String) -> [NSAttributedString.Key:Any] {
        let range = (t.output.string as NSString).range(of:label)
        precondition(range.location != NSNotFound)
        return t.output.attributes(at:range.location, effectiveRange:nil)
    }
    let file = attrs("menubar/build.sh"), code = attrs("windows/"), web = attrs("网站")
    precondition(file[.font] as? NSFont == code[.font] as? NSFont)
    precondition(file[.foregroundColor] as? NSColor == code[.foregroundColor] as? NSColor)
    let surface = NSAttributedString.Key("SessionViewer.surface")
    precondition(file[surface] as? String == "inline" && code[surface] as? String == "inline")
    precondition(file[.toolTip] as? String == "/demo/menubar/build.sh（点击复制路径）")
    precondition(file[.link] != nil && file[.cursor] != nil && code[.link] == nil)
    precondition(web[.link] != nil && web[surface] == nil)
}

func patterns() {
    for key in Highlight.rules.keys {
        precondition((Highlight.compiled[key] ?? nil) != nil, "Invalid pattern: \(key)")
    }
}

@main struct Checks {
    static func main() async throws {
        precondition(Transcript.filePath("sub/../a.swift#L4",base:"/tmp") == "/tmp/a.swift")
        precondition(Transcript.filePath("javascript:example",base:"/tmp") == nil)
        _ = NSApplication.shared
        try conversation()
        try fileLinkAppearance()
        try branches()
        try await scan()
        try await projectScan()
        readingHistory()
        patterns()
        print("Checks passed")
    }
}

func projectScan() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let source = Source(root: root)
    let fm = FileManager.default
    defer { try? fm.removeItem(at:root) }
    let store = SessionStore()
    do {
        _ = try await store.scan(source)
        preconditionFailure("A missing root should be reported")
    } catch is CocoaError {}
    for (i,path) in ["/work/tools", "/studio/tools", "/work/tools", "/work/other"].enumerated() {
        let folder = source.projects.appendingPathComponent("p\(i)")
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let row: JSON = ["uuid":"u","type":"user","cwd":path,"message":["content":"hello"]]
        try JSONSerialization.data(withJSONObject:row).write(to:folder.appendingPathComponent("a.jsonl"))
    }
    let broken = source.projects.appendingPathComponent("p0/broken.jsonl")
    try Data("not json".utf8).write(to:broken)
    let result = try await store.scan(source)
    precondition(result.skipped.map(\.lastPathComponent) == ["broken.jsonl"])
    precondition(result.sessions.count == 4)
    let groups = ProjectGroup.group(result.sessions)
    precondition(Set(groups.map(\.title)) == ["work/tools","studio/tools","other"])
    try fm.removeItem(at:broken)
    let next = try await store.scan(source)
    precondition(next.skipped.isEmpty && next.sessions.count == 4)
}

@MainActor func readingHistory() {
    let suite = "local.sessionviewer.checks." + UUID().uuidString
    let defaults = UserDefaults(suiteName:suite)!
    defer { defaults.removePersistentDomain(forName:suite) }
    let history = ReadingHistory(defaults:defaults)
    var position = ReadingPosition()
    position.messageID = "a:assistant"
    position.y = 720
    position.offset = -4
    position.expanded = ["groupa:assistant-0","a:assistant-1"]
    history["/backup/session.jsonl"] = position
    let restored = ReadingHistory(defaults:defaults)
    precondition(restored["/backup/session.jsonl"] == position)
    precondition(restored["/official/session.jsonl"] == ReadingPosition())
    for i in 1...100 { restored["/backup/\(i)"] = position }
    precondition(restored["/backup/session.jsonl"] == ReadingPosition())
    precondition(restored["/backup/100"] == position)
}
