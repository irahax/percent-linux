#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BUILDER="$ROOT_DIR/scripts/build-rootfs.sh"
TMP_DIR="$(mktemp -d)"
MOCK_BIN="$TMP_DIR/mock-bin"
FAIL_TARGET="$TMP_DIR/fail-rootfs"
INTERRUPT_TARGET="$TMP_DIR/interrupted-rootfs"
SIGNAL_MARKER="$TMP_DIR/debootstrap-started"
BUILDER_PID=""

cleanup() {
  if [[ -n "$BUILDER_PID" ]]; then
    kill -TERM -- "-$BUILDER_PID" 2>/dev/null || true
    wait "$BUILDER_PID" 2>/dev/null || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

if [[ "$EUID" -ne 0 ]]; then
  echo "Run the rootfs cleanup tests as root: sudo bash scripts/test-build-rootfs.sh" >&2
  exit 1
fi
command -v setsid >/dev/null || { echo "Missing test dependency: setsid" >&2; exit 2; }

mkdir -p "$MOCK_BIN"
cat > "$MOCK_BIN/debootstrap" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
previous=""
target=""
for argument in "$@"; do
  previous="$target"
  target="$argument"
done
target="$previous"
mkdir -p "$target"
printf '%s\n' 'partial-bootstrap-data' > "$target/partial-state"
if [[ "${MOCK_DEBOOTSTRAP_MODE:-fail}" == "interrupt" ]]; then
  : > "$MOCK_MARKER"
  while true; do sleep 1; done
fi
exit 42
STUB
chmod 0755 "$MOCK_BIN/debootstrap"

echo "Test 1/2: failed bootstrap removes its partial target"
if env PERCENT_ROOTFS_TARGET="$FAIL_TARGET" PATH="$MOCK_BIN:$PATH" \
  bash "$BUILDER" > "$TMP_DIR/failure.log" 2>&1; then
  echo "Builder unexpectedly succeeded when debootstrap failed." >&2
  exit 1
fi
[[ ! -e "$FAIL_TARGET" ]]

echo "Test 2/2: SIGTERM during bootstrap runs cleanup"
setsid env MOCK_DEBOOTSTRAP_MODE=interrupt MOCK_MARKER="$SIGNAL_MARKER" \
  PERCENT_ROOTFS_TARGET="$INTERRUPT_TARGET" PATH="$MOCK_BIN:$PATH" \
  bash "$BUILDER" > "$TMP_DIR/interrupted.log" 2>&1 &
BUILDER_PID=$!

for _ in {1..100}; do
  [[ -e "$SIGNAL_MARKER" ]] && break
  sleep 0.1
done
if [[ ! -e "$SIGNAL_MARKER" ]]; then
  echo "Timed out waiting for the mocked debootstrap process to start." >&2
  exit 1
fi

kill -TERM -- "-$BUILDER_PID"
set +e
wait "$BUILDER_PID"
status=$?
set -e
BUILDER_PID=""

if [[ "$status" -eq 0 ]]; then
  echo "Interrupted builder unexpectedly returned success." >&2
  exit 1
fi
[[ ! -e "$INTERRUPT_TARGET" ]]

echo "All rootfs cleanup tests passed."
