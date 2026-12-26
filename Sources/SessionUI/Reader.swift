import SwiftUI
import SessionCore

struct Reader: NSViewRepresentable {
    let path: String
    let history: ReadingHistory
    let messages: [Message]
    let cwd: String
    let size: Double
    let system: Bool
    let find: Int
    let revision: UUID
    let columnWidth: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let view = ConversationTextView(frame:scroll.contentView.bounds)
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.maxSize = NSSize(width:CGFloat.greatestFiniteMagnitude,height:CGFloat.greatestFiniteMagnitude)
        view.textContainer?.widthTracksTextView = true
        view.textContainer?.lineFragmentPadding = 0
        view.backgroundColor = .paper
        scroll.backgroundColor = .paper
        scroll.documentView = view
        view.isEditable = false
        view.isSelectable = true
        view.usesFindBar = true
        view.isAutomaticLinkDetectionEnabled = false
        view.allowsUndo = false
        view.textContainerInset = NSSize(width: 22, height: 42)
        view.linkTextAttributes = [.cursor:NSCursor.pointingHand]
        view.delegate = context.coordinator
        context.coordinator.observe(view,scroll:scroll)
        context.coordinator.find = find
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NSTextView else { return }
        let state = context.coordinator
        if state.find != find {
            state.find = find
            view.window?.makeFirstResponder(view)
            let item = NSMenuItem()
            item.tag = NSTextFinder.Action.showFindInterface.rawValue
            view.performTextFinderAction(item)
        }
        let changed = state.reader?.path != path
        if changed || state.reader?.revision != revision || state.reader?.size != size ||
            state.reader?.system != system || state.reader?.columnWidth != columnWidth {
            state.save()
            state.reader = self
            if changed { state.position = history[path] }
            state.draw(view)
        }
    }

    static func dismantleNSView(_ nsView: NSScrollView, coordinator: Coordinator) {
        coordinator.save()
        coordinator.job?.cancel()
        NotificationCenter.default.removeObserver(coordinator)
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        weak var view: NSTextView?
        var reader: Reader?
        var transcript = Transcript()
        var position = ReadingPosition()
        var find = 0
        var job: Task<Void,Never>?
        private var restoring = false

        func observe(_ view: NSTextView, scroll: NSScrollView) {
            self.view = view
            let center = NotificationCenter.default
            center.addObserver(self, selector:#selector(save), name:NSApplication.willTerminateNotification, object:nil)
            center.addObserver(self, selector:#selector(save), name:NSScrollView.didEndLiveScrollNotification, object:scroll)
            center.addObserver(self, selector:#selector(windowClosing), name:NSWindow.willCloseNotification, object:nil)
        }

        @objc private func windowClosing(_ event: Notification) {
            if let window = event.object as? NSWindow, window === view?.window { save() }
        }

        private func messageTop(_ start: Int, in view: NSTextView) -> CGFloat? {
            guard let manager = view.layoutManager, start < (view.textStorage?.length ?? 0) else { return nil }
            let glyph = manager.glyphIndexForCharacter(at:start)
            return manager.lineFragmentRect(forGlyphAt:glyph,effectiveRange:nil).minY + view.textContainerOrigin.y
        }

        @objc func save() {
            guard !restoring, let reader, let view, view.visibleRect.height > 0,
                  let manager = view.layoutManager, let container = view.textContainer,
                  !transcript.anchors.isEmpty else { return }
            position.y = max(0,view.visibleRect.minY)
            position.messageID = nil
            position.offset = 0
            if position.y > 0 {
                let point = NSPoint(x:0,y:max(0,position.y - view.textContainerOrigin.y))
                let glyph = manager.glyphIndex(for:point,in:container)
                if glyph < manager.numberOfGlyphs {
                    let index = manager.characterIndexForGlyph(at:glyph)
                    if let anchor = transcript.anchors.last(where:{ $0.start <= index }),
                       let top = messageTop(anchor.start,in:view) {
                        position.messageID = anchor.id
                        position.offset = position.y - top
                    }
                }
            }
            reader.history[reader.path] = position
        }

        private func restore(_ view: NSTextView) {
            guard let container = view.textContainer, let manager = view.layoutManager else { return }
            manager.ensureLayout(for:container)
            view.sizeToFit()
            var y = position.y
            if let id = position.messageID, let anchor = transcript.anchors.first(where:{ $0.id == id }),
               let top = messageTop(anchor.start,in:view) {
                y = top + position.offset
            }
            view.scroll(NSPoint(x:0,y:max(0,y)))
        }

        func draw(_ view: NSTextView) {
            guard let reader, let storage = view.textStorage else { return }
            job?.cancel()
            restoring = true
            let t = Transcript()
            t.size = reader.size
            t.expanded = position.expanded
            t.width = max(200, reader.columnWidth-44)
            // Keep the old text and its actions paired until the replacement is ready.
            // A first visit can stream from the top; restoring a position must not flash the top.
            let stream = storage.length == 0 && position.y == 0
            job = Task { [weak self] in
                var start = 0
                var clock = Date()
                for (i,message) in reader.messages.enumerated() {
                    guard !Task.isCancelled else { return }
                    t.render(message,system:reader.system,base:reader.cwd)
                    let finished = i == reader.messages.count-1
                    if finished { t.finish() }
                    if finished || Date().timeIntervalSince(clock) > 0.018 {
                        if stream || finished {
                            guard let self else { return }
                            self.transcript = t
                            let part = t.output.attributedSubstring(from:NSRange(location:start,length:t.output.length-start))
                            if start == 0 { storage.setAttributedString(part) } else { storage.append(part) }
                            if start == 0 { self.restore(view) }
                            self.restoring = false
                            start = t.output.length
                        }
                        await Task.yield()
                        clock = Date()
                    }
                }
            }
        }

        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            guard let id = Int(String(describing:link).dropFirst(7)), transcript.actions.indices.contains(id) else { return true }
            switch transcript.actions[id] {
            case .fold(let key):
                if !position.expanded.insert(key).inserted { position.expanded.remove(key) }
                save()
                draw(textView)
            case .copy(let text):
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text,forType:.string)
                textView.showFindIndicator(for: (textView.string as NSString).lineRange(for: NSRange(location:charIndex,length:0)))
            case .open(let url): NSWorkspace.shared.open(url)
            case let .inspect(raw,language):
                let scroll = NSTextView.scrollableTextView()
                scroll.hasHorizontalScroller = true
                let code = scroll.documentView as! NSTextView
                code.isEditable = false
                code.isHorizontallyResizable = true
                code.textContainerInset = NSSize(width:16,height:16)
                code.textContainer?.widthTracksTextView = false
                code.textContainer?.containerSize = NSSize(width:CGFloat.greatestFiniteMagnitude,height:CGFloat.greatestFiniteMagnitude)
                let value = NSMutableAttributedString(string:raw,attributes:[.font:transcript.mono,.foregroundColor:NSColor.labelColor])
                Highlight.apply(value,language:language)
                code.textStorage?.setAttributedString(value)
                let window = NSWindow(contentRect:NSRect(x:0,y:0,width:760,height:480),
                                      styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
                window.title = language.isEmpty ? "原始文本" : language
                window.contentView = scroll
                window.center()
                window.makeKeyAndOrderFront(nil)
            }
            return true
        }
    }
}
