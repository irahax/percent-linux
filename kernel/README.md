# Percent Kernel

Percent's standard kernel profile targets the upstream Linux **7.3 LTS stable** line, currently pinned to **7.3.11** for the initial build. This is the normal/default kernel track; Linux 7.4 is kept separate and experimental.

The generic amd64 profile starts from upstream `x86_64_defconfig` and adds a deliberately small set of common storage, filesystem, firmware, and laptop-bus options. It must remain compatible with baseline x86-64 CPUs; architecture-specific optimizations such as x86-64-v3 are not part of this profile.

Build Debian packages with `make kernel`, or run the `Percent Kernel Build` GitHub Actions workflow. The resulting packages are build artifacts, not yet published in a signed APT repository.

**Integration status:** the standard profile is selected, but it is not yet the installed rootfs kernel. Keep Debian's kernel in the bootstrap rootfs until the Percent packages pass package inspection, module/initramfs checks, disposable-VM boot tests, and hardware compatibility tests. Do not remove the known-good fallback before those checks pass.
