#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid VERSION" >&2; exit 1; }
# Leave debug builds alone. Release binaries must not carry the linker's local paths.
scripts/swiftpm.sh build --disable-automatic-resolution -c release -debug-info-format none --product SessionViewer
arch=$(lipo -archs .build/release/SessionViewer)
[[ $arch == arm64 ]] || { echo "Expected an arm64 executable, got $arch" >&2; exit 1; }

out=${1:-dist}
mkdir -p "$out"
work=$(mktemp -d "$out/.app-stage.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/SessionViewer.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp -X .build/release/SessionViewer "$app/Contents/MacOS/"
strip -S "$app/Contents/MacOS/SessionViewer"
nm -ap "$app/Contents/MacOS/SessionViewer" | awk '$5 == "SO" || $5 == "OSO" { found = 1 } END { exit found }' ||
    { echo "Could not verify that the release executable has no debug map" >&2; exit 1; }
cp -X Resources/Info.plist "$app/Contents/"
plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
cp -X LICENSE Resources/AppIcon.icns .build/checkouts/swift-markdown/{LICENSE,NOTICE}.txt \
    .build/checkouts/swift-cmark/COPYING "$app/Contents/Resources/"
chmod u+w "$app/Contents/Resources/"*
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"

# Replace a previously built app as a unit. Never inherit stale resources or links.
target="$out/SessionViewer.app"
if [[ -e "$target" || -L "$target" ]]; then
    if [[ -L "$target" || "$(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist")" != local.sessionviewer ]]; then
        echo "Refusing to replace an unrelated app or symlink" >&2
        exit 1
    fi
    mv "$target" "$work/previous.app"
fi
if ! mv "$app" "$target"; then
    [[ ! -d "$work/previous.app" ]] || mv "$work/previous.app" "$target"
    exit 1
fi
