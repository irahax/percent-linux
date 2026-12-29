package main

import (
	"encoding/json"
	"fmt"
	"os"
	"slices"
	"strings"
	"time"

	tea "charm.land/bubbletea/v2"
	"charm.land/lipgloss/v2"
)

// Percent palette. Text is plain terminal white, because all four brand
// colors are too dark to read on the background.
var (
	cBg    = lipgloss.Color("#1A160F")
	cPanel = lipgloss.Color("#30271E")
	cLine  = lipgloss.Color("#4C4136")
	cMuted = lipgloss.Color("#6D5E4F")
	cSub   = lipgloss.Color("7")
	cText  = lipgloss.Color("15")
)

// alert marks destructive actions and errors.
func alert(s string) string {
	return lipgloss.NewStyle().Foreground(cText).Background(cMuted).Bold(true).Render(s)
}

func paint(c interface{ RGBA() (r, g, b, a uint32) }, s string) string {
	return lipgloss.NewStyle().Foreground(c).Render(s)
}

var logo = []string{
	"█▀█ █▀▀ █▀█ █▀▀ █▀▀ █▄ █ ▀█▀",
	"█▀▀ ██▄ █▀▄ █▄▄ ██▄ █ ▀█  █ ",
}

func banner(phase int) string {
	stops := []string{"#6D5E4F", "#6D5E4F", "15", "#6D5E4F"}
	var rows []string
	for _, row := range logo {
		var b strings.Builder
		for i, r := range []rune(row) {
			b.WriteString(paint(lipgloss.Color(stops[(i/3+phase)%len(stops)]), string(r)))
		}
		rows = append(rows, b.String())
	}
	return lipgloss.JoinVertical(lipgloss.Center, rows...)
}

type kind int

const (
	kInfo kind = iota
	kSelect
	kMulti
	kInput
	kParts
	kReview
)

type step struct {
	id, title, help string
	kind            kind
	options         func(*model) []string
	get             func(*model) string
	set             func(*model, string) error
	selected        func(*model) *[]string
	secret          bool
	skip            func(*model) bool
}

type model struct {
	cfg          Config
	disks        []Disk
	source       Disk // selected disk as detected
	out          string
	steps        []step
	idx, cursor  int
	input, first string // first holds a password awaiting confirmation
	err, notice  string
	w, h, phase  int
	execute      bool // allowed to run the plan (live system only)
	confirming   bool
	installed    bool
}

type tick struct{}

func nextTick() tea.Cmd {
	return tea.Tick(180*time.Millisecond, func(time.Time) tea.Msg { return tick{} })
}

func fixed(v ...string) func(*model) []string { return func(*model) []string { return v } }

func choice(id, title, help string, field func(*model) *string, options ...string) step {
	return step{id: id, title: title, help: help, kind: kSelect, options: fixed(options...),
		get: func(m *model) string { return *field(m) },
		set: func(m *model, v string) error { *field(m) = v; return nil }}
}

func yesNo(id, title, help string, field func(*model) *bool) step {
	return step{id: id, title: title, help: help, kind: kSelect, options: fixed("no", "yes"),
		get: func(m *model) string { return map[bool]string{false: "no", true: "yes"}[*field(m)] },
		set: func(m *model, v string) error { *field(m) = v == "yes"; return nil }}
}

func text(id, title, help string, field func(*model) *string, valid func(string) error) step {
	return step{id: id, title: title, help: help, kind: kInput,
		get: func(m *model) string { return *field(m) },
		set: func(m *model, v string) error {
			if err := valid(v); err != nil {
				return err
			}
			*field(m) = v
			return nil
		}}
}

func password(id, title string, field func(*model) *string) step {
	s := text(id, title, "At least 12 characters. Typed twice. Never written to the plan.", field, func(v string) error {
		if len(v) < 12 {
			return fmt.Errorf("at least 12 characters")
		}
		return nil
	})
	s.secret = true
	return s
}

func multi(id, title string, field func(*model) *[]string, options ...string) step {
	return step{id: id, title: title, help: "space toggles, enter continues", kind: kMulti, options: fixed(options...), selected: field}
}

func buildSteps() []step {
	erase := func(m *model) bool { return m.cfg.Mode != "erase" }
	disk := step{id: "disk", title: "Target disk", help: "Disks with mounted partitions cannot be used.", kind: kSelect,
		options: func(m *model) []string {
			var v []string
			for _, d := range m.disks {
				label := fmt.Sprintf("%s  %s  %s", d.Path, human(d.Size), d.Model)
				if d.InUse {
					label += "  (in use)"
				}
				v = append(v, label)
			}
			return v
		},
		get: func(m *model) string { return "" },
		set: func(m *model, v string) error {
			path, _, _ := strings.Cut(v, " ")
			for _, d := range m.disks {
				if d.Path != path {
					continue
				}
				if d.InUse {
					return fmt.Errorf("%s is in use", path)
				}
				if m.source.Path != path {
					m.source, m.cfg.Disk = d, d
					m.cfg.Disk.Parts = slices.Clone(d.Parts)
				}
				return nil
			}
			return fmt.Errorf("no disk")
		}}
	mode := choice("mode", "Partitioning", "erase: wipe the whole disk.  manual: keep, delete and create partitions.",
		func(m *model) *string { return &m.cfg.Mode }, "erase", "manual")
	mode.set = func(m *model, v string) error {
		// Drop an automatic erase layout before manual editing starts.
		if v != m.cfg.Mode {
			m.cfg.Disk = m.source
			m.cfg.Disk.Parts = slices.Clone(m.source.Parts)
		}
		m.cfg.Mode = v
		return nil
	}
	swapSize := step{id: "swapsize", title: "Swap size (GiB)", help: "1 to 128", kind: kInput}
	swapSize.get = func(m *model) string { return fmt.Sprint(m.cfg.SwapGiB) }
	swapSize.set = func(m *model, v string) error {
		var n int
		if _, err := fmt.Sscanf(v, "%d", &n); err != nil || n < 1 || n > 128 || fmt.Sprint(n) != v {
			return fmt.Errorf("enter a number from 1 to 128")
		}
		m.cfg.SwapGiB = n
		return nil
	}
	swapSize.skip = func(m *model) bool { return m.cfg.Swap != "file" && m.cfg.Swap != "partition" }

	fs := choice("fs", "Root filesystem", "btrfs enables Percent generations and rollback.",
		func(m *model) *string { return &m.cfg.Filesystem }, "btrfs", "ext4", "xfs")
	fs.skip = erase
	subs := multi("subvols", "Btrfs subvolumes (@ and @generations are always made)",
		func(m *model) *[]string { return &m.cfg.Subvolumes }, "@home", "@log", "@cache")
	compress := choice("compress", "Btrfs compression", "Higher levels save space and cost CPU.",
		func(m *model) *string { return &m.cfg.Compress }, "zstd:1", "zstd:3", "zstd:9", "lzo", "none")
	btrfsOnly := func(m *model) bool { return m.cfg.Mode == "erase" && m.cfg.Filesystem != "btrfs" }
	subs.skip, compress.skip = btrfsOnly, btrfsOnly
	luksPass := password("lukspass", "Encryption passphrase", func(m *model) *string { return &m.cfg.LUKSPass })
	luksPass.skip = func(m *model) bool { return !m.cfg.Encrypt }

	return []step{
		{id: "welcome", title: "Welcome to Percent Linux", kind: kInfo,
			help: "Choose your system one step at a time.\nNothing changes until you confirm on the review screen."},
		choice("locale", "Language and locale", "System messages and formats.", func(m *model) *string { return &m.cfg.Locale },
			"en_US.UTF-8", "en_GB.UTF-8", "fa_IR.UTF-8", "de_DE.UTF-8", "fr_FR.UTF-8", "tr_TR.UTF-8"),
		choice("keyboard", "Keyboard layout", "", func(m *model) *string { return &m.cfg.Keyboard }, "us", "us,ir", "gb", "de", "fr", "tr"),
		choice("timezone", "Time zone", "", func(m *model) *string { return &m.cfg.Timezone },
			"Asia/Tehran", "UTC", "Europe/London", "Europe/Berlin", "Europe/Istanbul", "Asia/Dubai", "America/New_York"),
		disk,
		mode,
		yesNo("encrypt", "Encrypt the root partition (LUKS)?", "Recovery boot entries are not available with encryption yet.",
			func(m *model) *bool { return &m.cfg.Encrypt }),
		luksPass,
		fs,
		choice("swap", "Swap", "zram compresses memory and needs no disk space.", func(m *model) *string { return &m.cfg.Swap },
			"zram", "file", "partition", "none"),
		swapSize,
		{id: "parts", title: "Partition editor", kind: kParts,
			help: "n new   d delete/restore   m mount   f filesystem   b BIOS boot   r reset",
			skip: erase},
		subs, compress,
		choice("shell", "Login shell", "", func(m *model) *string { return &m.cfg.Shell }, "bash", "zsh", "fish"),
		multi("apps", "Applications", func(m *model) *[]string { return &m.cfg.Apps },
			"Firefox ESR", "Chromium", "Kitty terminal", "Neovim", "Git and build tools", "LibreOffice", "mpv", "VLC", "GIMP", "Flatpak"),
		multi("services", "Services", func(m *model) *[]string { return &m.cfg.Services },
			"SSH server", "Bluetooth", "Printing (CUPS)", "Firewall (ufw)"),
		text("extra", "Extra packages", "Space-separated Debian package names, or leave empty.",
			func(m *model) *string { return &m.cfg.Extra }, validExtra),
		text("cmdline", "Extra kernel options", "Leave empty unless you need them.",
			func(m *model) *string { return &m.cfg.Cmdline }, validCmdline),
		yesNo("firmware", "Keep non-free firmware?", "Many Wi-Fi and graphics chips need it.",
			func(m *model) *bool { return &m.cfg.Firmwares }),
		text("hostname", "Computer name", "", func(m *model) *string { return &m.cfg.Hostname }, validHostname),
		text("username", "Username", "Gets sudo. The root account stays locked.", func(m *model) *string { return &m.cfg.Username }, validUsername),
		password("password", "User password", func(m *model) *string { return &m.cfg.Password }),
		{id: "review", title: "Review", kind: kReview},
	}
}

func newModel(firmware string, disks []Disk, out string) model {
	m := model{cfg: defaultConfig(firmware), disks: disks, out: out, steps: buildSteps()}
	m.enter()
	return m
}

func (m model) Init() tea.Cmd { return nextTick() }

// enter prepares cursor and input for the current step.
func (m *model) enter() {
	s := m.steps[m.idx]
	m.cursor, m.input, m.first, m.err, m.notice = 0, "", "", "", ""
	switch s.kind {
	case kSelect:
		if i := slices.Index(s.options(m), s.get(m)); i >= 0 {
			m.cursor = i
		}
	case kInput:
		if !s.secret {
			m.input = s.get(m)
		}
	}
}

// move goes to the next applicable step in direction d.
func (m *model) move(d int) {
	for i := m.idx + d; i >= 0 && i < len(m.steps); i += d {
		if m.steps[i].skip != nil && m.steps[i].skip(m) {
			continue
		}
		if m.steps[i].id == "parts" || m.steps[i].kind == kReview {
			if m.cfg.Mode == "erase" {
				if err := m.cfg.prepareErase(m.source); err != nil {
					m.err = err.Error()
					return
				}
			}
		}
		m.idx = i
		m.enter()
		return
	}
}

func (m model) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
	switch msg := msg.(type) {
	case installDone:
		if msg.err != nil {
			m.err = "installation failed: " + msg.err.Error() + " (see " + logPath + ")"
		} else {
			m.installed, m.notice = true, "installed. Remove the live medium and reboot."
		}
	case tick:
		m.phase++
		return m, nextTick()
	case tea.WindowSizeMsg:
		m.w, m.h = msg.Width, msg.Height
	case tea.PasteMsg:
		if m.steps[m.idx].kind == kInput || m.editing() {
			m.input += strings.Map(func(r rune) rune {
				if r < 32 || r == 127 {
					return -1
				}
				return r
			}, msg.Content)
		}
	case tea.KeyPressMsg:
		key := msg.String()
		if key == "ctrl+c" {
			return m, tea.Quit
		}
		cmd := m.key(key, msg.Text)
		return m, cmd
	}
	return m, nil
}

func (m *model) key(key, typed string) tea.Cmd {
	s := m.steps[m.idx]
	if m.editing() {
		m.editKey(key, typed)
		return nil
	}
	if m.confirming {
		return m.confirmKey(key, typed)
	}
	if m.installed {
		if key == "q" {
			return tea.Quit
		}
		return nil
	}
	m.err = ""
	if key == "esc" {
		m.move(-1)
		return nil
	}
	move := func(n int) {
		if n > 0 && (key == "up" || key == "k") {
			m.cursor = (m.cursor + n - 1) % n
		}
		if n > 0 && (key == "down" || key == "j") {
			m.cursor = (m.cursor + 1) % n
		}
	}
	switch s.kind {
	case kInfo:
		if key == "enter" {
			m.move(1)
		} else if key == "q" {
			return tea.Quit
		}
	case kSelect:
		opts := s.options(m)
		move(len(opts))
		if key == "enter" && len(opts) > 0 {
			if err := s.set(m, opts[m.cursor]); err != nil {
				m.err = err.Error()
			} else {
				m.move(1)
			}
		}
	case kMulti:
		opts := s.options(m)
		move(len(opts))
		sel := s.selected(m)
		switch key {
		case "space":
			if i := slices.Index(*sel, opts[m.cursor]); i >= 0 {
				*sel = slices.Delete(*sel, i, i+1)
			} else {
				*sel = append(*sel, opts[m.cursor])
			}
		case "enter":
			m.move(1)
		}
	case kInput:
		switch key {
		case "enter":
			if s.secret && m.first == "" {
				if len(m.input) < 12 {
					m.err = "at least 12 characters"
				} else {
					m.first, m.input = m.input, ""
				}
				return nil
			}
			if s.secret && m.input != m.first {
				m.first, m.input, m.err = "", "", "passwords do not match"
				return nil
			}
			if err := s.set(m, m.input); err != nil {
				m.err = err.Error()
			} else {
				m.move(1)
			}
		case "backspace":
			m.input = dropLast(m.input)
		case "ctrl+u":
			m.input = ""
		default:
			m.input += typed
		}
	case kParts:
		m.partsKey(key)
	case kReview:
		switch key {
		case "s":
			m.save()
		case "i":
			if !m.execute {
				break
			}
			if probs := m.cfg.Problems(); len(probs) > 0 {
				m.err = probs[0]
			} else {
				m.confirming, m.input, m.notice = true, "", ""
			}
		case "q":
			return tea.Quit
		}
	}
	return nil
}

func dropLast(s string) string {
	r := []rune(s)
	if len(r) == 0 {
		return ""
	}
	return string(r[:len(r)-1])
}

// The partition editor asks for a size after "n"; notice marks that state.
const sizePrompt = "new size (e.g. 40G, 512M, rest):"

func (m model) editing() bool { return m.notice == sizePrompt }

type installDone struct{ err error }

func (m *model) confirmKey(key, typed string) tea.Cmd {
	switch key {
	case "esc":
		m.confirming, m.input, m.err = false, "", ""
	case "backspace":
		m.input = dropLast(m.input)
	case "enter":
		if m.input != m.cfg.Disk.Path {
			m.err = "type " + m.cfg.Disk.Path + " exactly, or press esc"
			return nil
		}
		m.confirming, m.input, m.err = false, "", ""
		cmd, err := installCommand(m.cfg)
		if err != nil {
			m.err = err.Error()
			return nil
		}
		return tea.ExecProcess(cmd, func(err error) tea.Msg { return installDone{err} })
	default:
		m.input += typed
	}
	return nil
}

func (m *model) editKey(key, typed string) {
	switch key {
	case "esc":
		m.notice, m.input, m.err = "", "", ""
	case "backspace":
		m.input = dropLast(m.input)
	case "enter":
		size, err := parseSize(m.input)
		if err == nil {
			err = m.cfg.Disk.Add(size, "ext4", "", false)
		}
		if err != nil {
			m.err = err.Error()
			return
		}
		m.notice, m.input, m.err = "", "", ""
		m.cursor = len(m.cfg.Disk.Parts) - 1
	default:
		m.input += typed
	}
}

func next(list []string, v string) string { return list[(slices.Index(list, v)+1)%len(list)] }

func (m *model) originalFS(num int) string {
	for _, o := range m.source.Parts {
		if o.Num == num {
			return o.FS
		}
	}
	return ""
}

func (m *model) partsKey(key string) {
	d := &m.cfg.Disk
	n := len(d.Parts)
	var p *Partition
	if m.cursor < n {
		p = &d.Parts[m.cursor]
	}
	switch key {
	case "up", "k":
		if n > 0 {
			m.cursor = (m.cursor + n - 1) % n
		}
	case "down", "j":
		if n > 0 {
			m.cursor = (m.cursor + 1) % n
		}
	case "n":
		m.notice, m.input = sizePrompt, ""
	case "r":
		*d = m.source
		d.Parts = slices.Clone(m.source.Parts)
		if d.Table == "" {
			d.Table = map[string]string{"uefi": "gpt", "bios": "dos"}[m.cfg.Firmware]
		}
		m.cursor = 0
	case "b":
		if err := d.Add(1, "", "", true); err != nil {
			m.err = err.Error()
		}
	case "d":
		if p != nil {
			if err := d.Remove(m.cursor); err != nil {
				m.err = err.Error()
			}
			m.cursor = max(0, min(m.cursor, len(d.Parts)-1))
		}
	case "m":
		if p != nil && !p.Delete && !p.Bios {
			p.Mount = next([]string{"", "/", "/boot", "/boot/efi", "/home", "swap"}, p.Mount)
			// Suggest a matching filesystem for new partitions.
			if !p.Existing {
				if fs := map[string]string{"/": m.cfg.Filesystem, "/boot": "ext4", "/boot/efi": "vfat", "swap": "swap"}[p.Mount]; fs != "" {
					p.FS = fs
				}
			}
			// An existing partition is formatted only as "/", so that cycling
			// past "/" never leaves another system marked for formatting.
			if p.Existing {
				p.Format, p.FS = false, m.originalFS(p.Num)
				if p.Mount == "/" {
					p.Format, p.FS = true, m.cfg.Filesystem
				}
			}
		}
	case "f":
		// Cycling an existing partition passes through "keep".
		if p != nil && !p.Delete && !p.Bios {
			list := []string{"btrfs", "ext4", "xfs", "vfat", "swap"}
			if !p.Existing {
				p.FS = next(list, p.FS)
				return
			}
			orig := m.originalFS(p.Num)
			switch {
			case !p.Format:
				p.Format, p.FS = true, list[0]
			case p.FS == list[len(list)-1]:
				p.Format, p.FS = false, orig
			default:
				p.FS = next(list, p.FS)
			}
		}
	case "enter":
		// Layout problems unrelated to later steps must be fixed here.
		probe := m.cfg
		probe.Username, probe.Password = "check", "check-password"
		if probs := probe.Problems(); len(probs) > 0 {
			m.err = probs[0]
			return
		}
		m.move(1)
	}
}

func (m *model) save() {
	if probs := m.cfg.Problems(); len(probs) > 0 {
		m.err = probs[0]
		return
	}
	data, err := json.MarshalIndent(m.cfg, "", "  ")
	if err == nil {
		err = os.WriteFile(m.out+".json", data, 0o600)
	}
	if err == nil {
		err = os.WriteFile(m.out+".sh", []byte(m.cfg.Script()), 0o600)
	}
	if err != nil {
		m.err = err.Error()
		return
	}
	m.notice = fmt.Sprintf("saved %s.sh and %s.json", m.out, m.out)
}

func (m model) list(opts []string, marks []string) string {
	rows := max(4, m.h-16)
	start := max(0, min(m.cursor-rows/2, len(opts)-rows))
	var out []string
	for i := start; i < len(opts) && i < start+rows; i++ {
		prefix, style := "  ", lipgloss.NewStyle().Foreground(cSub)
		if i == m.cursor {
			prefix, style = paint(cText, "▌ "), lipgloss.NewStyle().Foreground(cText).Bold(true).Background(cPanel)
		}
		box := ""
		if marks != nil {
			box = paint(cMuted, "[ ] ")
			if slices.Contains(marks, opts[i]) {
				box = paint(cText, "[x] ")
			}
		}
		out = append(out, prefix+box+style.Render(opts[i]))
	}
	return strings.Join(out, "\n")
}

// diskBar draws the planned layout to scale.
func diskBar(d Disk, width, cursor int) string {
	cells := []string{}
	for range width {
		cells = append(cells, paint(cPanel, "░"))
	}
	for i, p := range d.Parts {
		if p.Delete || d.Size == 0 {
			continue
		}
		c := []string{"#6D5E4F", "#4C4136"}[i%2]
		if i == cursor {
			c = "15"
		}
		from := min(width-1, p.Start*width/d.Size)
		to := min(width, max(from+1, (p.Start+p.Size)*width/d.Size))
		for x := from; x < to; x++ {
			cells[x] = paint(lipgloss.Color(c), "█")
		}
	}
	return strings.Join(cells, "")
}

func (m model) body(width int) string {
	s := m.steps[m.idx]
	head := lipgloss.NewStyle().Foreground(cText).Bold(true).Render(s.title)
	if s.help != "" {
		head += "\n" + lipgloss.NewStyle().Foreground(cSub).Width(width).Render(s.help)
	}
	var b string
	switch s.kind {
	case kSelect:
		b = m.list(s.options(&m), nil)
	case kMulti:
		marks := *s.selected(&m)
		if marks == nil {
			marks = []string{}
		}
		b = m.list(s.options(&m), marks)
	case kInput:
		v := m.input
		if s.secret {
			v = strings.Repeat("•", len([]rune(v)))
		}
		label := "> "
		if m.first != "" {
			label = "again > "
		}
		b = paint(cText, label) + paint(cText, v) + paint(cText, "▏")
	case kParts:
		d := m.cfg.Disk
		rows := []string{paint(cText, fmt.Sprintf("%s  %s  %s", d.Path, d.Table, human(d.Size))), diskBar(d, width, m.cursor), ""}
		for i, p := range d.Parts {
			mark, c := "  ", cSub
			if i == m.cursor {
				mark, c = paint(cText, "▌ "), cText
			}
			state := "keep"
			switch {
			case p.Delete:
				state = alert("DELETE")
			case p.Bios:
				state = "bios boot"
			case !p.Existing:
				state = "new"
			case p.Format:
				state = alert("FORMAT")
			}
			rows = append(rows, mark+paint(c, fmt.Sprintf("%-16s %10s %-6s %-10s ", p.Path, human(p.Size), p.FS, p.Mount))+state)
		}
		rows = append(rows, "", paint(cMuted, "largest free region: "+human(d.LargestFree().Size)))
		if m.editing() {
			rows = append(rows, paint(cText, sizePrompt+" ")+paint(cText, m.input+"▏"))
		}
		b = strings.Join(rows, "\n")
	case kReview:
		c := m.cfg
		rows := []string{
			fmt.Sprintf("firmware   %s", c.Firmware),
			fmt.Sprintf("system     %s · %s · %s", c.Locale, c.Keyboard, c.Timezone),
			fmt.Sprintf("disk       %s (%s)", c.Disk.Path, c.Mode),
			diskBar(c.Disk, width, -1),
		}
		for _, p := range c.Disk.Parts {
			switch {
			case p.Delete:
				rows = append(rows, alert("  DELETE "+p.Path+" "+human(p.Size)))
			case p.Mount != "":
				rows = append(rows, fmt.Sprintf("  %s %s %s → %s", p.Path, human(p.Size), p.FS, p.Mount))
			}
		}
		rows = append(rows, fmt.Sprintf("encrypted  %v   swap %s", c.Encrypt, c.Swap),
			fmt.Sprintf("user       %s@%s (%s)", c.Username, c.Hostname, c.Shell),
			fmt.Sprintf("packages   %s", strings.Join(c.packages(), " ")))
		if c.Mode == "erase" {
			rows = append(rows, alert("ALL DATA on "+c.Disk.Path+" would be erased."))
		}
		for _, p := range c.Problems() {
			rows = append(rows, alert("✗ "+p))
		}
		if m.confirming {
			rows = append(rows, "", alert("This changes "+c.Disk.Path+". Type its path to install:"), "> "+m.input+"▏")
		}
		b = lipgloss.NewStyle().Foreground(cText).Width(width).Render(strings.Join(rows, "\n"))
	}
	if b != "" {
		head += "\n\n" + b
	}
	return head
}

func (m model) keys() string {
	switch m.steps[m.idx].kind {
	case kInfo:
		return "enter start · q quit"
	case kMulti:
		return "↑↓ move · space toggle · enter next · esc back"
	case kInput:
		return "enter next · ctrl+u clear · esc back"
	case kReview:
		if m.installed {
			return "q quit"
		}
		if m.execute {
			return "i install · s save plan · q quit · esc back"
		}
		return "s save plan · q quit · esc back"
	}
	return "↑↓ move · enter next · esc back"
}

var consoleGlyphs = strings.NewReplacer("╭", "┌", "╮", "┐", "╰", "└", "╯", "┘",
	"━", "─", "▌", ">", "▏", "_", "•", "*", "✓", "+", "✗", "x", "…", ".", "→", ">")

func (m model) render() string {
	if m.w > 0 && (m.w < 60 || m.h < 22) {
		return "Please enlarge the terminal to at least 60x22."
	}
	w, h := m.w, m.h
	if w == 0 {
		w, h = 90, 32
	}
	inner := min(76, w-8)
	done := (m.idx + 1) * 28 / len(m.steps)
	progress := paint(cText, strings.Repeat("━", done)) + paint(cLine, strings.Repeat("━", 28-done)) +
		paint(cMuted, fmt.Sprintf("  %d/%d", m.idx+1, len(m.steps)))
	top := lipgloss.JoinVertical(lipgloss.Center, banner(m.phase/2), paint(cSub, map[bool]string{false: "dry run · nothing is written", true: "live installer"}[m.execute]), progress)

	content := m.body(inner)
	if m.err != "" {
		content += "\n\n" + alert("✗ "+m.err)
	} else if m.notice != "" && !m.editing() {
		content += "\n\n" + paint(cText, "✓ "+m.notice)
	}
	// Clip so that the header and key hints stay on screen.
	lines := strings.Split(content, "\n")
	if room := h - lipgloss.Height(top) - 6; room > 0 && len(lines) > room {
		lines = append([]string{paint(cMuted, "… enlarge the terminal to see everything")}, lines[len(lines)-room+1:]...)
	}
	box := lipgloss.NewStyle().Border(lipgloss.RoundedBorder()).BorderForeground(cLine).
		Padding(1, 2).Width(inner + 6).Render(strings.Join(lines, "\n"))
	page := lipgloss.JoinVertical(lipgloss.Center, top, box, paint(cMuted, m.keys()))
	if os.Getenv("TERM") == "linux" {
		page = consoleGlyphs.Replace(page)
	}
	return lipgloss.Place(w, h, lipgloss.Center, lipgloss.Center, page)
}

func (m model) View() tea.View {
	v := tea.NewView(m.render())
	v.AltScreen = true
	v.BackgroundColor = cBg
	return v
}
