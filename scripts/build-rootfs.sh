#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/release.conf"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/kernel.conf"

TARGET="${ROOT_DIR}/build/rootfs"
DEBIAN_PACKAGE_FILE="${ROOT_DIR}/config/packages.debian-base"
PERCENT_PACKAGE_FILE="${ROOT_DIR}/config/packages.percent-base"
MOUNT_POINTS=()

cleanup_mounts() {
  for mount_point in "${MOUNT_POINTS[@]:-}"; do
    umount -R "$mount_point" 2>/dev/null || true
  done
}
trap cleanup_mounts EXIT

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with elevated privileges: sudo $0" >&2
  exit 1
fi

for command_name in debootstrap chroot mount umount systemctl; do
  command -v "$command_name" >/dev/null || {
    echo "Missing build dependency: $command_name" >&2
    exit 1
  }
done

for package_file in "$DEBIAN_PACKAGE_FILE" "$PERCENT_PACKAGE_FILE"; do
  [[ -f "$package_file" ]] || {
    echo "Missing package manifest: $package_file" >&2
    exit 1
  }
done

if [[ -d "$TARGET" ]] && [[ -n "$(find "$TARGET" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
  echo "Refusing to overwrite a non-empty target: $TARGET" >&2
  echo "Remove build/rootfs explicitly before starting a clean build." >&2
  exit 1
fi

mkdir -p "$TARGET"
read_package_manifest() {
  local manifest="$1"
  mapfile -t REPLY < <(grep -Ev '^[[:space:]]*(#|$)' "$manifest" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
}
read_package_manifest "$DEBIAN_PACKAGE_FILE"
DEBIAN_PACKAGES=("${REPLY[@]}")
read_package_manifest "$PERCENT_PACKAGE_FILE"
PERCENT_PACKAGES=("${REPLY[@]}")

(("${#DEBIAN_PACKAGES[@]}" > 0)) || {
  echo "Debian base package manifest must not be empty." >&2
  exit 1
}

echo "Bootstrapping Debian ${DEBIAN_SUITE} for ${ARCHITECTURE}..."
debootstrap --arch="$ARCHITECTURE" --variant=minbase \
  "$DEBIAN_SUITE" "$TARGET" "$DEBIAN_MIRROR"

install -D -m 0644 "$ROOT_DIR/system/etc/os-release" "$TARGET/etc/os-release"
install -D -m 0644 "$ROOT_DIR/system/etc/percent-release" "$TARGET/etc/percent-release"
install -D -m 0644 "$ROOT_DIR/system/etc/apt/sources.list.d/percent.sources" \
  "$TARGET/etc/apt/sources.list.d/percent.sources"

for virtual_fs in dev proc sys run; do
  mount --rbind "/$virtual_fs" "$TARGET/$virtual_fs"
  mount --make-rslave "$TARGET/$virtual_fs"
  MOUNT_POINTS+=("$TARGET/$virtual_fs")
done

echo "Installing Debian foundation packages (${#DEBIAN_PACKAGES[@]})..."
chroot "$TARGET" apt-get update
chroot "$TARGET" apt-get install -y --no-install-recommends "${DEBIAN_PACKAGES[@]}"

if (("${#PERCENT_PACKAGES[@]}" > 0)); then
  echo "Installing Percent integration packages (${#PERCENT_PACKAGES[@]})..."
  chroot "$TARGET" apt-get install -y --no-install-recommends "${PERCENT_PACKAGES[@]}"
else
  echo "No separately packaged Percent components are selected yet."
fi

grep -q '^en_US.UTF-8 UTF-8
rm -rf "$TARGET/var/lib/apt/lists/"*

: > "$TARGET/etc/machine-id"
rm -f "$TARGET/var/lib/dbus/machine-id"
ln -s /etc/machine-id "$TARGET/var/lib/dbus/machine-id"

printf '%s\n' "percent" > "$TARGET/etc/hostname"
cat > "$TARGET/etc/hosts" <<'HOSTS'
127.0.0.1 localhost
127.0.1.1 percent
::1 localhost ip6-localhost ip6-loopback
HOSTS

printf '%s\n' 'LANG=en_US.UTF-8' > "$TARGET/etc/default/locale"
printf '%s\n' 'Etc/UTC' > "$TARGET/etc/timezone"
ln -snf /usr/share/zoneinfo/Etc/UTC "$TARGET/etc/localtime"

systemctl --root="$TARGET" enable NetworkManager.service
systemctl --root="$TARGET" enable systemd-timesyncd.service
systemctl --root="$TARGET" enable systemd-resolved.service
ln -snf /run/systemd/resolve/stub-resolv.conf "$TARGET/etc/resolv.conf"

mkdir -p "$ROOT_DIR/build"
{
  printf 'name=%s\n' "$PERCENT_NAME"
  printf 'version=%s\n' "$PERCENT_VERSION"
  printf 'codename=%s\n' "$PERCENT_CODENAME"
  printf 'debian_suite=%s\n' "$DEBIAN_SUITE"
  printf 'architecture=%s\n' "$ARCHITECTURE"
  printf 'debian_base_package_count=%s\n' "${#DEBIAN_PACKAGES[@]}"
  printf 'percent_base_package_count=%s\n' "${#PERCENT_PACKAGES[@]}"
  printf 'kernel_package=%s\n' 'linux-image-amd64'
  printf 'kernel_package_source=%s\n' 'debian-trixie'
  printf 'kernel_target_policy=%s\n' "$PERCENT_KERNEL_POLICY"
  printf 'kernel_target_version=%s\n' "$PERCENT_KERNEL_VERSION"
  printf 'kernel_target_minimum_stable=%s\n' "$PERCENT_KERNEL_MINIMUM_STABLE"
  printf 'kernel_target_status=%s\n' "$PERCENT_KERNEL_STATUS"
  printf 'initramfs=%s\n' 'initramfs-tools'
  printf 'built_at=%s\n' "$(date -u +%FT%TZ)"
} > "$ROOT_DIR/build/manifest.txt"

echo "Percent base root filesystem created at: $TARGET"
 "$TARGET/etc/locale.gen" || \
  printf '%s\n' 'en_US.UTF-8 UTF-8' >> "$TARGET/etc/locale.gen"
chroot "$TARGET" locale-gen
chroot "$TARGET" apt-get clean
rm -rf "$TARGET/var/lib/apt/lists/"*

: > "$TARGET/etc/machine-id"
rm -f "$TARGET/var/lib/dbus/machine-id"
ln -s /etc/machine-id "$TARGET/var/lib/dbus/machine-id"

printf '%s\n' "percent" > "$TARGET/etc/hostname"
cat > "$TARGET/etc/hosts" <<'HOSTS'
127.0.0.1 localhost
127.0.1.1 percent
::1 localhost ip6-localhost ip6-loopback
HOSTS

grep -q '^en_US.UTF-8 UTF-8$' "$TARGET/etc/locale.gen" || \
  printf '%s\n' 'en_US.UTF-8 UTF-8' >> "$TARGET/etc/locale.gen"
printf '%s\n' 'LANG=en_US.UTF-8' > "$TARGET/etc/default/locale"
printf '%s\n' 'Etc/UTC' > "$TARGET/etc/timezone"
ln -snf /usr/share/zoneinfo/Etc/UTC "$TARGET/etc/localtime"

systemctl --root="$TARGET" enable NetworkManager.service
systemctl --root="$TARGET" enable systemd-timesyncd.service
systemctl --root="$TARGET" enable systemd-resolved.service

mkdir -p "$ROOT_DIR/build"
{
  printf 'name=%s\n' "$PERCENT_NAME"
  printf 'version=%s\n' "$PERCENT_VERSION"
  printf 'codename=%s\n' "$PERCENT_CODENAME"
  printf 'debian_suite=%s\n' "$DEBIAN_SUITE"
  printf 'architecture=%s\n' "$ARCHITECTURE"
  printf 'debian_base_package_count=%s\n' "${#DEBIAN_PACKAGES[@]}"
  printf 'percent_base_package_count=%s\n' "${#PERCENT_PACKAGES[@]}"
  printf 'kernel_package=%s\n' 'linux-image-amd64'
  printf 'kernel_package_source=%s\n' 'debian-trixie'
  printf 'kernel_target_policy=%s\n' "$PERCENT_KERNEL_POLICY"
  printf 'kernel_target_version=%s\n' "$PERCENT_KERNEL_VERSION"
  printf 'kernel_target_minimum_stable=%s\n' "$PERCENT_KERNEL_MINIMUM_STABLE"
  printf 'kernel_target_status=%s\n' "$PERCENT_KERNEL_STATUS"
  printf 'initramfs=%s\n' 'initramfs-tools'
  printf 'built_at=%s\n' "$(date -u +%FT%TZ)"
} > "$ROOT_DIR/build/manifest.txt"

echo "Percent base root filesystem created at: $TARGET"
