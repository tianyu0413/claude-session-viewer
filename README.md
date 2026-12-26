# 会话查看器

在 Mac 上只读浏览 Claude Code 的本地历史记录。原生版使用 SwiftUI 与 AppKit，无需 Python、浏览器或本地服务器。这是独立的第三方项目。

## 快速开始

需要 macOS 14 或更高版本，以及支持 Swift 5.10 或更高版本的 Xcode 或 Command Line Tools。首次构建需要从 GitHub 获取 Swift Markdown 和 cmark。

```sh
git clone https://github.com/tianyu0413/session-viewer.git
cd session-viewer
scripts/build.sh
open dist/SessionViewer.app
```

## 使用

本机构建的应用采用临时签名，未做 Apple 公证。应用不会自动联网或修改会话文件。主动点击网页链接会调用默认浏览器，外部图片不会自动下载。

- 默认使用官方目录。若通过 Finder 启动，应用通常不会继承终端设置的 `CLAUDE_CONFIG_DIR`，可在侧栏菜单选择自定义目录。
- 从项目的 `dist/` 运行时，“本地备份”可直接读取项目下的 `session/`。移至其他位置后可选择备份目录，选中包含 `projects/` 的根目录或 `projects/` 本身。目录和选中记录的路径保存在本机用户偏好中。
- 每个数据源分别记住上次选中的会话和折叠的项目。最近 100 个会话的阅读位置和展开状态保存在本机偏好设置中，不保存消息正文。刷新时优先按原消息恢复，找不到原消息时按卷动距离恢复。
- 同名项目会显示上级目录。若发现无法读取的文件或项目，鼠标悬停在侧栏底部的警告图标上可查看跳过数量和部分名称。单行 JSON 损坏时仍会继续读取其余行。
- 用 ⌘⇧F 搜索标题、首条消息或工作目录。⌘F 查找已展开正文，⌘R 刷新，⌘= 和 ⌘- 调整字号，⌘0 重置，⌘, 打开设置。
- 连续的工具调用和思考过程合并为摘要，点按摘要再点按具体项目可查看详情。代码在正文内折行，点按代码块左上角的语言名称可在独立窗口按原宽查看。点按文件链接只复制路径。
- 只显示活跃分支。未记录消息 UUID 或不符合 Claude Code 格式的记录可能无法显示。语法高亮基于正则，超过 10 万 UTF-16 单元的代码不着色。
- 使用顶部的左右箭头在已浏览的会话间切换。点按项目名折叠会话列表，悬停查看会话时间、轮数和首条消息。仅支持 Claude Code 记录，聊天和协作标签暂不可用。

### 构建与验证

各脚本从仓库根目录调用。

```sh
scripts/build.sh            # 构建 dist/SessionViewer.app
scripts/check.sh            # 合成样本、分支、缓存、文件路径及语法规则检查
scripts/build_dmg.sh        # 构建应用和本地 DMG
scripts/install.sh          # 可选，将应用安装到 /Applications
```

`SessionCore` 负责文件、索引与会话解析，`SessionUI` 提供可嵌入的会话视图，`SessionViewerApp` 提供窗口、设置和快捷键。两个库可作为本地 Swift Package 产品使用。会话数据不会打包到应用中。

## 旧版 Web 应用

旧版已停止维护。可在单独的目录中恢复源码，个人会话数据不包含在仓库中。

```sh
git clone --branch web-final --single-branch https://github.com/tianyu0413/session-viewer.git session-viewer-web
```

## 许可证

本项目的原生版和历史 Web 版均采用 [MIT 许可证](LICENSE)。第三方依赖沿用各自的许可证。
