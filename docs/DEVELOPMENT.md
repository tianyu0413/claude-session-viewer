# 集成示例 · Integration

在 Xcode 中将本地仓库作为 Swift Package 加入 macOS 14+ 项目。只读数据时选择 `SessionCore`，需要完整阅读视图时选择 `SessionUI`。下列示例可分别使用。

Add this checkout as a local Swift package in Xcode. Link `SessionCore` for read-only access or `SessionUI` for the reader. These examples are independent and target macOS 14 or later.

## SessionCore

```swift
import Foundation
import SessionCore

func latestMessages(in root: URL) async throws -> [Message] {
    let store = SessionStore()
    let result = try await store.scan(Source(root: root))
    guard let latest = result.sessions.first else { return [] }
    return try await store.load(latest)
}
```

`root` 指向 `projects/` 或其上级目录。目录不可读时 `scan` 抛出错误，单个项目或记录读取失败时查看 `result.skipped`。复用同一个 `SessionStore` 可利用内存缓存。

Pass `projects/` or its parent. An unreadable root throws. Inspect `result.skipped` for individual failures. Reuse the actor across scans to benefit from its in-memory cache.

## SessionUI

```swift
import SwiftUI
import SessionUI

@MainActor
struct HistoryPane: View {
    @State private var model = ViewerModel()
    var body: some View {
        Viewer(model: model)
    }
}
```

视图使用宿主应用的标准偏好设置保存数据源、路径和阅读进度。嵌入前检查 [Viewer.swift](../Sources/SessionUI/Viewer.swift) 和 [ReadingHistory.swift](../Sources/SessionUI/ReadingHistory.swift) 中的键名。只需要自行控制访问目录时，使用 `SessionCore` 和自己的界面。

The reader stores sources, paths and reading state in the host’s standard preferences. Check the linked files for key collisions. Use `SessionCore` with your own views if the host must control the source directory.

## 应用图标 · App icon

图标源文件为带透明边距的 [1024 × 1024 PNG](../Resources/AppIcon.png)。构建时，`scripts/build.sh` 用 macOS 自带的 `sips` 和 `iconutil` 生成 16 至 1024 像素的 `AppIcon.icns`。更换源图后，在仓库根目录运行以下命令，同步更新 README 缩略图。

The build generates the app icon from the 1024 × 1024 PNG above. Keep the transparent margins. After replacing the artwork, refresh the README thumbnail from the repository root.

```sh
sips -Z 256 Resources/AppIcon.png --out docs/images/icon.png
```

## 随包声明 · Notices

应用资源包含本项目的 [MIT 许可证](../LICENSE)、Swift Markdown 的 `LICENSE.txt` 和 `NOTICE.txt`，以及 swift-cmark 的 `COPYING`。构建使用 [Package.resolved](../Package.resolved) 中的版本。

The app includes the project license and the upstream notices listed above in `Contents/Resources/`. Review the notices again when updating dependencies or distributing an embedded reader.
