#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BUILDER="$ROOT_DIR/scripts/build-rootfs.sh"
TMP_DIR="$(mktemp -d)"
MOCK_BIN="$TMP_DIR/mock-bin"
MOUNT_MOCK_BIN="$TMP_DIR/mount-mock-bin"
FAIL_TARGET="$TMP_DIR/fail-rootfs"
INTERRUPT_TARGET="$TMP_DIR/interrupted-rootfs"
UNMOUNT_TARGET="$TMP_DIR/umount-failure-rootfs"
SIGNAL_MARKER="$TMP_DIR/debootstrap-started"
UNMOUNT_LOG="$TMP_DIR/umount.log"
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

mkdir -p "$MOCK_BIN" "$MOUNT_MOCK_BIN"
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
mkdir -p "$target"/{dev,proc,sys,run,usr/sbin}
printf '%s\n' 'partial-bootstrap-data' > "$target/partial-state"
case "${MOCK_DEBOOTSTRAP_MODE:-fail}" in
  interrupt)
    : > "$MOCK_MARKER"
    while true; do sleep 1; done
    ;;
  mount-cleanup)
    exit 0
    ;;
  *)
    exit 42
    ;;
esac
STUB
chmod 0755 "$MOCK_BIN/debootstrap"

echo "Test 1/3: failed bootstrap removes its partial target"
if env PERCENT_ROOTFS_TARGET="$FAIL_TARGET" PATH="$MOCK_BIN:$PATH" \
  bash "$BUILDER" > "$TMP_DIR/failure.log" 2>&1; then
  echo "Builder unexpectedly succeeded when debootstrap failed." >&2
  exit 1
fi
[[ ! -e "$FAIL_TARGET" ]]

echo "Test 2/3: SIGTERM during bootstrap runs cleanup"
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

echo "Test 3/3: failed unmount retains the RootFS target and fails the build"
cat > "$MOUNT_MOCK_BIN/mountpoint" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
[[ "${1:-}" == "-q" ]] || exit 2
path="${2:-}"
printf 'mountpoint: %s\n' "$path" >&2
case "$path" in
  */dev|*/proc|*/sys|*/run) exit 0 ;;
esac
exit 1
STUB
cat > "$MOUNT_MOCK_BIN/mount" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
cat > "$MOUNT_MOCK_BIN/umount" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_UMOUNT_LOG"
exit 32
STUB
cat > "$MOUNT_MOCK_BIN/chroot" <<'STUB'
#!/usr/bin/env bash
exit 42
STUB
chmod 0755 "$MOUNT_MOCK_BIN/"*

if env MOCK_DEBOOTSTRAP_MODE=mount-cleanup \
  MOCK_UMOUNT_LOG="$UNMOUNT_LOG" \
  PERCENT_ROOTFS_TARGET="$UNMOUNT_TARGET" \
  PATH="$MOUNT_MOCK_BIN:$MOCK_BIN:$PATH" \
  bash "$BUILDER" > "$TMP_DIR/umount-failure.log" 2>&1; then
  echo "Builder unexpectedly succeeded after unmount failures." >&2
  exit 1
fi
echo "--- unmount failure builder log ---"
cat "$TMP_DIR/umount-failure.log"
echo "--- mocked umount calls ---"
cat "$UNMOUNT_LOG" 2>/dev/null || true
[[ -d "$UNMOUNT_TARGET" ]] || { echo "RootFS target was removed unexpectedly." >&2; exit 1; }
[[ -s "$UNMOUNT_TARGET/partial-state" ]]
grep -q 'could not recursively unmount' "$TMP_DIR/umount-failure.log"
grep -q 'Retaining the RootFS target' "$TMP_DIR/umount-failure.log"
grep -q -- '-R ' "$UNMOUNT_LOG"

echo "All RootFS cleanup tests passed."
