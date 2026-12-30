// Command percent-installer collects installation choices for Percent Linux.
// This version never writes to a disk: it produces a reviewable plan.
package main

import (
	"flag"
	"fmt"
	"os"

	tea "charm.land/bubbletea/v2"
)

func main() {
	demo := flag.Bool("demo", false, "use fake disks")
	out := flag.String("out", "percent-install", "file prefix for the saved plan")
	flag.Parse()

	firmware := "bios"
	if _, err := os.Stat("/sys/firmware/efi"); err == nil {
		firmware = "uefi"
	}
	disks := demoDisks()
	if !*demo {
		var err error
		if disks, err = detectDisks(); err != nil {
			fmt.Fprintln(os.Stderr, err, "(try --demo)")
			os.Exit(1)
		}
	}
	if _, err := tea.NewProgram(newModel(firmware, disks, *out)).Run(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
