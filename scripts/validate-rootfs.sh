#!/usr/bin/env bash
set -Eeuo pipefail

ROOTFS="${1:-build/rootfs}"
[[ -d "$ROOTFS" ]] || { echo "Rootfs not found: $ROOTFS" >&2; exit 2; }

failed=0
for path in etc/os-release etc/percent-release etc/apt/sources.list.d/percent.sources bin/bash; do
  if [[ -s "$ROOTFS/$path" ]]; then
    printf '[ OK ] %s\n' "$path"
  else
    printf '[FAIL] %s\n' "$path"
    failed=1
  fi
done

grep -q '^ID=percent$' "$ROOTFS/etc/os-release" || failed=1
grep -q '^VERSION_CODENAME=rose$' "$ROOTFS/etc/os-release" || failed=1
(( failed == 0 )) || exit 1
echo "Percent rootfs validation passed."
