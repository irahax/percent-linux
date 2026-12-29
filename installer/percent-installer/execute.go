package main

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
	"os/exec"
)

const (
	logPath    = "/var/log/percent-install.log"
	planPath   = "/run/percent-install.sh"
	liveRootfs = "/run/live/medium/live/filesystem.squashfs"
)

// canExecute keeps the installer from running on an installed system.
func canExecute(demo bool) error {
	if demo {
		return fmt.Errorf("--execute cannot be combined with --demo")
	}
	if os.Geteuid() != 0 {
		return fmt.Errorf("--execute needs root")
	}
	if _, err := os.Stat(liveRootfs); err != nil {
		return fmt.Errorf("--execute works only on the Percent live system")
	}
	return nil
}

// installCommand writes the plan and returns a command that runs it with logging.
// Secrets travel in the environment only.
func installCommand(c Config) (*exec.Cmd, error) {
	if err := os.WriteFile(planPath, []byte(c.Script()), 0o700); err != nil {
		return nil, err
	}
	cmd := exec.Command("bash", "-o", "pipefail", "-c", `bash "$1" 2>&1 | tee "$2"; status=$?
if [ -t 0 ]; then read -r -p "Press enter to return to the installer " _; fi; exit $status`, "percent", planPath, logPath)
	cmd.Env = append(os.Environ(), "ROOTFS="+liveRootfs, "USER_PASSWORD="+c.Password, "LUKS_PASSPHRASE="+c.LUKSPass)
	return cmd, nil
}

// loadUnattended reads a saved config and rebuilds the layout from the real disk.
func loadUnattended(data []byte, firmware string, disks []Disk) (Config, error) {
	c := defaultConfig(firmware)
	if err := json.Unmarshal(data, &c); err != nil {
		return c, err
	}
	c.Firmware = firmware
	c.Password, c.LUKSPass = os.Getenv("USER_PASSWORD"), os.Getenv("LUKS_PASSPHRASE")
	if c.Mode != "erase" {
		return c, fmt.Errorf("unattended install supports erase mode only")
	}
	for _, d := range disks {
		if d.Path == c.Disk.Path {
			if err := c.prepareErase(d); err != nil {
				return c, err
			}
			if p := c.Problems(); len(p) > 0 {
				return c, fmt.Errorf("unsafe configuration: %v", p)
			}
			return c, nil
		}
	}
	return c, fmt.Errorf("disk %q not found", c.Disk.Path)
}

func unattended(path, firmware string, disks []Disk, run bool) error {
	data, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	c, err := loadUnattended(data, firmware, disks)
	if err != nil {
		return err
	}
	if !run {
		_, err = io.WriteString(os.Stdout, c.Script())
		return err
	}
	cmd, err := installCommand(c)
	if err != nil {
		return err
	}
	cmd.Stdout, cmd.Stderr = os.Stdout, os.Stderr
	return cmd.Run()
}
