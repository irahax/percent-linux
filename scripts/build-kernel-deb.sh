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

for cmd in git make gcc bc bison flex openssl pahole fakeroot dpkg-buildpackage dpkg-deb sha256sum; do
  command -v "$cmd" >/dev/null || { echo "Missing build dependency: $cmd" >&2; exit 1; }
done

[[ -s "$CONFIG_FRAGMENT" ]] || { echo "Missing kernel config fragment: $CONFIG_FRAGMENT" >&2; exit 1; }
[[ -x "${ROOT_DIR}/scripts/validate-kernel-config.sh" ]] || chmod +x "${ROOT_DIR}/scripts/validate-kernel-config.sh"

mkdir -p "$WORK_DIR"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
find "$WORK_DIR" -maxdepth 1 -type f -name '*.deb' -delete
if [[ ! -d "$SOURCE_DIR/.git" ]]; then
  git clone --filter=blob:none --no-checkout https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git "$SOURCE_DIR"
fi

git -C "$SOURCE_DIR" fetch --depth=1 origin "refs/tags/$TAG:refs/tags/$TAG"
git -C "$SOURCE_DIR" checkout --detach "$TAG"

make -C "$SOURCE_DIR" mrproper
make -C "$SOURCE_DIR" x86_64_defconfig

# Merge a small, auditable set of generic optimizations without dropping
# drivers or narrowing the supported x86-64 CPU baseline.
"$SOURCE_DIR/scripts/kconfig/merge_config.sh" -m \
  "$SOURCE_DIR/.config" "$CONFIG_FRAGMENT"
make -C "$SOURCE_DIR" olddefconfig

# Fail closed when Kconfig drops or changes a required option.
bash "${ROOT_DIR}/scripts/validate-kernel-config.sh" "$SOURCE_DIR/.config"

make -C "$SOURCE_DIR" -j"$JOBS" bindeb-pkg LOCALVERSION=-percent KDEB_PKGVERSION="${PERCENT_KERNEL_VERSION}.${PERCENT_KERNEL_PATCHLEVEL:-11}-percent1"

find "$WORK_DIR" -maxdepth 1 -type f -name '*.deb' -exec cp -f {} "$OUT_DIR/" \\;
shopt -s nullglob
packages=("$OUT_DIR"/*.deb)
(("${#packages[@]}" > 0)) || { echo "Kernel build produced no Debian packages." >&2; exit 1; }

(
  cd "$OUT_DIR"
  sha256sum ./*.deb > SHA256SUMS
  sha256sum "$CONFIG_FRAGMENT" | awk '{print $1 "  kernel-percent.config"}' > CONFIG-SHA256
  sha256sum -c SHA256SUMS
  for package in ./*.deb; do
    echo "Inspecting $package"
    dpkg-deb --info "$package" >/dev/null
    dpkg-deb -f "$package" Package Version Architecture
  done
  {
    printf 'kernel_version=%s.%s\\n' "$PERCENT_KERNEL_VERSION" "${PERCENT_KERNEL_PATCHLEVEL:-11}"
    printf 'source_tag=%s\\n' "$TAG"
    printf 'architecture=amd64\\n'
    printf 'profile=generic-safe-optimized-x86-64\\n'
    printf 'config_fragment_sha256=%s\\n' "$(awk '{print $1}' CONFIG-SHA256)"
  } > BUILD-INFO
)
echo "Percent kernel Debian packages are in: $OUT_DIR"
