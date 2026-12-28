#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT_DIR}/config/release.conf"

OS_RELEASE="${ROOT_DIR}/system/etc/os-release"
PERCENT_RELEASE="${ROOT_DIR}/system/etc/percent-release"

for file in "$OS_RELEASE" "$PERCENT_RELEASE"; do
  [[ -s "$file" ]] || { echo "Missing or empty release metadata: $file" >&2; exit 1; }
done

expect_value() {
  local file="$1" key="$2" expected="$3" actual
  actual="$(sed -n "s/^${key}=//p" "$file" | head -n 1)"
  actual="${actual%\"}"
  actual="${actual#\"}"
  if [[ "$actual" != "$expected" ]]; then
    printf 'Release metadata mismatch: %s in %s (expected %s, got %s)\n' "$key" "$file" "$expected" "${actual:-<missing>}" >&2
    exit 1
  fi
}

expect_value "$OS_RELEASE" NAME "$PERCENT_NAME"
expect_value "$OS_RELEASE" PRETTY_NAME "$PERCENT_PRETTY_NAME"
expect_value "$OS_RELEASE" ID "$PERCENT_ID"
expect_value "$OS_RELEASE" VERSION "$PERCENT_VERSION"
expect_value "$OS_RELEASE" VERSION_ID "$PERCENT_VERSION"
expect_value "$OS_RELEASE" VERSION_CODENAME "$PERCENT_CODENAME"

expect_value "$PERCENT_RELEASE" PERCENT_NAME "$PERCENT_NAME"
expect_value "$PERCENT_RELEASE" PERCENT_VERSION "$PERCENT_VERSION"
expect_value "$PERCENT_RELEASE" PERCENT_CODENAME "$PERCENT_CODENAME"

echo "Percent release metadata is consistent (${PERCENT_CODENAME})."
