import AppKit
import Markdown
import SessionCore

enum ReaderAction {
    case fold(String), copy(String), open(URL), inspect(String, String)
}

// A single text storage preserves selection across messages, Markdown and code.
package final class Transcript {
    package init() {}
    package let output = NSMutableAttributedString()
    private(set) var anchors: [(id:String, start:Int)] = []
    var actions = [ReaderAction]()
    package var expanded = Set<String>()
    var size: CGFloat = 15
    var cwd = ""
    var width: CGFloat = 680
    var body: NSFont { .systemFont(ofSize:size+0.5) }
    var mono: NSFont { .monospacedSystemFont(ofSize: size - 2, weight: .regular) }

    func put(_ text: String, font: NSFont? = nil, color: NSColor = .ink,
             background: NSColor? = nil, action: ReaderAction? = nil, hint: String? = nil) {
        var attrs: [NSAttributedString.Key:Any] = [.font: font ?? body, .foregroundColor: color]
        if let background { attrs[.backgroundColor] = background }
        if let action {
            attrs[.link] = "viewer:\(actions.count)"
            attrs[.cursor] = NSCursor.pointingHand
            actions.append(action)
        }
        if let hint { attrs[.toolTip] = hint }
        output.append(NSAttributedString(string: text, attributes: attrs))
    }

    func paragraph(_ start: Int, indent: CGFloat = 0, after: CGFloat = 9, before: CGFloat = 0,
                   block: NSTextBlock? = nil, trailing: CGFloat = 0) {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 5
        style.tailIndent = -trailing
        style.paragraphSpacing = after
        style.paragraphSpacingBefore = before
        style.headIndent = indent
        style.firstLineHeadIndent = indent
        if let block { style.textBlocks = [block] }
        output.addAttribute(.paragraphStyle, value: style, range: NSRange(location: start, length: output.length-start))
    }

    func caption(_ label: String, action: ReaderAction? = nil, failed: Bool = false) {
        let start = output.length
        put(label, font: .systemFont(ofSize: size-2, weight: .medium),
            color: failed ? .failureInk : .detailInk, action: action)
        put("\n")
        paragraph(start, after: 12, before: 3)
    }

    private func icon(_ name: String, label: String, action: ReaderAction) {
        let attachment = NSTextAttachment()
        let image = NSImage(systemSymbolName:name, accessibilityDescription:label)?
            .withSymbolConfiguration(.init(pointSize:13,weight:.regular))?
            .withSymbolConfiguration(.init(paletteColors:[.secondaryLabelColor]))
        attachment.attachmentCell = NSTextAttachmentCell(imageCell:image)
        let icon = NSMutableAttributedString(attachment:attachment)
        icon.addAttributes([.link:"viewer:\(actions.count)",.toolTip:label,.cursor:NSCursor.pointingHand],
                           range:NSRange(location:0,length:1))
        actions.append(action)
        output.append(icon)
    }

    private func user(_ text: String, time: String) {
        guard !text.isEmpty else { return }
        if output.length == 0 { spacer(12) }
        let start = output.length
        let content = text.trimmingCharacters(in:.newlines)
        let font = NSFont.systemFont(ofSize:size)
        put(content + "\n",font:font,hint:time)
        let style = NSMutableParagraphStyle()
        // Anchor the bubble to the right, but align wrapped lines to the same left edge.
        let available = width*0.82 - 15
        let measured = (content as NSString).boundingRect(
            with:NSSize(width:available,height:.greatestFiniteMagnitude),
            options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:font])
        style.alignment = .left
        style.tailIndent = -15
        style.headIndent = max(width*0.18, width-16-ceil(measured.width))
        style.firstLineHeadIndent = style.headIndent
        style.lineSpacing = 3
        let range = NSRange(location:start,length:output.length-start)
        output.addAttributes([.paragraphStyle:style,.surface:"user\(start)"],range:range)
        spacer(34)
    }

    private func spacer(_ amount: CGFloat) {
        let start = output.length
        put("\n",font:.systemFont(ofSize:1))
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = amount
        style.maximumLineHeight = amount
        output.addAttribute(.paragraphStyle,value:style,range:NSRange(location:start,length:1))
    }

    package static func summary(_ blocks: [Block]) -> String {
        let tools = blocks.filter { $0.kind == .tool }
        let reads = tools.filter { $0.label.split(separator:" ").first == "Read" }
        let files = Set(reads.compactMap { block -> String? in
            let input = try? JSONSerialization.jsonObject(with:Data(block.input.utf8)) as? [String:Any]
            return input?["file_path"] as? String
        })
        let commands = tools.filter { $0.label.split(separator:" ").first == "Bash" }.count
        let other = tools.count - reads.count - commands
        var parts = [String]()
        if !files.isEmpty { parts.append("查看了 \(files.count) 个文件") }
        else if !reads.isEmpty { parts.append("读取了 \(reads.count) 次文件") }
        if commands > 0 { parts.append("运行了 \(commands) 条命令") }
        if other > 0 { parts.append("调用了 \(other) 次工具") }
        if tools.contains(where:\.failed) { parts.append("有错误") }
        return parts.isEmpty ? "思考过程" : parts.joined(separator:"，")
    }

    private func details(_ b: Block, key: String) {
        let visible = expanded.contains(key)
        caption((visible ? "⌄  " : "›  ") + b.label, action:.fold(key),failed:b.failed)
        guard visible else { return }
        if b.kind == .compact { markdown(b.text) }
        else {
            if !b.input.isEmpty { code(b.input,"json",key:key+"in") }
            if !b.text.isEmpty { code(b.text,b.language,key:key+"out") }
        }
        pictures(b)
    }

    private func pictures(_ b: Block) {
        for raw in b.images {
            guard let bytes = Data(base64Encoded: raw), let image = NSImage(data: bytes),
                  image.size.width > 0, image.size.height > 0 else { continue }
            let attachment = NSTextAttachment()
            let scale = min(1,width/image.size.width,500/image.size.height)
            image.size = NSSize(width:image.size.width*scale,height:image.size.height*scale)
            attachment.attachmentCell = NSTextAttachmentCell(imageCell:image)
            output.append(NSAttributedString(attachment:attachment))
            put("\n")
        }
    }

    package func render(_ message: Message, system: Bool, base: String) {
        let messageStart = output.length
        cwd = message.cwd.isEmpty ? base : message.cwd
        let time = localTimestamp(message.ts)
        let visible = message.blocks.indices.filter { system || message.blocks[$0].kind != .system }
        var cursor = 0
        var reply = [String]()
        while cursor < visible.count {
            let i = visible[cursor]
            let b = message.blocks[i]
            let key = "\(message.id)-\(i)"
            cursor += 1
            switch b.kind {
            case .text:
                markdown(b.text)
                reply.append(b.text)
            case .user:
                user(b.text,time:time)
                pictures(b)
            case .thinking,.tool:
                let first = cursor-1
                while cursor < visible.count && [.tool,.thinking].contains(message.blocks[visible[cursor]].kind) {
                    cursor += 1
                }
                let group = visible[first..<cursor]
                if group.count == 1 { details(b,key:key); continue }
                let blocks = group.map { message.blocks[$0] }
                let open = expanded.contains("group"+key)
                caption(Self.summary(blocks) + (open ? "   ⌄" : "   ›"),
                        action:.fold("group"+key),failed:blocks.contains(where:\.failed))
                if open {
                    for j in group { details(message.blocks[j],key:"\(message.id)-\(j)") }
                }
            default:
                details(b,key:key)
            }
        }
        if !reply.isEmpty {
            let start = output.length
            icon("doc.on.doc",label:"复制回复 · \(time) \(message.model)",action:.copy(reply.joined(separator:"\n\n")))
            put("\n")
            paragraph(start,after:24,before:2)
        }
        if output.length > messageStart { anchors.append((message.id,messageStart)) }
    }

    func finish() {
        let mark = NSTextAttachment()
        let image = NSImage(size:NSSize(width:18,height:18),flipped:false) { _ in
            NSColor.endMark.setFill()
            for i in 0..<12 {
                let ray = NSBezierPath(roundedRect:NSRect(x:8.15,y:9,width:1.7,height:i % 3 == 1 ? 7 : 8.7),
                                       xRadius:0.7,yRadius:0.7)
                let rotate = NSAffineTransform()
                rotate.translateX(by:9,yBy:9)
                rotate.rotate(byDegrees:CGFloat(i*30+8))
                rotate.translateX(by:-9,yBy:-9)
                ray.transform(using:rotate as AffineTransform)
                ray.fill()
            }
            return true
        }
        mark.attachmentCell = NSTextAttachmentCell(imageCell:image)
        output.append(NSAttributedString(attachment:mark))
    }

    func code(_ raw: String, _ lang: String, key: String? = nil) {
        spacer(14)
        let start = output.length
        put(lang.isEmpty ? "文本" : lang,font:.systemFont(ofSize:size-3),color:.codeLabel,
            action:.inspect(raw,lang),hint:"原宽查看")
        put("\t",font:.systemFont(ofSize:12))
        icon("doc.on.doc",label:"复制代码",action:.copy(raw))
        put("\n")
        let header = NSMutableParagraphStyle()
        header.firstLineHeadIndent = 15
        header.tabStops = [NSTextTab(textAlignment:.right,location:width-18)]
        header.paragraphSpacing = 8
        output.addAttribute(.paragraphStyle,value:header,range:NSRange(location:start,length:output.length-start))
        let short = key.map { !expanded.contains($0) && raw.utf8.count > 4000 } ?? false
        let text = short ? String(raw.prefix(4000)) : raw
        let code = NSMutableAttributedString(string:text,attributes:[.font:mono,.foregroundColor:NSColor.ink])
        Highlight.apply(code,language:lang)
        let pos = output.length
        output.append(code)
        if !text.hasSuffix("\n") { put("\n") }
        paragraph(pos,indent:15,after:2,trailing:15)
        output.addAttribute(.surface,value:"code\(start)",range:NSRange(location:start,length:output.length-start))
        spacer(22)
        if let key, short, text != raw { caption("显示全部",action:.fold(key)) }
    }

    func markdown(_ raw: String) {
        for child in Document(parsing: raw).children { block(child) }
    }

    private func block(_ node: Markup, depth: Int = 0, prefix: String = "") {
        let start = output.length
        let indent = CGFloat(depth)*16
        switch node {
        case let c as CodeBlock:
            code(c.code, c.language ?? "")
        case let table as Markdown.Table:
            drawTable(table)
        case let h as Heading:
            inline(h, font: .systemFont(ofSize: size + CGFloat(max(1, 7-h.level*2)), weight: .semibold))
            put("\n")
            paragraph(start, indent: indent, before: 9)
        case is UnorderedList, is OrderedList:
            let first = Int((node as? OrderedList)?.startIndex ?? 1)
            for (i,item) in node.children.enumerated() {
                for (j,part) in item.children.enumerated() {
                    block(part, depth: depth+1, prefix: j > 0 ? "" : node is OrderedList ? "\(first+i).  " : "•  ")
                }
            }
            if depth == 0 { spacer(6) }
        case is BlockQuote:
            for child in node.children { block(child,depth: depth+1,prefix:"┃  ") }
        case is ThematicBreak: caption("──────────────────────")
        default:
            put(prefix, color: .secondaryLabelColor)
            inline(node, font: body)
            put("\n")
            paragraph(start, indent: indent, after: depth == 0 ? 10 : 6)
        }
    }

    private func drawTable(_ table: Markdown.Table) {
        let grid = NSTextTable()
        grid.numberOfColumns = max(1,table.maxColumnCount)
        grid.collapsesBorders = true
        let rows: [Markup] = [table.head] + Array(table.body.children)
        for (r,row) in rows.enumerated() {
            for (c,cell) in row.children.enumerated() {
                let box = NSTextTableBlock(table: grid, startingRow: r, rowSpan: 1, startingColumn: c, columnSpan: 1)
                box.setWidth(6, type: .absoluteValueType, for: .padding)
                box.setWidth(0.5, type: .absoluteValueType, for: .border)
                box.setBorderColor(.tableBorder)
                if r == 0 { box.backgroundColor = .tableHeader }
                let start = output.length
                inline(cell, font: .systemFont(ofSize: size-1, weight: r == 0 ? .semibold : .regular))
                put("\n")
                paragraph(start, after: 0, block: box)
            }
        }
        put("\n", font: .systemFont(ofSize: 5))
    }

    private func inlineCode(_ text: String, filePath: String? = nil) {
        let start = output.length
        put(text, font: mono, color: .coral, action: filePath.map(ReaderAction.copy),
            hint: filePath.map { $0 + "（点击复制路径）" })
        output.addAttribute(.surface, value: "inline", range: NSRange(location: start, length: output.length - start))
    }

    private static let webLinks = try! NSRegularExpression(pattern: #"https?://[^\s<>)），。]+"#)
    private func inline(_ node: Markup, font: NSFont) {
        var next = font
        let start = output.length
        switch node {
        case let text as Markdown.Text:
            let value = text.string as NSString
            var cursor = 0
            for match in Self.webLinks.matches(in:text.string,range:NSRange(location:0,length:value.length)) {
                let urlText = value.substring(with:match.range)
                guard let url = URL(string:urlText) else { continue }
                put(value.substring(with:NSRange(location:cursor,length:match.range.location-cursor)),font:font)
                put(urlText,font:font,color:.webLink,action:.open(url))
                cursor = NSMaxRange(match.range)
            }
            put(value.substring(from:cursor),font:font)
            return
        case let code as InlineCode:
            inlineCode(code.code)
            return
        case is SoftBreak, is LineBreak: put("\n"); return
        case let html as InlineHTML: put(html.rawHTML, font:font); return
        case let html as HTMLBlock: put(html.rawHTML, font:font); return
        case is Strong: next = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
        case is Emphasis: next = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
        case let link as Markdown.Link:
            let target = link.destination ?? ""
            if let url = URL(string: target), ["https","http"].contains(url.scheme?.lowercased() ?? "") {
                put(link.plainText, font: font, color: .webLink, action: .open(url))
            } else if let path = Self.filePath(target, base: cwd) {
                inlineCode(link.plainText, filePath: path)
            } else { put(link.format(), font:font) }
            return
        default: break
        }
        for child in node.children { inline(child,font:next) }
        if node is Strikethrough {
            output.addAttribute(.strikethroughStyle, value: 1, range: NSRange(location:start,length:output.length-start))
        }
    }

    package static func filePath(_ target: String, base: String) -> String? {
        let path = (target.removingPercentEncoding ?? target).replacingOccurrences(
            of: #"(?::\d+(?:[-:]\d+)?|#L\d+(?:-L?\d+)?)$"#, with: "", options: .regularExpression)
        guard !path.isEmpty, !path.hasPrefix("#"),
              path.range(of: #"^[a-zA-Z][\w+.-]*:"#,options:.regularExpression) == nil else { return nil }
        if path.hasPrefix("/") || path.hasPrefix("~") || base.isEmpty { return path }
        return URL(fileURLWithPath: base).appendingPathComponent(path).standardizedFileURL.path
    }
}

func localTimestamp(_ value: String) -> String {
    let precise = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    guard let date = (try? precise.parse(value)) ?? (try? Date.ISO8601FormatStyle().parse(value)) else { return value }
    return date.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits).hour().minute())
}
