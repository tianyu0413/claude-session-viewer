import SwiftUI
import SessionUI

#if !arch(arm64)
#error("Claude Session Viewer requires Apple silicon (arm64).")
#endif

@main struct SessionViewerApp: App {
    @State private var model = ViewerModel()
    @AppStorage("theme") private var theme = "auto"
    @AppStorage("fontSize") private var size = 15.0
    @AppStorage("showSystem") private var system = false
    @AppStorage("showArchived") private var archived = false
    var scheme: ColorScheme? { theme == "dark" ? .dark : theme == "light" ? .light : nil }

    var body: some Scene {
        Window(Viewer.appName,id:"viewer") {
            Viewer(model:model).frame(minWidth:740,minHeight:460).preferredColorScheme(scheme)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width:1260,height:840)
        .commands {
            CommandGroup(after:.toolbar) {
                Button("切换侧边栏") { model.sidebarVisible.toggle() }.keyboardShortcut("s",modifiers:[.command,.option])
            }
            CommandGroup(after:.textEditing) {
                Button("在正文中查找…") { model.find += 1 }.keyboardShortcut("f")
                Button("搜索会话…") { model.focusSearch += 1 }.keyboardShortcut("f",modifiers:[.command,.shift])
            }
            CommandGroup(after:.toolbar) {
                Button("刷新会话") { model.refresh() }.keyboardShortcut("r")
                Divider()
                Button("放大文字") { size = min(26,size+1) }.keyboardShortcut("=")
                Button("缩小文字") { size = max(12,size-1) }.keyboardShortcut("-")
                Button("实际大小") { size = 15 }.keyboardShortcut("0")
            }
        }
        Settings {
            Form {
                Picker("外观",selection:$theme) {
                    Text("跟随系统").tag("auto")
                    Text("浅色").tag("light")
                    Text("深色").tag("dark")
                }.pickerStyle(.segmented)
                Stepper("阅读字号  \(Int(size)) pt",value:$size,in:12...26)
                Toggle("显示已归档会话",isOn:$archived)
                Toggle("显示系统上下文",isOn:$system)
            }.formStyle(.grouped).frame(width:400,height:230).preferredColorScheme(scheme)
        }
    }
}
