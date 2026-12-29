#!/usr/bin/env bash
# Build the Percent live ISO (BIOS and UEFI) from a finished rootfs.
# PERCENT_ISO_TEST=1 builds a CI-only image that ERASES /dev/vda unattended.
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "${ROOT_DIR}/config/release.conf"
ROOTFS="${PERCENT_ROOTFS_TARGET:-${ROOT_DIR}/build/rootfs}"
LIVE="${ROOT_DIR}/build/live-root"
ISO_DIR="${ROOT_DIR}/build/iso"
INSTALLER="${PERCENT_INSTALLER_BIN:-${ROOT_DIR}/build/percent-installer}"
TEST="${PERCENT_ISO_TEST:-0}"
OUT="${PERCENT_ISO_OUT:-${ROOT_DIR}/build/percent-${PERCENT_CODENAME}-${PERCENT_VERSION}-amd64.iso}"

[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }
for c in mksquashfs grub-mkrescue xorriso mformat; do
  command -v "$c" >/dev/null || { echo "Missing build dependency: $c" >&2; exit 1; }
done
[[ -x "$ROOTFS/usr/bin/apt-get" ]] || { echo "Build the rootfs first: $ROOTFS" >&2; exit 1; }
[[ -x "$INSTALLER" ]] || { echo "Build the installer first: $INSTALLER" >&2; exit 1; }

unmount_live() {
  local fs
  for fs in run sys proc dev; do
    if mountpoint -q "$LIVE/$fs" 2>/dev/null; then umount -R -l "$LIVE/$fs"; fi
  done
}
trap unmount_live EXIT
unmount_live
rm -rf "$LIVE" "$ISO_DIR"
mkdir -p "$ISO_DIR/live" "$ISO_DIR/boot/grub"
cp -a "$ROOTFS" "$LIVE"

# Live-only packages, from the same immutable snapshot as the rootfs.
sources="$LIVE/etc/apt/sources.list.d"
mv "$sources/percent.sources" "$LIVE/root/percent.sources"
sed -e "s|@DEBIAN_MIRROR@|${DEBIAN_MIRROR%/}|g" \
  -e "s|@DEBIAN_SECURITY_MIRROR@|${DEBIAN_SECURITY_MIRROR%/}|g" \
  -e "s|@DEBIAN_SNAPSHOT_ID@|${DEBIAN_SNAPSHOT_ID}|g" \
  "$ROOT_DIR/system/etc/apt/sources.list.d/percent-build.sources" > "$sources/percent-build.sources"
printf '#!/bin/sh\nexit 101\n' > "$LIVE/usr/sbin/policy-rc.d"
chmod 0755 "$LIVE/usr/sbin/policy-rc.d"
for fs in dev proc sys run; do
  mount --rbind "/$fs" "$LIVE/$fs"
  mount --make-rslave "$LIVE/$fs"
done
# resolv.conf points into /run, which is the build host's here.
export DEBIAN_FRONTEND=noninteractive PERCENT_NO_SNAPSHOT=1
chroot "$LIVE" apt-get -o Acquire::Retries=3 update
chroot "$LIVE" apt-get install -y --no-install-recommends \
  live-boot live-boot-initramfs-tools arch-install-scripts squashfs-tools parted fdisk \
  cage foot fonts-dejavu-core
chroot "$LIVE" update-initramfs -u -k all
chroot "$LIVE" apt-get clean
unmount_live
rm -rf "$LIVE/var/lib/apt/lists/"*
rm "$sources/percent-build.sources" "$LIVE/usr/sbin/policy-rc.d"
mv "$LIVE/root/percent.sources" "$sources/percent.sources"

# Live session: root on tty1 goes straight into the installer.
install -D -m 0755 "$INSTALLER" "$LIVE/usr/sbin/percent-installer"
install -d "$LIVE/var/lib/percent" "$LIVE/etc/systemd/system/getty@tty1.service.d"
echo "live=1" > "$LIVE/var/lib/percent/firstboot-complete"
cat > "$LIVE/etc/systemd/system/getty@tty1.service.d/20-percent-live.conf" <<'UNIT'
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear %I $TERM
UNIT
cat > "$LIVE/root/.bash_profile" <<'PROFILE'
if [[ "$(tty)" == /dev/tty1 ]]; then
  # A graphical terminal gives true colors; fall back to the console.
  if compgen -G '/dev/dri/card*' >/dev/null; then
    XDG_RUNTIME_DIR=/run/user/0 LIBSEAT_BACKEND=builtin
    export XDG_RUNTIME_DIR LIBSEAT_BACKEND
    mkdir -p -m 700 "$XDG_RUNTIME_DIR"
    cage -s -- foot --font='DejaVu Sans Mono:size=13' \
      --override=colors.background=1A160F percent-installer --execute 2>/var/log/percent-session.log && return
  fi
  percent-installer --execute
fi
PROFILE

timeout=5
extra="quiet"
if [[ "$TEST" == 1 ]]; then
  timeout=1
  extra="console=ttyS0,115200"
  install -d "$LIVE/usr/lib/percent" "$LIVE/etc/systemd/system/multi-user.target.wants"
  cat > "$LIVE/usr/lib/percent/autoinstall" <<'AUTO'
#!/bin/bash
# CI only. Erases /dev/vda.
set -u
encrypt=false
grep -qw percent.test=encrypt /proc/cmdline && encrypt=true
cat > /run/autoinstall.json <<JSON
{"disk_mode":"erase","hostname":"percenttest","username":"tester","encrypt":$encrypt,
 "kernel_cmdline":"console=ttyS0,115200","disk":{"Path":"/dev/vda"}}
JSON
export USER_PASSWORD=percent-test-password LUKS_PASSPHRASE=percent-test-passphrase
if percent-installer --execute --yes --config /run/autoinstall.json; then
  echo PERCENT_INSTALL_OK
else
  echo PERCENT_INSTALL_FAILED
fi
systemctl poweroff
AUTO
  chmod 0755 "$LIVE/usr/lib/percent/autoinstall"
  cat > "$LIVE/etc/systemd/system/percent-autoinstall.service" <<'UNIT'
[Unit]
Description=Percent CI unattended install
After=multi-user.target
ConditionKernelCommandLine=boot=live
[Service]
Type=simple
ExecStart=/usr/lib/percent/autoinstall
StandardOutput=journal+console
StandardError=journal+console
[Install]
WantedBy=multi-user.target
UNIT
  ln -s ../percent-autoinstall.service "$LIVE/etc/systemd/system/multi-user.target.wants/percent-autoinstall.service"
fi

kernel="$(ls "$LIVE"/boot/vmlinuz-* | sort -V | tail -n1)"
cp "$kernel" "$ISO_DIR/live/vmlinuz"
cp "$LIVE/boot/initrd.img-${kernel##*/vmlinuz-}" "$ISO_DIR/live/initrd.img"
mksquashfs "$LIVE" "$ISO_DIR/live/filesystem.squashfs" -comp zstd -noappend -no-progress

{
  echo "set default=0"
  echo "set timeout=$timeout"
  for entry in "Percent Linux ${PERCENT_VERSION} installer|" "Percent Linux installer (safe graphics)|nomodeset"; do
    printf 'menuentry "%s" {\n  linux /live/vmlinuz boot=live components %s %s\n  initrd /live/initrd.img\n}\n' \
      "${entry%|*}" "$extra" "${entry#*|}"
  done
  if [[ "$TEST" == 1 ]]; then
    printf 'menuentry "CI encrypted" --id enc {\n  linux /live/vmlinuz boot=live components %s percent.test=encrypt\n  initrd /live/initrd.img\n}\n' "$extra"
  fi
} > "$ISO_DIR/boot/grub/grub.cfg"

grub-mkrescue -o "$OUT" "$ISO_DIR" -- -volid PERCENT
(cd "$(dirname "$OUT")" && sha256sum "$(basename "$OUT")" > "$(basename "$OUT").sha256")
echo "ISO ready: $OUT"
