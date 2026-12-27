#!/bin/bash
# Local rehearsal and CI share this path. This script never publishes.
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
[[ $(plutil -extract CFBundleShortVersionString raw Resources/Info.plist) == "$version" ]] ||
    { echo "VERSION and Info.plist disagree" >&2; exit 1; }
mkdir -p .build
notes=.build/release-notes.md
awk -v version="$version" '
    /^## / { active = ($2 == version); next }
    active { print }
' CHANGELOG.md > "$notes"
grep -q '^[-*] ' "$notes" || { echo "Missing changelog entry for $tag" >&2; exit 1; }

name="SessionViewer-$version-arm64.dmg"
cat >> "$notes" <<END

---

macOS 14+ · Apple Silicon (arm64) · 界面语言为简体中文 / Simplified Chinese UI

应用采用临时签名，未经 Apple 公证。请先校验下载的文件，再打开磁盘映像并将应用拖入 Applications。

Ad hoc signed and not notarized by Apple. Verify the download before opening the disk image and dragging the app to Applications.

\`\`\`sh
shasum -a 256 -c "$name.sha256"
\`\`\`
END
inputs=$(shasum -a 256 Package.resolved VERSION Resources/Info.plist)
scripts/privacy_check.sh
scripts/check.sh
scripts/build_dmg.sh
[[ $inputs == "$(shasum -a 256 Package.resolved VERSION Resources/Info.plist)" ]] ||
    { echo "Build inputs changed during release preparation" >&2; exit 1; }
(cd dist && shasum -a 256 -c "$name.sha256")
echo "Prepared $tag locally. Notes: $notes"
