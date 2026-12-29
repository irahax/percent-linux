#!/usr/bin/env bash
set -Eeuo pipefail

PACKAGE_DIR="${1:-build/kernel-packages}"
EXPECTED_VERSION="${2:-7.3.11-percent1}"
[[ -d "$PACKAGE_DIR" ]] || { echo "Package directory not found: $PACKAGE_DIR" >&2; exit 2; }

shopt -s nullglob
packages=("$PACKAGE_DIR"/*.deb)
(("${#packages[@]}" > 0)) || { echo "No kernel Debian packages found." >&2; exit 1; }

image_package=""
for package in "${packages[@]}"; do
  name="$(dpkg-deb -f "$package" Package)"
  version="$(dpkg-deb -f "$package" Version)"
  arch="$(dpkg-deb -f "$package" Architecture)"
  [[ "$version" == "$EXPECTED_VERSION" ]] || { echo "Unexpected package version: $name $version" >&2; exit 1; }
  [[ "$arch" == "amd64" ]] || { echo "Unexpected package architecture: $name $arch" >&2; exit 1; }
  if [[ "$name" == linux-image-*percent* ]]; then image_package="$package"; fi
done

[[ -n "$image_package" ]] || { echo "No Percent linux-image package was produced." >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
dpkg-deb -x "$image_package" "$tmp/root"

kernel_image="$(find "$tmp/root/boot" -maxdepth 1 -type f -name 'vmlinuz-*' -print -quit)"
[[ -n "$kernel_image" ]] || { echo "Kernel image is missing from the Debian package." >&2; exit 1; }

module_dir="$(find "$tmp/root/lib/modules" -mindepth 1 -maxdepth 1 -type d -print -quit)"
[[ -n "$module_dir" ]] || { echo "Kernel module directory is missing from the Debian package." >&2; exit 1; }
find "$module_dir" -type f -name '*.ko*' -print -quit | grep -q . || { echo "No loadable kernel modules found." >&2; exit 1; }

config_file="$(find "$tmp/root/boot" -maxdepth 1 -type f -name 'config-*' -print -quit)"
[[ -n "$config_file" ]] || { echo "Installed kernel config is missing from package." >&2; exit 1; }
grep -qx 'CONFIG_BTRFS_FS=y' "$config_file"
grep -qx 'CONFIG_PAGE_SIZE_LESS_THAN_256KB=y' "$config_file"
grep -qx 'CONFIG_EXT4_FS=y' "$config_file"
grep -qx 'CONFIG_PSI=y' "$config_file"
grep -qx 'CONFIG_ZRAM=m' "$config_file"

echo "Kernel Debian packages, image, modules and embedded config are valid."
