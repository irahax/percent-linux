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
  etc/localtime
  etc/resolv.conf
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

grep -q '^ID=percent$' "$ROOTFS/etc/os-release" || { echo "[FAIL] os-release ID"; failed=1; }
grep -q '^VERSION_CODENAME=astraea$' "$ROOTFS/etc/os-release" || { echo "[FAIL] Astraea codename"; failed=1; }
grep -q '^PERCENT_CODENAME="astraea"$' "$ROOTFS/etc/percent-release" || { echo "[FAIL] percent-release codename"; failed=1; }
grep -q '^percent$' "$ROOTFS/etc/hostname" || { echo "[FAIL] hostname"; failed=1; }
grep -q '^LANG=en_US.UTF-8$' "$ROOTFS/etc/default/locale" || { echo "[FAIL] default locale"; failed=1; }
grep -q '^en_US.UTF-8 UTF-8$' "$ROOTFS/etc/locale.gen" || { echo "[FAIL] locale is not enabled"; failed=1; }

if [[ -L "$ROOTFS/etc/resolv.conf" ]]; then
  target="$(readlink "$ROOTFS/etc/resolv.conf")"
  [[ "$target" == "/run/systemd/resolve/stub-resolv.conf" ]] || {
    echo "[FAIL] unexpected resolv.conf target: $target"
    failed=1
  }
else
  echo "[FAIL] resolv.conf is not linked to systemd-resolved"
  failed=1
fi

[[ ! -s "$ROOTFS/etc/machine-id" ]] || {
  echo "[FAIL] machine-id must be generated on first boot"
  failed=1
}

command -v dpkg-query >/dev/null || { echo "[FAIL] dpkg-query is required to validate the target package database" >&2; exit 1; }
[[ -d "$ROOTFS/var/lib/dpkg" ]] || { echo "[FAIL] target dpkg database is missing" >&2; exit 1; }

required_packages=(
    systemd systemd-sysv systemd-resolved systemd-timesyncd
    linux-image-amd64 initramfs-tools network-manager locales
    btrfs-progs apt ca-certificates
  )
for package in "${required_packages[@]}"; do
    status="$(dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)"
    if [[ "$status" == "installed" ]]; then
      printf '[ OK ] package %s\n' "$package"
    else
      printf '[FAIL] package %s (status: %s)\n' "$package" "${status:-missing}"
      failed=1
    fi
done

kernel_count="$(find "$ROOTFS/boot" -maxdepth 1 -type f -name 'vmlinuz-*' 2>/dev/null | wc -l)"
initrd_count="$(find "$ROOTFS/boot" -maxdepth 1 -type f -name 'initrd.img-*' 2>/dev/null | wc -l)"
if (( kernel_count > 0 )); then echo "[ OK ] kernel image"; else echo "[FAIL] kernel image"; failed=1; fi
if (( initrd_count > 0 )); then echo "[ OK ] initramfs image"; else echo "[FAIL] initramfs image"; failed=1; fi

(( failed == 0 )) || exit 1
echo "Percent Astraea base rootfs validation passed."
