# Building Percent Linux Astraea

## Root filesystem

Use a Debian 13 (Trixie) or compatible Linux host with root privileges, network access, and enough free disk space.

```sh
sudo apt install debootstrap debian-archive-keyring gpgv wget make
make rootfs
make validate
make check
```

This creates a configured Debian-based root filesystem. CI validates package states, enabled services, locale and resolver configuration, kernel/initramfs pairing, and selected runtime binaries. It also runs positive and negative validator fixtures. This is a root filesystem artifact, not a bootable installer or ISO.

## Percent kernel packages

The selected upstream target is Linux **7.3.11** from the 7.3 LTS stable line.

On a Debian/Ubuntu amd64 build host, install the kernel build dependencies:

```sh
sudo apt-get update
sudo apt-get install -y bc bison build-essential flex git libelf-dev libncurses-dev libssl-dev openssl pahole dwarves fakeroot rsync xz-utils zstd
make kernel
```

The build fetches the upstream stable tag, applies Percent's initial x86-64 configuration profile, and creates Debian kernel packages under `build/kernel-packages/`. GitHub Actions performs the same build through `.github/workflows/kernel.yml` and uploads the packages as an artifact.

The build profile is an initial generic amd64 baseline, not a fully hardware-tuned configuration. Review the generated packages and test installation, initramfs generation, and boot in a disposable virtual machine before integrating them into the rootfs. The rootfs builder intentionally continues using Debian's kernel until those checks pass.

## Safety boundary

Do not install an unverified kernel on the host machine. Keep the existing working kernel available and test new builds in a disposable virtual machine first.
