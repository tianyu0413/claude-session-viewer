import Foundation

package enum Claude {
    // Parallel tool calls share a message id, but only one UUID may be on the parent chain.
    static func branch(_ rows: [JSON]) -> [JSON] {
        var parents = [String: String]()
        var leaf = ""
        for row in rows {
            let id = row.string("uuid")
            guard !id.isEmpty else { continue }
            let parent = row.string("parentUuid")
            parents[id] = parent.isEmpty ? row.string("logicalParentUuid") : parent
            if ["user","assistant"].contains(row.type), !row.flag("isSidechain") { leaf = id }
        }
        var chain = Set<String>()
        while !leaf.isEmpty && chain.insert(leaf).inserted { leaf = parents[leaf] ?? "" }
        let ids = Set(rows.compactMap { row -> String? in
            guard row.type == "assistant", chain.contains(row.string("uuid")) else { return nil }
            return row.message["id"] as? String
        })
        return rows.filter { chain.contains($0.string("uuid")) ||
            ($0.type == "assistant" && !$0.flag("isSidechain") && ids.contains($0.message.string("id"))) }
    }

    static func images(_ parts: [JSON]) -> [String] {
        parts.compactMap {
            let source = $0.object("source")
            guard $0.type == "image", source.type == "base64",
                  ["image/png","image/jpeg","image/gif","image/webp"].contains(source.string("media_type")) else { return nil }
            return source["data"] as? String
        }
    }

    static func tool(_ part: JSON, result: JSON) -> Block {
        let input = part.object("input")
        let name = part.string("name")
        let detail = ["description","command","file_path","path","query","url","pattern","prompt","skill","title"]
            .lazy.map { input.string($0) }.first { !$0.isEmpty } ?? ""
        let label = name + (detail.isEmpty ? "" : "   " + String(detail.prefix(120).prefix { !$0.isNewline }))
        let data = try? JSONSerialization.data(withJSONObject: input, options: [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes])
        let text = result["content"] as? String ?? result.content.compactMap { b -> String? in
            if b.type == "text" { return b.string("text") }
            if b.type == "tool_reference" { return "[已加载工具] " + b.string("tool_name") }
            return nil
        }.joined(separator: "\n")
        let language = name == "Bash" ? "bash" : (input.string("file_path") as NSString).pathExtension
        return Block(kind: .tool, text: text, label: label, input: String(decoding: data ?? Data(), as: UTF8.self),
                     language: language, images: images(result.content), failed: result.flag("is_error"))
    }

    package static func messages(_ rows: [JSON]) throws -> [Message] {
        var results = [String: JSON]()
        for row in rows where row.type == "user" {
            for b in row.message.content where b.type == "tool_result" { results[b.string("tool_use_id")] = b }
        }
        var items = [Message]()
        for row in branch(rows) {
            try Task.checkCancellation()
            let msg = row.message
            func add(_ block: Block, grouped: Bool = false) {
                if grouped && items.last?.kind == "assistant" {
                    items[items.count - 1].blocks.append(block)
                } else {
                    let kind = grouped && block.kind != .system ? "assistant" : block.kind.rawValue
                    items.append(Message(id:row.string("uuid") + ":" + kind, kind:kind,
                        ts: row.string("timestamp"), model: msg.string("model"), cwd: row.string("cwd"), blocks: [block]))
                }
            }
            switch row.type {
            case "assistant":
                for b in msg.content {
                    switch b.type {
                    case "text" where !b.string("text").trimmed.isEmpty:
                        add(Block(kind: .text, text: b.string("text")), grouped: true)
                    case "thinking","redacted_thinking":
                        let ms = (row["thinkingDurationMs"] as? Double).map { String(format: "  %.1f 秒", $0/1000) } ?? ""
                        add(Block(kind: .thinking, text: b.string("thinking"), label: "思考过程" + ms), grouped: true)
                    case "tool_use","server_tool_use":
                        add(tool(b, result: results[b.string("id")] ?? [:]), grouped: true)
                    default: break
                    }
                }
            case "user":
                let raw = msg.raw
                if row.flag("isCompactSummary") {
                    add(Block(kind: .compact, text: raw.clean, label: "之前的对话已压缩 · 查看摘要"))
                } else if let output = (raw.tags("local-command-stdout") + raw.tags("local-command-stderr")).first {
                    add(Block(kind: .system, text: output.trimmed, label: "命令输出"))
                } else {
                    let attachments = images(msg.content)
                    let prompt = row.prompt
                    if !prompt.isEmpty || !attachments.isEmpty {
                        let reminders = raw.tags("system-reminder").map { "<system-reminder>" + $0 + "</system-reminder>" }
                        if !reminders.isEmpty {
                            add(Block(kind: .system, text: reminders.joined(separator: "\n\n"), label: "注入的上下文"))
                        }
                        add(Block(kind: .user, text: prompt, images: attachments))
                    } else if row.flag("isMeta"), !raw.trimmed.isEmpty {
                        add(Block(kind: .system, text: raw.trimmed, label: "元消息"), grouped: true)
                    }
                }
            case "attachment":
                let text = (row["rendered"] as? [JSON] ?? []).map { $0.string("content") }.joined(separator: "\n\n")
                if !text.trimmed.isEmpty {
                    add(Block(kind: .system, text: text, label: row.object("attachment")["type"] as? String ?? "附件"), grouped: true)
                }
            default: break
            }
        }
        return items
    }
}
