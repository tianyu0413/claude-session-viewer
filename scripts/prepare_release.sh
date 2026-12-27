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

确认结果为 \`OK\` 后，打开 DMG，将 **$appName** 拖入「应用程序」。应用采用临时签名，未经 Apple 公证，macOS 可能阻止首次打开。请确认下载来源并阅读 [Apple 的安全说明](https://support.apple.com/zh-cn/102445)。

After you see \`OK\`, open the DMG and drag **$appName** into Applications. The app is ad hoc signed and has not been notarized by Apple. macOS may block the first launch. Verify the source and review [Apple’s security guidance](https://support.apple.com/en-us/102445).

本项目由第三方独立开发，与 Anthropic 无隶属关系，也未获其背书。This independent project is unaffiliated with and not endorsed by Anthropic.
END
inputs=$(shasum -a 256 Package.resolved VERSION Resources/Info.plist)
scripts/check.sh
scripts/build_dmg.sh
[[ $inputs == "$(shasum -a 256 Package.resolved VERSION Resources/Info.plist)" ]] ||
    { echo "Build inputs changed during release preparation" >&2; exit 1; }
(cd dist && shasum -a 256 -c "$name.sha256")
echo "Prepared $tag locally. Notes: $notes"
