#!/usr/bin/env bash
# Exercise percent-generation on a real Btrfs loop filesystem. Needs root.
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TOOL="$ROOT_DIR/system/usr/sbin/percent-generation"
[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 2; }
command -v mkfs.btrfs >/dev/null || { echo "btrfs-progs is required." >&2; exit 2; }

tmp="$(mktemp -d)"
trap 'umount "$tmp/running" 2>/dev/null || true; umount "$tmp/top" 2>/dev/null || true; rm -rf "$tmp"' EXIT
truncate -s 300M "$tmp/disk.img"
mkfs.btrfs -q "$tmp/disk.img"
mkdir "$tmp/top"
mount -o loop "$tmp/disk.img" "$tmp/top"
btrfs subvolume create "$tmp/top/@" >/dev/null
btrfs subvolume create "$tmp/top/@home" >/dev/null
mkdir "$tmp/top/@/boot"
echo k > "$tmp/top/@/boot/vmlinuz-1.0"
echo i > "$tmp/top/@/boot/initrd.img-1.0"
echo old > "$tmp/top/@/state"
echo document > "$tmp/top/@home/file"

export PERCENT_BTRFS_TOP="$tmp/top" PERCENT_ROOT_UUID=test-uuid PERCENT_GENERATION_KEEP=2
pg() { bash "$TOOL" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

first="$(pg create --reason "before 'update'")"
echo new > "$tmp/top/@/state"
[[ "$(cat "$tmp/top/@generations/$first/root/state")" == old ]] || fail "snapshot changed with root"
grep -q "reason=before update" "$tmp/top/@generations/$first/meta" || fail "reason not sanitised"

entries="$(pg grub-entries)"
grep -q "rootflags=subvol=@generations/$first/root" <<<"$entries" || fail "missing GRUB entry"
if command -v grub-script-check >/dev/null; then grub-script-check <<<"$entries" || fail "bad GRUB syntax"; fi

echo new-document > "$tmp/top/@home/file"
# A mounted @ stands in for the running system; rollback must not destroy it.
mkdir "$tmp/running"
mount -o loop,subvol=@ "$tmp/disk.img" "$tmp/running"
pg rollback "$first" >/dev/null
[[ "$(cat "$tmp/running/state")" == new ]] || fail "rollback destroyed the running root"
echo still-writable > "$tmp/running/probe" || fail "running root is no longer writable"
umount "$tmp/running"
[[ "$(cat "$tmp/top/@/state")" == old ]] || fail "rollback did not restore root"
[[ "$(cat "$tmp/top/@home/file")" == new-document ]] || fail "rollback touched user data"
grep -lx new "$tmp"/top/@generations/*/root/state >/dev/null || fail "replaced root was not saved"
[[ ! -e "$tmp/top/@.rollback" && ! -e "$tmp/top/@.replaced" ]] || fail "temporary subvolume left behind"

if pg rollback ../../@home 2>/dev/null; then fail "accepted a path as id"; fi

pg mark-good "$first"
for _ in 1 2 3 4; do pg create >/dev/null; done
before="$(ls "$tmp/top/@generations" | wc -l)"
pg prune >/dev/null
[[ "$(ls "$tmp/top/@generations" | wc -l)" == "$before" ]] || fail "dry run removed data"
pg prune --apply >/dev/null
[[ "$(ls "$tmp/top/@generations" | wc -l)" == 3 ]] || fail "expected 2 recent plus 1 known-good"
[[ -d "$tmp/top/@generations/$first/root" ]] || fail "removed the known-good generation"
echo "All generation tests passed."
