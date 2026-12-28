#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SETUP_SCRIPT="$ROOT_DIR/system/usr/lib/percent/firstboot-setup"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

if [[ "$EUID" -ne 0 ]]; then
  echo "Run the first-boot tests as root: sudo bash scripts/test-firstboot.sh" >&2
  exit 1
fi

MOCK_BIN="$TMP_DIR/mock-bin"
ROOTFS="$TMP_DIR/rootfs"
FAIL_ROOTFS="$TMP_DIR/fail-rootfs"
LOG="$TMP_DIR/actions.log"
mkdir -p "$MOCK_BIN" "$ROOTFS/etc" "$FAIL_ROOTFS/etc"
: > "$ROOTFS/etc/machine-id"
: > "$FAIL_ROOTFS/etc/machine-id"

cat > "$MOCK_BIN/systemd-machine-id-setup" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
root="/"
for arg in "$@"; do
  [[ "$arg" == --root=* ]] && root="${arg#--root=}"
done
mkdir -p "$root/etc"
if [[ ! -s "$root/etc/machine-id" ]]; then
  printf '%s\n' '0123456789abcdef0123456789abcdef' > "$root/etc/machine-id"
fi
STUB

cat > "$MOCK_BIN/getent" <<'STUB'
#!/usr/bin/env bash
exit 2
STUB

cat > "$MOCK_BIN/adduser" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
username="${@: -1}"
printf 'adduser:%s\n' "$*" >> "$TEST_LOG"
: > "$TEST_ROOT/user-$username"
STUB

cat > "$MOCK_BIN/usermod" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
printf 'usermod:%s\n' "$*" >> "$TEST_LOG"
[[ "${FAIL_USERMOD:-0}" != 1 ]]
STUB

cat > "$MOCK_BIN/chpasswd" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
IFS= read -r account
printf 'chpasswd:%s\n' "$account" >> "$TEST_LOG"
STUB

cat > "$MOCK_BIN/passwd" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
printf 'passwd:%s\n' "$*" >> "$TEST_LOG"
STUB

cat > "$MOCK_BIN/deluser" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
username="${@: -1}"
printf 'deluser:%s\n' "$*" >> "$TEST_LOG"
rm -f "$TEST_ROOT/user-$username"
STUB

chmod 0755 "$MOCK_BIN/"*
export PATH="$MOCK_BIN:$PATH"
export TEST_LOG="$LOG"

echo "Test 1/3: create a non-root administrator and machine identity"
input=$'root\nbad/name\npercenttest\nTest Person\nabcdefghijkl\nabcdefghijkl\n'
printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$ROOTFS" TEST_ROOT="$ROOTFS" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/success.log" 2>&1

[[ -s "$ROOTFS/etc/machine-id" ]]
[[ -s "$ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ -e "$ROOTFS/user-percenttest" ]]
grep -q '^adduser:--disabled-password --gecos Test Person --shell /bin/bash percenttest$' "$LOG"
grep -q '^usermod:--append --groups sudo percenttest$' "$LOG"
grep -q '^chpasswd:percenttest:abcdefghijkl$' "$LOG"
grep -q '^passwd:--lock root$' "$LOG"

echo "Test 2/3: completed setup is idempotent"
env PERCENT_FIRSTBOOT_ROOT="$ROOTFS" TEST_ROOT="$ROOTFS" \
  bash "$SETUP_SCRIPT" </dev/null > "$TMP_DIR/idempotent.log" 2>&1
grep -q 'already been completed' "$TMP_DIR/idempotent.log"

echo "Test 3/3: failed account configuration rolls back the partial account"
input=$'percentfail\nFailure Test\nabcdefghijkl\nabcdefghijkl\n'
if printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$FAIL_ROOTFS" \
  TEST_ROOT="$FAIL_ROOTFS" FAIL_USERMOD=1 TEST_LOG="$TMP_DIR/failure.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/failure-output.log" 2>&1; then
  echo "First-boot setup unexpectedly accepted a failed sudo-group assignment." >&2
  exit 1
fi
[[ ! -e "$FAIL_ROOTFS/user-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-complete" ]]
grep -q '^deluser:--remove-home percentfail$' "$TMP_DIR/failure.log"

echo "All first-boot setup tests passed."
