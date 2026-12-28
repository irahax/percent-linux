#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
ROOTFS="${1:-build/rootfs}"
[[ -d "$ROOTFS" ]] || { echo "Rootfs not found: $ROOTFS" >&2; exit 2; }
ROOTFS="$(cd -- "$ROOTFS" && pwd)"

for command_name in dpkg-query dpkg find readlink; do
  command -v "$command_name" >/dev/null || {
    echo "Missing validator dependency: $command_name" >&2
    exit 2
  }
done

failed=0
pass() { printf '[ OK ] %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1" >&2; failed=1; }
require_path() {
  local path="$1"
  if [[ -e "$ROOTFS/$path" || -L "$ROOTFS/$path" ]]; then pass "$path"; else fail "$path is missing"; fi
}
require_link() {
  local path="$1" expected="$2" actual
  if [[ ! -L "$ROOTFS/$path" ]]; then fail "$path is not a symlink"; return; fi
  actual="$(readlink "$ROOTFS/$path")"
  if [[ "$actual" == "$expected" ]]; then pass "$path -> $expected"; else fail "$path points to $actual (expected $expected)"; fi
}

required_paths=(
  etc/os-release
  etc/percent-release
  etc/default/grub
  usr/share/keyrings/debian-archive-keyring.gpg
  usr/sbin/grub-install
  usr/sbin/grub-mkconfig
  usr/bin/lsinitramfs
  usr/lib/systemd/systemd
  usr/bin/locale
  etc/apt/sources.list.d/percent.sources
  etc/hostname
  etc/hosts
  etc/machine-id
  etc/locale.gen
  etc/default/locale
  etc/timezone
  etc/localtime
  etc/resolv.conf
  etc/systemd/system/default.target
  bin/bash
  sbin/init
  usr/sbin/NetworkManager
  usr/bin/apt-get
  usr/sbin/update-initramfs
  var/lib/dpkg/status
)
for path in "${required_paths[@]}"; do require_path "$path"; done

grep -qx 'ID=percent' "$ROOTFS/etc/os-release" && pass "os-release ID" || fail "os-release ID"
grep -qx 'VERSION_CODENAME=astraea' "$ROOTFS/etc/os-release" && pass "Astraea codename" || fail "Astraea codename"
grep -qx 'PERCENT_CODENAME="astraea"' "$ROOTFS/etc/percent-release" && pass "Percent release codename" || fail "Percent release codename"
grep -qx 'GRUB_DISTRIBUTOR="Percent Linux"' "$ROOTFS/etc/default/grub" && pass "GRUB distributor" || fail "GRUB distributor"
grep -qx 'GRUB_DISABLE_OS_PROBER=true' "$ROOTFS/etc/default/grub" && pass "GRUB os-prober disabled by default" || fail "GRUB os-prober policy"
for platform_dir in i386-pc x86_64-efi; do
  [[ -d "$ROOTFS/usr/lib/grub/$platform_dir" ]] && pass "GRUB platform modules $platform_dir" || fail "GRUB platform modules missing: $platform_dir"
done
grep -qx 'percent' "$ROOTFS/etc/hostname" && pass "hostname" || fail "hostname"
grep -qx 'LANG=en_US.UTF-8' "$ROOTFS/etc/default/locale" && pass "default locale" || fail "default locale"
grep -qx 'en_US.UTF-8 UTF-8' "$ROOTFS/etc/locale.gen" && pass "enabled locale" || fail "enabled locale"
grep -qx 'Etc/UTC' "$ROOTFS/etc/timezone" && pass "timezone" || fail "timezone"
require_link etc/localtime /usr/share/zoneinfo/Etc/UTC
require_link var/lib/dbus/machine-id /etc/machine-id
require_link etc/resolv.conf /run/systemd/resolve/stub-resolv.conf
require_link etc/systemd/system/default.target /lib/systemd/system/multi-user.target
for unit in NetworkManager.service systemd-timesyncd.service systemd-resolved.service; do
  if find "$ROOTFS/etc/systemd/system" -type l \
      \( -lname "/lib/systemd/system/$unit" -o -lname "/usr/lib/systemd/system/$unit" \) \
      -print -quit | grep -q .; then
    pass "enabled service $unit"
  else
    fail "service $unit is not enabled"
  fi
done

[[ ! -s "$ROOTFS/etc/machine-id" ]] && pass "machine-id deferred to first boot" || fail "machine-id must be empty"
[[ ! -e "$ROOTFS/usr/sbin/policy-rc.d" ]] && pass "temporary policy-rc.d removed" || fail "temporary policy-rc.d remains"
[[ ! -e "$ROOTFS/etc/apt/sources.list" ]] && pass "single deb822 APT source configuration" || fail "legacy sources.list causes duplicate source configuration"
grep -q '^Suites: trixie trixie-updates$' "$ROOTFS/etc/apt/sources.list.d/percent.sources" && pass "Debian Trixie APT suites" || fail "Debian Trixie APT suites"
grep -q '^Suites: trixie-security$' "$ROOTFS/etc/apt/sources.list.d/percent.sources" && pass "Debian security suite" || fail "Debian security suite"
grep -q '^Components: main contrib non-free non-free-firmware
manifest_packages=()
for manifest in "$PROJECT_ROOT/config/packages.debian-base" "$PROJECT_ROOT/config/packages.percent-base"; do
  if [[ ! -f "$manifest" ]]; then
    fail "package manifest missing: $manifest"
    continue
  fi
  while IFS= read -r package; do
    [[ -n "$package" ]] && manifest_packages+=("$package")
  done < <(grep -Ev '^[[:space:]]*(#|$)' "$manifest" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
done

for package in "${manifest_packages[@]}"; do
  status="$(dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)"
  if [[ "$status" == "installed" ]]; then
    pass "package $package"
  else
    fail "manifest package $package is not installed (status: ${status:-missing})"
  fi
done

if dpkg --admindir="$ROOTFS/var/lib/dpkg" --audit 2>&1 | grep -q .; then
  fail "dpkg reports unpacked or partially configured packages"
else
  pass "dpkg package database has no pending configuration"
fi

kernel_files=("$ROOTFS"/boot/vmlinuz-*)
if [[ ! -e "${kernel_files[0]}" ]]; then
  fail "no kernel image in /boot"
else
  for kernel_file in "${kernel_files[@]}"; do
    [[ -f "$kernel_file" ]] || continue
    version="${kernel_file##*/vmlinuz-}"
    initrd="$ROOTFS/boot/initrd.img-$version"
    if [[ -s "$initrd" ]]; then pass "kernel and initramfs $version"; else fail "initramfs missing or empty for kernel $version"; fi
  done
fi

if [[ -d "$ROOTFS/var/lib/apt/lists" ]] && find "$ROOTFS/var/lib/apt/lists" -mindepth 1 -type f -print -quit | grep -q .; then
  fail "APT index files were not cleaned"
else
  pass "APT index cache cleaned"
fi

(( failed == 0 )) || exit 1
echo "Percent Astraea rootfs validation passed."
 "$ROOTFS/etc/apt/sources.list.d/percent.sources" && pass "APT components" || fail "APT components"
[[ "$(grep -c '^Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
manifest_packages=()
for manifest in "$PROJECT_ROOT/config/packages.debian-base" "$PROJECT_ROOT/config/packages.percent-base"; do
  if [[ ! -f "$manifest" ]]; then
    fail "package manifest missing: $manifest"
    continue
  fi
  while IFS= read -r package; do
    [[ -n "$package" ]] && manifest_packages+=("$package")
  done < <(grep -Ev '^[[:space:]]*(#|$)' "$manifest" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
done

for package in "${manifest_packages[@]}"; do
  status="$(dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)"
  if [[ "$status" == "installed" ]]; then
    pass "package $package"
  else
    fail "manifest package $package is not installed (status: ${status:-missing})"
  fi
done

if dpkg --admindir="$ROOTFS/var/lib/dpkg" --audit 2>&1 | grep -q .; then
  fail "dpkg reports unpacked or partially configured packages"
else
  pass "dpkg package database has no pending configuration"
fi

kernel_files=("$ROOTFS"/boot/vmlinuz-*)
if [[ ! -e "${kernel_files[0]}" ]]; then
  fail "no kernel image in /boot"
else
  for kernel_file in "${kernel_files[@]}"; do
    [[ -f "$kernel_file" ]] || continue
    version="${kernel_file##*/vmlinuz-}"
    initrd="$ROOTFS/boot/initrd.img-$version"
    if [[ -s "$initrd" ]]; then pass "kernel and initramfs $version"; else fail "initramfs missing or empty for kernel $version"; fi
  done
fi

if [[ -d "$ROOTFS/var/lib/apt/lists" ]] && find "$ROOTFS/var/lib/apt/lists" -mindepth 1 -type f -print -quit | grep -q .; then
  fail "APT index files were not cleaned"
else
  pass "APT index cache cleaned"
fi

(( failed == 0 )) || exit 1
echo "Percent Astraea rootfs validation passed."
 "$ROOTFS/etc/apt/sources.list.d/percent.sources")" -eq 2 ]] && pass "APT archive keyring binding" || fail "APT archive keyring binding"

manifest_packages=()
for manifest in "$PROJECT_ROOT/config/packages.debian-base" "$PROJECT_ROOT/config/packages.percent-base"; do
  if [[ ! -f "$manifest" ]]; then
    fail "package manifest missing: $manifest"
    continue
  fi
  while IFS= read -r package; do
    [[ -n "$package" ]] && manifest_packages+=("$package")
  done < <(grep -Ev '^[[:space:]]*(#|$)' "$manifest" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
done

for package in "${manifest_packages[@]}"; do
  status="$(dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)"
  if [[ "$status" == "installed" ]]; then
    pass "package $package"
  else
    fail "manifest package $package is not installed (status: ${status:-missing})"
  fi
done

if dpkg --admindir="$ROOTFS/var/lib/dpkg" --audit 2>&1 | grep -q .; then
  fail "dpkg reports unpacked or partially configured packages"
else
  pass "dpkg package database has no pending configuration"
fi

kernel_files=("$ROOTFS"/boot/vmlinuz-*)
if [[ ! -e "${kernel_files[0]}" ]]; then
  fail "no kernel image in /boot"
else
  for kernel_file in "${kernel_files[@]}"; do
    [[ -f "$kernel_file" ]] || continue
    version="${kernel_file##*/vmlinuz-}"
    initrd="$ROOTFS/boot/initrd.img-$version"
    if [[ -s "$initrd" ]]; then pass "kernel and initramfs $version"; else fail "initramfs missing or empty for kernel $version"; fi
  done
fi

if [[ -d "$ROOTFS/var/lib/apt/lists" ]] && find "$ROOTFS/var/lib/apt/lists" -mindepth 1 -type f -print -quit | grep -q .; then
  fail "APT index files were not cleaned"
else
  pass "APT index cache cleaned"
fi

(( failed == 0 )) || exit 1
echo "Percent Astraea rootfs validation passed."
