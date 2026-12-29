package main

import (
	"encoding/json"
	"fmt"
	"os/exec"
	"slices"
	"strconv"
	"strings"
)

// All sizes are MiB. Partitions are aligned to 1 MiB.
const (
	minRootMiB = 16 * 1024
	minESPMiB  = 300
)

type Partition struct {
	Num                  int
	Path                 string
	Start, Size          int
	FS, Mount            string
	Existing             bool
	Delete, Format, Bios bool // Bios marks a BIOS boot partition on GPT.
}

type Disk struct {
	Path, Model, Table string // Table is "gpt", "dos" or "" for a blank disk.
	Size               int
	InUse              bool // something on it is mounted, or it is read-only
	Parts              []Partition
}

type Region struct{ Start, Size int }

// Free returns the gaps left by partitions that are not marked for deletion.
func (d Disk) Free() []Region {
	used := slices.DeleteFunc(slices.Clone(d.Parts), func(p Partition) bool { return p.Delete })
	slices.SortFunc(used, func(a, b Partition) int { return a.Start - b.Start })
	var free []Region
	cursor := 1
	for _, p := range used {
		if p.Start-cursor >= 1 {
			free = append(free, Region{cursor, p.Start - cursor})
		}
		cursor = max(cursor, p.Start+p.Size)
	}
	// The last MiB is left for the backup GPT.
	if end := d.Size - 1; end-cursor >= 1 {
		free = append(free, Region{cursor, end - cursor})
	}
	return free
}

func (d Disk) LargestFree() (best Region) {
	for _, r := range d.Free() {
		if r.Size > best.Size {
			best = r
		}
	}
	return best
}

func partPath(disk string, n int) string {
	if c := disk[len(disk)-1]; c >= '0' && c <= '9' {
		return fmt.Sprintf("%sp%d", disk, n)
	}
	return fmt.Sprintf("%s%d", disk, n)
}

// Add creates a partition in the first gap that fits. size 0 means "the largest gap".
func (d *Disk) Add(size int, fs, mount string, bios bool) error {
	region := d.LargestFree()
	if size > 0 {
		for _, r := range d.Free() {
			if r.Size >= size {
				region = r
				break
			}
		}
		if region.Size < size {
			return fmt.Errorf("no free region of %d MiB (largest is %d MiB)", size, region.Size)
		}
	} else {
		size = region.Size
	}
	if size <= 0 {
		return fmt.Errorf("no free space")
	}
	taken := map[int]bool{}
	for _, p := range d.Parts {
		taken[p.Num] = true // also skips numbers of partitions marked for deletion
	}
	num := 1
	for taken[num] {
		num++
	}
	d.Parts = append(d.Parts, Partition{Num: num, Path: partPath(d.Path, num), Start: region.Start,
		Size: size, FS: fs, Mount: mount, Format: true, Bios: bios})
	return nil
}

// Remove drops a new partition, or toggles deletion of an existing one.
func (d *Disk) Remove(i int) error {
	p := &d.Parts[i]
	if !p.Existing {
		d.Parts = slices.Delete(d.Parts, i, i+1)
		return nil
	}
	if p.Delete {
		for _, o := range d.Parts {
			if !o.Delete && o.Start < p.Start+p.Size && p.Start < o.Start+o.Size {
				return fmt.Errorf("its space is already reused; remove %s first", o.Path)
			}
		}
	}
	p.Delete, p.Format, p.Mount = !p.Delete, false, ""
	return nil
}

// Wipe returns the disk as a blank one with the given partition table.
func (d Disk) Wipe(table string) Disk {
	d.Table, d.Parts = table, nil
	return d
}

type lsblkNode struct {
	Path, Type, Fstype, Pttype, Model string
	Size                              int64
	Start, Partn                      int64
	RO                                bool
	Mountpoints                       []*string
	Children                          []lsblkNode
}

func mounted(n lsblkNode) bool {
	for _, m := range n.Mountpoints {
		if m != nil && *m != "" {
			return true
		}
	}
	return slices.ContainsFunc(n.Children, mounted)
}

func parseLsblk(data []byte) ([]Disk, error) {
	var out struct{ Blockdevices []lsblkNode }
	if err := json.Unmarshal(data, &out); err != nil {
		return nil, err
	}
	var disks []Disk
	for _, n := range out.Blockdevices {
		if n.Type != "disk" || n.Size == 0 || strings.HasPrefix(n.Path, "/dev/zram") {
			continue
		}
		d := Disk{Path: n.Path, Model: strings.TrimSpace(n.Model), Table: n.Pttype,
			Size: int(n.Size >> 20), InUse: n.RO || mounted(n)}
		for _, c := range n.Children {
			if c.Type != "part" {
				continue
			}
			// lsblk START counts 512-byte sectors. Round outwards so that
			// free space never overlaps an unaligned partition.
			start := int(c.Start / 2048)
			end := int((c.Start*512 + c.Size + (1 << 20) - 1) >> 20)
			d.Parts = append(d.Parts, Partition{Num: int(c.Partn), Path: c.Path, Start: start,
				Size: end - start, FS: c.Fstype, Existing: true})
		}
		disks = append(disks, d)
	}
	return disks, nil
}

func detectDisks() ([]Disk, error) {
	out, err := exec.Command("lsblk", "--json", "--bytes", "--tree", "--output",
		"PATH,TYPE,SIZE,FSTYPE,START,PARTN,PTTYPE,MODEL,RO,MOUNTPOINTS").Output()
	if err != nil {
		return nil, fmt.Errorf("lsblk: %w", err)
	}
	return parseLsblk(out)
}

func demoDisks() []Disk {
	return []Disk{
		{Path: "/dev/sda", Model: "Demo SATA disk", Table: "dos", Size: 476940, Parts: []Partition{
			{Num: 1, Path: "/dev/sda1", Start: 1, Size: 102400, FS: "ntfs", Existing: true},
			{Num: 2, Path: "/dev/sda2", Start: 102401, Size: 61440, FS: "ext4", Existing: true},
		}},
		{Path: "/dev/nvme0n1", Model: "Demo NVMe", Table: "gpt", Size: 244198},
	}
}

// parseSize accepts "512M", "40G", "40" (GiB) or "" / "rest" for all free space.
func parseSize(s string) (int, error) {
	s = strings.ToUpper(strings.TrimSpace(s))
	if s == "" || s == "REST" {
		return 0, nil
	}
	unit := 1024
	if rest, ok := strings.CutSuffix(s, "M"); ok {
		s, unit = rest, 1
	} else {
		s = strings.TrimSuffix(s, "G")
	}
	n, err := strconv.Atoi(s)
	if err != nil || n <= 0 || n > 1<<30 {
		return 0, fmt.Errorf("use a size such as 512M, 40G or rest")
	}
	return n * unit, nil
}

func human(mib int) string {
	if mib >= 1024 {
		return fmt.Sprintf("%.1f GiB", float64(mib)/1024)
	}
	return fmt.Sprintf("%d MiB", mib)
}
