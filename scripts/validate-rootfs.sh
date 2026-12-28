#!/usr/bin/env bash
set -Eeuo pipefail

ROOTFS="${1:-build/rootfs}"
[[ -d "$ROOTFS" ]] || { echo "Rootfs not found: $ROOTFS" >&2; exit 2; }

failed=0
required_paths=(
  etc/os-release
  etc/percent-release
  etc/apt/sources.list.d/percent.sources
  etc/hostname
  etc/hosts
  etc/machine-id
  etc/locale.gen
  etc/default/locale
  etc/timezone
  bin/bash
  sbin/init
  usr/sbin/NetworkManager
  usr/bin/apt-get
  usr/sbin/update-initramfs
)

for path in "${required_paths[@]}"; do
  if [[ -e "$ROOTFS/$path" || -L "$ROOTFS/$path" ]]; then
    printf '[ OK ] %s\n' "$path"
  else
    printf '[FAIL] %s\n' "$path"
    failed=1
  fi
done

grep -q '^ID=percent$' "$ROOTFS/etc/os-release" || failed=1
grep -q '^VERSION_CODENAME=astraea$' "$ROOTFS/etc/os-release" || failed=1
grep -q '^percent$' "$ROOTFS/etc/hostname" || failed=1
[[ ! -s "$ROOTFS/etc/machine-id" ]] || {
  echo "[FAIL] machine-id must be generated on first boot"
  failed=1
}

kernel_count="$(find "$ROOTFS/boot" -maxdepth 1 -type f -name 'vmlinuz-*' 2>/dev/null | wc -l)"
initrd_count="$(find "$ROOTFS/boot" -maxdepth 1 -type f -name 'initrd.img-*' 2>/dev/null | wc -l)"
if (( kernel_count > 0 )); then echo "[ OK ] kernel image"; else echo "[FAIL] kernel image"; failed=1; fi
if (( initrd_count > 0 )); then echo "[ OK ] initramfs image"; else echo "[FAIL] initramfs image"; failed=1; fi

(( failed == 0 )) || exit 1
echo "Percent base rootfs validation passed."
