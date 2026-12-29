#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/release.conf"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/kernel.conf"

TARGET="${PERCENT_ROOTFS_TARGET:-${ROOT_DIR}/build/rootfs}"
DEBIAN_PACKAGE_FILE="${ROOT_DIR}/config/packages.debian-base"
PERCENT_PACKAGE_FILE="${ROOT_DIR}/config/packages.percent-base"
BUILD_SOURCE_TEMPLATE="${ROOT_DIR}/system/etc/apt/sources.list.d/percent-build.sources"
KEYRING="/usr/share/keyrings/debian-archive-keyring.gpg"
COMPONENTS="main,contrib,non-free,non-free-firmware"
MOUNT_POINTS=()
TARGET_SAFE_TO_CLEAN=0

cleanup() {
  local status=$?
  local index all_unmounted=1 cleanup_failed=0 mount_path
  trap - EXIT

  for ((index=${#MOUNT_POINTS[@]}-1; index>=0; index--)); do
    mount_path="${MOUNT_POINTS[index]}"
    if mountpoint -q "$mount_path" 2>/dev/null; then
      if ! umount -R "$mount_path"; then
        echo "Cleanup error: could not recursively unmount $mount_path." >&2
        cleanup_failed=1
      fi
    fi
  done

  for virtual_fs in dev proc sys run; do
    if mountpoint -q "$TARGET/$virtual_fs" 2>/dev/null; then
      echo "Cleanup error: $TARGET/$virtual_fs is still mounted." >&2
      all_unmounted=0
    fi
  done

  if (( cleanup_failed == 1 || all_unmounted == 0 )); then
    echo "Retaining the RootFS target because mount cleanup was not confirmed: $TARGET" >&2
    all_unmounted=0
    (( status != 0 )) || status=1
  fi

  if (( status != 0 && TARGET_SAFE_TO_CLEAN == 1 && all_unmounted == 1 && cleanup_failed == 0 )); then
    rm -rf -- "$TARGET"
  fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with elevated privileges: sudo $0" >&2
  exit 1
fi
for command_name in debootstrap chroot mount umount mountpoint systemctl dpkg-query wget gpgv python3 date; do
  command -v "$command_name" >/dev/null || {
    echo "Missing build dependency: $command_name" >&2
    exit 1
  }
done
[[ -s "$KEYRING" ]] || { echo "Missing Debian archive keyring: $KEYRING" >&2; exit 1; }
[[ "${DEBIAN_SNAPSHOT_ID:-}" =~ ^[0-9]{8}T[0-9]{6}Z$ ]] || {
  echo "DEBIAN_SNAPSHOT_ID must use YYYYMMDDTHHMMSSZ in config/release.conf." >&2
  exit 1
}
[[ -n "${DEBIAN_MIRROR:-}" && -n "${DEBIAN_SECURITY_MIRROR:-}" ]] || {
  echo "Debian snapshot mirror URLs must be configured." >&2
  exit 1
}
SNAPSHOT_MAIN_URI="${DEBIAN_MIRROR%/}/${DEBIAN_SNAPSHOT_ID}"
SNAPSHOT_SECURITY_URI="${DEBIAN_SECURITY_MIRROR%/}/${DEBIAN_SNAPSHOT_ID}"
SOURCE_DATE_EPOCH="$(date -u -d "${DEBIAN_SNAPSHOT_ID:0:8} ${DEBIAN_SNAPSHOT_ID:9:2}:${DEBIAN_SNAPSHOT_ID:11:2}:${DEBIAN_SNAPSHOT_ID:13:2} UTC" +%s)"
SBOM_NAME="${PERCENT_PRETTY_NAME} ${ARCHITECTURE} Root Filesystem"

for package_file in "$DEBIAN_PACKAGE_FILE" "$PERCENT_PACKAGE_FILE"; do
  [[ -f "$package_file" ]] || { echo "Missing package manifest: $package_file" >&2; exit 1; }
done
if [[ -L "$TARGET" ]]; then
  echo "Refusing to use a symlink as the rootfs target: $TARGET" >&2
  exit 1
fi
if mountpoint -q "$TARGET" 2>/dev/null; then
  echo "Refusing to build over a mounted filesystem: $TARGET" >&2
  exit 1
fi
if [[ -d "$TARGET" ]] && [[ -n "$(find "$TARGET" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
  echo "Refusing to overwrite a non-empty target: $TARGET" >&2
  echo "Remove build/rootfs explicitly before starting a clean build." >&2
  exit 1
fi

TARGET_SAFE_TO_CLEAN=1
mkdir -p "$TARGET"

read_package_manifest() {
  local manifest="$1"
  mapfile -t REPLY < <(grep -Ev '^[[:space:]]*(#|$)' "$manifest" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
  for package in "${REPLY[@]}"; do
    [[ "$package" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] || {
      echo "Invalid package name in $manifest: $package" >&2
      return 1
    }
  done
}
read_package_manifest "$DEBIAN_PACKAGE_FILE"
DEBIAN_PACKAGES=("${REPLY[@]}")
read_package_manifest "$PERCENT_PACKAGE_FILE"
PERCENT_PACKAGES=("${REPLY[@]}")
(("${#DEBIAN_PACKAGES[@]}" > 0)) || { echo "Debian base package manifest must not be empty." >&2; exit 1; }

echo "Bootstrapping Debian ${DEBIAN_SUITE} for ${ARCHITECTURE}..."
debootstrap --arch="$ARCHITECTURE" --variant=minbase --include=ca-certificates \
  --components="$COMPONENTS" --keyring="$KEYRING" \
  "$DEBIAN_SUITE" "$TARGET" "$SNAPSHOT_MAIN_URI"

# Debian owns /etc/os-release through base-files. Divert its path before
# installing Percent identity so future base-files upgrades preserve it.
chroot "$TARGET" dpkg-divert --local --add --rename \
  --divert /etc/os-release.debian /etc/os-release

# Seed the target with the archive keyring used by its Signed-By source entry.
install -D -m 0644 "$KEYRING" "$TARGET/usr/share/keyrings/debian-archive-keyring.gpg"

rm -f "$TARGET/etc/apt/sources.list"
install -D -m 0644 "$ROOT_DIR/system/etc/os-release" "$TARGET/etc/os-release"
install -D -m 0644 "$ROOT_DIR/system/etc/percent-release" "$TARGET/etc/percent-release"
install -D -m 0644 "$ROOT_DIR/system/etc/default/grub" "$TARGET/etc/default/grub"
install -D -m 0755 "$ROOT_DIR/system/usr/lib/percent/firstboot-setup" "$TARGET/usr/lib/percent/firstboot-setup"
install -D -m 0644 "$ROOT_DIR/system/etc/systemd/system/percent-firstboot.service" "$TARGET/etc/systemd/system/percent-firstboot.service"
install -D -m 0644 "$ROOT_DIR/system/etc/systemd/system/getty@tty1.service.d/10-percent-firstboot.conf" \
  "$TARGET/etc/systemd/system/getty@tty1.service.d/10-percent-firstboot.conf"
install -D -m 0755 "$ROOT_DIR/system/usr/sbin/percent-generation" "$TARGET/usr/sbin/percent-generation"
install -D -m 0755 "$ROOT_DIR/system/etc/grub.d/41_percent_generations" "$TARGET/etc/grub.d/41_percent_generations"
install -D -m 0644 "$ROOT_DIR/system/etc/apt/apt.conf.d/80-percent-generation" "$TARGET/etc/apt/apt.conf.d/80-percent-generation"
install -D -m 0644 "$ROOT_DIR/system/etc/NetworkManager/conf.d/10-percent-dns.conf" \
  "$TARGET/etc/NetworkManager/conf.d/10-percent-dns.conf"

# Replace bootstrap sources with the immutable build-only snapshot source.
mkdir -p "$TARGET/etc/apt/sources.list.d"
rm -f "$TARGET/etc/apt/sources.list"
find "$TARGET/etc/apt/sources.list.d" -maxdepth 1 \
  \( -type f -o -type l \) \( -name "*.list" -o -name "*.sources" \) -delete
sed \
  -e "s|@DEBIAN_MIRROR@|${DEBIAN_MIRROR%/}|g" \
  -e "s|@DEBIAN_SECURITY_MIRROR@|${DEBIAN_SECURITY_MIRROR%/}|g" \
  -e "s|@DEBIAN_SNAPSHOT_ID@|${DEBIAN_SNAPSHOT_ID}|g" \
  "$BUILD_SOURCE_TEMPLATE" > "$TARGET/etc/apt/sources.list.d/percent-build.sources"

# Keep maintainer scripts from starting services inside the build chroot.
if [[ -e "$TARGET/usr/sbin/policy-rc.d" ]]; then
  echo "Unexpected policy-rc.d already exists in fresh rootfs." >&2
  exit 1
fi
cat > "$TARGET/usr/sbin/policy-rc.d" <<'POLICY'
#!/bin/sh
exit 101
POLICY
chmod 0755 "$TARGET/usr/sbin/policy-rc.d"

for virtual_fs in dev proc sys run; do
  mount --rbind "/$virtual_fs" "$TARGET/$virtual_fs"
  MOUNT_POINTS+=("$TARGET/$virtual_fs")
  mount --make-rslave "$TARGET/$virtual_fs"
done

echo "Installing Debian foundation packages (${#DEBIAN_PACKAGES[@]})..."
DEBIAN_FRONTEND=noninteractive chroot "$TARGET" apt-get -o Acquire::Retries=3 update
DEBIAN_FRONTEND=noninteractive chroot "$TARGET" apt-get -o Dpkg::Options::=--force-confold \
  install -y --no-install-recommends "${DEBIAN_PACKAGES[@]}"
if (("${#PERCENT_PACKAGES[@]}" > 0)); then
  echo "Installing Percent integration packages (${#PERCENT_PACKAGES[@]})..."
  DEBIAN_FRONTEND=noninteractive chroot "$TARGET" apt-get -o Dpkg::Options::=--force-confold \
    install -y --no-install-recommends "${PERCENT_PACKAGES[@]}"
else
  echo "No separately packaged Percent components are selected yet."
fi

# Debian ships these utilities under different executable names than their
# widely used upstream commands. Keep both names available to users.
install -d "$TARGET/usr/local/bin"
ln -sfn /usr/bin/batcat "$TARGET/usr/local/bin/bat"
ln -sfn /usr/bin/fdfind "$TARGET/usr/local/bin/fd"

rm -f "$TARGET/usr/sbin/policy-rc.d"

# Keep the immutable build sources out of the installed operating system.
rm -f "$TARGET/etc/apt/sources.list.d/percent-build.sources"
install -D -m 0644 "$ROOT_DIR/system/etc/apt/sources.list.d/percent.sources" \
  "$TARGET/etc/apt/sources.list.d/percent.sources"

grep -q '^en_US.UTF-8 UTF-8$' "$TARGET/etc/locale.gen" || \
  printf '%s\n' 'en_US.UTF-8 UTF-8' >> "$TARGET/etc/locale.gen"
chroot "$TARGET" locale-gen
printf '%s\n' 'LANG=en_US.UTF-8' > "$TARGET/etc/default/locale"
printf '%s\n' 'Etc/UTC' > "$TARGET/etc/timezone"
ln -snf /usr/share/zoneinfo/Etc/UTC "$TARGET/etc/localtime"

: > "$TARGET/etc/machine-id"
mkdir -p "$TARGET/var/lib/dbus"
rm -f "$TARGET/var/lib/dbus/machine-id"
ln -s /etc/machine-id "$TARGET/var/lib/dbus/machine-id"
printf '%s\n' "percent" > "$TARGET/etc/hostname"
cat > "$TARGET/etc/hosts" <<'HOSTS'
127.0.0.1 localhost
127.0.1.1 percent
::1 localhost ip6-localhost ip6-loopback
HOSTS

mkdir -p "$TARGET/etc/systemd/system"
ln -snf /lib/systemd/system/multi-user.target "$TARGET/etc/systemd/system/default.target"
systemctl --root="$TARGET" enable percent-firstboot.service
systemctl --root="$TARGET" enable NetworkManager.service
systemctl --root="$TARGET" enable systemd-timesyncd.service
systemctl --root="$TARGET" enable systemd-resolved.service
ln -snf /run/systemd/resolve/stub-resolv.conf "$TARGET/etc/resolv.conf"

dpkg-query --admindir="$TARGET/var/lib/dpkg" -W -f='${db:Status-Status}\n' apt |
  grep -qx 'installed'
chroot "$TARGET" apt-get clean
rm -rf "$TARGET/var/lib/apt/lists/"*
# Do not ship package-manager logs created only by the image build.
if [[ -d "$TARGET/var/log" ]]; then
  find "$TARGET/var/log" -type f -exec truncate -s 0 {} +
fi

mkdir -p "$ROOT_DIR/build"
manifest_tmp="$ROOT_DIR/build/manifest.txt.tmp"
package_lock_tmp="$ROOT_DIR/build/packages.lock.tsv.tmp"
dpkg-query --admindir="$TARGET/var/lib/dpkg" -W \
  -f='${binary:Package}\t${Version}\t${Architecture}\t${db:Status-Abbrev}\n' | \
  awk -F '\t' '$4 ~ /^ii/ { print }' | LC_ALL=C sort > "$package_lock_tmp"
mv -f "$package_lock_tmp" "$ROOT_DIR/build/packages.lock.tsv"
installed_package_count="$(wc -l < "$ROOT_DIR/build/packages.lock.tsv" | tr -d " ")"
python3 "$ROOT_DIR/scripts/generate-sbom.py" \
  --package-lock "$ROOT_DIR/build/packages.lock.tsv" \
  --output "$ROOT_DIR/build/sbom.spdx.json" \
  --name "$SBOM_NAME" \
  --snapshot-id "$DEBIAN_SNAPSHOT_ID"
sbom_sha256="$(sha256sum "$ROOT_DIR/build/sbom.spdx.json" | awk '{print $1}')"
package_lock_sha256="$(sha256sum "$ROOT_DIR/build/packages.lock.tsv" | awk '{print $1}')"
{
  printf 'name=%s\n' "$PERCENT_NAME"
  printf 'pretty_name=%s\n' "$PERCENT_PRETTY_NAME"
  printf 'version=%s\n' "$PERCENT_VERSION"
  printf 'codename=%s\n' "$PERCENT_CODENAME"
  printf 'debian_suite=%s\n' "$DEBIAN_SUITE"
  printf 'debian_snapshot_id=%s\n' "$DEBIAN_SNAPSHOT_ID"
  printf 'debian_snapshot_main_uri=%s\n' "$SNAPSHOT_MAIN_URI"
  printf 'debian_snapshot_security_uri=%s\n' "$SNAPSHOT_SECURITY_URI"
  printf 'runtime_debian_mirror=%s\n' 'https://deb.debian.org/debian'
  printf 'runtime_debian_security_mirror=%s\n' 'https://security.debian.org/debian-security'
  printf 'source_date_epoch=%s\n' "$SOURCE_DATE_EPOCH"
  printf 'sbom_sha256=%s\n' "$sbom_sha256"
  printf 'architecture=%s\n' "$ARCHITECTURE"
  printf 'runtime_apt_sources_sha256=%s\n' "$(sha256sum "$ROOT_DIR/system/etc/apt/sources.list.d/percent.sources" | awk '{print $1}')"
  printf 'build_apt_sources_template_sha256=%s\n' "$(sha256sum "$BUILD_SOURCE_TEMPLATE" | awk '{print $1}')"
  printf 'debian_manifest_sha256=%s\n' "$(sha256sum "$DEBIAN_PACKAGE_FILE" | awk '{print $1}')"
  printf 'percent_manifest_sha256=%s\n' "$(sha256sum "$PERCENT_PACKAGE_FILE" | awk '{print $1}')"
  printf 'os_release_sha256=%s\n' "$(sha256sum "$ROOT_DIR/system/etc/os-release" | awk '{print $1}')"
  printf 'percent_release_sha256=%s\n' "$(sha256sum "$ROOT_DIR/system/etc/percent-release" | awk '{print $1}')"
  printf 'debian_base_package_count=%s\n' "${#DEBIAN_PACKAGES[@]}"
  printf 'percent_base_package_count=%s\n' "${#PERCENT_PACKAGES[@]}"
  printf 'installed_package_count=%s\n' "$installed_package_count"
  printf 'package_lock_sha256=%s\n' "$package_lock_sha256"
  printf 'kernel_package=%s\n' 'linux-image-amd64'
  printf 'kernel_package_source=%s\n' 'debian-trixie'
  printf 'kernel_target_policy=%s\n' "$PERCENT_KERNEL_POLICY"
  printf 'kernel_target_version=%s\n' "$PERCENT_KERNEL_VERSION"
  printf 'kernel_target_minimum_stable=%s\n' "$PERCENT_KERNEL_MINIMUM_STABLE"
  printf 'kernel_target_status=%s\n' "$PERCENT_KERNEL_STATUS"
  printf 'initramfs=%s\n' 'initramfs-tools'
} > "$manifest_tmp"
mv -f "$manifest_tmp" "$ROOT_DIR/build/manifest.txt"
echo "Percent base root filesystem created at: $TARGET"
