#!/usr/bin/env bash
set -Eeuo pipefail

PACKAGE_DIR="${1:-build/kernel-packages}"
EXPECTED_VERSION="${2:-7.3.11-percent1}"
EXPECTED_KERNEL_RELEASE="${3:-7.3.11-percent}"

for cmd in dpkg-deb qemu-system-x86_64 cpio gzip timeout; do
  command -v "$cmd" >/dev/null || { echo "Missing boot-test dependency: $cmd" >&2; exit 2; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/package" "$tmp/initramfs"/{bin,dev,proc,sys}

image_package=""
for package in "$PACKAGE_DIR"/*.deb; do
  [[ -f "$package" ]] || continue
  name="$(dpkg-deb -f "$package" Package)"
  version="$(dpkg-deb -f "$package" Version)"
  if [[ "$name" == linux-image-*percent* && "$version" == "$EXPECTED_VERSION" ]]; then
    image_package="$package"
    break
  fi
done
[[ -n "$image_package" ]] || { echo "Matching Percent linux-image package not found." >&2; exit 1; }

dpkg-deb -x "$image_package" "$tmp/package"
kernel_image="$tmp/package/boot/vmlinuz-$EXPECTED_KERNEL_RELEASE"
[[ -s "$kernel_image" ]] || {
  echo "Expected kernel image vmlinuz-$EXPECTED_KERNEL_RELEASE is missing (possible duplicated localversion suffix)." >&2
  exit 1
}

busybox="$(command -v busybox)"
cp "$busybox" "$tmp/initramfs/bin/busybox"
ln -s busybox "$tmp/initramfs/bin/sh"
cat > "$tmp/initramfs/init" <<'EOF'
#!/bin/sh
/bin/busybox mount -t devtmpfs devtmpfs /dev 2>/dev/null || true
/bin/busybox mount -t proc proc /proc 2>/dev/null || true

# x86-64 has a fixed 4 KiB base page size. Verify it from the running guest
# instead of requiring a Kconfig symbol that x86-64 does not expose.
page_size=""
while read -r key value unit rest; do
  if [ "$key" = "KernelPageSize:" ]; then
    page_size="$value $unit"
    break
  fi
done < /proc/self/smaps

if [ "$page_size" != "4 kB" ]; then
  echo "PERCENT_KERNEL_PAGE_SIZE_ERROR:$page_size" > /dev/console
  exit 1
fi

echo PERCENT_KERNEL_PAGE_SIZE_4KB_OK > /dev/console
echo PERCENT_KERNEL_BOOT_OK > /dev/console
/bin/busybox poweroff -f
EOF
chmod 0755 "$tmp/initramfs/init"
mknod -m 600 "$tmp/initramfs/dev/console" c 5 1
mknod -m 666 "$tmp/initramfs/dev/null" c 1 3
(
  cd "$tmp/initramfs"
  find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9 > "$tmp/initramfs.cpio.gz"
)

set +e
timeout 60 qemu-system-x86_64 \
  -machine q35 -cpu qemu64 -m 1024 -smp 2 \
  -kernel "$kernel_image" -initrd "$tmp/initramfs.cpio.gz" \
  -append "console=ttyS0 rdinit=/init panic=-1" \
  -display none -serial stdio -monitor none -no-reboot \
  > "$tmp/boot.log" 2>&1
status=$?
set -e

cat "$tmp/boot.log"
grep -q 'PERCENT_KERNEL_PAGE_SIZE_4KB_OK' "$tmp/boot.log" || {
  echo "Kernel did not report a 4 KiB base page size (qemu exit: $status)." >&2
  exit 1
}
grep -q 'PERCENT_KERNEL_BOOT_OK' "$tmp/boot.log" || {
  echo "Kernel did not reach the initramfs success marker (qemu exit: $status)." >&2
  exit 1
}
echo "Percent kernel QEMU boot and 4 KiB page-size smoke tests passed."
