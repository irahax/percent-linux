#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/release.conf"

TARGET="${ROOT_DIR}/build/rootfs"
PACKAGES="$(grep -Ev '^[[:space:]]*(#|$)' "${ROOT_DIR}/config/packages.base" | paste -sd, -)"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with elevated privileges: sudo $0" >&2
  exit 1
fi
command -v debootstrap >/dev/null || { echo "Missing dependency: debootstrap" >&2; exit 1; }

if [[ -d "$TARGET" ]] && [[ -n "$(find "$TARGET" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
  echo "Refusing to overwrite a non-empty target: $TARGET" >&2
  exit 1
fi

mkdir -p "$TARGET"
echo "Bootstrapping ${PERCENT_PRETTY_NAME} for ${ARCHITECTURE}..."
debootstrap --arch="$ARCHITECTURE" --variant=minbase --include="$PACKAGES" \
  "$DEBIAN_SUITE" "$TARGET" "$DEBIAN_MIRROR"

install -D -m 0644 "$ROOT_DIR/system/etc/os-release" "$TARGET/etc/os-release"
install -D -m 0644 "$ROOT_DIR/system/etc/percent-release" "$TARGET/etc/percent-release"
install -D -m 0644 "$ROOT_DIR/system/etc/apt/sources.list.d/percent.sources" \
  "$TARGET/etc/apt/sources.list.d/percent.sources"

mkdir -p "$ROOT_DIR/build"
{
  printf 'name=%s\n' "$PERCENT_NAME"
  printf 'version=%s\n' "$PERCENT_VERSION"
  printf 'codename=%s\n' "$PERCENT_CODENAME"
  printf 'debian_suite=%s\n' "$DEBIAN_SUITE"
  printf 'architecture=%s\n' "$ARCHITECTURE"
  printf 'built_at=%s\n' "$(date -u +%FT%TZ)"
} > "$ROOT_DIR/build/manifest.txt"

echo "Root filesystem created at: $TARGET"
