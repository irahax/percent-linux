.PHONY: rootfs validate clean

rootfs:
	sudo bash scripts/build-rootfs.sh

validate:
	bash scripts/validate-rootfs.sh

clean:
	rm -rf build/rootfs build/manifest.txt
