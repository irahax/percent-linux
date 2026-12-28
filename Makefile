.PHONY: rootfs validate kernel check check-base-manifests check-release-metadata test-rootfs-validator test-kernel-config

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

test-rootfs-validator:
	bash scripts/test-rootfs-validator.sh

test-kernel-config:
	bash scripts/test-kernel-config.sh

check: check-base-manifests check-release-metadata test-rootfs-validator test-kernel-config
	bash -n scripts/build-rootfs.sh
	bash -n scripts/validate-rootfs.sh
	bash -n scripts/build-kernel-deb.sh
	bash -n scripts/validate-kernel-config.sh
	bash -n scripts/test-kernel-config.sh
	bash -n scripts/validate-package-manifests.sh
	bash -n scripts/validate-release-metadata.sh
	bash -n scripts/test-rootfs-validator.sh
	bash -n scripts/test-firstboot.sh
	bash -n scripts/test-build-rootfs.sh
	bash -n system/usr/lib/percent/firstboot-setup
	python3 -m py_compile scripts/generate-sbom.py
	bash scripts/test-generate-sbom.sh
