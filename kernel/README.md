# Percent Kernel

Percent's standard kernel profile targets the upstream Linux **7.3 LTS stable** line, currently pinned to **7.3.11** for the initial build. This is the normal/default kernel track; Linux 7.4 is kept separate and experimental.

## Generic profile

The amd64 profile starts from upstream `x86_64_defconfig`. Percent adds only a small, explicit optimization fragment:

- PSI (Pressure Stall Information) for observing CPU, memory, and I/O pressure.
- Control groups and memory cgroups for modern system resource management.
- ZRAM and ZSMALLOC as loadable modules, keeping compressed-RAM support available without forcing it on at boot.

The profile does not remove hardware drivers, force a newer CPU microarchitecture, change scheduler policy, or apply device-specific tuning. It retains the baseline x86-64 target and common storage, filesystem, firmware, laptop-bus, and graphics support inherited from the generic upstream configuration.

The fragment is in `config/kernel-percent.config`. The build merges it with the upstream defconfig and validates the resulting `.config`; if Kconfig silently drops a required option, the build stops.

## Build and validation

Build Debian packages with `make kernel`, or run the `Percent Kernel Build` GitHub Actions workflow. The resulting packages are build artifacts, not yet published in a signed APT repository.

Run the lightweight config checks with:

```sh
bash scripts/test-kernel-config.sh
```

The build also verifies the package checksums after generating them and records the optimization-fragment checksum in `BUILD-INFO`.

## Integration status

The standard profile is selected, but it is not yet the installed rootfs kernel. Keep Debian's kernel in the bootstrap rootfs until the Percent packages pass package inspection, module/initramfs checks, disposable-VM boot tests, and hardware compatibility tests. Do not remove the known-good fallback before those checks pass.
