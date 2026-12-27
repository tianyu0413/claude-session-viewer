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
appName=$(plutil -extract CFBundleDisplayName raw Resources/Info.plist)
app="$work/$appName.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp -X .build/release/SessionViewer "$app/Contents/MacOS/"
strip -S "$app/Contents/MacOS/SessionViewer"
nm -ap "$app/Contents/MacOS/SessionViewer" | awk '$5 == "SO" || $5 == "OSO" { found = 1 } END { exit found }' ||
    { echo "Could not verify that the release executable has no debug map" >&2; exit 1; }
plutil -insert CFBundleShortVersionString -string "$version" -o "$app/Contents/Info.plist" Resources/Info.plist
cp -X LICENSE .build/checkouts/swift-markdown/{LICENSE,NOTICE}.txt \
    .build/checkouts/swift-cmark/COPYING "$app/Contents/Resources/"
# Package the same artwork at all standard and Retina sizes.
icons="$work/AppIcon.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
    base="$icons/icon_${size}x${size}"
    sips -Z "$size" Resources/AppIcon.png --out "$base.png" >/dev/null
    sips -Z "$((size * 2))" Resources/AppIcon.png --out "$base@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$app/Contents/Resources/AppIcon.icns"
chmod u+w "$app/Contents/Resources/"*
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"

# Replace a previously built app as a unit. Never inherit stale resources or links.
target="$out/$appName.app"
previous="$target"
# Upgrade the old filename only if it belongs to this app.
if [[ ! -e "$target" && ! -L "$target" && -d "$out/SessionViewer.app" && ! -L "$out/SessionViewer.app" ]] &&
   [[ $(plutil -extract CFBundleIdentifier raw "$out/SessionViewer.app/Contents/Info.plist" 2>/dev/null) == local.sessionviewer ]]; then
    previous="$out/SessionViewer.app"
fi
if [[ -e "$previous" || -L "$previous" ]]; then
    if [[ -L "$previous" || "$(plutil -extract CFBundleIdentifier raw "$previous/Contents/Info.plist")" != local.sessionviewer ]]; then
        echo "Refusing to replace an unrelated app or symlink" >&2
        exit 1
    fi
    mv "$previous" "$work/previous.app"
fi
if ! mv "$app" "$target"; then
    [[ ! -d "$work/previous.app" ]] || mv "$work/previous.app" "$previous"
    exit 1
fi
