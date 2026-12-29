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
BASE_CONFIG_DEB="${WORK_DIR}/${PERCENT_KERNEL_BASE_CONFIG_PACKAGE}"
BASE_CONFIG_ROOT="${WORK_DIR}/debian-kernel-config"
BASE_CONFIG_XZ="${BASE_CONFIG_ROOT}/usr/src/linux-config-6.12/config.amd64_none_amd64.xz"

[[ -n "${PERCENT_KERNEL_BASE_CONFIG_URL:-}" && -n "${PERCENT_KERNEL_BASE_CONFIG_SHA256:-}" ]] || {
  echo "Debian generic amd64 base-config package is not pinned in config/kernel.conf." >&2
  exit 2
}

[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || { echo "PERCENT_KERNEL_JOBS must be a positive integer." >&2; exit 2; }
HOST_ARCH="$(dpkg --print-architecture)"
[[ "$HOST_ARCH" == "amd64" ]] || { echo "Percent kernel builds currently require an amd64 build host (found: $HOST_ARCH)." >&2; exit 1; }
for cmd in git make gcc bc bison flex openssl pahole fakeroot dpkg dpkg-buildpackage dpkg-deb dh sha256sum wget xz; do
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
  git clone --filter=blob:none --no-checkout https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git "$SOURCE_DIR"
fi

git -C "$SOURCE_DIR" fetch --depth=1 origin "refs/tags/$TAG:refs/tags/$TAG"
git -C "$SOURCE_DIR" checkout --detach "$TAG"
SOURCE_COMMIT="$(git -C "$SOURCE_DIR" rev-parse HEAD)"
TAG_COMMIT="$(git -C "$SOURCE_DIR" rev-parse "$TAG^{commit}")"
[[ "$SOURCE_COMMIT" == "$TAG_COMMIT" ]] || { echo "Checked-out source does not match the requested release tag." >&2; exit 1; }
[[ "$SOURCE_COMMIT" == "$PERCENT_KERNEL_SOURCE_COMMIT" ]] || { echo "Upstream kernel commit differs from the pinned Percent source revision." >&2; exit 1; }
SOURCE_DATE_EPOCH="$(git -C "$SOURCE_DIR" show -s --format=%ct HEAD)"

# Reuse Debian's tested distribution-wide amd64 hardware configuration rather
# than starting from the intentionally small upstream x86_64_defconfig.
wget --https-only --tries=4 --waitretry=2 -O "$BASE_CONFIG_DEB" "$PERCENT_KERNEL_BASE_CONFIG_URL"
printf '%s  %s\n' "$PERCENT_KERNEL_BASE_CONFIG_SHA256" "$BASE_CONFIG_DEB" | sha256sum --check -
[[ "$(dpkg-deb -f "$BASE_CONFIG_DEB" Package)" == "linux-config-6.12" ]] || {
  echo "Unexpected Debian kernel config package name." >&2
  exit 1
}
[[ "$(dpkg-deb -f "$BASE_CONFIG_DEB" Version)" == "$PERCENT_KERNEL_BASE_CONFIG_VERSION" ]] || {
  echo "Unexpected Debian kernel config package version." >&2
  exit 1
}
rm -rf "$BASE_CONFIG_ROOT"
dpkg-deb -x "$BASE_CONFIG_DEB" "$BASE_CONFIG_ROOT"
[[ -s "$BASE_CONFIG_XZ" ]] || {
  echo "Debian generic amd64 kernel config is missing from the pinned package." >&2
  exit 1
}

make -C "$SOURCE_DIR" mrproper
xz --decompress --stdout "$BASE_CONFIG_XZ" > "$SOURCE_DIR/.config"
"$SOURCE_DIR/scripts/kconfig/merge_config.sh" -m "$SOURCE_DIR/.config" "$CONFIG_FRAGMENT"
"$SOURCE_DIR/scripts/config" --disable LOCALVERSION_AUTO
make -C "$SOURCE_DIR" olddefconfig
bash "${ROOT_DIR}/scripts/validate-kernel-config.sh" "$SOURCE_DIR/.config"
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
    printf 'profile=debian-amd64-generic-plus-percent-overlay\n'
    printf 'base_config_package=%s\n' "$PERCENT_KERNEL_BASE_CONFIG_PACKAGE"
    printf 'base_config_version=%s\n' "$PERCENT_KERNEL_BASE_CONFIG_VERSION"
    printf 'base_config_package_sha256=%s\n' "$PERCENT_KERNEL_BASE_CONFIG_SHA256"
    printf 'base_config_profile=%s\n' 'config.amd64_none_amd64'
    printf 'config_fragment_sha256=%s\n' "$(awk '{print $1}' CONFIG-SHA256)"
  } > BUILD-INFO
)
echo "Percent kernel Debian packages are in: $OUT_DIR"
