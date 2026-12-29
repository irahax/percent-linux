#!/usr/bin/env python3
"""Install from the test ISO in QEMU, boot the disk, then verify a rollback."""
import os
import re
import select
import shutil
import subprocess
import sys
import time

PASSWORD = "percent-test-password"
PASSPHRASE = "percent-test-passphrase"


class VM:
    def __init__(self, args, log):
        self.log = open(log, "ab")
        self.buffer = ""
        accel = ["-enable-kvm", "-cpu", "host"] if os.path.exists("/dev/kvm") else []
        self.proc = subprocess.Popen(
            ["qemu-system-x86_64", "-m", "3072", "-smp", "2", "-display", "none",
             "-serial", "stdio", "-monitor", "none", *accel, *args],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)

    def expect(self, pattern, timeout=600):
        end = time.time() + timeout
        while True:
            match = re.search(pattern, self.buffer)
            if match:
                self.buffer = self.buffer[match.end():]
                return match
            if time.time() > end:
                sys.exit(f"timeout waiting for {pattern!r}")
            if select.select([self.proc.stdout], [], [], 5)[0]:
                data = os.read(self.proc.stdout.fileno(), 4096)
                if not data:
                    sys.exit(f"QEMU exited while waiting for {pattern!r}")
                self.log.write(data)
                self.log.flush()
                self.buffer = (self.buffer + data.decode(errors="replace"))[-20000:]

    def send(self, text):
        self.proc.stdin.write((text + "\r").encode())
        self.proc.stdin.flush()

    def wait(self):
        end = time.time() + 300
        while self.proc.poll() is None and time.time() < end:
            if select.select([self.proc.stdout], [], [], 1)[0]:
                self.log.write(os.read(self.proc.stdout.fileno(), 4096))
        if self.proc.poll() is None:
            self.proc.kill()
            sys.exit("guest did not power off")


def main():
    iso, mode = sys.argv[1], sys.argv[2]  # bios | uefi | encrypt
    disk, log = f"disk-{mode}.qcow2", f"serial-{mode}.log"
    subprocess.run(["qemu-img", "create", "-q", "-f", "qcow2", disk, "24G"], check=True)
    firmware = []
    if mode == "uefi":
        shutil.copy("/usr/share/OVMF/OVMF_VARS_4M.fd", "vars.fd")
        firmware = ["-machine", "q35",
                    "-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd",
                    "-drive", "if=pflash,format=raw,file=vars.fd"]
    target = ["-drive", f"file={disk},if=virtio,format=qcow2", "-nic", "user,model=virtio-net-pci"]

    live = ["-cdrom", iso, "-boot", "d"]
    if mode == "encrypt":
        # Boot the live kernel directly to select the encrypted test.
        subprocess.run(["xorriso", "-osirrox", "on", "-indev", iso,
                        "-extract", "/live/vmlinuz", "vmlinuz",
                        "-extract", "/live/initrd.img", "initrd.img"], check=True)
        live = ["-cdrom", iso, "-kernel", "vmlinuz", "-initrd", "initrd.img", "-append",
                "boot=live components console=ttyS0,115200 percent.test=encrypt"]
    vm = VM([*firmware, *target, *live], log)
    result = vm.expect(r"PERCENT_INSTALL_(OK|FAILED)", 1800).group(1)
    vm.wait()
    if result != "OK":
        sys.exit("installation failed")
    print("installed", flush=True)

    vm = VM([*firmware, *target], log)

    def boot_and_login():
        if mode == "encrypt":
            vm.expect(r"(?i)passphrase[^\n]*:")
            vm.send(PASSPHRASE)
        vm.expect(r"percenttest login:")
        vm.send("tester")
        vm.expect(r"Password:")
        vm.send(PASSWORD)
        vm.expect(r"\$ ")

    def run(command):
        # The quotes keep the echoed command line from matching the marker.
        vm.send(f'{command}; echo "RC""=$?"')
        match = vm.expect(r"(?s)(.*?)RC=(\d+)", 180)
        if match.group(2) != "0":
            print(match.group(1)[-3000:])
            sys.exit(f"command failed: {command}")

    def sudo(command):
        run(f"echo {PASSWORD} | sudo -S -p '' {command}")

    boot_and_login()
    print("installed system booted", flush=True)
    run("grep -q astraea /etc/os-release")
    run("! dpkg -s live-boot >/dev/null 2>&1 && ! test -e /usr/sbin/percent-installer")
    sudo("sh -c 'percent-generation create --reason citest > /var/tmp/id'")
    sudo("touch /etc/percent-after-snapshot")
    sudo("sh -c 'percent-generation rollback $(cat /var/tmp/id)'")
    sudo("systemctl reboot")
    boot_and_login()
    run("test ! -e /etc/percent-after-snapshot")
    print("rollback verified", flush=True)
    sudo("systemctl poweroff")
    vm.wait()


if __name__ == "__main__":
    main()
