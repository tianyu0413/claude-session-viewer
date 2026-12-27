# 贡献指南 · Contributing

## 开始开发

按 [README](README.md) 准备 macOS 和 Swift 工具链。在仓库根目录执行以下命令，不需要个人会话数据。

```sh
scripts/check.sh
scripts/build.sh
git diff --check
```

`scripts/check.sh` 运行 Swift 可执行目标 `ViewerChecks`。回归样本放在 [CoreTests.swift](Tests/SessionCoreTests/CoreTests.swift)，用虚构内容构造输入。需要文件时，在临时目录创建并在测试结束后清理。

- **解析与索引**　修改 `SessionCore` 时，为相关的分支回退、不完整行或缺失字段补充测试，保持对源文件只读。
- **阅读界面**　修改 `SessionUI` 时，检查深浅色、较大字号、文本选择与查找。使用虚构会话截图，检查项目名、路径和工具输出。
- **文档**　功能、快捷键或构建流程变化时，同步更新中英文 README 和 [更新日志](CHANGELOG.md) 的「未发布」部分。

一次聚焦一个问题，说明复现步骤、预期与实际结果以及验证环境。提交前用 `git diff --cached` 检查暂存内容。不要强制添加真实 JSONL、个人配置、凭据或构建产物。涉及敏感信息的问题请遵循[安全反馈指南](SECURITY.md)。

推送前运行 `scripts/privacy_check.sh`。改动检查逻辑时，另运行 `scripts/test_privacy.sh`，它会在临时仓库测试暂存区和已删除的历史记录。首次检查需要下载校验过的 Gitleaks。参与讨论请遵守[行为准则](CODE_OF_CONDUCT.md)。

## Development workflow

Follow the [English setup guide](README.en.md) and run the commands above from the repository root. No personal transcripts are required. The check script runs the Swift executable `ViewerChecks`. Add synthetic regression cases to [CoreTests.swift](Tests/SessionCoreTests/CoreTests.swift). Create any files in a temporary directory and clean up after the test.

- Keep source files read-only. Cover relevant branch changes, malformed lines and missing fields in parser tests.
- For reader changes, verify both appearances, larger text, selection and find. Use fictional projects, paths and tool output in screenshots.
- Keep both READMEs and the unreleased section of the [changelog](CHANGELOG.md) in sync with user-facing changes.

Keep changes focused. Include reproduction steps, expected and actual behavior, and your test environment. Review `git diff --cached` before committing. Never force-add personal records, credentials, local settings or build products. Follow the [security guide](SECURITY.md) for sensitive reports.

Run `scripts/privacy_check.sh` before pushing. For changes to the scanner, run `scripts/test_privacy.sh` to exercise staged and deleted data in a temporary repository. The first check downloads and verifies Gitleaks. Follow the [code of conduct](CODE_OF_CONDUCT.md).
