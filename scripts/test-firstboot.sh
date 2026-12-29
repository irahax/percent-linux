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
INTERRUPTED_ROOTFS="$TMP_DIR/interrupted-rootfs"
COLLISION_ROOTFS="$TMP_DIR/collision-rootfs"
LOG="$TMP_DIR/actions.log"
mkdir -p "$MOCK_BIN" "$ROOTFS/etc" "$FAIL_ROOTFS/etc" "$INTERRUPTED_ROOTFS/etc" "$COLLISION_ROOTFS/etc"
: > "$ROOTFS/etc/machine-id"
: > "$FAIL_ROOTFS/etc/machine-id"
: > "$INTERRUPTED_ROOTFS/etc/machine-id"
: > "$COLLISION_ROOTFS/etc/machine-id"
: > "$COLLISION_ROOTFS/group-sudo"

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
set -Eeuo pipefail
kind="${1:-}"
name="${2:-}"
case "$kind" in
  passwd)
    if [[ -e "$TEST_ROOT/user-$name" ]]; then
      printf '%s:x:1000:1000:Test:/home/%s:/bin/bash\n' "$name" "$name"
      exit 0
    fi
    ;;
  group)
    if [[ -e "$TEST_ROOT/group-$name" ]]; then
      printf '%s:x:1000:\n' "$name"
      exit 0
    fi
    ;;
esac
exit 2
STUB

cat > "$MOCK_BIN/adduser" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
username="${@: -1}"
printf 'adduser:%s\n' "$*" >> "$TEST_LOG"
: > "$TEST_ROOT/user-$username"
: > "$TEST_ROOT/group-$username"
mkdir -p "$TEST_ROOT/home/$username"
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

cat > "$MOCK_BIN/delgroup" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
username="${@: -1}"
printf 'delgroup:%s\n' "$*" >> "$TEST_LOG"
rm -f "$TEST_ROOT/group-$username"
STUB

chmod 0755 "$MOCK_BIN/"*
export PATH="$MOCK_BIN:$PATH"

echo "Test 1/5: create a non-root administrator and machine identity"
input=$'root\nbad/name\npercenttest\nTest Person\nabcdefghijkl\nabcdefghijkl\n'
printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$ROOTFS" TEST_ROOT="$ROOTFS" TEST_LOG="$LOG" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/success.log" 2>&1

[[ -s "$ROOTFS/etc/machine-id" ]]
[[ -s "$ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$ROOTFS/var/lib/percent/firstboot-pending" ]]
[[ -e "$ROOTFS/user-percenttest" ]]
grep -q '^adduser:--disabled-password --comment Test Person --shell /bin/bash percenttest
grep -q '^usermod:--append --groups sudo percenttest$' "$LOG"
grep -q '^chpasswd:percenttest:abcdefghijkl$' "$LOG"
grep -q '^passwd:--lock root$' "$LOG"

echo "Test 2/5: completed setup is idempotent"
env PERCENT_FIRSTBOOT_ROOT="$ROOTFS" TEST_ROOT="$ROOTFS" TEST_LOG="$LOG" \
  bash "$SETUP_SCRIPT" </dev/null > "$TMP_DIR/idempotent.log" 2>&1
grep -q 'already been completed' "$TMP_DIR/idempotent.log"

echo "Test 3/5: failed account configuration rolls back the partial account"
input=$'percentfail\nFailure Test\nabcdefghijkl\nabcdefghijkl\n'
if printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$FAIL_ROOTFS" \
  TEST_ROOT="$FAIL_ROOTFS" FAIL_USERMOD=1 TEST_LOG="$TMP_DIR/failure.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/failure-output.log" 2>&1; then
  echo "First-boot setup unexpectedly accepted a failed sudo-group assignment." >&2
  exit 1
fi
[[ ! -e "$FAIL_ROOTFS/user-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/group-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/home/percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentfail$' "$TMP_DIR/failure.log"
grep -q '^delgroup:percentfail$' "$TMP_DIR/failure.log"

echo "Test 4/5: a pending journal recovers a power-interrupted account"
mkdir -p "$INTERRUPTED_ROOTFS/var/lib/percent" "$INTERRUPTED_ROOTFS/home"
printf '%s\n%s\n' 'percentinterrupted' '1' > "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending"
: > "$INTERRUPTED_ROOTFS/user-percentinterrupted"
: > "$INTERRUPTED_ROOTFS/group-percentinterrupted"
mkdir -p "$INTERRUPTED_ROOTFS/home/percentinterrupted"
input=$'percentrecovered\nRecovered Test\nabcdefghijkl\nabcdefghijkl\n'
printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$INTERRUPTED_ROOTFS" \
  TEST_ROOT="$INTERRUPTED_ROOTFS" TEST_LOG="$TMP_DIR/recovery.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/recovery-output.log" 2>&1
[[ ! -e "$INTERRUPTED_ROOTFS/user-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/group-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/home/percentinterrupted" ]]
[[ -e "$INTERRUPTED_ROOTFS/user-percentrecovered" ]]
[[ -s "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentinterrupted$' "$TMP_DIR/recovery.log"
grep -q '^delgroup:percentinterrupted$' "$TMP_DIR/recovery.log"

echo "Test 5/5: never remove a pre-existing system group"
collision_log="$TMP_DIR/collision.log"
printf '%s\n' 'sudo' 'percentcollision' 'Collision Test' 'abcdefghijkl' 'abcdefghijkl' |
  env PERCENT_FIRSTBOOT_ROOT="$COLLISION_ROOTFS" TEST_ROOT="$COLLISION_ROOTFS" TEST_LOG="$collision_log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/collision-output.log" 2>&1
[[ -e "$COLLISION_ROOTFS/group-sudo" ]]
[[ -e "$COLLISION_ROOTFS/group-percentcollision" ]]
[[ -e "$COLLISION_ROOTFS/user-percentcollision" ]]
! grep -q '^delgroup:sudo
 "$LOG"
grep -q '^usermod:--append --groups sudo percenttest$' "$LOG"
grep -q '^chpasswd:percenttest:abcdefghijkl$' "$LOG"
grep -q '^passwd:--lock root$' "$LOG"

echo "Test 2/5: completed setup is idempotent"
env PERCENT_FIRSTBOOT_ROOT="$ROOTFS" TEST_ROOT="$ROOTFS" TEST_LOG="$LOG" \
  bash "$SETUP_SCRIPT" </dev/null > "$TMP_DIR/idempotent.log" 2>&1
grep -q 'already been completed' "$TMP_DIR/idempotent.log"

echo "Test 3/5: failed account configuration rolls back the partial account"
input=$'percentfail\nFailure Test\nabcdefghijkl\nabcdefghijkl\n'
if printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$FAIL_ROOTFS" \
  TEST_ROOT="$FAIL_ROOTFS" FAIL_USERMOD=1 TEST_LOG="$TMP_DIR/failure.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/failure-output.log" 2>&1; then
  echo "First-boot setup unexpectedly accepted a failed sudo-group assignment." >&2
  exit 1
fi
[[ ! -e "$FAIL_ROOTFS/user-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/group-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/home/percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentfail$' "$TMP_DIR/failure.log"
grep -q '^delgroup:percentfail$' "$TMP_DIR/failure.log"

echo "Test 4/5: a pending journal recovers a power-interrupted account"
mkdir -p "$INTERRUPTED_ROOTFS/var/lib/percent" "$INTERRUPTED_ROOTFS/home"
printf '%s\n' 'percentinterrupted' > "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending"
: > "$INTERRUPTED_ROOTFS/user-percentinterrupted"
: > "$INTERRUPTED_ROOTFS/group-percentinterrupted"
mkdir -p "$INTERRUPTED_ROOTFS/home/percentinterrupted"
input=$'percentrecovered\nRecovered Test\nabcdefghijkl\nabcdefghijkl\n'
printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$INTERRUPTED_ROOTFS" \
  TEST_ROOT="$INTERRUPTED_ROOTFS" TEST_LOG="$TMP_DIR/recovery.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/recovery-output.log" 2>&1
[[ ! -e "$INTERRUPTED_ROOTFS/user-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/group-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/home/percentinterrupted" ]]
[[ -e "$INTERRUPTED_ROOTFS/user-percentrecovered" ]]
[[ -s "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentinterrupted$' "$TMP_DIR/recovery.log"
grep -q '^delgroup:percentinterrupted$' "$TMP_DIR/recovery.log"

echo "All first-boot setup and crash-recovery tests passed."
 "$collision_log"
grep -q '^adduser:--disabled-password --comment Collision Test --shell /bin/bash percentcollision
 "$LOG"
grep -q '^usermod:--append --groups sudo percenttest$' "$LOG"
grep -q '^chpasswd:percenttest:abcdefghijkl$' "$LOG"
grep -q '^passwd:--lock root$' "$LOG"

echo "Test 2/5: completed setup is idempotent"
env PERCENT_FIRSTBOOT_ROOT="$ROOTFS" TEST_ROOT="$ROOTFS" TEST_LOG="$LOG" \
  bash "$SETUP_SCRIPT" </dev/null > "$TMP_DIR/idempotent.log" 2>&1
grep -q 'already been completed' "$TMP_DIR/idempotent.log"

echo "Test 3/5: failed account configuration rolls back the partial account"
input=$'percentfail\nFailure Test\nabcdefghijkl\nabcdefghijkl\n'
if printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$FAIL_ROOTFS" \
  TEST_ROOT="$FAIL_ROOTFS" FAIL_USERMOD=1 TEST_LOG="$TMP_DIR/failure.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/failure-output.log" 2>&1; then
  echo "First-boot setup unexpectedly accepted a failed sudo-group assignment." >&2
  exit 1
fi
[[ ! -e "$FAIL_ROOTFS/user-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/group-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/home/percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentfail$' "$TMP_DIR/failure.log"
grep -q '^delgroup:percentfail$' "$TMP_DIR/failure.log"

echo "Test 4/5: a pending journal recovers a power-interrupted account"
mkdir -p "$INTERRUPTED_ROOTFS/var/lib/percent" "$INTERRUPTED_ROOTFS/home"
printf '%s\n' 'percentinterrupted' > "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending"
: > "$INTERRUPTED_ROOTFS/user-percentinterrupted"
: > "$INTERRUPTED_ROOTFS/group-percentinterrupted"
mkdir -p "$INTERRUPTED_ROOTFS/home/percentinterrupted"
input=$'percentrecovered\nRecovered Test\nabcdefghijkl\nabcdefghijkl\n'
printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$INTERRUPTED_ROOTFS" \
  TEST_ROOT="$INTERRUPTED_ROOTFS" TEST_LOG="$TMP_DIR/recovery.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/recovery-output.log" 2>&1
[[ ! -e "$INTERRUPTED_ROOTFS/user-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/group-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/home/percentinterrupted" ]]
[[ -e "$INTERRUPTED_ROOTFS/user-percentrecovered" ]]
[[ -s "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentinterrupted$' "$TMP_DIR/recovery.log"
grep -q '^delgroup:percentinterrupted$' "$TMP_DIR/recovery.log"

echo "All first-boot setup and crash-recovery tests passed."
 "$collision_log"

echo "All first-boot setup and crash-recovery tests passed."
 "$LOG"
grep -q '^usermod:--append --groups sudo percenttest$' "$LOG"
grep -q '^chpasswd:percenttest:abcdefghijkl$' "$LOG"
grep -q '^passwd:--lock root$' "$LOG"

echo "Test 2/5: completed setup is idempotent"
env PERCENT_FIRSTBOOT_ROOT="$ROOTFS" TEST_ROOT="$ROOTFS" TEST_LOG="$LOG" \
  bash "$SETUP_SCRIPT" </dev/null > "$TMP_DIR/idempotent.log" 2>&1
grep -q 'already been completed' "$TMP_DIR/idempotent.log"

echo "Test 3/5: failed account configuration rolls back the partial account"
input=$'percentfail\nFailure Test\nabcdefghijkl\nabcdefghijkl\n'
if printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$FAIL_ROOTFS" \
  TEST_ROOT="$FAIL_ROOTFS" FAIL_USERMOD=1 TEST_LOG="$TMP_DIR/failure.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/failure-output.log" 2>&1; then
  echo "First-boot setup unexpectedly accepted a failed sudo-group assignment." >&2
  exit 1
fi
[[ ! -e "$FAIL_ROOTFS/user-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/group-percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/home/percentfail" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$FAIL_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentfail$' "$TMP_DIR/failure.log"
grep -q '^delgroup:percentfail$' "$TMP_DIR/failure.log"

echo "Test 4/5: a pending journal recovers a power-interrupted account"
mkdir -p "$INTERRUPTED_ROOTFS/var/lib/percent" "$INTERRUPTED_ROOTFS/home"
printf '%s\n' 'percentinterrupted' > "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending"
: > "$INTERRUPTED_ROOTFS/user-percentinterrupted"
: > "$INTERRUPTED_ROOTFS/group-percentinterrupted"
mkdir -p "$INTERRUPTED_ROOTFS/home/percentinterrupted"
input=$'percentrecovered\nRecovered Test\nabcdefghijkl\nabcdefghijkl\n'
printf '%s' "$input" | env PERCENT_FIRSTBOOT_ROOT="$INTERRUPTED_ROOTFS" \
  TEST_ROOT="$INTERRUPTED_ROOTFS" TEST_LOG="$TMP_DIR/recovery.log" \
  bash "$SETUP_SCRIPT" > "$TMP_DIR/recovery-output.log" 2>&1
[[ ! -e "$INTERRUPTED_ROOTFS/user-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/group-percentinterrupted" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/home/percentinterrupted" ]]
[[ -e "$INTERRUPTED_ROOTFS/user-percentrecovered" ]]
[[ -s "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-complete" ]]
[[ ! -e "$INTERRUPTED_ROOTFS/var/lib/percent/firstboot-pending" ]]
grep -q '^deluser:--remove-home percentinterrupted$' "$TMP_DIR/recovery.log"
grep -q '^delgroup:percentinterrupted$' "$TMP_DIR/recovery.log"

echo "All first-boot setup and crash-recovery tests passed."
