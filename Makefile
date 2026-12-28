.PHONY: rootfs validate kernel check check-base-manifests check-release-metadata

rootfs:
	sudo bash scripts/build-rootfs.sh

validate:
	bash scripts/validate-rootfs.sh

kernel:
	bash scripts/build-kernel-deb.sh

check-base-manifests:
	bash scripts/validate-package-manifests.sh

check-release-metadata:
	bash scripts/validate-release-metadata.sh

check: check-base-manifests check-release-metadata
	bash -n scripts/build-rootfs.sh
	bash -n scripts/validate-rootfs.sh
	bash -n scripts/build-kernel-deb.sh
	bash -n scripts/validate-package-manifests.sh
	bash -n scripts/validate-release-metadata.sh
