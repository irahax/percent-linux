# System updates, generations, and rollback

## Goal

A Percent system update must not require reinstalling the operating system. Updates should be explicit transactions that can be reviewed before application and recovered if the new system does not boot or fails validation.

Percent is not defined as a rolling-release, stable-release, or hybrid-release distribution. Its release labels describe Percent releases; Aqua independently manages application version policies.

## Update experience

The intended system update flow is:

1. Notify the user that an update is available.
2. Show the proposed changes, package sources, versions, download size, required disk space, and any reboot requirement.
3. Let the user approve or postpone the update.
4. Check signatures, dependencies, disk space, and compatibility before changing the active system.
5. Create a recoverable pre-update system generation.
6. Stage and apply the update as a transaction.
7. Validate the staged system and make it bootable.
8. On first successful boot, allow the new generation to become the active known-good generation.
9. If boot or validation fails, provide a boot-menu recovery path to the previous generation.

Updates must not be silently installed or activated. Notifications and user-approved scheduling are allowed; unattended system replacement is not the default behavior.

## Generations

A generation is a complete, identifiable system state with its package set, configuration state, and boot metadata. The boot menu should identify generations clearly, including their creation time and whether they are known-good.

The system should retain:
- the active generation;
- the previous known-good generation;
- any generation explicitly pinned by the user;
- a small configurable number of recent recovery generations.

The user must be able to inspect generations and request rollback. Rollback must restore the system state, not erase user documents.

## Storage design

Btrfs is the preferred initial filesystem for installations that enable snapshot-based rollback. The intended layout uses separate subvolumes for the operating-system root and user data. System snapshots must not recursively snapshot or delete the user's home directory.

Btrfs snapshots are copy-on-write, not free: changed blocks consume additional space over time. Percent therefore needs disk-space monitoring, snapshot quotas or limits, retention policies, and a preview before cleanup.

Storage requirements:

- Reuse identical immutable package objects where possible.
- Keep system generations as references to shared package payloads rather than copying every unchanged file.
- Retain only active, pinned, and configured recovery generations.
- Provide a dry-run garbage-collection report showing reclaimable space.
- Never remove the active generation or the last known-good generation.
- Never remove user-pinned generations without explicit confirmation.
- Keep user data outside the system rollback boundary by default.

A rollback storage backend must be designed for filesystems without Btrfs too. The existence of Btrfs snapshots must not be presented as universal rollback support on ext4 or other filesystems.

## Failure handling

A failed download, signature check, dependency resolution, staging operation, or boot validation must leave the currently active generation usable. Recovery should not depend on a working graphical desktop.

## Relationship to Aqua

Aqua manages per-application version selection. System generations manage the operating-system state. These are related but distinct mechanisms:

- Changing an application's Aqua version policy should not silently replace the operating-system generation.
- A system rollback must restore a coherent system generation and the application references that belong to it.
- User data and user-created files must remain outside system rollback unless the user explicitly chooses otherwise.

## Current implementation status

A first slice exists: `percent-generation` (snapshot, list, pin, mark-good, rollback, prune), a snapshot before dpkg runs, and GRUB recovery entries. It requires root in subvolume `@` and user data in `@home`, which the installer must create; `/var/log` and caches should also be separate subvolumes. It has been tested on a loop device only, not booted. After booting a recovery entry, run `percent-generation rollback ID` to make it permanent.

The rest of this document is an architectural target. The current bootstrap milestone does not yet provide transactional system updates, bootable generations, automatic rollback, a generation-aware boot menu, or space-aware garbage collection. These must be implemented and tested before being advertised as available.
