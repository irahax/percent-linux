# percent-installer

Terminal installer for Percent Linux (Go, Bubble Tea v2, Lip Gloss).

```sh
go run . --demo      # fake disks, safe to try anywhere
sudo go run .        # read the real disks; still writes nothing
```

On the review screen, `s` saves `percent-install.json` (choices, no passwords)
and `percent-install.sh` (the commands that would run).

## Status

`--execute` installs, and is accepted only on the Percent live system. The ISO
(`scripts/build-iso.sh`) is tested in QEMU by `scripts/test-iso-install.py`.
Not yet tested on real hardware. Manual mode does not add other systems to GRUB.

A live image running the plan needs: `fdisk`, `parted`, `btrfs-progs`,
`dosfstools`, `e2fsprogs`, `xfsprogs`, `cryptsetup`, `arch-install-scripts`
(for `genfstab`), and a root filesystem archive in `$ROOTFS`.

The interface is English only: terminals do not lay out Persian text reliably.
