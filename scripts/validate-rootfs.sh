#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"
ROOTFS="${1:-build/rootfs}"
[[ -d "$ROOTFS" ]] || { echo "Rootfs not found: $ROOTFS" >&2; exit 2; }
ROOTFS="$(cd -- "$ROOTFS" && pwd -P)"

for command_name in dpkg-query dpkg find readlink python3 cmp awk; do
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
  etc/os-release etc/os-release.debian etc/percent-release etc/default/grub
  etc/NetworkManager/conf.d/10-percent-dns.conf
  etc/passwd etc/group etc/shadow
  usr/share/keyrings/debian-archive-keyring.gpg etc/ssl/certs/ca-certificates.crt
  usr/sbin/grub-install usr/sbin/grub-mkconfig usr/bin/lsinitramfs
  usr/lib/systemd/systemd usr/bin/locale usr/bin/resolvectl usr/bin/which
  etc/apt/sources.list.d/percent.sources etc/hostname etc/hosts
  etc/machine-id etc/locale.gen etc/default/locale etc/timezone
  etc/localtime etc/resolv.conf etc/systemd/system/default.target
  bin/bash sbin/init usr/sbin/NetworkManager usr/bin/apt-get
  usr/sbin/update-initramfs usr/local/bin/bat usr/local/bin/fd usr/lib/percent/firstboot-setup etc/systemd/system/percent-firstboot.service var/lib/dpkg/status var/lib/dpkg/diversions
)
for path in "${required_paths[@]}"; do require_path "$path"; done

if awk -F: '$1 == "sudo" { found=1 } END { exit !found }' "$ROOTFS/etc/group"; then
  pass "sudo administrative group exists"
else
  fail "sudo administrative group is missing"
fi
if [[ -r "$ROOTFS/etc/shadow" ]]; then
  if awk -F: '$1 == "root" && $2 ~ /^[!*]/ { locked=1 } END { exit !locked }' "$ROOTFS/etc/shadow"; then
    pass "root password is locked in the build image"
  else
    fail "root password must remain locked until first-boot setup"
  fi
else
  printf '[SKIP] cannot read %s as the current user; rerun with root to verify root-account locking\n' "$ROOTFS/etc/shadow"
fi
if awk -F: '$3 >= 1000 && $3 != 65534 && $7 !~ /(nologin|false)$/ { found=1 } END { exit !found }' "$ROOTFS/etc/passwd"; then
  fail "build image contains a default human login account"
else
  pass "no default human login account is embedded"
fi

if [[ -f "$ROOTFS/etc/os-release" && ! -L "$ROOTFS/etc/os-release" ]]; then
  pass "Percent owns a regular /etc/os-release file"
else
  fail "/etc/os-release must be a regular Percent-owned file, not Debian's symlink"
fi
if awk 'NR % 3 == 1 { diverted=$0; if (getline > 0 && diverted == "/etc/os-release" && $0 == "/etc/os-release.debian") found=1 } END { exit !found }' "$ROOTFS/var/lib/dpkg/diversions"; then
  pass "Debian /etc/os-release path is locally diverted"
else
  fail "dpkg-divert record for /etc/os-release is missing"
fi
grep -qx 'ID=percent' "$ROOTFS/etc/os-release" && pass "os-release ID" || fail "os-release ID"
grep -qx 'VERSION_CODENAME=astraea' "$ROOTFS/etc/os-release" && pass "Astraea codename" || fail "Astraea codename"
grep -qx 'PERCENT_CODENAME="astraea"' "$ROOTFS/etc/percent-release" && pass "Percent release codename" || fail "Percent release codename"
grep -qx 'GRUB_DISTRIBUTOR="Percent Linux"' "$ROOTFS/etc/default/grub" && pass "GRUB distributor" || fail "GRUB distributor"
grep -qx 'GRUB_DISABLE_OS_PROBER=true' "$ROOTFS/etc/default/grub" && pass "GRUB os-prober disabled by default" || fail "GRUB os-prober policy"
grep -qx '\[main\]' "$ROOTFS/etc/NetworkManager/conf.d/10-percent-dns.conf" &&
  grep -qx 'dns=systemd-resolved' "$ROOTFS/etc/NetworkManager/conf.d/10-percent-dns.conf" &&
  pass "NetworkManager DNS integration" || fail "NetworkManager DNS integration"
[[ -s "$ROOTFS/usr/share/keyrings/debian-archive-keyring.gpg" ]] && pass "non-empty Debian archive keyring" || fail "Debian archive keyring missing or empty"
for platform_dir in i386-pc x86_64-efi; do
  if [[ -d "$ROOTFS/usr/lib/grub/$platform_dir" ]] &&
      find "$ROOTFS/usr/lib/grub/$platform_dir" -type f -name '*.mod' -print -quit | grep -q .; then
    pass "GRUB platform modules $platform_dir"
  else
    fail "GRUB platform modules missing or empty: $platform_dir"
  fi
done

grep -qx 'percent' "$ROOTFS/etc/hostname" && pass "hostname" || fail "hostname"
grep -qx 'LANG=en_US.UTF-8' "$ROOTFS/etc/default/locale" && pass "default locale" || fail "default locale"
grep -qx 'en_US.UTF-8 UTF-8' "$ROOTFS/etc/locale.gen" && pass "enabled locale" || fail "enabled locale"
grep -qx 'Etc/UTC' "$ROOTFS/etc/timezone" && pass "timezone" || fail "timezone"
require_link etc/localtime /usr/share/zoneinfo/Etc/UTC
require_link var/lib/dbus/machine-id /etc/machine-id
require_link etc/resolv.conf /run/systemd/resolve/stub-resolv.conf
require_link etc/systemd/system/default.target /lib/systemd/system/multi-user.target
require_link etc/systemd/system/multi-user.target.wants/percent-firstboot.service /etc/systemd/system/percent-firstboot.service
[[ -x "$ROOTFS/usr/lib/percent/firstboot-setup" ]] && pass "executable first-boot setup program" || fail "first-boot setup program is not executable"
grep -qx 'Before=getty.target getty@tty1.service' "$ROOTFS/etc/systemd/system/percent-firstboot.service" && pass "first-boot runs before tty1 getty" || fail "first-boot ordering"
grep -qx 'Restart=on-failure' "$ROOTFS/etc/systemd/system/percent-firstboot.service" && pass "first-boot retries after failure" || fail "first-boot retry policy"
grep -qx 'RestartSec=5s' "$ROOTFS/etc/systemd/system/percent-firstboot.service" && pass "first-boot retry delay" || fail "first-boot retry delay"
grep -qx 'TTYPath=/dev/console' "$ROOTFS/etc/systemd/system/percent-firstboot.service" && pass "first-boot uses system console" || fail "first-boot console"
grep -qx 'After=percent-firstboot.service' "$ROOTFS/etc/systemd/system/getty@tty1.service.d/10-percent-firstboot.conf" && pass "tty1 waits for first-boot service" || fail "tty1 first-boot ordering"
grep -qx 'ConditionPathExists=/var/lib/percent/firstboot-complete' "$ROOTFS/etc/systemd/system/getty@tty1.service.d/10-percent-firstboot.conf" && pass "tty1 waits for setup completion marker" || fail "tty1 completion gate"
require_link usr/local/bin/bat /usr/bin/batcat
require_link usr/local/bin/fd /usr/bin/fdfind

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
if [[ ! -e "$ROOTFS/etc/apt/sources.list" && ! -L "$ROOTFS/etc/apt/sources.list" ]]; then
  pass "legacy sources.list absent"
else
  fail "legacy sources.list causes duplicate source configuration"
fi
mapfile -t apt_source_files < <(find "$ROOTFS/etc/apt" -maxdepth 2 \( -type f -o -type l \) \
  \( -name '*.list' -o -name '*.sources' -o -name 'sources.list' \) | sort)
if [[ "${#apt_source_files[@]}" -eq 1 && "${apt_source_files[0]}" == "$ROOTFS/etc/apt/sources.list.d/percent.sources" ]]; then
  pass "exactly one reviewed deb822 APT source file"
else
  fail "unexpected or duplicate APT source files: ${apt_source_files[*]:-none}"
fi
grep -q '^Suites: trixie trixie-updates$' "$ROOTFS/etc/apt/sources.list.d/percent.sources" && pass "Debian Trixie APT suites" || fail "Debian Trixie APT suites"
grep -q '^Suites: trixie-security$' "$ROOTFS/etc/apt/sources.list.d/percent.sources" && pass "Debian security suite" || fail "Debian security suite"
grep -q '^Components: main contrib non-free non-free-firmware$' "$ROOTFS/etc/apt/sources.list.d/percent.sources" && pass "APT components" || fail "APT components"
[[ "$(grep -c '^Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg$' "$ROOTFS/etc/apt/sources.list.d/percent.sources")" -eq 2 ]] && pass "APT archive keyring binding" || fail "APT archive keyring binding"

manifest_packages=()
for manifest in "$PROJECT_ROOT/config/packages.debian-base" "$PROJECT_ROOT/config/packages.percent-base"; do
  if [[ ! -f "$manifest" ]]; then fail "package manifest missing: $manifest"; continue; fi
  while IFS= read -r package; do
    [[ -n "$package" ]] && manifest_packages+=("$package")
  done < <(grep -Ev '^[[:space:]]*(#|$)' "$manifest" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
done

for package in "${manifest_packages[@]}"; do
  status="$(dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)"
  if [[ "$status" == "installed" ]]; then pass "package $package"; else fail "manifest package $package is not installed (status: ${status:-missing})"; fi
done

if audit_output="$(dpkg --admindir="$ROOTFS/var/lib/dpkg" --audit 2>&1)"; then
  if [[ -n "$audit_output" ]]; then
    fail "dpkg reports inconsistent package state: $audit_output"
  else
    pass "dpkg package database has no pending configuration"
  fi
else
  fail "dpkg audit command failed: $audit_output"
fi

if [[ "$ROOTFS" == "$PROJECT_ROOT/build/rootfs" ]] && { [[ -e "$PROJECT_ROOT/build/manifest.txt" ]] || [[ -e "$PROJECT_ROOT/build/packages.lock.tsv" ]] || [[ -e "$PROJECT_ROOT/build/sbom.spdx.json" ]]; }; then
  if [[ -s "$PROJECT_ROOT/build/manifest.txt" && -s "$PROJECT_ROOT/build/packages.lock.tsv" && -s "$PROJECT_ROOT/build/sbom.spdx.json" ]]; then
    expected_lock_sha="$(sed -n 's/^package_lock_sha256=//p' "$PROJECT_ROOT/build/manifest.txt" | head -n 1)"
    actual_lock_sha="$(sha256sum "$PROJECT_ROOT/build/packages.lock.tsv" | awk '{print $1}')"
    expected_lock_count="$(sed -n 's/^installed_package_count=//p' "$PROJECT_ROOT/build/manifest.txt" | head -n 1)"
    actual_lock_count="$(wc -l < "$PROJECT_ROOT/build/packages.lock.tsv" | tr -d ' ')"
    [[ -n "$expected_lock_sha" && "$expected_lock_sha" == "$actual_lock_sha" ]] && pass "installed package lock checksum" || fail "installed package lock checksum mismatch"
    [[ -n "$expected_lock_count" && "$expected_lock_count" == "$actual_lock_count" ]] && pass "installed package lock count" || fail "installed package lock count mismatch"
    actual_dpkg_lock="$(mktemp)"
    dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W \
      -f='${binary:Package}\t${Version}\t${Architecture}\t${db:Status-Abbrev}\n' | \
      awk -F '\t' '$4 ~ /^ii/ { print }' | LC_ALL=C sort > "$actual_dpkg_lock"
    if cmp -s "$PROJECT_ROOT/build/packages.lock.tsv" "$actual_dpkg_lock"; then
      pass "package lock matches the RootFS dpkg database"
    else
      fail "package lock does not match the RootFS dpkg database"
    fi
    rm -f "$actual_dpkg_lock"
    expected_sbom_sha="$(sed -n 's/^sbom_sha256=//p' "$PROJECT_ROOT/build/manifest.txt" | head -n 1)"
    actual_sbom_sha="$(sha256sum "$PROJECT_ROOT/build/sbom.spdx.json" | awk '{print $1}')"
    [[ -n "$expected_sbom_sha" && "$expected_sbom_sha" == "$actual_sbom_sha" ]] && pass "SBOM checksum" || fail "SBOM checksum mismatch"
    # shellcheck disable=SC1091
    source "$PROJECT_ROOT/config/release.conf"
    if python3 "$PROJECT_ROOT/scripts/generate-sbom.py" \
      --package-lock "$PROJECT_ROOT/build/packages.lock.tsv" \
      --output "$PROJECT_ROOT/build/sbom.spdx.json" \
      --name "$PERCENT_PRETTY_NAME $ARCHITECTURE Root Filesystem" \
      --snapshot-id "$DEBIAN_SNAPSHOT_ID" --check; then
      pass "SPDX package inventory matches installed package lock"
    else
      fail "SPDX package inventory validation"
    fi
  else
    fail "build manifest, package lock, and SPDX SBOM must all exist and be non-empty"
  fi
else
  pass "build-artifact checks skipped for a non-build RootFS target"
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
