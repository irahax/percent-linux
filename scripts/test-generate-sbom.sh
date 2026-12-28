#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
GENERATOR="$ROOT_DIR/scripts/generate-sbom.py"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

LOCK="$TMP_DIR/packages.lock.tsv"
SBOM="$TMP_DIR/sbom.spdx.json"
SNAPSHOT_ID="20261228T000000Z"
NAME="Percent Linux test image"

cat > "$LOCK" <<'EOF'
bash	5.2.37-2+b5	amd64	ii 
coreutils	9.7-3	amd64	ii 
EOF

echo "Test 1/3: generate and verify the SPDX package inventory"
python3 "$GENERATOR" --package-lock "$LOCK" --output "$SBOM" \
  --name "$NAME" --snapshot-id "$SNAPSHOT_ID"
python3 "$GENERATOR" --package-lock "$LOCK" --output "$SBOM" \
  --name "$NAME" --snapshot-id "$SNAPSHOT_ID" --check

echo "Test 2/3: reject a modified SBOM package version"
sed -i 's/"versionInfo": "9.7-3"/"versionInfo": "9.7-4"/' "$SBOM"
if python3 "$GENERATOR" --package-lock "$LOCK" --output "$SBOM" \
  --name "$NAME" --snapshot-id "$SNAPSHOT_ID" --check >/dev/null 2>&1; then
  echo "SBOM verifier accepted a modified package version." >&2
  exit 1
fi

echo "Test 3/3: reject an empty or malformed package lock"
printf 'not-a-valid-package-record\n' > "$LOCK"
if python3 "$GENERATOR" --package-lock "$LOCK" --output "$SBOM" \
  --name "$NAME" --snapshot-id "$SNAPSHOT_ID" >/dev/null 2>&1; then
  echo "SBOM generator accepted a malformed package lock." >&2
  exit 1
fi

echo "All SPDX SBOM tests passed."
