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
  "$ROOTFS/etc/default" "$ROOTFS/etc/NetworkManager/conf.d" \
  "$ROOTFS/etc/systemd/system/multi-user.target.wants" \
  "$ROOTFS/etc/systemd/system/sysinit.target.wants" \
  "$ROOTFS/etc/systemd/system/timers.target.wants" \
  "$ROOTFS/etc/systemd/system/getty@tty1.service.d" \
  "$ROOTFS/usr/sbin" "$ROOTFS/usr/bin" "$ROOTFS/usr/local/bin" "$ROOTFS/usr/lib/systemd" "$ROOTFS/usr/lib/percent" "$ROOTFS/bin" "$ROOTFS/sbin" \
  "$ROOTFS/var/lib/dpkg/info" "$ROOTFS/var/lib/dbus" "$ROOTFS/var/lib/apt/lists" \
  "$ROOTFS/boot" \
  "$ROOTFS/usr/share/keyrings" "$ROOTFS/etc/ssl/certs" \
  "$ROOTFS/usr/lib/grub/i386-pc" "$ROOTFS/usr/lib/grub/x86_64-efi"
touch "$ROOTFS/usr/lib/grub/i386-pc/core.mod" "$ROOTFS/usr/lib/grub/x86_64-efi/core.mod"

cat > "$ROOTFS/etc/os-release" <<'EOF'
ID=percent
VERSION_CODENAME=astraea
EOF
cat > "$ROOTFS/etc/percent-release" <<'EOF'
PERCENT_CODENAME="astraea"
EOF
cat > "$ROOTFS/etc/NetworkManager/conf.d/10-percent-dns.conf" <<'EOF'
# Percent Linux DNS integration
[main]
dns=systemd-resolved
EOF
cat > "$ROOTFS/etc/default/grub" <<'EOF'
GRUB_DEFAULT=0
GRUB_TIMEOUT=5
GRUB_TIMEOUT_STYLE=menu
GRUB_DISTRIBUTOR="Percent Linux"
GRUB_CMDLINE_LINUX_DEFAULT="quiet apparmor=1 security=apparmor"
GRUB_CMDLINE_LINUX=""
GRUB_DISABLE_OS_PROBER=true
EOF
cat > "$ROOTFS/etc/apt/sources.list.d/percent.sources" <<'EOF'
Types: deb
URIs: https://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: https://security.debian.org/debian-security
Suites: trixie-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF
printf 'percent\n' > "$ROOTFS/etc/hostname"
printf 'LANG=en_US.UTF-8\n' > "$ROOTFS/etc/default/locale"
printf 'en_US.UTF-8 UTF-8\n' > "$ROOTFS/etc/locale.gen"
printf 'Etc/UTC\n' > "$ROOTFS/etc/timezone"
: > "$ROOTFS/etc/machine-id"
printf '127.0.0.1 localhost\n' > "$ROOTFS/etc/hosts"
cat > "$ROOTFS/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/bash
nobody:x:65534:65534:nobody:/nonexistent:/usr/sbin/nologin
EOF
cat > "$ROOTFS/etc/group" <<'EOF'
root:x:0:
sudo:x:27:
EOF
cat > "$ROOTFS/etc/shadow" <<'EOF'
root:!:1:0:99999:7:::
EOF

ln -s /usr/share/zoneinfo/Etc/UTC "$ROOTFS/etc/localtime"
ln -s /etc/machine-id "$ROOTFS/var/lib/dbus/machine-id"
ln -s /run/systemd/resolve/stub-resolv.conf "$ROOTFS/etc/resolv.conf"
ln -s /lib/systemd/system/multi-user.target "$ROOTFS/etc/systemd/system/default.target"
cat > "$ROOTFS/etc/systemd/system/percent-firstboot.service" <<'EOF'
[Unit]
Before=getty.target getty@tty1.service
[Service]
ExecStart=/usr/lib/percent/firstboot-setup
TTYPath=/dev/console
[Install]
WantedBy=multi-user.target
EOF
cat > "$ROOTFS/etc/systemd/system/getty@tty1.service.d/10-percent-firstboot.conf" <<'EOF'
[Unit]
After=percent-firstboot.service
ConditionPathExists=/var/lib/percent/firstboot-complete
EOF
printf '#!/bin/sh\nexit 0\n' > "$ROOTFS/usr/lib/percent/firstboot-setup"
chmod 0755 "$ROOTFS/usr/lib/percent/firstboot-setup"
ln -s /etc/systemd/system/percent-firstboot.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/percent-firstboot.service"
ln -s /lib/systemd/system/NetworkManager.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
ln -s /lib/systemd/system/systemd-timesyncd.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/systemd-timesyncd.service"
ln -s /lib/systemd/system/systemd-resolved.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/systemd-resolved.service"
ln -s /lib/systemd/system/apparmor.service "$ROOTFS/etc/systemd/system/sysinit.target.wants/apparmor.service"
ln -s /lib/systemd/system/bluetooth.service "$ROOTFS/etc/systemd/system/multi-user.target.wants/bluetooth.service"
ln -s /lib/systemd/system/fstrim.timer "$ROOTFS/etc/systemd/system/timers.target.wants/fstrim.timer"
ln -s /lib/systemd/systemd "$ROOTFS/sbin/init"
ln -s /usr/bin/batcat "$ROOTFS/usr/local/bin/bat"
ln -s /usr/bin/fdfind "$ROOTFS/usr/local/bin/fd"
printf '#!/bin/sh\n' > "$ROOTFS/bin/bash"
printf '#!/bin/sh\n' > "$ROOTFS/usr/sbin/NetworkManager"
printf '#!/bin/sh\n' > "$ROOTFS/usr/bin/apt-get"
printf '#!/bin/sh\n' > "$ROOTFS/usr/sbin/update-initramfs"
printf '#!/bin/sh\n' > "$ROOTFS/usr/sbin/grub-install"
printf '#!/bin/sh\n' > "$ROOTFS/usr/sbin/grub-mkconfig"
printf '#!/bin/sh\n' > "$ROOTFS/usr/bin/lsinitramfs"
printf '#!/bin/sh\n' > "$ROOTFS/usr/bin/locale"
printf '#!/bin/sh\n' > "$ROOTFS/usr/bin/resolvectl"
printf '#!/bin/sh\n' > "$ROOTFS/usr/bin/which"
printf '#!/bin/sh\n' > "$ROOTFS/usr/sbin/aa-status"
printf '#!/bin/sh\n' > "$ROOTFS/usr/lib/systemd/systemd"
printf 'test-keyring\n' > "$ROOTFS/usr/share/keyrings/debian-archive-keyring.gpg"
printf 'test-ca-bundle\n' > "$ROOTFS/etc/ssl/certs/ca-certificates.crt"
chmod +x "$ROOTFS/bin/bash" "$ROOTFS/usr/sbin/NetworkManager" "$ROOTFS/usr/bin/apt-get" "$ROOTFS/usr/sbin/update-initramfs" "$ROOTFS/usr/sbin/grub-install" "$ROOTFS/usr/sbin/grub-mkconfig" "$ROOTFS/usr/bin/lsinitramfs" "$ROOTFS/usr/bin/locale" "$ROOTFS/usr/bin/resolvectl" "$ROOTFS/usr/lib/systemd/systemd"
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
Maintainer: Percent Linux test fixture <tests@example.invalid>
Description: validator fixture

EOF
  : > "$ROOTFS/var/lib/dpkg/info/$package.list"
  : > "$ROOTFS/var/lib/dpkg/info/$package.md5sums"
done

echo "Test 1/12: valid rootfs fixture must pass"
bash "$VALIDATOR" "$ROOTFS"

echo "Test 2/12: broken resolver link must fail"
rm "$ROOTFS/etc/resolv.conf"
ln -s /run/NetworkManager/resolv.conf "$ROOTFS/etc/resolv.conf"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted an invalid resolver link." >&2
  exit 1
fi
rm "$ROOTFS/etc/resolv.conf"
ln -s /run/systemd/resolve/stub-resolv.conf "$ROOTFS/etc/resolv.conf"

echo "Test 3/12: missing initramfs must fail"
rm "$ROOTFS/boot/initrd.img-6.12.0-test"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a kernel without its initramfs." >&2
  exit 1
fi

echo "Test 4/12: missing required package must fail"
cp "$ROOTFS/var/lib/dpkg/status" "$TMP_DIR/status.backup"
sed -i '/^Package: linux-image-amd64$/,/^$/d' "$ROOTFS/var/lib/dpkg/status"
rm -f "$ROOTFS/var/lib/dpkg/info/linux-image-amd64.list" "$ROOTFS/var/lib/dpkg/info/linux-image-amd64.md5sums"
printf 'initramfs-test\n' > "$ROOTFS/boot/initrd.img-6.12.0-test"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a rootfs without the required kernel package." >&2
  exit 1
fi
mv "$TMP_DIR/status.backup" "$ROOTFS/var/lib/dpkg/status"
: > "$ROOTFS/var/lib/dpkg/info/linux-image-amd64.list"
: > "$ROOTFS/var/lib/dpkg/info/linux-image-amd64.md5sums"

echo "Test 5/12: missing Debian archive keyring must fail"
mv "$ROOTFS/usr/share/keyrings/debian-archive-keyring.gpg" "$TMP_DIR/keyring.backup"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a rootfs without the Debian archive keyring." >&2
  exit 1
fi
mv "$TMP_DIR/keyring.backup" "$ROOTFS/usr/share/keyrings/debian-archive-keyring.gpg"

echo "Test 6/12: missing CA bundle must fail"
mv "$ROOTFS/etc/ssl/certs/ca-certificates.crt" "$TMP_DIR/ca.backup"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a rootfs without its CA bundle." >&2
  exit 1
fi
mv "$TMP_DIR/ca.backup" "$ROOTFS/etc/ssl/certs/ca-certificates.crt"

echo "Test 7/12: missing NetworkManager DNS integration must fail"
mv "$ROOTFS/etc/NetworkManager/conf.d/10-percent-dns.conf" "$TMP_DIR/dns.backup"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted missing NetworkManager DNS integration." >&2
  exit 1
fi
mv "$TMP_DIR/dns.backup" "$ROOTFS/etc/NetworkManager/conf.d/10-percent-dns.conf"

echo "Test 8/12: duplicate APT source must fail"
cp "$ROOTFS/etc/apt/sources.list.d/percent.sources" "$ROOTFS/etc/apt/sources.list.d/duplicate.sources"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted duplicate APT sources." >&2
  exit 1
fi
rm "$ROOTFS/etc/apt/sources.list.d/duplicate.sources"

echo "Test 9/12: missing tty1 first-boot gate must fail"
mv "$ROOTFS/etc/systemd/system/getty@tty1.service.d/10-percent-firstboot.conf" "$TMP_DIR/getty-firstboot.backup"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a tty1 getty without a first-boot gate." >&2
  exit 1
fi
mv "$TMP_DIR/getty-firstboot.backup" "$ROOTFS/etc/systemd/system/getty@tty1.service.d/10-percent-firstboot.conf"

echo "Test 10/12: missing UEFI GRUB modules must fail"
rm "$ROOTFS/usr/lib/grub/x86_64-efi/core.mod"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a rootfs without UEFI GRUB modules." >&2
  exit 1
fi
touch "$ROOTFS/usr/lib/grub/x86_64-efi/core.mod"

echo "Test 11/12: missing AppArmor boot arguments must fail"
cp "$ROOTFS/etc/default/grub" "$TMP_DIR/grub.backup"
sed -i 's/ apparmor=1 security=apparmor//' "$ROOTFS/etc/default/grub"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted GRUB without the AppArmor boot policy." >&2
  exit 1
fi
mv "$TMP_DIR/grub.backup" "$ROOTFS/etc/default/grub"

echo "Test 12/12: missing Bluetooth service must fail"
mv "$ROOTFS/etc/systemd/system/multi-user.target.wants/bluetooth.service" "$TMP_DIR/bluetooth.backup"
if bash "$VALIDATOR" "$ROOTFS" >/dev/null 2>&1; then
  echo "Validator accepted a rootfs without the Bluetooth service." >&2
  exit 1
fi
mv "$TMP_DIR/bluetooth.backup" "$ROOTFS/etc/systemd/system/multi-user.target.wants/bluetooth.service"

echo "All rootfs validator tests passed."
