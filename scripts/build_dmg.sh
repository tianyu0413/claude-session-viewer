#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto dist/SessionViewer.app "$stage/SessionViewer.app"
ln -s /Applications "$stage/Applications"
hdiutil create -ov -format UDZO -volname "会话查看器" -srcfolder "$stage" "dist/SessionViewer-$(cat VERSION).dmg"
