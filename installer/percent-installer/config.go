package main

import (
	"fmt"
	"regexp"
	"slices"
	"strings"
)

// Config holds every choice. Passwords are excluded from JSON on purpose.
type Config struct {
	Firmware   string   `json:"firmware"` // "uefi" or "bios"
	Locale     string   `json:"locale"`
	Keyboard   string   `json:"keyboard"`
	Timezone   string   `json:"timezone"`
	Mode       string   `json:"disk_mode"` // "erase" or "manual"
	Filesystem string   `json:"filesystem"`
	Subvolumes []string `json:"subvolumes"`
	Compress   string   `json:"compression"`
	Encrypt    bool     `json:"encrypt"`
	Swap       string   `json:"swap"` // zram, file, partition, none
	SwapGiB    int      `json:"swap_gib"`
	Shell      string   `json:"shell"`
	Apps       []string `json:"apps"`
	Services   []string `json:"services"`
	Extra      string   `json:"extra_packages"`
	Firmwares  bool     `json:"nonfree_firmware"`
	Hostname   string   `json:"hostname"`
	Username   string   `json:"username"`
	Disk       Disk     `json:"disk"`
	Cmdline    string   `json:"kernel_cmdline"`

	Password string `json:"-"`
	LUKSPass string `json:"-"`
}

func defaultConfig(firmware string) Config {
	return Config{Firmware: firmware, Locale: "en_US.UTF-8", Keyboard: "us", Timezone: "Asia/Tehran",
		Mode: "erase", Filesystem: "btrfs", Subvolumes: []string{"@home", "@log", "@cache"},
		Compress: "zstd:3", Swap: "zram", SwapGiB: 4, Shell: "bash", Firmwares: true, Hostname: "percent"}
}

var (
	reHost    = regexp.MustCompile(`^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$`)
	reUser    = regexp.MustCompile(`^[a-z][a-z0-9_-]{0,31}$`)
	rePackage = regexp.MustCompile(`^[a-z0-9][a-z0-9+.-]+$`)
)

var reservedUsers = []string{"root", "daemon", "bin", "sys", "sync", "games", "man", "lp", "mail", "news",
	"uucp", "proxy", "www-data", "backup", "list", "irc", "nobody", "sudo", "users", "staff", "adm"}

var reCmdline = regexp.MustCompile(`^[A-Za-z0-9_.,=:/ -]*$`)

func validCmdline(s string) error {
	if !reCmdline.MatchString(s) {
		return fmt.Errorf("kernel options may not contain quotes or shell characters")
	}
	return nil
}

func validHostname(s string) error {
	if !reHost.MatchString(s) {
		return fmt.Errorf("lowercase letters, digits and hyphens only")
	}
	return nil
}

func validUsername(s string) error {
	if !reUser.MatchString(s) || slices.Contains(reservedUsers, s) {
		return fmt.Errorf("invalid or reserved username")
	}
	return nil
}

func validExtra(s string) error {
	for _, p := range strings.Fields(s) {
		if !rePackage.MatchString(p) {
			return fmt.Errorf("%q is not a Debian package name", p)
		}
	}
	return nil
}

// prepareErase replaces the disk layout with the automatic one.
func (c *Config) prepareErase(source Disk) error {
	table := "dos"
	if c.Firmware == "uefi" {
		table = "gpt"
	}
	d := source.Wipe(table)
	type req struct {
		size      int
		fs, mount string
	}
	var reqs []req
	if c.Firmware == "uefi" {
		reqs = append(reqs, req{1024, "vfat", "/boot/efi"})
	}
	if c.Encrypt {
		reqs = append(reqs, req{1024, "ext4", "/boot"})
	}
	if c.Swap == "partition" {
		reqs = append(reqs, req{c.SwapGiB * 1024, "swap", "swap"})
	}
	reqs = append(reqs, req{0, c.Filesystem, "/"})
	for _, r := range reqs {
		if err := d.Add(r.size, r.fs, r.mount, false); err != nil {
			return err
		}
	}
	c.Disk = d
	return nil
}

// Problems lists everything that makes the layout unsafe or unbootable.
func (c Config) Problems() []string {
	var out []string
	add := func(f string, a ...any) { out = append(out, fmt.Sprintf(f, a...)) }
	d := c.Disk
	if d.Path == "" {
		return []string{"no disk selected"}
	}
	if d.InUse {
		add("%s is in use (mounted or read-only)", d.Path)
	}
	if d.Table != "gpt" && d.Table != "dos" {
		add("unsupported partition table %q; use erase mode", d.Table)
	}
	mounts := map[string]Partition{}
	live, bios := 0, false
	for _, p := range d.Parts {
		if p.Delete {
			continue
		}
		live++
		bios = bios || p.Bios
		if d.Table == "dos" && p.Num > 4 {
			add("MBR logical partitions are not supported (%s)", p.Path)
		}
		if p.Mount == "" {
			continue
		}
		if _, dup := mounts[p.Mount]; dup {
			add("%s is assigned twice", p.Mount)
		}
		mounts[p.Mount] = p
	}
	if d.Table == "dos" && live > 4 {
		add("MBR allows at most 4 primary partitions")
	}
	root, ok := mounts["/"]
	switch {
	case !ok:
		add("assign a partition to /")
	case !root.Format:
		add("the / partition must be formatted")
	case root.Size < minRootMiB:
		add("/ needs at least %s", human(minRootMiB))
	case root.FS != "btrfs" && root.FS != "ext4" && root.FS != "xfs":
		add("/ must be btrfs, ext4 or xfs")
	}
	if c.Firmware == "uefi" {
		esp, ok := mounts["/boot/efi"]
		switch {
		case d.Table != "gpt":
			add("UEFI install needs a GPT disk")
		case !ok:
			add("UEFI needs a vfat partition on /boot/efi")
		case esp.FS != "vfat" || esp.Size < minESPMiB:
			add("/boot/efi must be vfat and at least %d MiB", minESPMiB)
		}
	} else if d.Table == "gpt" && !bios {
		add("BIOS boot on GPT needs a 1 MiB BIOS boot partition")
	}
	if c.Encrypt {
		if _, ok := mounts["/boot"]; !ok {
			add("encryption needs a separate unencrypted /boot")
		}
		if _, ok := mounts["swap"]; ok {
			add("an unencrypted swap partition would leak encrypted data; use zram or a swap file")
		}
		if len(c.LUKSPass) < 12 {
			add("encryption passphrase needs at least 12 characters")
		}
	}
	for m, p := range mounts {
		want := map[string]string{"/boot": "ext4", "swap": "swap"}[m]
		if want != "" && p.FS != want {
			add("%s must be %s", m, want)
		}
	}
	if _, ok := mounts["swap"]; c.Swap == "partition" && !ok {
		add("swap partition selected but none is assigned")
	}
	if validHostname(c.Hostname) != nil {
		add("invalid hostname")
	}
	if validUsername(c.Username) != nil {
		add("set a valid username")
	}
	if len(c.Password) < 12 {
		add("user password needs at least 12 characters")
	}
	if err := validCmdline(c.Cmdline); err != nil {
		add("%v", err)
	}
	// These values reach config files of the installed system.
	for _, v := range []string{c.Locale, c.Keyboard, c.Timezone} {
		if !reCmdline.MatchString(v) || v == "" || strings.Contains(v, "..") {
			add("invalid locale, keyboard or time zone")
		}
	}
	if !slices.Contains([]string{"bash", "zsh", "fish"}, c.Shell) {
		add("unknown shell")
	}
	for _, v := range c.Subvolumes {
		if !slices.Contains([]string{"@home", "@log", "@cache"}, v) {
			add("unknown subvolume")
		}
	}
	if !slices.Contains([]string{"zstd:1", "zstd:3", "zstd:9", "lzo", "none"}, c.Compress) {
		add("unknown compression")
	}
	if err := validExtra(c.Extra); err != nil {
		add("%v", err)
	}
	slices.Sort(out)
	return out
}
