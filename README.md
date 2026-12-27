<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>
<h1 align="center">Claude Session Viewer</h1>
<p align="center">Apple Silicon · macOS 14+ · SwiftUI + AppKit · MIT</p>
<p align="center">
  <strong><a href="https://github.com/tianyu0413/claude-session-viewer/releases/download/v1.0.2/ClaudeSessionViewer-1.0.2-arm64.dmg">下载 Mac 版 DMG</a></strong> ·
  <a href="https://github.com/tianyu0413/claude-session-viewer/releases/download/v1.0.2/ClaudeSessionViewer-1.0.2-arm64.dmg.sha256">SHA-256</a> ·
  <a href="https://github.com/tianyu0413/claude-session-viewer/releases/tag/v1.0.2">v1.0.2 发布说明</a>
</p>

**简体中文** · [English](README.en.md)

在 Mac 上离线回看 Claude Code 的历史会话。按项目找回之前讨论过的方案，直接阅读 Markdown、表格和代码，下次打开时接着上次的位置读。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark.png">
  <img src="docs/images/light.png" alt="Claude Session Viewer 按项目列出历史会话，右侧显示照片时间线的分组表格和 Swift 代码">
</picture>

[浅色截图](docs/images/light.png) · [深色截图](docs/images/dark.png) · 截图中的项目和会话均为虚构示例。

## 快速开始

仅支持搭载 **Apple 芯片（M1 及后续型号）** 且运行 macOS 14 或更高版本的 Mac。安装 DMG 无需 Xcode。

1. 将上方的 DMG 和 SHA-256 校验文件下载到同一目录。在该目录打开终端，运行 `shasum -a 256 -c ClaudeSessionViewer-1.0.2-arm64.dmg.sha256`，确认结果为 `OK`。
2. 打开 DMG，将 **Claude Session Viewer** 拖入「应用程序」，推出磁盘映像。
3. 在「应用程序」中双击 **Claude Session Viewer**。打开后，展开侧边栏中的项目并选择会话。要阅读备份，点数据源菜单中的「选择备份目录…」。

应用只读本地的 Claude Code 记录，无需启动 Claude 或登录账号，不支持发消息或继续执行任务。

**如果 macOS 阻止首次打开**

应用采用临时签名，未经 Apple 公证。如果 macOS 仅提示无法验证开发者或无法检查应用是否含有恶意软件，请关闭提示。**仅在确认来源可信且文件未被篡改时继续**。上面的命令只用于校验文件，打开应用无需额外的终端命令。

1. 前往「系统设置」→「隐私与安全性」，向下滚动到「安全性」。
2. 找到 **Claude Session Viewer**，点击「仍要打开」。部分 macOS 版本需先点「打开」，再点「仍要打开」。
3. 按提示验证身份并确认打开。之后通常可以直接双击启动。

如果系统提示应用已损坏、会损坏电脑或检测到恶意软件，**请停止安装**。参阅 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。

<details>
<summary>从源码构建</summary>

需要带有 Swift 5.10 或更高版本的 Xcode 或 Command Line Tools。请使用原生 arm64 终端，关闭 Rosetta 转译。首次构建会联网下载 Swift Markdown 和 cmark。在项目根目录运行以下命令。

```sh
scripts/build.sh
open "dist/Claude Session Viewer.app"
```

可选运行 `scripts/install.sh` 重新构建并安装到 `/Applications`。

</details>

## 选择记录来源

点击侧边栏搜索框下方的数据源菜单切换目录。

| 来源 | 如何使用 |
| --- | --- |
| 官方目录 | 默认读取 `~/.claude/projects/`。若进程收到 `CLAUDE_CONFIG_DIR`，则读取该目录下的 `projects/`。 |
| 本地备份 | 从仓库的 `dist/` 启动时，默认查找 `session/projects/`。应用移到其他位置后，可点「选择备份目录…」。 |
| 自定义目录 | 点「选择自定义目录…」，选取包含 `projects/` 的目录或直接选取 `projects/`。 |

例如，记录位于 `Backup/projects/Atlas/demo.jsonl` 时，选择 `Backup` 或 `projects`。请保留项目子目录。备份需自行准备，应用只负责读取。

<details>
<summary>没有会话记录？用一条虚构消息试读</summary>

在终端运行以下命令，把打印出的目录粘贴到「选择自定义目录…」的 ⌘⇧G 输入框中，展开 Atlas 并选择会话。

```sh
demo=$(mktemp -d)
mkdir -p "$demo/projects/Atlas"
echo '{"type":"user","uuid":"demo-1","message":{"content":"如何按日期整理照片？"}}' > "$demo/projects/Atlas/demo.jsonl"
echo "$demo"
```

</details>

**没找到会话？** 从 Finder 启动时可能读不到终端的环境变量，试试手动选目录并按 ⌘R。已归档会话默认隐藏，可在设置中开启。若侧边栏底部出现警告图标，悬停查看跳过的项目或文件。

## 阅读与搜索

- 点按侧边栏顶部应用名右侧的菜单，可刷新会话、显示已归档会话，或一次展开、折叠所有项目。
- 点按工具调用摘要可逐层展开详情。点代码块左上角的语言名，在单独窗口查看不折行的代码。
- 每个数据源分别记住选中的会话和折叠的项目。最近 100 个会话会保留阅读位置和展开状态。
- 只显示会话的活跃分支。缺少消息 UUID 或格式不兼容的记录可能无法完整显示。

| 快捷键 | 操作 |
| --- | --- |
| ⌘⇧F | 搜索标题、首条消息的前 200 个字符和工作目录 |
| ⌘F | 在当前会话已展开的正文中查找 |
| ⌘R | 重新扫描记录 |
| ⌥⌘S | 显示或隐藏侧边栏 |
| ⌘= / ⌘- / ⌘0 | 放大、缩小或恢复默认字号 |
| ⌘, | 设置外观、字号、归档会话和系统上下文 |

## 隐私

应用只读访问会话文件，不上传记录，不自动加载远程图片。点击网页链接会打开默认浏览器，点击文件链接会把路径复制到剪贴板。本机偏好设置会保存目录、会话路径和阅读状态，不保存消息正文或工具输出。分享截图前请检查侧边栏、文件路径及代码内容。

若存在 Claude 桌面端索引，应用还会读取标题、归档状态及部分账号标识。官方目录对应 `~/Library/Application Support/Claude/claude-code-sessions/`，备份和自定义目录对应 `projects/` 旁的 `claude-code-sessions/`。分享截图时请关闭「会话信息」。

## 开发

`SessionCore` 负责扫描、索引和解析，`SessionUI` 提供可嵌入的阅读视图，`SessionViewerApp` 管理窗口、设置和快捷键。前两个模块可作为 Swift Package 库单独使用，见[集成示例](docs/DEVELOPMENT.md)。

运行 `scripts/check.sh` 验证合成样本，运行 `scripts/build_dmg.sh` 生成 arm64 版 DMG 和 SHA-256 校验文件。发布前运行 `scripts/prepare_release.sh`，并按[打包与发布指南](docs/RELEASING.md)单独复核隐私。

需要在 macOS 15 和 26 上验证时，可在 GitHub Actions 中手动运行 [macOS checks](.github/workflows/ci.yml)。推送和拉取请求不会触发 CI。

旧版 Web 已停止维护，可在包含完整历史的本地仓库中通过 `web-final` 标签查看。

[贡献指南](CONTRIBUTING.md) · [安全反馈](SECURITY.md) · [更新日志](CHANGELOG.md) · [MIT 许可证](LICENSE)

本项目的原生版和历史 Web 版均采用 MIT 许可证，第三方依赖沿用各自的许可证。
