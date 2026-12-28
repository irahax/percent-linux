.PHONY: rootfs validate check

rootfs:
	sudo bash scripts/build-rootfs.sh

validate:
	bash scripts/validate-rootfs.sh

check:
	bash -n scripts/build-rootfs.sh
	bash -n scripts/validate-rootfs.sh
