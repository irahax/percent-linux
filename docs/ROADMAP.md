# Percent Linux — Engineering Roadmap

This roadmap tracks implementation, not aspirations. Items should only be marked complete when their verification evidence is recorded.

## 0.1 — Rose foundation

### Repository and build system
- [ ] Publish the source tree and keep generated root filesystems and images out of Git.
- [ ] Define a reproducible Debian rootfs build.
- [ ] Pin the Debian release and document enabled repositories.
- [ ] Add automated lint and build checks.

### System identity
- [ ] Build and test Percent's `base-files` package.
- [ ] Install Percent os-release, issue, and vendor identity files.
- [ ] Verify Debian compatibility metadata and upgrade behavior.

### Base system
- [ ] Install and configure systemd, systemd-sysv, udev, and a Debian kernel.
- [ ] Define firmware policy and supported hardware scope.
- [ ] Define network, audio, graphics, and laptop power defaults.
- [ ] Produce a bootable rootfs test in a virtual machine.

### Storage and recovery
- [ ] Finalize Btrfs subvolume and mount layout.
- [ ] Define ext4 as an installer alternative.
- [ ] Implement pre-transaction snapshots.
- [ ] Implement snapshot listing, boot selection, and rollback.
- [ ] Test interrupted updates and recovery in a VM.

### Package ecosystem
- [ ] Document Debian APT sources and Percent repository policy.
- [ ] Define package signing, key rotation, and repository metadata.
- [ ] Specify Aqua's application-version catalog and isolation model.
- [ ] Ensure Aqua never corrupts dpkg/APT ownership.
- [ ] Prototype install, switch, rollback, and removal for one isolated app.

### Desktop
- [ ] Integrate Hyprland and the Percent Shell.
- [ ] Complete session startup, launcher, settings, and system controls.
- [ ] Validate login, logout, suspend, resume, and multi-monitor behavior.

### Installer and image
- [ ] Implement safe disk selection and explicit destructive-operation confirmation.
- [ ] Implement Btrfs and ext4 installation paths.
- [ ] Add bootloader installation and recovery integration.
- [ ] Build a reproducible amd64 ISO.
- [ ] Test fresh install, upgrade, rollback, and recovery in virtual machines.

## Release policy — Hybrid

- Debian Stable remains the base for core system packages.
- Percent desktop components and selected applications may update independently.
- Security fixes take priority over feature cadence.
- Application version selection must remain isolated from system package downgrades.
- A release is not considered ready until installation, upgrade, and recovery tests pass.

## Hardware validation matrix

Track results by exact device model and component. Initial coverage should include:
- A legacy BIOS laptop with integrated graphics.
- A UEFI laptop with integrated graphics.
- A modern laptop with Wi-Fi and suspend/resume testing.
- A virtual machine for repeatable installation and rollback tests.

Do not infer compatibility with all laptops from a successful build on one machine.
