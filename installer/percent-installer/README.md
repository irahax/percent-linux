# percent-installer

Terminal installer for Percent Linux (Go, Bubble Tea v2, Lip Gloss).

```sh
go run . --demo      # fake disks, safe to try anywhere
sudo go run .        # read the real disks; still writes nothing
```

On the review screen, `s` saves `percent-install.json` (choices, no passwords)
and `percent-install.sh` (the commands that would run).

## Status

The interface, layout checks and plan generation work. The installer does **not**
execute the plan. The disk section has been run on loop devices; the system
section (rootfs extraction, chroot, GRUB) is untested.

A live image running the plan needs: `fdisk`, `parted`, `btrfs-progs`,
`dosfstools`, `e2fsprogs`, `xfsprogs`, `cryptsetup`, `arch-install-scripts`
(for `genfstab`), and a root filesystem archive in `$ROOTFS`.

The interface is English only: terminals do not lay out Persian text reliably.
