#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh
target=/Applications/SessionViewer.app
if [[ -e "$target" ]] && [[ "$(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist")" != local.sessionviewer ]]; then
    echo "目标位置已有其他应用，停止安装" >&2
    exit 1
fi
ditto dist/SessionViewer.app "$target"
codesign --verify --strict "$target"
