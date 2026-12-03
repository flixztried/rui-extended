#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source ./config.sh
for s in scripts/0*.sh; do
    echo "=== $s ==="
    bash "$s"
done
echo "=== Build complete: $WORK/super_new.img ==="
