# Percent Kernel

Percent's initial kernel build profile targets upstream Linux 7.3.11 (7.3 LTS) for amd64. The profile is currently generated from upstream `x86_64_defconfig` with a small set of storage, filesystem, firmware and laptop-bus options. The build script packages the result as Debian `.deb` files. It is a starting point for compatibility testing, not yet a hardware-validated configuration.

Run `make kernel` to build locally, or use the `Percent Kernel Build` GitHub Actions workflow. Do not integrate the artifact into the base rootfs until package inspection, initramfs validation and disposable-VM boot tests pass.
