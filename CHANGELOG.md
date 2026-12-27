# 更新日志 · Changelog

## 未发布 · Unreleased

## 1.0.1 · 2026-12-27

- 完善中英文使用说明，加入深浅色演示截图、贡献指南和安全反馈说明。
- 扩展 Git 忽略规则，减少误提交会话记录、本地配置和构建产物的风险。
- 从空目录组装应用，关闭发布构建的调试信息，检查签名后的可执行文件是否包含本机路径。
- DMG 文件名包含处理器架构，随附 SHA-256 校验文件。打包后只读挂载，核对签名、应用内容及安装快捷方式。
- 增加 Git 历史、暂存区与工作区的隐私检查，覆盖已删除文件和改名记录。
- 仅支持 Apple 芯片（arm64），在 macOS 15 和 26 上自动测试。修复 macOS 15 创建 DMG 时不支持卷名参数的问题。
- 创建 Release 草稿需手动触发，上传任务只使用测试通过的文件。

Session Viewer now targets Apple silicon only. Disk image creation works with the tools on macOS 15. Release builds omit local debug paths. Packaging checks the signed app inside the final disk image and generates a SHA-256 checksum. The new privacy checks also cover deleted Git history entries and staged changes.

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
