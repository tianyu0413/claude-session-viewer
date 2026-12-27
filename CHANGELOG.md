# 更新日志 · Changelog

## 未发布 · Unreleased

- 应用更名为 Claude Session Viewer，换用暖白底橙色书签图标，沿用原有偏好设置和阅读进度。
- 侧边栏顶部显示应用名称和项目菜单，移除未启用的模式切换和重复的搜索按钮。搜索框和 ⌘⇧F 快捷键保留。
- 按数据源保存选中的会话，仍可恢复旧版记录的上次选择。
- 应用版本号统一从 `VERSION` 读取，构建时自动写入应用的 `Info.plist`。

The app is now called Claude Session Viewer and has a new orange bookmark icon. Existing preferences and reading positions carry over. The sidebar header replaces the inactive mode selector and duplicate search button with the app name and project menu. The search field and ⌘⇧F shortcut remain available.

Session selections are saved per source, with support for restoring the previous global selection. The build reads the app version from `VERSION` and writes it to the bundled `Info.plist`.

## 1.0.1 · 2026-12-27

- 完善中英文使用说明，加入深浅色演示截图、贡献指南和安全反馈说明。
- 扩展 Git 忽略规则，减少误提交会话记录、本地配置和构建产物的风险。
- 从空目录组装应用，关闭发布构建的调试信息，确认可执行文件不含调试映射。
- DMG 文件名包含处理器架构，随附 SHA-256 校验文件。打包后只读挂载，核对签名、应用内容及安装快捷方式。
- 推送和发布前单独审查源码、提交历史与分发文件。
- 仅支持 Apple 芯片（arm64），修复 macOS 15 创建 DMG 时不支持卷名参数的问题。
- 可手动运行 macOS 15 和 26 的测试及打包检查。发布文件由本地脚本生成，手动上传到 GitHub。

Session Viewer now targets Apple silicon only. Disk image creation works with the tools on macOS 15. Release builds omit debug maps. Packaging checks the signed app inside the final disk image and generates a SHA-256 checksum. Run macOS 15 and 26 checks on demand. Prepare release files locally, review privacy separately and upload the verified files manually.

## 1.0.0 · 2026-12-27

### 新增

- 推出 macOS 原生会话查看器，支持 Claude Code 默认目录、本地备份和自定义目录。
- 支持按项目浏览、搜索会话、查找正文、连续选择文本和在独立窗口查看代码。
- 支持浅色、深色和跟随系统，可调整阅读字号及系统上下文的显示方式。
- 按数据源记住选中的会话和折叠的项目，恢复最近 100 个会话的阅读位置与展开状态。

### 改进

- 同名项目按路径区分，仅在重名时显示上级目录。
- 扫描时跳过无法读取的项目或会话，在侧边栏显示警告，其他记录仍可查看。

### 旧版归档

Web 版停止维护，保留在 `web-final` 标签。原生版可直接读取旧版备份。在含该标签的本地仓库中运行以下命令，可将旧版源码检出到相邻目录，不切换当前分支。

```sh
git worktree add --detach ../session-viewer-web web-final
```

个人会话数据不在 Git 历史中，新工作目录不包含备份。
