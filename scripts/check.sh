#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/swiftpm.sh run --disable-automatic-resolution ViewerChecks
