#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/release.conf"

TARGET="${ROOT_DIR}/build/rootfs"
PACKAGE_FILE="${ROOT_DIR}/config/packages.base"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with elevated privileges: sudo $0" >&2
  exit 1
fi

for command_name in debootstrap chroot; do
  command -v "$command_name" >/dev/null || {
    echo "Missing build dependency: $command_name" >&2
    exit 1
  }
done

[[ -s "$PACKAGE_FILE" ]] || { echo "Package list is empty: $PACKAGE_FILE" >&2; exit 1; }

if [[ -d "$TARGET" ]] && [[ -n "$(find "$TARGET" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
  echo "Refusing to overwrite a non-empty target: $TARGET" >&2
  echo "Remove build/rootfs explicitly before starting a clean build." >&2
  exit 1
fi

mkdir -p "$TARGET"
mapfile -t PACKAGES < <(grep -Ev '^[[:space:]]*(#|$)' "$PACKAGE_FILE" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')

echo "Bootstrapping Debian ${DEBIAN_SUITE} for ${ARCHITECTURE}..."
debootstrap --arch="$ARCHITECTURE" --variant=minbase \
  "$DEBIAN_SUITE" "$TARGET" "$DEBIAN_MIRROR"

install -D -m 0644 "$ROOT_DIR/system/etc/os-release" "$TARGET/etc/os-release"
install -D -m 0644 "$ROOT_DIR/system/etc/percent-release" "$TARGET/etc/percent-release"
install -D -m 0644 "$ROOT_DIR/system/etc/apt/sources.list.d/percent.sources" \
  "$TARGET/etc/apt/sources.list.d/percent.sources"

echo "Installing Percent base packages..."
chroot "$TARGET" apt-get update
chroot "$TARGET" apt-get install -y --no-install-recommends "${PACKAGES[@]}"
chroot "$TARGET" apt-get clean
rm -rf "$TARGET/var/lib/apt/lists/"*

# Stable machine identity is generated on first boot, not during image builds.
: > "$TARGET/etc/machine-id"
rm -f "$TARGET/var/lib/dbus/machine-id"
ln -s /etc/machine-id "$TARGET/var/lib/dbus/machine-id"

printf '%s\n' "percent" > "$TARGET/etc/hostname"
install -D -m 0644 /dev/null "$TARGET/etc/hosts"
cat > "$TARGET/etc/hosts" <<'HOSTS'
127.0.0.1 localhost
127.0.1.1 percent
::1 localhost ip6-localhost ip6-loopback
HOSTS

install -D -m 0644 /dev/null "$TARGET/etc/locale.gen"
grep -q '^en_US.UTF-8 UTF-8$' "$TARGET/etc/locale.gen" || \
  printf '%s\n' 'en_US.UTF-8 UTF-8' >> "$TARGET/etc/locale.gen"
printf '%s\n' 'LANG=en_US.UTF-8' > "$TARGET/etc/default/locale"
printf '%s\n' 'Etc/UTC' > "$TARGET/etc/timezone"
ln -snf /usr/share/zoneinfo/Etc/UTC "$TARGET/etc/localtime"

# Enable essential services in the target without starting them on the builder.
chroot "$TARGET" systemctl enable NetworkManager.service
chroot "$TARGET" systemctl enable systemd-timesyncd.service
chroot "$TARGET" systemctl enable systemd-resolved.service

mkdir -p "$ROOT_DIR/build"
{
  printf 'name=%s\n' "$PERCENT_NAME"
  printf 'version=%s\n' "$PERCENT_VERSION"
  printf 'codename=%s\n' "$PERCENT_CODENAME"
  printf 'debian_suite=%s\n' "$DEBIAN_SUITE"
  printf 'architecture=%s\n' "$ARCHITECTURE"
  printf 'kernel_package=%s\n' 'linux-image-amd64'
  printf 'initramfs=%s\n' 'initramfs-tools'
  printf 'built_at=%s\n' "$(date -u +%FT%TZ)"
} > "$ROOT_DIR/build/manifest.txt"

echo "Percent base root filesystem created at: $TARGET"
