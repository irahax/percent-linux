#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/kernel.conf"

WORK_DIR="${ROOT_DIR}/build/kernel"
SOURCE_DIR="${WORK_DIR}/linux"
OUT_DIR="${ROOT_DIR}/build/kernel-packages"
JOBS="${PERCENT_KERNEL_JOBS:-2}"
TAG="v${PERCENT_KERNEL_VERSION}.${PERCENT_KERNEL_PATCHLEVEL:-11}"
CONFIG_FRAGMENT="${ROOT_DIR}/config/kernel-percent.config"
EXPECTED_VERSION="${PERCENT_KERNEL_VERSION}.${PERCENT_KERNEL_PATCHLEVEL:-11}-percent1"
EXPECTED_KERNEL_RELEASE="${PERCENT_KERNEL_VERSION}.${PERCENT_KERNEL_PATCHLEVEL:-11}-percent"

[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || { echo "PERCENT_KERNEL_JOBS must be a positive integer." >&2; exit 2; }
HOST_ARCH="$(dpkg --print-architecture)"
[[ "$HOST_ARCH" == "amd64" ]] || { echo "Percent kernel builds currently require an amd64 build host (found: $HOST_ARCH)." >&2; exit 1; }
for cmd in git make gcc bc bison flex openssl pahole fakeroot dpkg dpkg-buildpackage dpkg-deb dh sha256sum; do
  command -v "$cmd" >/dev/null || { echo "Missing build dependency: $cmd" >&2; exit 1; }
done

[[ -s "$CONFIG_FRAGMENT" ]] || { echo "Missing kernel config fragment: $CONFIG_FRAGMENT" >&2; exit 1; }
for script in validate-kernel-config.sh validate-kernel-packages.sh; do
  [[ -f "${ROOT_DIR}/scripts/$script" ]] || { echo "Kernel validation script is missing: $script" >&2; exit 1; }
done

mkdir -p "$WORK_DIR"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
find "$WORK_DIR" -maxdepth 1 -type f -name '*.deb' -delete
if [[ ! -d "$SOURCE_DIR/.git" ]]; then
  rm -rf "$SOURCE_DIR"
  mkdir -p "$SOURCE_DIR"
  git -C "$SOURCE_DIR" init
  git -C "$SOURCE_DIR" remote add origin https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
else
  git -C "$SOURCE_DIR" remote set-url origin https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git
fi

git -C "$SOURCE_DIR" fetch --depth=1 --no-tags origin "refs/tags/$TAG:refs/tags/$TAG"
git -C "$SOURCE_DIR" checkout --detach "$TAG"
SOURCE_COMMIT="$(git -C "$SOURCE_DIR" rev-parse HEAD)"
TAG_COMMIT="$(git -C "$SOURCE_DIR" rev-parse "$TAG^{commit}")"
[[ "$SOURCE_COMMIT" == "$TAG_COMMIT" ]] || { echo "Checked-out source does not match the requested release tag." >&2; exit 1; }
[[ "$SOURCE_COMMIT" == "$PERCENT_KERNEL_SOURCE_COMMIT" ]] || { echo "Upstream kernel commit differs from the pinned Percent source revision." >&2; exit 1; }
SOURCE_DATE_EPOCH="$(git -C "$SOURCE_DIR" show -s --format=%ct HEAD)"

make -C "$SOURCE_DIR" mrproper
make -C "$SOURCE_DIR" x86_64_defconfig
"$SOURCE_DIR/scripts/kconfig/merge_config.sh" -m -O "$SOURCE_DIR" "$SOURCE_DIR/.config" "$CONFIG_FRAGMENT"
# Btrfs requires PAGE_SIZE_LESS_THAN_256KB. On x86-64, select the supported
# 4 KiB page-size choice explicitly; Kconfig derives the less-than guard.
"$SOURCE_DIR/scripts/config" --file "$SOURCE_DIR/.config" --enable PAGE_SIZE_4KB
"$SOURCE_DIR/scripts/config" --file "$SOURCE_DIR/.config" --disable LOCALVERSION_AUTO
make -C "$SOURCE_DIR" olddefconfig
echo "Resolved kernel page-size and root-filesystem options:"
grep -E '^(CONFIG_PAGE_SIZE_4KB|CONFIG_PAGE_SIZE_LESS_THAN_256KB|CONFIG_PAGE_SIZE_256KB|CONFIG_BTRFS_FS|CONFIG_EXT4_FS)=' "$SOURCE_DIR/.config" || true
bash "${ROOT_DIR}/scripts/validate-kernel-config.sh" "$SOURCE_DIR/.config"
# kernelrelease reads include/config/auto.conf, which olddefconfig does not write.
make -C "$SOURCE_DIR" syncconfig
ACTUAL_KERNEL_RELEASE="$(make -s -C "$SOURCE_DIR" kernelrelease)"
[[ "$ACTUAL_KERNEL_RELEASE" == "$EXPECTED_KERNEL_RELEASE" ]] || {
  echo "Unexpected kernel release string: $ACTUAL_KERNEL_RELEASE (expected $EXPECTED_KERNEL_RELEASE)." >&2
  exit 1
}

make -C "$SOURCE_DIR" -j"$JOBS" bindeb-pkg \
  KDEB_PKGVERSION="$EXPECTED_VERSION" \
  KBUILD_BUILD_USER=percent \
  KBUILD_BUILD_HOST=build.percentlinux \
  KBUILD_BUILD_TIMESTAMP="$(date -u -d "@$SOURCE_DATE_EPOCH" '+%Y-%m-%d %H:%M:%S UTC')"

find "$WORK_DIR" -maxdepth 1 -type f -name '*.deb' -exec cp -f {} "$OUT_DIR/" \;
shopt -s nullglob
packages=("$OUT_DIR"/*.deb)
(("${#packages[@]}" > 0)) || { echo "Kernel build produced no Debian packages." >&2; exit 1; }

bash "${ROOT_DIR}/scripts/validate-kernel-packages.sh" "$OUT_DIR" "$EXPECTED_VERSION" "$EXPECTED_KERNEL_RELEASE"
(
  cd "$OUT_DIR"
  sha256sum ./*.deb > SHA256SUMS
  sha256sum "$CONFIG_FRAGMENT" | awk '{print $1 "  kernel-percent.config"}' > CONFIG-SHA256
  sha256sum -c SHA256SUMS
  {
    printf 'kernel_version=%s\n' "$EXPECTED_VERSION"
    printf 'kernel_release=%s\n' "$EXPECTED_KERNEL_RELEASE"
    printf 'source_tag=%s\n' "$TAG"
    printf 'source_commit=%s\n' "$SOURCE_COMMIT"
    printf 'source_date_epoch=%s\n' "$SOURCE_DATE_EPOCH"
    printf 'architecture=amd64\n'
    printf 'profile=upstream-x86_64-defconfig-plus-percent-hardware-overlay\n'
    printf 'base_config_profile=%s\n' 'upstream-x86_64_defconfig'
    printf 'config_fragment_sha256=%s\n' "$(awk '{print $1}' CONFIG-SHA256)"
  } > BUILD-INFO
)
echo "Percent kernel Debian packages are in: $OUT_DIR"
