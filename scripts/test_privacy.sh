#!/bin/bash
# Exercise the real scanner in a disposable repository with synthetic data only.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d "${TMPDIR:-/tmp}/viewer-checks.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/repo/"{scripts,.build}
cp scripts/privacy_check.sh "$work/repo/scripts/"
cp .gitignore "$work/repo/"
for cache in .build/gitleaks_*.tar.gz; do
    if [[ -f "$cache" ]]; then cp "$cache" "$work/repo/.build/"; fi
done
cd "$work/repo"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
git init -q
git config user.name Fixture
git config user.email fixture@users.noreply.github.com
git config core.hooksPath /dev/null
printf 'public\n' > example.txt
git add example.txt scripts/
git commit -qm baseline
scripts/privacy_check.sh > "$work/result"

expect_block() {
    if scripts/privacy_check.sh >"$work/result" 2>&1 || ! grep -Fq "$1" "$work/result"; then
        echo "Missing privacy block for $2" >&2
        exit 1
    fi
    if grep -Fq "$fixture" "$work/result"; then
        echo "The check printed private content" >&2
        exit 1
    fi
}

fixture=$(printf '/%s/%s/project' Users synthetic)
printf '%s\n' "$fixture" > example.txt
git add example.txt
printf 'public\n' > example.txt
expect_block "index, working tree" "staged-only path"
git commit -qm "add synthetic path"
git add example.txt
git commit -qm "remove synthetic path"
expect_block "Git history" "deleted path"

git mv example.txt record.jsonl
git commit -qm "rename unchanged file"
git rm -q record.jsonl
git commit -qm "remove record"
expect_block "repository paths" "deleted, renamed record"
echo "Privacy regression checks passed"
