package main

import (
	"fmt"
	"slices"
	"strings"
)

var appPackages = map[string][]string{
	"Firefox ESR": {"firefox-esr"}, "Chromium": {"chromium"}, "Kitty terminal": {"kitty"},
	"Neovim": {"neovim"}, "Git and build tools": {"git", "build-essential"},
	"LibreOffice": {"libreoffice"}, "mpv": {"mpv"}, "VLC": {"vlc"}, "GIMP": {"gimp"}, "Flatpak": {"flatpak"},
}

var servicePackages = map[string]struct{ pkg, unit string }{
	"SSH server": {"openssh-server", "ssh"}, "Bluetooth": {"bluez", "bluetooth"},
	"Printing (CUPS)": {"cups", "cups"}, "Firewall (ufw)": {"ufw", "ufw"},
}

func quote(s string) string { return "'" + strings.ReplaceAll(s, "'", `'\''`) + "'" }

// packages returns the extra Debian packages the choices require.
func (c Config) packages() []string {
	var out []string
	for _, a := range c.Apps {
		out = append(out, appPackages[a]...)
	}
	for _, s := range c.Services {
		out = append(out, servicePackages[s].pkg)
	}
	if c.Shell != "bash" {
		out = append(out, c.Shell)
	}
	if c.Encrypt {
		out = append(out, "cryptsetup", "cryptsetup-initramfs")
	}
	if c.Swap == "zram" {
		out = append(out, "systemd-zram-generator")
	}
	out = append(out, strings.Fields(c.Extra)...)
	slices.Sort(out)
	return slices.Compact(out)
}

// DiskScript partitions, formats and mounts the target under $TARGET.
func (c Config) DiskScript() []string {
	d := c.Disk
	var s []string
	add := func(f string, a ...any) { s = append(s, fmt.Sprintf(f, a...)) }
	if c.Mode == "erase" {
		add("wipefs --all %s", quote(d.Path))
		label := d.Table
		add("echo 'label: %s' | sfdisk %s", label, quote(d.Path))
	} else {
		for _, p := range d.Parts {
			if p.Delete {
				add("sfdisk --delete %s %d", quote(d.Path), p.Num)
			}
		}
	}
	for _, p := range d.Parts {
		if p.Existing || p.Delete {
			continue
		}
		kind := map[string]string{"gpt": "L", "dos": "83"}[d.Table]
		switch {
		case p.Bios:
			kind = "21686148-6449-6E6F-744E-656564454649"
		case p.FS == "vfat":
			kind = "U"
		case p.FS == "swap":
			kind = "S"
		}
		add("echo '%s : start=%dMiB, size=%dMiB, type=%s' | sfdisk --no-reread --force --append %s",
			p.Path, p.Start, p.Size, kind, quote(d.Path))
	}
	add("partprobe %s && udevadm settle", quote(d.Path))

	var mounts []Partition
	for _, p := range d.Parts {
		if p.Delete || p.Bios || p.Mount == "" {
			continue
		}
		dev := p.Path
		if p.Mount == "/" && c.Encrypt {
			add(`printf %%s "$LUKS_PASSPHRASE" | cryptsetup luksFormat --batch-mode %s -`, quote(dev))
			add(`printf %%s "$LUKS_PASSPHRASE" | cryptsetup open %s percent-root -`, quote(dev))
			dev, p.Path = "/dev/mapper/percent-root", "/dev/mapper/percent-root"
		}
		if p.Format {
			mkfs := map[string]string{"btrfs": "mkfs.btrfs -f", "ext4": "mkfs.ext4 -F", "xfs": "mkfs.xfs -f",
				"vfat": "mkfs.vfat -F 32", "swap": "mkswap"}[p.FS]
			add("%s %s", mkfs, quote(dev))
		}
		if p.Mount == "swap" {
			add("swapon %s", quote(dev))
			continue
		}
		mounts = append(mounts, p)
	}
	// Parents before children.
	slices.SortFunc(mounts, func(a, b Partition) int { return strings.Compare(a.Mount, b.Mount) })
	for _, p := range mounts {
		if p.Mount == "/" && p.FS == "btrfs" {
			opts := "noatime"
			if c.Compress != "none" {
				opts += ",compress=" + c.Compress
			}
			subs := append([]string{"@"}, c.Subvolumes...)
			if c.Swap == "file" {
				subs = append(subs, "@swap")
			}
			add(`mount %s "$TARGET"`, quote(p.Path))
			// @generations is required by percent-generation.
			for _, v := range append(slices.Clone(subs), "@generations") {
				add(`btrfs subvolume create "$TARGET/%s"`, v)
			}
			add(`umount "$TARGET"`)
			dirs := map[string]string{"@": "", "@home": "/home", "@log": "/var/log", "@cache": "/var/cache", "@swap": "/swap"}
			for _, v := range subs {
				add(`mkdir -p "$TARGET%s" && mount -o %s,subvol=%s %s "$TARGET%s"`, dirs[v], opts, v, quote(p.Path), dirs[v])
			}
			continue
		}
		dir := strings.TrimSuffix(p.Mount, "/")
		add(`mkdir -p "$TARGET%s" && mount %s "$TARGET%s"`, dir, quote(p.Path), dir)
	}
	if c.Swap == "file" {
		if c.Filesystem == "btrfs" && c.rootFS() == "btrfs" {
			add(`btrfs filesystem mkswapfile --size %dg "$TARGET/swap/swapfile"`, c.SwapGiB)
			add(`swapon "$TARGET/swap/swapfile"`)
		} else {
			add(`mkdir -p "$TARGET/swap" && fallocate -l %dG "$TARGET/swap/swapfile"`, c.SwapGiB)
			add(`chmod 600 "$TARGET/swap/swapfile" && mkswap "$TARGET/swap/swapfile" && swapon "$TARGET/swap/swapfile"`)
		}
	}
	return s
}

func (c Config) rootFS() string {
	for _, p := range c.Disk.Parts {
		if !p.Delete && p.Mount == "/" {
			return p.FS
		}
	}
	return ""
}

// SystemScript installs and configures the system mounted on $TARGET.
func (c Config) SystemScript() []string {
	var s []string
	add := func(f string, a ...any) { s = append(s, fmt.Sprintf(f, a...)) }
	add(`unsquashfs -f -d "$TARGET" "$ROOTFS"`)
	// subvolid would pin mounts to the old subvolume and break rollback.
	add(`genfstab -U "$TARGET" | sed 's/subvolid=[0-9]*,//g' > "$TARGET/etc/fstab"`)
	add(`for d in dev proc sys run; do mount --rbind "/$d" "$TARGET/$d" && mount --make-rslave "$TARGET/$d"; done`)
	if c.Encrypt {
		for _, p := range c.Disk.Parts {
			if p.Mount == "/" && !p.Delete {
				add(`echo "percent-root UUID=$(blkid -s UUID -o value %s) none luks" >> "$TARGET/etc/crypttab"`, quote(p.Path))
			}
		}
	}
	add(`echo %s > "$TARGET/etc/hostname"`, quote(c.Hostname))
	add(`printf '127.0.0.1 localhost\n127.0.1.1 %%s\n' %s > "$TARGET/etc/hosts"`, quote(c.Hostname))
	add(`ln -sfn %s "$TARGET/etc/localtime"`, quote("/usr/share/zoneinfo/"+c.Timezone))
	add(`echo %s > "$TARGET/etc/timezone"`, quote(c.Timezone))
	add(`echo %s > "$TARGET/etc/locale.gen" && chroot "$TARGET" locale-gen`, quote(c.Locale+" UTF-8"))
	add(`echo %s > "$TARGET/etc/default/locale"`, quote("LANG="+c.Locale))
	add(`printf 'XKBMODEL="pc105"\nXKBLAYOUT="%%s"\n' %s > "$TARGET/etc/default/keyboard"`, quote(c.Keyboard))
	if c.Firmwares {
		add("# non-free-firmware stays enabled for hardware support")
	} else {
		add(`sed -i 's/ non-free-firmware//g; s/ non-free//g' "$TARGET/etc/apt/sources.list.d/percent.sources"`)
	}
	// Drop everything that only belongs to the live system.
	add(`rm -rf "$TARGET/etc/systemd/system/getty@tty1.service.d/20-percent-live.conf" "$TARGET/etc/systemd/system/percent-autoinstall.service" "$TARGET/etc/systemd/system/multi-user.target.wants/percent-autoinstall.service" "$TARGET/usr/sbin/percent-installer" "$TARGET/usr/lib/percent/autoinstall" "$TARGET/root/.bash_profile"`)
	add(`chroot "$TARGET" apt-get purge -y live-boot live-boot-initramfs-tools live-boot-doc`)
	if pkgs := c.packages(); len(pkgs) > 0 {
		// Only missing packages need the network.
		add(`missing=""; for p in %s; do chroot "$TARGET" dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'ok installed' || missing="$missing $p"; done`, strings.Join(pkgs, " "))
		add(`if [[ -n "$missing" ]]; then chroot "$TARGET" apt-get update && chroot "$TARGET" apt-get install -y $missing; fi`)
	}
	if c.Cmdline != "" {
		add(`printf 'GRUB_CMDLINE_LINUX=%%s\n' %s >> "$TARGET/etc/default/grub"`, quote(`"`+c.Cmdline+`"`))
	}
	for _, svc := range c.Services {
		add(`chroot "$TARGET" systemctl enable %s`, servicePackages[svc].unit)
	}
	if c.Swap == "zram" {
		add(`printf '[zram0]\nzram-size = min(ram / 2, 4096)\n' > "$TARGET/etc/systemd/zram-generator.conf"`)
	}
	add(`chroot "$TARGET" adduser --disabled-password --gecos '' --shell /usr/bin/%s %s`, c.Shell, quote(c.Username))
	add(`chroot "$TARGET" usermod -aG sudo %s`, quote(c.Username))
	add(`printf '%%s:%%s\n' %s "$USER_PASSWORD" | chroot "$TARGET" chpasswd`, quote(c.Username))
	add(`chroot "$TARGET" passwd --lock root`)
	// The account exists, so the first-boot wizard must not run.
	add(`mkdir -p "$TARGET/var/lib/percent" && echo %s > "$TARGET/var/lib/percent/firstboot-complete"`, quote("username="+c.Username))
	add(`chroot "$TARGET" update-initramfs -u -k all`)
	if c.Firmware == "uefi" {
		add(`chroot "$TARGET" grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=Percent`)
		if c.Mode == "erase" {
			add(`chroot "$TARGET" grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable`)
		}
	} else {
		add(`chroot "$TARGET" grub-install --target=i386-pc %s`, quote(c.Disk.Path))
	}
	add(`chroot "$TARGET" update-grub`)
	add("cleanup")
	add("trap - EXIT")
	return s
}

// Script is the full plan as a reviewable shell script. It holds no secrets.
func (c Config) Script() string {
	head := []string{"#!/bin/bash", "# Percent Linux install plan. This erases or changes disks.",
		"set -Eeuo pipefail", `: "${ROOTFS:?}" "${USER_PASSWORD:?}"`, "TARGET=${TARGET:-/mnt/percent}", `mkdir -p "$TARGET"`,
		"export DEBIAN_FRONTEND=noninteractive PERCENT_NO_SNAPSHOT=1",
		"cleanup() {", `  swapoff "$TARGET/swap/swapfile" 2>/dev/null || true`}
	for _, p := range c.Disk.Parts {
		if !p.Delete && p.Mount == "swap" {
			head = append(head, fmt.Sprintf("  swapoff %s 2>/dev/null || true", quote(p.Path)))
		}
	}
	head = append(head, `  umount -R "$TARGET" 2>/dev/null || umount -R -l "$TARGET" 2>/dev/null || true`)
	if c.Encrypt {
		head = append(head, "  cryptsetup close percent-root 2>/dev/null || true")
	}
	head = append(head, "}", "trap cleanup EXIT", "")
	if c.Encrypt {
		head = slices.Insert(head, 4, `: "${LUKS_PASSPHRASE:?}"`)
	}
	return strings.Join(slices.Concat(head, c.DiskScript(), []string{""}, c.SystemScript()), "\n") + "\n"
}
