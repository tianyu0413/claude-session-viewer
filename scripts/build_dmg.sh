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
binary="$app/Contents/MacOS/SessionViewer"
arch=$(lipo -archs "$binary")
[[ $arch == arm64 || $arch == x86_64 ]] || { echo "Unexpected architecture: $arch" >&2; exit 1; }
[[ $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]]
ln -s /Applications "$stage/Applications"
name="SessionViewer-$version-$arch.dmg"
if diskutil image create from --help >/dev/null 2>&1; then
    diskutil image create from --format UDZO --volumeName "会话查看器" "$stage" "$work/$name"
else
    hdiutil create -format UDZO -volname "会话查看器" -srcfolder "$stage" "$work/$name"
fi
hdiutil verify "$work/$name"
# Check the actual download, including hidden entries. Never recursively delete a mount.
(
    mount=$(mktemp -d "${TMPDIR:-/tmp}/session-viewer.XXXXXXXX")
    trap 'rmdir "$mount" 2>/dev/null || true' EXIT
    if diskutil image attach --help >/dev/null 2>&1; then
        diskutil image attach --readOnly --nobrowse --mountPoint "$mount" "$work/$name" >/dev/null
        detach=(diskutil eject)
    else
        hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$work/$name" >/dev/null
        detach=(hdiutil detach)
    fi
    trap '"${detach[@]}" "$mount" >/dev/null || exit 1; rmdir "$mount" 2>/dev/null || true' EXIT
    [[ $(readlink "$mount/Applications") == /Applications ]]
    [[ -z $(find "$mount" -mindepth 1 -maxdepth 1 ! -name Applications ! -name SessionViewer.app -print -quit) ]]
    mounted="$mount/SessionViewer.app"
    codesign --verify --deep --strict "$mounted"
    scripts/privacy_check.sh "$mounted"
    diff -qr "$app" "$mounted"
)
(
    cd "$work"
    shasum -a 256 "$name" > "$name.sha256"
    shasum -a 256 -c "$name.sha256"
)
mv "$work/$name" "$work/$name.sha256" dist/
echo "dist/$name"
