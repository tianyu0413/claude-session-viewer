# 打包与发布 · Release guide

[简体中文 README](../README.md) · [English README](../README.en.md)

## 公开前的隐私检查

隐私审查在本地单独进行。构建、打包和 CI 不执行隐私扫描。可使用 Codex 的 `$before-release` Skill 辅助检查，构建项目无需安装它。

- **推送前**，检查工作区、暂存区及将公开的完整 Git 历史，包括已删除或改名的文件、提交信息和标签。核对作者和提交者的显示名、邮箱，可使用 GitHub 的 noreply 邮箱。确认没有真实会话、凭据、个人路径或备份，人工检查截图文字和图片元数据。
- **分发前**，复核发布说明、最终 DMG 和校验文件。只读挂载 DMG，检查卷内应用的可执行文件和资源是否含本机路径或私人数据。只附加本轮产出的 DMG 与校验文件，不上传整个 `dist/`、构建缓存、日志或 Git 备份。
- **发现凭据时**，停止推送或发布，先撤销或轮换凭据。仅删除工作区文件仍会保留旧提交。清理受影响的历史后重新审查，避免推送仍含敏感内容的分支和标签。不要把匹配内容粘贴到公开讨论中。

若旧检出目录的本地 `pre-push` 钩子仍调用已移除的扫描脚本，请只移除该调用，保留其他检查。

## 本地验证

在搭载 Apple 芯片的 Mac 上，使用原生 arm64 终端，从项目根目录运行以下命令。无需 GitHub 账号，脚本不会提交、打标签或上传文件。

```sh
scripts/prepare_release.sh
cd dist
shasum -a 256 -c "SessionViewer-$(cat ../VERSION)-arm64.dmg.sha256"
```

脚本读取 [VERSION](../VERSION) 及[更新日志](../CHANGELOG.md) 中匹配的版本段落，执行原生测试，按锁定依赖构建应用并验证临时签名、版本号、磁盘映像和校验文件。发布说明预览位于 `.build/release-notes.md`，不含「未发布」部分。请从完整、干净的 Git 检出目录复验，不要发布 `.build/` 下的缓存、符号文件或可执行文件。

- 仅打包可运行 `scripts/build_dmg.sh`。它使用独立目录，生成 DMG 后只读挂载，核对卷内文件、Applications 快捷方式、签名和应用内容。需要单独构建应用时，运行 `scripts/build.sh`，已有的 DMG 会保留。
- 仅分发 Apple 芯片版本，文件为 `dist/SessionViewer-<版本>-arm64.dmg` 及其同名 `.sha256`。当系统的 `diskutil` 缺少 `--volumeName` 参数时，脚本会自动使用 `hdiutil` 创建和挂载磁盘映像。
- 下载时将两个文件放在同一目录，在该目录运行发布说明中的校验命令。校验值用于检查文件是否一致，不能替代开发者身份验证。应用目前使用临时签名，未经 Apple 公证，macOS 可能阻止打开。

## 在 GitHub 发布

普通推送和拉取请求不会创建 Release。

1. 选取未使用过的 `X.Y.Z` 版本号，更新 `VERSION` 和 [Info.plist](../Resources/Info.plist) 的 `CFBundleShortVersionString`，递增 `CFBundleVersion`。把「未发布」中的本次变更移到形如 `## X.Y.Z · YYYY-MM-DD` 的二级标题下，用列表记录变更。
2. 在本地运行上述检查。打开 DMG，核对应用、图标和 Applications 快捷方式，使用虚构会话验证阅读、搜索与备份切换。检查发布说明，确认没有个人信息。
3. 检查仓库的私密漏洞报告入口、密钥扫描、推送保护、默认分支及版本标签保护规则。合入 `main`，等待 [macOS checks](../.github/workflows/ci.yml) 通过。对审核通过的主分支提交创建带注释的 `vX.Y.Z` 标签，并仅推送该标签。不要移动历史标签。
4. 在 GitHub Actions 中从 `main` 手动运行 [Draft macOS release](../.github/workflows/release.yml)。只有版本标签指向所选提交时才会继续。只读任务在 Apple 芯片运行器上测试、打包并记录三份文件的摘要。独立的草稿任务校验摘要和远端标签后，仅附加 DMG 和校验文件。该任务不检出源码，不重新构建。
5. 核对草稿的标签、架构和签名说明。下载草稿中的实际附件，验证校验值并重复分发前的隐私检查，确认后再选择 **Publish release**。如果已存在同名草稿，先检查现有内容，避免重复创建。

当前没有自动更新。升级前退出应用，保留会话目录，用校验通过的新版本替换应用。若发现异常，暂停分发并告知用户，可重新安装已核验的上一版本。修复后使用新版本号，保留历史标签及校验记录。

## English

Review privacy locally before pushing and again before distribution. Builds, packaging and CI do not run a privacy scan. The `$before-release` Codex Skill is optional. In older checkouts, remove any call to the retired scanner from your local `pre-push` hook, keeping other checks intact.

- Before pushing, review the working tree, index and full outgoing history, including deleted and renamed files, messages, tags, author and committer details. Check for real transcripts, secrets, personal paths and backups. Inspect screenshot text and image metadata manually.
- Before publishing, download the actual draft assets, verify the checksum and mount the DMG read-only. Inspect the executable, resources and release notes for private data and local paths. Attach only the DMG and its checksum.
- If you find a credential, stop and revoke or rotate it first. Deleting a file leaves earlier commits reachable. Recheck the cleaned history and avoid pushing affected branches or tags. Keep matches private.

Run the commands at the top of this guide from the repository root to rehearse a release locally. No GitHub account is needed. The script checks the version and changelog, runs native tests, builds an ad hoc signed app, verifies the disk image and writes a SHA-256 sidecar. Review `.build/release-notes.md`. The preview excludes unreleased changes. Packaging uses a clean directory and leaves any existing `dist/SessionViewer.app` untouched.

Build the arm64-only DMG in a native terminal on Apple silicon. The script uses `hdiutil` when `diskutil` lacks `--volumeName`. Keep the disk image and its checksum together and run the command in the release notes before mounting it. A checksum does not establish publisher identity. The app is not notarized by Apple.

After approval to publish, choose an unused version, update `VERSION` and both version fields in `Resources/Info.plist`, then add a matching changelog section. Rehearse from a clean checkout. Test the mounted app with fictional data and check GitHub protections and private reporting. Once CI passes, push an annotated `vX.Y.Z` tag for the reviewed commit on `main`. Manually run **Draft macOS release**. The read-only build job tests and packages the Apple silicon app. The draft job checks the transferred files and tag without rebuilding. Review the notes and both assets before publishing manually.

Updates are manual. Quit the app before replacing it. For rollback, suspend distribution and reinstall a verified earlier build, keeping the conversation folders intact. Use a new version for fixes.
