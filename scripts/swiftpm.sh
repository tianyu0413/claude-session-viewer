#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $(uname -m) != arm64 ]]; then
    echo "Claude Session Viewer requires Apple silicon. Run Terminal natively without Rosetta." >&2
    exit 1
fi
action=$1
shift
# Some CLT installations retain an older private interface after a Swift update.
interface="$(xcode-select -p)/usr/lib/swift/pm/ManifestAPI/PackageDescription.swiftmodule/arm64-apple-macos"
if [[ -f "$interface.private.swiftinterface" && -f "$interface.swiftinterface" ]] &&
   grep -q 'enum SwiftLanguageMode' "$interface.swiftinterface" &&
   ! grep -q 'enum SwiftLanguageMode' "$interface.private.swiftinterface"; then
    mkdir -p .build
    echo "{\"version\":0,\"roots\":[{\"type\":\"file\",\"name\":\"$interface.private.swiftinterface\",\"external-contents\":\"$interface.swiftinterface\"}]}" > .build/overlay.json
    exec swift "$action" -Xbuild-tools-swiftc -module-cache-path -Xbuild-tools-swiftc "$PWD/.build/manifest-cache" \
        -Xbuild-tools-swiftc -vfsoverlay -Xbuild-tools-swiftc "$PWD/.build/overlay.json" "$@"
fi
exec swift "$action" "$@"
