# 打包与发布 · Release guide

[简体中文 README](../README.md) · [English README](../README.en.md)

## 公开前的隐私检查

**第一次推送之前**先在本地运行 `scripts/privacy_check.sh`。远端 CI 只能检查已经上传的内容。检查需要完整 Git 历史，首次运行从 GitHub 下载固定版本的 Gitleaks，校验 SHA-256 后在本地扫描。源码、会话和检查结果不会发送给扫描服务。

- 自动检查覆盖可达 Git 历史、已删除和改名的文件、提交和标签信息、暂存区、未忽略的工作文件与发布说明。检测到常见凭据、个人邮箱、本机用户路径或高风险文件时停止。使用 GitHub 提供的 noreply 提交邮箱。可通过 `scripts/test_privacy.sh` 验证合成样本。
- 人工检查作者显示名、项目名、截图中的文字和图片元数据，以及发布说明和附件。扫描无法判断所有私人信息。只附加本轮产出的 DMG 与校验文件，禁止直接上传整个工作目录、构建缓存、日志、Git 备份或 `dist/`。
- 若发现真实凭据，停止推送，先撤销或轮换凭据。仅删除当前文件仍会保留旧提交。首次公开时，可将审查通过的源码导出到独立新仓库，保留原仓库私有，重新扫描公开副本。避免合入旧分支或推送旧标签。不要把匹配内容粘贴到公开讨论中。
- 可在本地 Git 的 `pre-push` 钩子中调用 `scripts/privacy_check.sh`。钩子不会随克隆复制。已有钩子时请保留原有检查。

## 本地验证

在搭载 Apple 芯片的 Mac 上，使用原生 arm64 终端，从项目根目录运行以下命令。无需 GitHub 账号，脚本不会提交、打标签或上传文件。

```sh
scripts/prepare_release.sh
cd dist
shasum -a 256 -c "SessionViewer-$(cat ../VERSION)-arm64.dmg.sha256"
```

脚本读取 [VERSION](../VERSION) 及[更新日志](../CHANGELOG.md) 中匹配的版本段落，检查历史和本地文件，执行原生测试，按锁定依赖构建应用并验证临时签名、版本号、磁盘映像和校验文件。发布说明预览位于 `.build/release-notes.md`，不含「未发布」部分。请从完整、干净的 Git 检出目录复验，不要发布 `.build/` 下的缓存、符号文件或可执行文件。

- 仅打包可运行 `scripts/build_dmg.sh`。它使用独立目录，生成 DMG 后只读挂载，核对卷内文件、Applications 快捷方式、签名和应用内容，并用 Gitleaks 扫描卷内应用。需要直接运行时，另用 `scripts/build.sh`。后者只执行本地应用检查，保留其他版本的 DMG。
- 仅分发 Apple 芯片版本，文件为 `dist/SessionViewer-<版本>-arm64.dmg` 及其同名 `.sha256`。当系统的 `diskutil` 缺少 `--volumeName` 参数时，脚本会自动使用 `hdiutil` 创建和挂载磁盘映像。
- 下载时将两个文件放在同一目录，在该目录运行发布说明中的校验命令。校验值用于检查文件是否一致，不能替代开发者身份验证。应用目前使用临时签名，未经 Apple 公证，macOS 可能阻止打开。

## 未来在 GitHub 发布

仅在项目获准重新公开后执行。普通推送和拉取请求不会创建 Release。

1. 选取未使用过的 `X.Y.Z` 版本号，更新 `VERSION` 和 [Info.plist](../Resources/Info.plist) 的 `CFBundleShortVersionString`，递增 `CFBundleVersion`。把「未发布」中的本次变更移到形如 `## X.Y.Z · YYYY-MM-DD` 的二级标题下，用列表记录变更。
2. 在本地运行上述检查。打开 DMG，核对应用、图标和 Applications 快捷方式，使用虚构会话验证阅读、搜索与备份切换。检查发布说明，确认没有个人信息。
3. 检查仓库的私密漏洞报告入口、密钥扫描、推送保护、默认分支及版本标签保护规则。合入 `main`，等待 [macOS checks](../.github/workflows/ci.yml) 通过。对审核通过的主分支提交创建带注释的 `vX.Y.Z` 标签，并仅推送该标签。不要移动历史标签。
4. 在 GitHub Actions 中从 `main` 手动运行 [Draft macOS release](../.github/workflows/release.yml)。只有版本标签指向所选提交时才会继续。只读任务在 Apple 芯片运行器上测试、打包并记录三份文件的摘要。独立的草稿任务校验摘要和远端标签后，仅附加 DMG 和校验文件。该任务不检出源码，不重新构建。
5. 人工核对草稿的标签、架构、签名说明及下载文件，确认后再选择 **Publish release**。如果已存在同名草稿，先检查现有内容，避免重复创建。

当前没有自动更新。升级前退出应用，保留会话目录，用校验通过的新版本替换应用。若发现异常，暂停分发并告知用户，可重新安装已核验的上一版本。修复后使用新版本号，保留历史标签及校验记录。

## English

Before the first push, run `scripts/privacy_check.sh` locally with full Git history. It verifies a pinned Gitleaks download and scans locally. Review author names, screenshots, metadata, notes and assets manually. Rotate exposed credentials before cleaning history. A local pre-push hook is not copied by Git clones.

Run the commands at the top of this guide from the repository root to rehearse a release locally. No GitHub account is needed. The script checks the version and changelog, runs native tests, builds an ad hoc signed app, verifies the disk image and writes a SHA-256 sidecar. Review `.build/release-notes.md`. The preview excludes unreleased changes. Packaging uses a clean directory and leaves any existing `dist/SessionViewer.app` untouched.

Build the arm64-only DMG in a native terminal on Apple silicon. The script uses `hdiutil` when `diskutil` lacks `--volumeName`. Keep the disk image and its checksum together and run the command in the release notes before mounting it. A checksum does not establish publisher identity. The app is not notarized by Apple.

Deleting a file leaves earlier commits reachable. If necessary, keep sensitive history private and rescan a separate, clean export. Never merge that history back into a public branch.

After approval to publish, choose an unused version, update `VERSION` and both version fields in `Resources/Info.plist`, then add a matching changelog section. Rehearse from a clean checkout. Test the mounted app with fictional data and check GitHub protections and private reporting. Once CI passes, push an annotated `vX.Y.Z` tag for the reviewed commit on `main`. Manually run **Draft macOS release**. The read-only build job tests and packages the Apple silicon app. The draft job checks the transferred files and tag without rebuilding. Review the notes and both assets before publishing manually.

Updates are manual. Quit the app before replacing it. For rollback, suspend distribution and reinstall a verified earlier build, keeping the conversation folders intact. Use a new version for fixes.
