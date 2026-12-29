# Percent Linux implementation roadmap

This roadmap separates written architecture from code that is implemented and validated. A design document or selected package is not considered a shipped feature.

## Current repository baseline

- [x] Debian 13 Trixie root filesystem bootstrap script.
- [x] Separate Debian foundation and Percent-owned package manifests.
- [x] Release metadata for Percent 0.1 (Astraea).
- [x] Shell syntax and package-manifest validation.
- [x] Cross-check release identity between build config, os-release, and Percent release metadata.
- [x] Rootfs bootstrap configures the locale before generating it and links the system resolver to systemd-resolved.
- [x] Kernel build script uses a pinned upstream source revision, Debian's generic amd64 config baseline, and a Percent hardware overlay; it rejects missing generated options and stale artifacts.
- [x] Kernel artifacts include checksums and build provenance metadata.
- [x] Rootfs validation script.
- [x] Initial upstream kernel build script and CI workflow.
- [x] Architecture documents for Aqua, system updates, rollback, desktop, and application selection.
- [ ] Reproducible, successful rootfs build and artifact validation on CI (latest run pending).
- [ ] Successful kernel package build and package inspection (script hardened; build not yet verified).
- [ ] Boot tests in virtual machines and on physical hardware.

## Milestone 1 — Base System completion

Priority: critical.

- [x] Pin Debian inputs to an immutable snapshot for debootstrap and APT package resolution; retain live Debian mirrors in the installed system for future updates.
- [x] Record source, manifest, and release metadata hashes in the rootfs build manifest.
- [x] Normalize CI artifact ordering, ownership, timestamps, and gzip headers.
- [x] Add a CI regression check that refuses to overwrite a non-empty rootfs target.
- [ ] Pass the updated CI regression suite for first-boot username/system-group collisions, interrupted-setup recovery, tty1 ordering and retry, `/etc/os-release` diversion, RootFS package validation, network, resolver, and time services.
- [ ] Run CI tests for clean builds, interrupted-build cleanup, and refusal to overwrite a non-empty rootfs; tests are implemented, latest end-to-end result pending.
- [ ] Pass CI validation of the console first-boot flow: create a non-root administrator, reject reserved users and groups, assign `sudo`, set its password, lock root password login, and safely recover partial account creation after failure or interruption.
- [x] Document the firmware policy for Debian `non-free` and `non-free-firmware` components, including disclosure and package review.
- [x] Keep desktop applications out of the minimal base manifest; the base manifest contains system and terminal utilities only.
- [ ] Verify the dpkg package lock, SPDX 2.3 SBOM, source/build provenance, and artifact SHA-256 together in CI.

Exit criteria: a clean snapshot-pinned CI rootfs build passes the full validator and runtime checks; first-boot account creation and rollback tests pass; package inventory, SBOM, provenance, and artifact checksum agree; and archive metadata normalization is verified. Full milestone sign-off remains blocked until the interrupted-build cleanup test and latest end-to-end CI run pass.

## Milestone 2 — Kernel and boot

Priority: critical.

- [x] Pin the selected upstream stable tag to an immutable commit and pin the Debian generic amd64 config package version and SHA-256 from the Debian snapshot.\n- [ ] Verify both pinned inputs and the generated kernel config during a clean CI build.
- [x] Add a generated-config validator and regression tests for invalid Kconfig types and missing hardware options.\n- [ ] Pass clean CI validation against the actual Linux 7.3.11 `.config` after `olddefconfig`.
- [ ] Separate generic kernel configuration from optional hardware/firmware profiles.
- [x] Add package-content validation for image naming, modules, embedded config, version metadata, and Debian package architecture.\n- [ ] Pass a clean kernel package build and package-content validation in CI.
- [x] Add a QEMU initramfs boot smoke test and verify the x86-64 guest's 4 KiB base-page report.\n- [ ] Pass the QEMU boot test and test initramfs/module behavior in a disposable installed VM.
- [ ] Test BIOS/MBR and UEFI boot in disposable virtual machines.
- [ ] Test storage, networking, graphics, suspend/resume, and Wi-Fi on representative hardware.
- [ ] Integrate the Percent kernel only after the Debian fallback and recovery path are proven.
- [ ] Add bootloader configuration, kernel selection, and a recovery entry.

Exit criteria: signed/verified package artifacts and repeatable BIOS/UEFI VM boot tests with a known-good fallback.

## Milestone 3 — Installer and disk layout

Priority: critical.

- [ ] Define supported install media and image format.
- [ ] Build a bootable installer environment.
- [ ] Offer a firmware-restricted install choice alongside the firmware-inclusive default, with the hardware-support trade-off disclosed.
- [ ] Implement hardware detection and installation preflight checks.
- [ ] Support guided and manual partitioning.
- [ ] Support Btrfs system subvolumes and a separate home/data boundary.
- [ ] Offer other filesystems with clearly stated rollback limitations.
- [ ] Implement bootloader installation and failure recovery.
- [ ] Test install, reinstall, upgrade, and recovery in virtual machines.

Exit criteria: a user can install Astraea onto a blank virtual disk and boot into the installed system.

## Milestone 4 — Aqua package manager

Priority: high.

- [x] Existing Aqua CLI provides an APT/dpkg frontend, package inspection, repository listing, and interactive transaction confirmation.
- [ ] Define the expanded CLI and machine-readable metadata for cross-source per-application version policies.
- [ ] Implement source adapters and repository trust policy.
- [ ] Implement signature/checksum verification and key rotation.
- [ ] Implement dependency solving, conflict detection, and transaction previews.
- [ ] Implement per-application latest, track, pin, and source policies.
- [ ] Implement isolated application payloads and version switching.
- [ ] Implement lock/state records and reproducible selections.
- [ ] Implement safe garbage collection with dry-run and rollback references.
- [ ] Test interrupted installs, failed upgrades, downgrade, and removal.

Exit criteria: tested install/update/remove/version-switch workflows with integrity verification and recovery.

## Milestone 5 — System updates and recovery

Priority: high.

- [ ] Implement explicit user-approved system update transactions.
- [ ] Implement Btrfs generation creation and boot menu integration.
- [ ] Preserve active, previous known-good, and user-pinned generations.
- [ ] Implement first-boot health validation and automatic recovery selection.
- [ ] Implement storage monitoring, retention, and safe garbage collection.
- [ ] Keep user data outside the system rollback boundary by default.
- [ ] Warn when rollback removes security fixes.
- [ ] Test failed download, signature validation, staging, boot, and rollback paths.

Exit criteria: a failed system update cannot replace the last known-good bootable generation.

## Milestone 6 — Desktop and %Shell

Priority: high, after install and boot are reliable.

- [x] Establish a separate %Shell source repository; the production shell is to be implemented as Percent-owned code from scratch, not shipped as an Impasto fork.
- [x] The experimental %Shell repository contains Quickshell UI and a Hyprland configuration; its Arch-oriented setup is not a supported Debian installation path.
- [ ] Verify and stabilize the shared Quickshell UI and its settings/theme system for Percent's Debian base.
- [ ] Implement the Hyprland adapter for the first Astraea desktop target.
- [ ] Implement session startup, logout, lock, idle, portals, audio, network, Bluetooth, and power integration.
- [ ] Ensure Kitty and other terminals are independent of %Shell lifecycle.
- [ ] Implement the launcher, panel, widgets, notifications, and settings UI.
- [ ] Test low-memory and older x86-64 hardware.
- [ ] Add Niri only after the first desktop target is stable.
- [ ] Treat MangoWM and AwesomeWM/Xorg as later adapters with separate capability checks.

Exit criteria: a complete, recoverable Hyprland desktop session with working system services and settings.

## Milestone 7 — Applications and Percent services

Priority: medium.

- [ ] Create explicit desktop/application profiles separate from Base System.
- [x] Add btop to the default Debian base utility set; keep desktop-specific applications in a separate profile.
- [ ] Package and validate the selected Maia and Kitty defaults.
- [ ] Keep browser installation user-selected; validate sources, signatures, updates, and uninstall.
- [ ] Implement optional office-suite installation with explicit consent.
- [ ] Develop A Editor as a separate project before selecting it as a default.
- [ ] Implement Percent settings, welcome/setup, update UI, and recovery UI.

Exit criteria: documented defaults match actual packages and each optional application can be installed and removed safely.

## Milestone 8 — Release engineering and quality

- [ ] Define release signing keys, artifact signatures, and key-revocation procedures.
- [ ] Publish reproducible build metadata and checksums.
- [ ] Define support windows and EOL for each LTS release.
- [ ] Test upgrade paths between supported Percent releases.
- [ ] Establish accessibility, localization, security, and performance test suites.
- [ ] Publish release notes, known issues, hardware compatibility, and recovery instructions.

## PUR status

The separate PUR repository now has recipe format v1, a JSON schema, a metadata/path validator, and CI. It has no reviewed package recipes or signed binary publication pipeline yet. PUR CI currently passes.

## Release gate

Astraea must not be described as a complete installable operating system until the installer, bootloader, kernel fallback, first-boot flow, and recovery path have passed their release tests. Features that exist only in design documents must remain labeled as planned.
