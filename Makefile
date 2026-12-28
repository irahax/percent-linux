.PHONY: rootfs validate kernel check

rootfs:
	sudo bash scripts/build-rootfs.sh

validate:
	bash scripts/validate-rootfs.sh

kernel:
	bash scripts/build-kernel-deb.sh

check:
	bash -n scripts/build-rootfs.sh
	bash -n scripts/validate-rootfs.sh
	bash -n scripts/build-kernel-deb.sh
