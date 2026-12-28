#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DEBIAN_MANIFEST="$ROOT_DIR/config/packages.debian-base"
PERCENT_MANIFEST="$ROOT_DIR/config/packages.percent-base"

for file in "$DEBIAN_MANIFEST" "$PERCENT_MANIFEST"; do
  [[ -f "$file" ]] || { echo "Missing manifest: $file" >&2; exit 1; }
done

parse_manifest() {
  local file="$1"
  grep -Ev '^[[:space:]]*(#|$)' "$file" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' || true
}

mapfile -t debian_packages < <(parse_manifest "$DEBIAN_MANIFEST")
mapfile -t percent_packages < <(parse_manifest "$PERCENT_MANIFEST")

(("${#debian_packages[@]}" > 0)) || {
  echo "Debian foundation manifest is empty." >&2
  exit 1
}

declare -A seen=()
for package in "${debian_packages[@]}" "${percent_packages[@]}"; do
  [[ "$package" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] || {
    echo "Invalid package name in manifests: $package" >&2
    exit 1
  }
  [[ -z "${seen[$package]:-}" ]] || {
    echo "Duplicate package across base manifests: $package" >&2
    exit 1
  }
  seen["$package"]=1
done

printf 'Debian foundation packages: %d\n' "${#debian_packages[@]}"
printf 'Percent-owned packages: %d\n' "${#percent_packages[@]}"
echo "Base package manifests are valid."
