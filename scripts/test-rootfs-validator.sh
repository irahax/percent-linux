#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
VALIDATOR="$ROOT_DIR/scripts/validate-rootfs.sh"
TMP_DIR="$(mktemp -d)"
ROOTFS="$TMP_DIR/rootfs"
trap 'rm -rf "$TMP_DIR"' EXIT

for command_name in dpkg dpkg-query; do
  command -v "$command_name" >/dev/null || {
    echo "Missing test dependency: $command_name" >&2
    exit 2
  }
done

mkdir -p \
  "$ROOTFS/etc/apt/sources.list.d" \
  "$ROOTFS/etc/default" \
  "$ROOTFS/etc/systemd/system/multi-user.target.wants" \
  "$ROOTFS/usr/sbin" "$ROOTFS/usr/bin" "$ROOTFS/bin" "$ROOTFS/sbin" \
  "$ROOTFS/var/lib/dpkg" "$ROOTFS/var/lib/dbus" "$ROOTFS/var/lib/apt/lists" \
  "$ROOTFS/boot"

cat > "$ROOTFS/etc/os-release" <<'EOF'
ID=percent
VERSION_CODENAME=astraea
EOF
cat > "$ROOTFS/etc/percent-release" <<'EOF'
PERCENT_CODENAME="astraea"
EOF
cat > "$ROOTFS/etc/default/grub" <<'EOF'
GRUB_DEFAULT=0
GRUB_TIMEOUT=5
GRUB_TIMEOUT_STYLE=menu
GRUB_DISTRIBUTOR="Percent Linux"
GRUB_CMDLINE_LINUX_DEFAULT="quiet"
GRUB_CMDLINE_LINUX=""
GRUB_DISABLE_OS_PROBER=true
EOF
cat > "$ROOTFS/etc/apt/sources.list.d/percent.sources" <<'EOF'
Types: deb
URIs: https://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main contrib non-free non-free-firmware

Types: deb
URIs: https://security.debian.org/debian-security
Suites: trixie-security
Components: main contrib non-free non-free-firmware
EOF
printf 'percent\n' > "$ROOTFS/etc/hostname"
printf 'LANG=en_US.UTF-8\n' > "$ROOTFS/etc/default/locale"
printf 'en_US.UTF-8 UTF-8\n' > "$ROOTFS/etc/locale.gen"
printf 'Etc/UTC\n' > "$ROOTFS/etc/timezone"
: > "$ROOTFS/etc/machine-id"
printf '127.0.0.1 localhost\n' > "$ROOTFS/etc/hosts"

ln -s /usr/share/zoneinfo/Etc/UTC "$ROOTFS/etc/localtime"
ln -s /etc/machine-id "$ROOTFS/var/lib/dbus/machine-id"
ln -s /run/systemd/resolve/stub-resolv.conf "$ROOTFS/etc/resolv.conf"
ln -s /lib/systemd/system/multi-user.target "$ROOTFS/etc/systemd/system/default.target"
ln -s /lib/systemd/system/NetworkManager.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
ln -s /lib/systemd/system/systemd-timesyncd.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/systemd-timesyncd.service"
ln -s /lib/systemd/system/systemd-resolved.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/systemd-resolved.service"
ln -s /lib/systemd/systemd "$ROOTFS/sbin/init"
printf '#!/bin/sh\n' > "$ROOTFS/bin/bash"
printf '#!/bin/sh\n' > "$ROOTFS/usr/sbin/NetworkManager"
printf '#!/bin/sh\n' > "$ROOTFS/usr/bin/apt-get"
printf '#!/bin/sh\n' > "$ROOTFS/usr/sbin/update-initramfs"
chmod +x "$ROOTFS/bin/bash" "$ROOTFS/usr/sbin/NetworkManager" "$ROOTFS/usr/bin/apt-get" "$ROOTFS/usr/sbin/update-initramfs"
printf 'kernel-test\n' > "$ROOTFS/boot/vmlinuz-6.12.0-test"
printf 'initramfs-test\n' > "$ROOTFS/boot/initrd.img-6.12.0-test"

mapfile -t packages < <(
  grep -hEv '^[[:space:]]*(#|$)' \
    "$ROOT_DIR/config/packages.debian-base" \
    "$ROOT_DIR/config/packages.percent-base" |
    sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
)

: > "$ROOTFS/var/lib/dpkg/status"
for package in "${packages[@]}"; do
  cat >> "$ROOTFS/var/lib/dpkg/status" <<EOF
Package: $package
Status: install ok installed
Version: 1.0
Architecture: amd64
Description: validator fixture

EOF
done

echo "Test 1/4: valid rootfs fixture must pass"
bash "$VALIDATOR" "$ROOTFS"

echo "Test 2/4: broken resolver link must fail"
rm "$ROOTFS/etc/resolv.conf"
ln -s /run/NetworkManager/resolv.conf "$ROOTFS/etc/resolv.conf"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted an invalid resolver link." >&2
  exit 1
fi
rm "$ROOTFS/etc/resolv.conf"
ln -s /run/systemd/resolve/stub-resolv.conf "$ROOTFS/etc/resolv.conf"

echo "Test 3/4: missing initramfs must fail"
rm "$ROOTFS/boot/initrd.img-6.12.0-test"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a kernel without its initramfs." >&2
  exit 1
fi

echo "Test 4/4: missing required package must fail"
cp "$ROOTFS/var/lib/dpkg/status" "$TMP_DIR/status.backup"
sed -i '/^Package: linux-image-amd64$/,/^$/d' "$ROOTFS/var/lib/dpkg/status"
printf 'initramfs-test\n' > "$ROOTFS/boot/initrd.img-6.12.0-test"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a rootfs without the required kernel package." >&2
  exit 1
fi
mv "$TMP_DIR/status.backup" "$ROOTFS/var/lib/dpkg/status"

echo "All rootfs validator tests passed."
