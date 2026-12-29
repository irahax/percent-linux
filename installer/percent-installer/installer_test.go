package main

import (
	"os"
	"strings"
	"testing"

	tea "charm.land/bubbletea/v2"
)

func ready(firmware string) Config {
	c := defaultConfig(firmware)
	c.Username, c.Password = "irahax", "a-long-password"
	return c
}

func TestEraseLayouts(t *testing.T) {
	for _, firmware := range []string{"bios", "uefi"} {
		for _, encrypt := range []bool{false, true} {
			c := ready(firmware)
			c.Encrypt, c.LUKSPass = encrypt, "a-long-passphrase"
			if err := c.prepareErase(demoDisks()[0]); err != nil {
				t.Fatal(err)
			}
			if p := c.Problems(); len(p) != 0 {
				t.Errorf("%s encrypt=%v: %v", firmware, encrypt, p)
			}
			s := c.Script()
			if strings.Contains(s, c.Password) || strings.Contains(s, c.LUKSPass) {
				t.Error("secret leaked into the plan")
			}
		}
	}
}

func TestManualKeepsOtherSystems(t *testing.T) {
	d := demoDisks()[0]
	if err := d.Add(0, "btrfs", "/", false); err != nil {
		t.Fatal(err)
	}
	c := ready("bios")
	c.Mode, c.Disk = "manual", d
	if p := c.Problems(); len(p) != 0 {
		t.Fatal(p)
	}
	s := strings.Join(c.DiskScript(), "\n")
	for _, bad := range []string{"wipefs", "'/dev/sda1'", "'/dev/sda2'", "--delete"} {
		if strings.Contains(s, bad) {
			t.Errorf("plan touches existing data: %s", bad)
		}
	}
}

func TestUnsafeLayoutsAreRejected(t *testing.T) {
	c := ready("bios")
	c.Mode, c.Disk = "manual", demoDisks()[0]
	c.Disk.Parts[1].Mount = "/" // existing and not formatted
	if len(c.Problems()) == 0 {
		t.Error("accepted unformatted root")
	}
	c = ready("uefi")
	c.Mode, c.Disk = "manual", demoDisks()[0]
	c.Disk.Add(0, "ext4", "/", false)
	if len(c.Problems()) == 0 {
		t.Error("accepted UEFI on MBR")
	}
}

func TestDeleteAndReuse(t *testing.T) {
	d := demoDisks()[0]
	if err := d.Remove(1); err != nil {
		t.Fatal(err)
	}
	if err := d.Add(0, "ext4", "/", false); err != nil {
		t.Fatal(err)
	}
	if got := d.Parts[2]; got.Start != 102401 || got.Num != 3 {
		t.Fatalf("unexpected partition %+v", got)
	}
	if d.Remove(1) == nil {
		t.Error("restored a partition over a new one")
	}
}

func TestMountedDiskIsInUse(t *testing.T) {
	disks, err := parseLsblk([]byte(`{"blockdevices":[{"path":"/dev/sdb","type":"disk","size":34359738368,
	"children":[{"path":"/dev/sdb1","type":"part","size":1048576,"start":2048,"partn":1,"mountpoints":["/run/live"]}]}]}`))
	if err != nil || len(disks) != 1 || !disks[0].InUse {
		t.Fatal(disks, err)
	}
}

func TestSizes(t *testing.T) {
	for in, want := range map[string]int{"512M": 512, "2G": 2048, "3": 3072, "rest": 0} {
		if got, err := parseSize(in); err != nil || got != want {
			t.Error(in, got, err)
		}
	}
	for _, in := range []string{"-1", "abc", "0"} {
		if _, err := parseSize(in); err == nil {
			t.Error("accepted", in)
		}
	}
}

// Walk the whole wizard with the keyboard.
func TestWizardReachesReview(t *testing.T) {
	m := newModel("bios", demoDisks(), t.TempDir()+"/plan")
	for i := 0; i < 60 && m.steps[m.idx].kind != kReview; i++ {
		s := m.steps[m.idx]
		if s.id == "username" {
			m.input = "irahax"
		}
		if s.secret {
			m.input = "a-long-password"
		}
		m.key("enter", "")
		if m.err != "" {
			t.Fatal(s.id, m.err)
		}
		for _, size := range [][2]int{{60, 22}, {100, 40}} {
			m.w, m.h = size[0], size[1]
			_ = m.render()
		}
	}
	m.key("s", "s")
	if m.err != "" {
		t.Fatal(m.err)
	}
	if _, err := os.Stat(m.out + ".sh"); err != nil {
		t.Fatal(err)
	}
	var _ tea.Model = m
}

// Set PLAN_DISK and PLAN_OUT to emit the disk script for a loop-device check.
func TestEmitDiskScript(t *testing.T) {
	disk, out := os.Getenv("PLAN_DISK"), os.Getenv("PLAN_OUT")
	if disk == "" || out == "" {
		t.Skip("manual check")
	}
	c := ready(os.Getenv("PLAN_FIRMWARE"))
	c.Swap, c.SwapGiB = os.Getenv("PLAN_SWAP"), 1
	if err := c.prepareErase(Disk{Path: disk, Size: 40960}); err != nil {
		t.Fatal(err)
	}
	os.WriteFile(out, []byte("set -euo pipefail\n"+strings.Join(c.DiskScript(), "\n")+"\n"), 0o600)
}

func TestManualEditorNeverFormatsByAccident(t *testing.T) {
	m := newModel("bios", demoDisks(), "unused")
	m.source = demoDisks()[0]
	m.cfg.Disk, m.cfg.Mode = demoDisks()[0], "manual"
	for i := range 6 { // cycle Windows through every mount point
		m.partsKey("m")
		p := m.cfg.Disk.Parts[0]
		if p.Format != (p.Mount == "/") {
			t.Fatalf("step %d: %+v", i, p)
		}
	}
	if p := m.cfg.Disk.Parts[0]; p.FS != "ntfs" || p.Format {
		t.Fatalf("partition not restored: %+v", p)
	}
}

func TestUnattendedRejectsUnsafeInput(t *testing.T) {
	t.Setenv("USER_PASSWORD", "a-long-password")
	good := `{"disk_mode":"erase","username":"irahax","disk":{"Path":"/dev/nvme0n1"}}`
	if _, err := loadUnattended([]byte(good), "uefi", demoDisks()); err != nil {
		t.Fatal(err)
	}
	for _, bad := range []string{
		`{"disk_mode":"manual","username":"irahax","disk":{"Path":"/dev/nvme0n1"}}`,
		`{"username":"irahax","disk":{"Path":"/dev/missing"}}`,
		`{"username":"irahax","shell":"bash;reboot","disk":{"Path":"/dev/nvme0n1"}}`,
		`{"username":"irahax","kernel_cmdline":"x\"; reboot","disk":{"Path":"/dev/nvme0n1"}}`,
		`{"username":"irahax","timezone":"../../etc/shadow","disk":{"Path":"/dev/nvme0n1"}}`,
	} {
		if _, err := loadUnattended([]byte(bad), "uefi", demoDisks()); err == nil {
			t.Error("accepted", bad)
		}
	}
}

func TestInstallNeedsTypedConfirmation(t *testing.T) {
	m := newModel("bios", demoDisks(), "unused")
	m.cfg = ready("bios")
	if err := m.cfg.prepareErase(demoDisks()[0]); err != nil {
		t.Fatal(err)
	}
	m.idx = len(m.steps) - 1
	m.key("i", "i")
	if m.confirming {
		t.Fatal("dry run offered to install")
	}
	m.execute = true
	m.key("i", "i")
	m.input = "/dev/sdb"
	if cmd := m.key("enter", ""); cmd != nil || m.err == "" {
		t.Fatal("installed without the exact disk path")
	}
}
