#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/swiftpm.sh build -c release --product SessionViewer
mkdir -p .build/AppIcon.iconset dist
if [[ ! -e Resources/AppIcon.icns || scripts/icon.swift -nt Resources/AppIcon.icns ]]; then
    swift scripts/icon.swift
    iconutil -c icns .build/AppIcon.iconset -o Resources/AppIcon.icns
fi
app="dist/SessionViewer.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp .build/release/SessionViewer "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
plutil -replace CFBundleShortVersionString -string "$(cat VERSION)" "$app/Contents/Info.plist"
cp -f LICENSE Resources/AppIcon.icns .build/checkouts/swift-markdown/{LICENSE,NOTICE}.txt .build/checkouts/swift-cmark/COPYING "$app/Contents/Resources/"
chmod u+w "$app/Contents/Resources/"*
codesign --force --sign - "$app"
codesign --verify --strict "$app"
