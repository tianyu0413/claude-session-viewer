import SwiftUI
import SessionCore

@MainActor @Observable public final class ViewerModel {
    public var focusSearch = 0
    public var find = 0
    public var sidebarVisible = true
    var back = [URL]()
    var forward = [URL]()
    var list = [Session]()
    var selection: URL?
    var messages = [Message]()
    var revision = UUID()
    var scanning = false
    var loading = false
    var error = ""
    var skipped = [URL]()
    let history = ReadingHistory()
    var collapsed = Set<String>() {
        didSet {
            guard let root = source?.projects.path, oldValue != collapsed else { return }
            var saved = UserDefaults.standard.dictionary(forKey:"collapsedProjects") ?? [:]
            saved[root] = Array(collapsed)
            UserDefaults.standard.set(saved,forKey:"collapsedProjects")
        }
    }
    private var loaded: Session?
    private let store = SessionStore()
    private var scanTask: Task<Void,Never>?
    private var loadTask: Task<Void,Never>?
    private var source: Source?
    var current: Session? { list.first { $0.id == selection } }

    public init() {}

    public func refresh() {
        if let source { scan(source) }
    }

    func scan(_ next: Source) {
        let changed = source?.projects != next.projects
        source = next
        scanTask?.cancel()
        loadTask?.cancel()
        loading = false
        if changed {
            let saved = UserDefaults.standard.dictionary(forKey:"collapsedProjects")
            collapsed = Set(saved?[next.projects.path] as? [String] ?? [])
            loaded = nil
            back.removeAll()
            forward.removeAll()
            list = []
            skipped = []
            messages = []
            selection = nil
        }
        scanning = true
        error = ""
        scanTask = Task {
            do {
                let result = try await store.scan(next)
                try Task.checkCancellation()
                let items = result.sessions
                skipped = result.skipped
                list = items
                let valid = Set(items.map(\.id))
                back.removeAll { !valid.contains($0) }
                forward.removeAll { !valid.contains($0) }
                let saved = UserDefaults.standard.dictionary(forKey:"sourceSelections")
                let path = saved?[next.projects.path] as? String ?? UserDefaults.standard.string(forKey:"lastSession")
                let wanted = selection?.path ?? path
                let match = items.first { $0.id.path == wanted }
                if let match, let loaded, loaded.id == match.id, loaded.modified == match.modified,
                   loaded.byteCount == match.byteCount, !messages.isEmpty {
                    // No content change. Keep the native view, selection, find bar and scroll position.
                    scanning = false
                    return
                }
                select(match?.id,record:false)
            } catch {
                guard !Task.isCancelled else { return }
                self.error = "无法读取目录\n" + next.projects.path + "\n" + error.localizedDescription
            }
            scanning = false
        }
    }

    func navigate(_ step:Int) {
        guard let next = (step < 0 ? back.popLast() : forward.popLast()) else { return }
        if let selection {
            if step < 0 { forward.append(selection) } else { back.append(selection) }
        }
        select(next,record:false)
    }

    func select(_ url: URL?,record:Bool = true) {
        if record, let selection, url != nil, url != selection {
            back.append(selection)
            forward.removeAll()
        }
        loadTask?.cancel()
        if selection != url || url == nil {
            messages = []
            loaded = nil
        }
        selection = url
        loading = false
        guard let session = current else { return }
        error = ""
        loading = messages.isEmpty
        if let root = source?.projects.path {
            var saved = UserDefaults.standard.dictionary(forKey:"sourceSelections") ?? [:]
            if saved[root] as? String != session.id.path {
                saved[root] = session.id.path
                UserDefaults.standard.set(saved,forKey:"sourceSelections")
            }
        }
        if UserDefaults.standard.string(forKey:"lastSession") != session.id.path {
            UserDefaults.standard.set(session.id.path,forKey:"lastSession")
        }
        loadTask = Task {
            do {
                let rows = try await store.load(session)
                try Task.checkCancellation()
                loaded = session
                messages = rows
                revision = UUID()
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            loading = false
        }
    }
}

public struct Viewer: View {
    private let model: ViewerModel
    @AppStorage("source") private var source = "official"
    @AppStorage("custom") private var custom = ""
    @AppStorage("backup") private var backup = ""
    @AppStorage("showArchived") private var archived = false
    @AppStorage("showSystem") private var system = false
    @AppStorage("fontSize") private var size = 15.0
    @State private var query = ""
    @State private var info = false
    @State private var searching = false
    @State private var hovered: URL?
    @State private var dragStart: CGFloat?
    @AppStorage("sidebarWidth") private var sidebarWidth = 238.0
    @FocusState private var focused: Bool

    public init(model: ViewerModel) { self.model = model }

    private var filtered: [Session] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return model.list.filter {
            (archived || !$0.archived) && (q.isEmpty || [$0.title,$0.firstPrompt,$0.cwd].contains { $0.localizedCaseInsensitiveContains(q) })
        }
    }

    private func choose(_ key: String) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.message = "选择包含 projects 的目录，或直接选择 projects 文件夹"
        panel.prompt = "选择目录"
        if panel.runModal() == .OK, let url = panel.url {
            if key == "backup" { backup = url.path } else { custom = url.path }
            source = key
        }
    }

    private var backupURL: URL {
        if !backup.isEmpty { return URL(fileURLWithPath: backup) }
        return Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("session")
    }

    private func scan() {
        query = ""
        switch source {
        case "backup":
            model.scan(Source(root:backupURL))
        case "custom": model.scan(Source(root:URL(fileURLWithPath:custom)))
        default: model.scan(.official)
        }
    }

    private var sources: some View {
        Menu {
            Button("官方目录") { source = "official" }
            Button("本地备份") {
                if FileManager.default.fileExists(atPath: Source(root:backupURL).projects.path) {
                    source = "backup"
                } else { choose("backup") }
            }
            if !custom.isEmpty { Button("自定义 · " + (custom as NSString).lastPathComponent) { source = "custom" } }
            Divider()
            Button("选择备份目录…") { choose("backup") }
            Button("选择自定义目录…") { choose("custom") }
        } label: {
            Label(source == "official" ? "官方目录" : source == "backup" ? "本地备份" : "自定义目录",
                  systemImage: source == "backup" ? "tray.and.arrow.down" : "folder")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private func search() {
        model.sidebarVisible = true
        searching = true
        DispatchQueue.main.async { focused = true }
    }

    @Environment(\.colorScheme) private var appearance
    private var theme: Theme { Theme(appearance:appearance) }

    private func mode(_ title:String, _ icon:String, active:Bool = false) -> some View {
        HStack(spacing:5) {
            Image(systemName:icon)
            Text(title)
        }
        .font(.system(size:12.5,weight:.medium))
        .frame(maxWidth:.infinity,minHeight:29)
        .background(active ? theme.modeFill : .clear,in:RoundedRectangle(cornerRadius:8))
        .foregroundStyle(active ? Color.primary : Color.secondary)
        .help(active ? "Claude Code 会话" : "暂不支持读取" + title + "记录")
    }

    private var searchField: some View {
        HStack(spacing:10) {
            Image(systemName:"magnifyingglass")
            if searching || !query.isEmpty {
                TextField("搜索会话",text:$query).textFieldStyle(.plain).focused($focused)
                    .onExitCommand { query = ""; searching = false }
                Button { query = ""; searching = false } label: {
                    Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary)
                }
            } else {
                Text("搜索会话")
                Spacer()
            }
        }
        .padding(.horizontal,10).frame(height:32)
        .background(searching ? Theme.searchFill : .clear,in:RoundedRectangle(cornerRadius:7))
        .contentShape(Rectangle())
        .onTapGesture { if !searching { search() } }
    }

    private func row(_ session:Session) -> some View {
        Button { model.select(session.id) } label: {
            HStack(spacing:10) {
                Image(systemName:session.archived ? "archivebox" : "circle")
                    .font(.system(size:11,weight:.light)).foregroundStyle(.secondary)
                Text(session.title).lineLimit(1).truncationMode(.tail)
                Spacer(minLength:0)
            }
            .padding(.horizontal,10).frame(height:28)
            .background(model.selection == session.id ? theme.activeFill : hovered == session.id ? theme.hoverFill : .clear,
                        in:RoundedRectangle(cornerRadius:7))
            .contentShape(Rectangle())
        }
        .padding(.leading,25)
        .accessibilityAddTraits(model.selection == session.id ? .isSelected : [])
        .onHover { over in
            if over { hovered = session.id } else if hovered == session.id { hovered = nil }
        }
        .help("\(localTimestamp(session.end)) · \(session.turns) 轮\n\(session.firstPrompt)")
        .contextMenu {
            Button("复制记录路径") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(session.id.path,forType:.string)
            }
            Button("在访达中显示") { NSWorkspace.shared.activateFileViewerSelecting([session.id]) }
        }
    }

    private var sessions: some View {
        let items = filtered
        let groups = ProjectGroup.group(items)
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment:.leading,spacing:1) {
                    ForEach(groups) { group in
                        let name = group.id
                        let closed = model.collapsed.contains(name) && query.isEmpty
                        Button {
                            if !model.collapsed.insert(name).inserted { model.collapsed.remove(name) }
                        } label: {
                            HStack(spacing:9) {
                                Image(systemName:closed ? "chevron.right" : "chevron.down")
                                    .font(.system(size:10)).frame(width:10)
                                Image(systemName:"folder")
                                Text(group.title).lineLimit(1).truncationMode(.middle).help(group.path)
                                Spacer()
                            }.padding(.leading,8).frame(height:29).contentShape(Rectangle())
                        }.padding(.top,6)
                        if !closed {
                            ForEach(group.sessions) { session in row(session).id(session.id) }
                        }
                    }
                    if groups.isEmpty && !model.scanning {
                        Text(model.list.isEmpty ? "暂无会话" : "没有匹配的会话")
                            .foregroundStyle(.secondary).padding(10)
                    }
                }.padding(.horizontal,10)
            }
            .onChange(of:model.selection) { if let id = model.selection { proxy.scrollTo(id) } }
        }
    }

    private var sidebar: some View {
        VStack(alignment:.leading,spacing:0) {
            Color.clear.frame(height:40)
            HStack {
                Menu {
                    Button("刷新会话") { model.refresh() }
                    Toggle("显示已归档会话",isOn:$archived)
                    Button("展开全部项目") { model.collapsed.removeAll() }
                    Button("折叠全部项目") { model.collapsed = Set(filtered.map(\.projectID)) }
                } label: { Image(systemName:"line.3.horizontal") }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                Spacer()
                Button { search() } label: { Image(systemName:"magnifyingglass") }.help("搜索会话  ⇧⌘F")
            }.font(.system(size:15)).padding(.horizontal,20).frame(height:40)
            HStack(spacing:2) {
                mode("聊天","bubble.left")
                mode("协作","person.2")
                mode("代码","chevron.left.forwardslash.chevron.right",active:true)
            }.padding(.horizontal,10).padding(.vertical,8)
            searchField.padding(.horizontal,10)
            sources.padding(.leading,20).frame(height:32)
            Text("项目").font(.system(size:12)).foregroundStyle(.secondary)
                .padding(.leading,20).padding(.top,22).padding(.bottom,6)
            sessions
            HStack {
                Label("只读",systemImage:"lock").help("\(filtered.count) 个会话")
                Spacer()
                if !model.skipped.isEmpty {
                    Image(systemName:"exclamationmark.triangle")
                        .help("已跳过 \(model.skipped.count) 个无法读取的项目或文件\\n" +
                              model.skipped.prefix(5).map(\.lastPathComponent).joined(separator:"\\n"))
                        .accessibilityLabel("已跳过 \(model.skipped.count) 个项目或文件")
                }
                SettingsLink { Image(systemName:"slider.horizontal.3") }.help("设置")
            }.padding(.horizontal,20).frame(height:46)
        }.font(.system(size:13.5)).buttonStyle(.plain)
        .background(Color(nsColor:.panel))
    }

    @ViewBuilder private var detail: some View {
        if !model.error.isEmpty {
            ContentUnavailableView {
                Label("读取失败",systemImage:"folder.badge.questionmark")
            } description: { Text(model.error).textSelection(.enabled) }
            actions: {
                Button("选择目录…") { choose(source == "backup" ? "backup" : "custom") }
                Button("重试") { model.refresh() }
            }
        } else if model.loading || (model.scanning && model.current == nil) {
            ProgressView().controlSize(.small)
        } else if let session = model.current {
            if model.messages.isEmpty {
                ContentUnavailableView("没有可显示的消息",systemImage:"text.bubble")
            } else {
                GeometryReader { geometry in
                    let width = min(744,geometry.size.width)
                    Reader(path:session.id.path, history:model.history, messages:model.messages,cwd:session.cwd,size:size,system:system,find:model.find,
                           revision:model.revision,columnWidth:width)
                        .frame(width:width).frame(maxWidth:.infinity)
                }
            }
        } else {
            ContentUnavailableView {
                Label("选择一个会话",systemImage:"bubble.left.and.text.bubble.right")
            } description: { Text("从侧边栏选择会话，查看本机保存的对话记录。") }
        }
    }

    @ViewBuilder private var sessionInfo: some View {
        if let s = model.current {
            VStack(alignment:.leading,spacing:10) {
                Text(s.title).font(.headline)
                Text("开始  " + localTimestamp(s.start))
                Text("更新  " + localTimestamp(s.end))
                Text("模型  " + s.model)
                Text("工作目录  " + s.cwd)
                Text("记录文件  " + s.id.path)
                Text("桌面端账号  " + (s.accounts.isEmpty ? "未收录" : s.accounts.joined(separator:"、")))
            }.textSelection(.enabled).padding(18).frame(width:380)
        }
    }

    private var header: some View {
        HStack(spacing:14) {
            Button { model.sidebarVisible.toggle() } label: { Image(systemName:"line.3.horizontal") }.help("切换侧边栏")
            Button { model.navigate(-1) } label: { Image(systemName:"chevron.left") }
                .disabled(model.back.isEmpty).help("后退")
            Button { model.navigate(1) } label: { Image(systemName:"chevron.right") }
                .disabled(model.forward.isEmpty).help("前进")
            HStack(spacing:8) {
                Circle().fill(Theme.projectDot)
                    .frame(width:14,height:14)
                Text(model.current?.title ?? "会话查看器").lineLimit(1).fontWeight(.medium)
                Button { info.toggle() } label: { Image(systemName:"ellipsis").frame(height:26) }
                    .disabled(model.current == nil).help("会话信息").popover(isPresented:$info) { sessionInfo }
            }.padding(.leading,5)
            Spacer(minLength:4)
            if model.scanning { ProgressView().controlSize(.small) }
            if let s = model.current {
                ShareLink(item:s.title + "\n" + s.id.path) { Image(systemName:"square.and.arrow.up") }
                    .help("分享会话标题与本地路径")
            }
            Menu {
                Button("刷新会话") { model.refresh() }
                Button("在正文中查找…") { model.find += 1 }
                Toggle("显示系统上下文",isOn:$system)
                Toggle("显示已归档会话",isOn:$archived)
                Divider()
                SettingsLink { Text("设置…") }
            } label: { Image(systemName:"slider.horizontal.3") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }.buttonStyle(.plain).font(.system(size:14))
        .padding(.leading,model.sidebarVisible ? 18 : 88).padding(.trailing,20)
        .frame(height:40).background(DragRegion())
    }

    public var body: some View {
        HStack(spacing:0) {
            if model.sidebarVisible {
                sidebar.frame(width:sidebarWidth)
                Divider().overlay {
                    Color.clear.frame(width:7).contentShape(Rectangle())
                        .onHover { if $0 { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
                        .gesture(DragGesture(coordinateSpace:.global).onChanged { value in
                            if dragStart == nil { dragStart = sidebarWidth }
                            sidebarWidth = min(360,max(210,(dragStart ?? 240) + value.translation.width))
                        }.onEnded { _ in dragStart = nil })
                }
            }
            VStack(spacing:0) {
                header
                Divider()
                detail.frame(maxWidth:.infinity,maxHeight:.infinity)
            }.background(Color(nsColor:.paper))
        }
        .ignoresSafeArea(.container,edges:.top)
        .navigationTitle(model.current?.title ?? "会话查看器")
        .onAppear { scan() }
        .onChange(of:[source,custom,backup]) { scan() }
        .onChange(of:model.focusSearch) { search() }
        .onChange(of:focused) { if !focused && query.isEmpty { searching = false } }
    }
}

private struct DragRegion: NSViewRepresentable {
    final class Handle: NSView {
        override func mouseDown(with event:NSEvent) {
            if event.clickCount == 2 { window?.performZoom(nil) }
            else { window?.performDrag(with:event) }
        }
    }
    func makeNSView(context:Context) -> NSView { Handle() }
    func updateNSView(_ view:NSView,context:Context) {}
}
