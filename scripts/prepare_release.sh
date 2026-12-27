#!/bin/bash
# Prepare and verify local release files without creating tags or publishing.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
tag="v$version"
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "VERSION must be X.Y.Z" >&2
    exit 1
fi
if git rev-parse --verify --quiet "refs/tags/$tag" >/dev/null &&
    [[ $(git rev-parse "refs/tags/$tag^{commit}") != "$(git rev-parse HEAD)" ]]; then
    echo "Version already tagged on a different commit. Choose a new VERSION." >&2
    exit 1
fi
mkdir -p .build
notes=.build/release-notes.md
awk -v version="$version" '
    /^## / { active = ($2 == version); next }
    active { print }
' CHANGELOG.md > "$notes"
grep -q '^[-*] ' "$notes" || { echo "Missing changelog entry for $tag" >&2; exit 1; }

appName=$(plutil -extract CFBundleDisplayName raw Resources/Info.plist)
name="${appName// /}-$version-arm64.dmg"
cat >> "$notes" <<END

---

### 安装 · Installation

macOS 14+ · Apple Silicon (arm64) · 简体中文界面 / Simplified Chinese UI

在 **Assets** 下载 \`$name\` 和 \`$name.sha256\`，放入同一目录。在该目录中运行以下命令。

Download the DMG and its .sha256 file from **Assets** into the same folder. Run this command there.

\`\`\`sh
shasum -a 256 -c "$name.sha256"
\`\`\`

确认结果为 \`OK\` 后，打开 DMG，将 **$appName** 拖入「应用程序」，推出磁盘映像。在「应用程序」中双击 **$appName**。

After you see \`OK\`, open the DMG, drag **$appName** into Applications, then eject the disk image. Double-click **$appName** in Applications.

**如果 macOS 阻止首次打开**

应用采用临时签名，未经 Apple 公证。如果 macOS 仅提示无法验证开发者或无法检查应用是否含有恶意软件，请关闭提示。**仅在确认来源可信且文件未被篡改时继续**。上面的命令只用于校验文件，打开应用无需额外的终端命令。

1. 前往「系统设置」→「隐私与安全性」，向下滚动到「安全性」。
2. 找到 **$appName**，点击「仍要打开」。部分 macOS 版本需先点「打开」，再点「仍要打开」。
3. 按提示验证身份并确认打开。之后通常可以直接双击启动。

如果系统提示应用已损坏、会损坏电脑或检测到恶意软件，**请停止安装**。参阅 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。

**If macOS blocks the first launch**

The app is ad hoc signed and has not been notarized by Apple. If macOS only says it cannot verify the developer or check the app for malware, dismiss the alert. **Continue only if you trust the source and are sure the file is intact.** The command above checks the download. Opening the app requires no additional Terminal commands.

1. Go to **System Settings → Privacy & Security** and scroll down to **Security**.
2. Find **$appName** and click **Open Anyway**. On some macOS versions, click **Open** first, then **Open Anyway**.
3. Authenticate if prompted and confirm that you want to open the app. You can usually double-click it on subsequent launches.

**Stop the installation** if macOS says the app is damaged, will harm your Mac, or contains malware. See [Apple’s security guidance](https://support.apple.com/en-us/102445).
END
inputs=$(shasum -a 256 Package.resolved VERSION Resources/Info.plist)
scripts/check.sh
scripts/build_dmg.sh
[[ $inputs == "$(shasum -a 256 Package.resolved VERSION Resources/Info.plist)" ]] ||
    { echo "Build inputs changed during release preparation" >&2; exit 1; }
(cd dist && shasum -a 256 -c "$name.sha256")
echo "Prepared $tag locally. Notes: $notes"
