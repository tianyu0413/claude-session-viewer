#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "VERSION must be X.Y.Z" >&2
    exit 1
fi

# Build in an empty folder. Never package an existing dist/ or its contents.
mkdir -p dist .build
work=$(mktemp -d "$PWD/.build/dmg-stage.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
stage="$work/image"
scripts/build.sh "$stage"
app="$stage/SessionViewer.app"
[[ $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]]
ln -s /Applications "$stage/Applications"
name="SessionViewer-$version-arm64.dmg"
# macOS 15 has the diskutil subcommand but lacks the volume naming option.
if diskutil image create from --help 2>&1 | grep -F -- '--volumeName' >/dev/null; then
    diskutil image create from --format UDZO --volumeName "会话查看器" "$stage" "$work/$name"
    attach=(diskutil image attach --readOnly --nobrowse --mountPoint)
    detach=(diskutil eject)
else
    hdiutil create -format UDZO -volname "会话查看器" -srcfolder "$stage" "$work/$name"
    attach=(hdiutil attach -readonly -nobrowse -noautoopen -mountpoint)
    detach=(hdiutil detach)
fi
hdiutil verify "$work/$name"
# Check the actual download, including hidden entries. Never recursively delete a mount.
(
    mount=$(mktemp -d "${TMPDIR:-/tmp}/session-viewer.XXXXXXXX")
    trap 'rmdir "$mount" 2>/dev/null || true' EXIT
    "${attach[@]}" "$mount" "$work/$name" >/dev/null
    trap '"${detach[@]}" "$mount" >/dev/null || exit 1; rmdir "$mount" 2>/dev/null || true' EXIT
    [[ $(readlink "$mount/Applications") == /Applications ]]
    [[ -z $(find "$mount" -mindepth 1 -maxdepth 1 ! -name Applications ! -name SessionViewer.app -print -quit) ]]
    mounted="$mount/SessionViewer.app"
    [[ -d "$mounted" && ! -L "$mounted" ]]
    link=$(find "$mounted" -type l -print -quit)
    [[ -z "$link" ]] || { echo "Unexpected link inside the mounted app" >&2; exit 1; }
    codesign --verify --deep --strict "$mounted"
    diff -qr "$app" "$mounted"
)
(
    cd "$work"
    shasum -a 256 "$name" > "$name.sha256"
    shasum -a 256 -c "$name.sha256"
)
mv "$work/$name" "$work/$name.sha256" dist/
echo "dist/$name"
