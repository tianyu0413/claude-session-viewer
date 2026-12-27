# 打包与发布 · Release guide

[简体中文 README](../README.md) · [English README](../README.en.md)

## 公开前的隐私检查

隐私审查在本地单独进行。构建、打包和 CI 不执行隐私扫描。可使用 Codex 的 `$before-release` Skill 辅助检查，构建项目无需安装它。

- **推送前**，检查工作区、暂存区及将公开的完整 Git 历史，包括已删除或改名的文件、提交信息和标签。核对作者和提交者的显示名、邮箱，可使用 GitHub 的 noreply 邮箱。确认没有真实会话、凭据、个人路径或备份，人工检查截图文字和图片元数据。
- **分发前**，复核发布说明、最终 DMG 和校验文件。只读挂载 DMG，检查卷内应用的可执行文件和资源是否含本机路径或私人数据。只附加本轮产出的 DMG 与校验文件，不上传整个 `dist/`、构建缓存、日志或 Git 备份。
- **发现凭据时**，停止推送或发布，先撤销或轮换凭据。仅删除工作区文件仍会保留旧提交。清理受影响的历史后重新审查，避免推送仍含敏感内容的分支和标签。不要把匹配内容粘贴到公开讨论中。

## 本地验证

在搭载 Apple 芯片的 Mac 上，使用原生 arm64 终端，从项目根目录运行以下命令。无需 GitHub 账号，脚本不会提交、打标签或上传文件。

```sh
scripts/prepare_release.sh
cd dist
shasum -a 256 -c "ClaudeSessionViewer-$(cat ../VERSION)-arm64.dmg.sha256"
```

脚本读取 [VERSION](../VERSION) 及[更新日志](../CHANGELOG.md) 中匹配的版本段落，执行原生测试，按锁定依赖构建应用并验证临时签名、版本号、磁盘映像和校验文件。发布说明预览位于 `.build/release-notes.md`，不含「未发布」部分。请从完整、干净的 Git 检出目录复验，不要发布 `.build/` 下的缓存、符号文件或可执行文件。

- 仅打包可运行 `scripts/build_dmg.sh`。它使用独立目录，生成 DMG 后只读挂载，核对卷内文件、Applications 快捷方式、签名和应用内容。需要单独构建应用时，运行 `scripts/build.sh`，已有的 DMG 会保留。
- 仅分发 Apple 芯片版本，文件为 `dist/ClaudeSessionViewer-<版本>-arm64.dmg` 及其同名 `.sha256`。当系统的 `diskutil` 缺少 `--volumeName` 参数时，脚本会自动使用 `hdiutil` 创建和挂载磁盘映像。
- 下载时将两个文件放在同一目录，在该目录运行发布说明中的校验命令。校验值用于检查文件是否一致，不能替代开发者身份验证。应用目前使用临时签名，未经 Apple 公证，macOS 可能阻止打开。

## 在 GitHub 发布

推送和拉取请求不会触发 CI。需要跨版本验证时，在 GitHub Actions 中选择 [macOS checks](../.github/workflows/ci.yml) → **Run workflow**，选择要验证的分支。工作流在 macOS 15 和 26 上测试并核对 DMG，不上传文件或创建 Release。

1. 在 [VERSION](../VERSION) 中填写未使用过的 `X.Y.Z` 版本号。构建脚本会将它写入应用的 `CFBundleShortVersionString`。在 [Info.plist](../Resources/Info.plist) 中只需递增构建号 `CFBundleVersion`。把「未发布」中的本次变更移到形如 `## X.Y.Z · YYYY-MM-DD` 的二级标题下，用列表记录变更。
2. 从已审查的 `main` 提交干净检出，在本地运行 `scripts/prepare_release.sh`。检查发布说明和 DMG，核对图标与 Applications 快捷方式，使用虚构会话验证阅读、搜索和备份切换。
3. 确认分发前的隐私检查通过。在同一提交创建带注释的 `vX.Y.Z` 标签，仅推送该标签。不要移动历史标签。
4. 在 GitHub Releases 中选择该标签，填入 `.build/release-notes.md` 的内容，手动上传本次核验过的 DMG 和同名 `.sha256` 文件。保存为草稿，下载附件并复核校验值与本地文件一致，再选择 **Publish release**。

当前没有自动更新。升级前退出应用，保留会话目录。若从 DMG 手动升级旧版 `SessionViewer.app`，先将旧应用改名为 `Claude Session Viewer.app`，再用校验通过的新版替换。应用标识保持不变，原有设置和阅读进度会沿用。若发现异常，暂停分发并告知用户，可重新安装已核验的上一版本。修复后使用新版本号，保留历史标签及校验记录。

## English

Review privacy locally before pushing and again before distribution. Builds, packaging and CI do not run a privacy scan. The `$before-release` Codex Skill is optional.

- Before pushing, review the working tree, index and full outgoing history, including deleted and renamed files, messages, tags, author and committer details. Check for real transcripts, secrets, personal paths and backups. Inspect screenshot text and image metadata manually.
- Before uploading, verify the checksum and mount the DMG read-only. Inspect the executable, resources and release notes for private data and local paths. Attach only the DMG and its checksum.
- If you find a credential, stop and revoke or rotate it first. Deleting a file leaves earlier commits reachable. Recheck the cleaned history and avoid pushing affected branches or tags. Keep matches private.

Run the commands at the top of this guide from the repository root to rehearse a release locally. No GitHub account is needed. The script checks the version and changelog, runs native tests, builds an ad hoc signed app, verifies the disk image and writes a SHA-256 sidecar. Review `.build/release-notes.md`. The preview excludes unreleased changes. Packaging uses a clean directory and leaves any existing `dist/Claude Session Viewer.app` untouched.

Build the arm64-only DMG in a native terminal on Apple silicon. The script uses `hdiutil` when `diskutil` lacks `--volumeName`. Keep the disk image and its checksum together and run the command in the release notes before mounting it. A checksum does not establish publisher identity. The app is not notarized by Apple.

Pushes and pull requests do not trigger CI. For optional checks on macOS 15 and 26, select **macOS checks** → **Run workflow** in GitHub Actions and choose a branch. The workflow verifies the DMG without uploading files or creating a release.

Set `VERSION` to an unused `X.Y.Z` version. The build writes it to the app’s `CFBundleShortVersionString`. Increment the build number (`CFBundleVersion`) in `Resources/Info.plist` and add a matching changelog section. Run `scripts/prepare_release.sh` from a clean checkout of the reviewed commit on `main`. Test the mounted app with fictional data and complete the privacy review. Push an annotated `vX.Y.Z` tag for that same commit. Keep earlier tags intact.

In GitHub Releases, select that tag, paste the contents of `.build/release-notes.md`, attach the verified local DMG and its checksum, then save the draft. Download the attachments and compare the checksum with your local copy before choosing **Publish release**.

Updates are manual. Quit the app first. When upgrading the original `SessionViewer.app` from a disk image, rename it to `Claude Session Viewer.app` before replacing it. The bundle identifier, preferences and reading positions carry over. For rollback, suspend distribution and reinstall a verified earlier build, keeping the conversation folders intact. Use a new version for fixes.
