#!/bin/bash
# Never read ignored conversations, print matched text or send findings off the Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
export LC_ALL=C GIT_NO_REPLACE_OBJECTS=1
fail() { echo "$1" >&2; exit 1; }

# Ordinary app builds stay offline. Packaging and repository checks also run Gitleaks.
local_only=0
if [[ ${1:-} == --local-app ]]; then
    local_only=1
    shift
    [[ $# == 1 ]] || fail "Missing local app"
fi
[[ $# -le 1 ]] || fail "Expected a single app or no arguments"

mkdir -p .build
work=$(mktemp -d "$PWD/.build/privacy.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
if [[ $local_only == 0 ]]; then
    version=8.30.1
    case "$(uname -m)" in
        arm64) arch=arm64; digest=b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5 ;;
        x86_64) arch=x64; digest=dfe101a4db2255fc85120ac7f3d25e4342c3c20cf749f2c20a18081af1952709 ;;
        *) fail "Unsupported scanner architecture" ;;
    esac
    archive="gitleaks_${version}_darwin_${arch}.tar.gz"
    if [[ ! -f ".build/$archive" ]]; then
        curl --fail --silent --show-error --location --retry 2 \
            "https://github.com/gitleaks/gitleaks/releases/download/v$version/$archive" -o "$work/archive"
        mv "$work/archive" ".build/$archive"
    fi
    echo "$digest  .build/$archive" | shasum -a 256 -c -
    tar -xzf ".build/$archive" -C "$work" gitleaks
    scanner=("$work/gitleaks" --no-banner --redact --log-level error)
fi

scan_stream() {
    # Drop NUL padding in UTF-16 paths and check printable spans of binary objects.
    tr -d '\000' | tr -cs '[:print:]' '\n' | perl -ne '
        s/[a-zA-Z0-9+_.-]+\@users\.noreply\.github\.com\b//g;
        s/\bnoreply\@github\.com\b//g;
        $found = 1 if m{/(?:Users/|home/[^/\s"]+/|private/var/|var/folders/)|[a-z]:[\\/]+Users[\\/]+|[\w.+%-]+\@[\w.-]+\.[a-z]{2,}|-----BEGIN [A-Z ]*PRIVATE KEY-----}i;
        print;
        END { exit 1 if $found }
    ' | {
        if [[ $local_only == 1 ]]; then cat >/dev/null; else "${scanner[@]}" stdin; fi
    } || fail "Privacy review required for $1. Check credentials, email and local paths."
}

if [[ $# == 1 ]]; then
    app=$1
    binary="$app/Contents/MacOS/SessionViewer"
    [[ -f "$binary" && ! -L "$app" ]] || fail "Missing app executable"
    [[ -z $(find "$app" -type l -print -quit) ]] || fail "Unexpected link inside app"
    nm -ap "$binary" | awk '$5 == "SO" || $5 == "OSO" { found = 1 } END { exit found }' ||
        fail "Unable to verify removal of the Mach-O debug map"
    find "$app" -type f -exec cat {} + | scan_stream "application"
    echo "Application privacy check passed"
    exit 0
fi

[[ $(git rev-parse --is-shallow-repository) == false ]] || fail "Full Git history required"
# Check every historical name, including renames reusing an existing blob.
git log --all --format= --no-renames -m --name-only -z > "$work/names"
git ls-files --cached --others --exclude-standard -z > "$work/files"
perl -0ne '
    next if m{(?:^|/)\.env\.example\x00$};
    exit 1 if m{(?:^|/)(?:session|dist|\.build|\.local-backups|\.ssh|\.aws|\.claude|\.codex|xcuserdata|[^/]+\.(?:app|dSYM))/|(?:^|/)\.env(?:\x00|\.)|\.(?:jsonl|pem|key|p12|pfx|p8|cer|csr|keychain-db|provisionprofile|mobileprovision|dmg|log|bundle|zip|tgz|tar\.gz)\x00$}i;
' "$work/names" "$work/files" || fail "Private file or build artifact found in repository paths"
"${scanner[@]}" git --log-opts=--all .
git rev-list --objects --all --no-object-names | git cat-file --batch |
    scan_stream "Git history and metadata"
{
    tr '\000' '\n' < "$work/files"
    git for-each-ref --format='%(refname) %(taggeremail)'
    git ls-files --stage | awk '$1 ~ /^100/ || $1 == "120000" {print $2}' | git cat-file --batch
    while IFS= read -r -d '' file; do
        if [[ -L "$file" ]]; then readlink "./$file"
        elif [[ -f "$file" ]]; then cat "./$file"; printf '\n'; fi
    done < "$work/files"
    if [[ -f .build/release-notes.md ]]; then cat .build/release-notes.md; fi
} | scan_stream "index, working tree and release notes"
echo "Repository privacy check passed"
