.PHONY: rootfs validate kernel check check-base-manifests check-release-metadata test-rootfs-validator test-firstboot test-kernel-config test-kernel-packages test-kernel-boot test-generations

rootfs:
	sudo env PERCENT_ROOTFS_TARGET="$(PERCENT_ROOTFS_TARGET)" bash scripts/build-rootfs.sh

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

test-firstboot:
	sudo bash scripts/test-firstboot.sh

test-generations:
	sudo bash scripts/test-generations.sh

test-kernel-config:
	bash scripts/test-kernel-config.sh

test-kernel-packages:
	bash scripts/validate-kernel-packages.sh

test-kernel-boot:
	sudo bash scripts/test-kernel-boot.sh

check: check-base-manifests check-release-metadata test-rootfs-validator test-kernel-config
	bash -n scripts/build-rootfs.sh
	bash -n system/usr/sbin/percent-generation
	bash -n scripts/test-generations.sh
	bash -n scripts/validate-rootfs.sh
	bash -n scripts/build-kernel-deb.sh
	bash -n scripts/validate-kernel-config.sh
	bash -n scripts/test-kernel-config.sh
	bash -n scripts/validate-kernel-packages.sh
	bash -n scripts/test-kernel-boot.sh
	bash -n scripts/validate-package-manifests.sh
	bash -n scripts/validate-release-metadata.sh
	bash -n scripts/test-rootfs-validator.sh
	bash -n scripts/test-firstboot.sh
	bash -n scripts/test-build-rootfs.sh
	bash -n system/usr/lib/percent/firstboot-setup
	python3 -m py_compile scripts/generate-sbom.py
	bash scripts/test-generate-sbom.sh
