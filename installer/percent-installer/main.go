// Command percent-installer collects installation choices for Percent Linux.
// Without --execute it never writes to a disk: it only produces a plan.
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
	execute := flag.Bool("execute", false, "allow installing (live system, root)")
	config := flag.String("config", "", "unattended install from a saved JSON file (erase mode)")
	yes := flag.Bool("yes", false, "confirm the unattended install")
	flag.Parse()

	if *execute {
		if err := canExecute(*demo); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
	}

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
	if *config != "" {
		if err := unattended(*config, firmware, disks, *execute && *yes); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		return
	}
	model := newModel(firmware, disks, *out)
	model.execute = *execute
	if _, err := tea.NewProgram(model).Run(); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
