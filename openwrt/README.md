# openwrt/ – building OpenWrt for the EDUP SF810 V11

Support for this board as a patch against OpenWrt **v25.12.6**, the build configuration used, and a Docker build environment.

> **Status:** built, tested on the hardware (RAM boot) and flashed. Test results: [../docs/openwrt-build.md](../docs/openwrt-build.md#test-plan-ram-boot-first); flashing: [../docs/flashing-and-recovery.md](../docs/flashing-and-recovery.md). If you change the patch, RAM-boot your image before flashing it.

## Contents

| Path | What |
|---|---|
| [patches/0001-ramips-add-edup-sf810-v11.patch](patches/0001-ramips-add-edup-sf810-v11.patch) | `git diff` against tag v25.12.6: new DTS, `mt76x8.mk` device entry, `board.d/01_leds`, `board.d/02_network` |
| [files/mt7628an_edup_sf810-v11.dts](files/mt7628an_edup_sf810-v11.dts) | The DTS from the patch, extracted for easy reading (the patch is the source of truth) |
| [sf810.config](sf810.config) | Build config (`./scripts/diffconfig.sh` output): single device, full `wpad-mbedtls`, LuCI over HTTPS, `ip-full` |
| [docker/Dockerfile](docker/Dockerfile) | Debian trixie build environment |
| [docker/run.sh](docker/run.sh) | Runs one build step in a detached container and logs it |

## Requirements

| Resource | Needed |
|---|---|
| Disk | about 11 GB for the source tree and build output |
| RAM | 4–5 GB for the build (the container is capped at 4.5 GB) |
| Time | about 1.5 h for the first full build on 4 cores with `-j3` |
| Network | to clone OpenWrt and download feeds and sources |

Any Linux host with Docker works. Without Docker, install the [OpenWrt build prerequisites](https://openwrt.org/docs/guide-developer/toolchain/install-buildsystem) and run the same `make` commands directly.

## Build

Run from a working directory that holds a checkout of this repo (`edup-openwrt/`) and will hold the OpenWrt tree (`openwrt/`):

```sh
# 1. builder image (uid/gid match yours so the tree stays writable)
docker build -t openwrt-builder:trixie \
  --build-arg BUILDER_UID=$(id -u) --build-arg BUILDER_GID=$(id -g) \
  edup-openwrt/openwrt/docker/

# 2. OpenWrt source at the exact tag, plus this board's patch and config
git clone --depth 1 --branch v25.12.6 https://github.com/openwrt/openwrt.git openwrt
cd openwrt
git apply ../edup-openwrt/openwrt/patches/0001-ramips-add-edup-sf810-v11.patch
cp ../edup-openwrt/openwrt/sf810.config .config
cd ..

# 3. feeds, config, build (each step runs detached; follow logs/<step>.log)
R=edup-openwrt/openwrt/docker/run.sh
$R feeds "./scripts/feeds update -a && ./scripts/feeds install -a"
$R defconfig "make defconfig"
$R build "make -j4 download && make -j3"
tail -f logs/build.log        # the log ends with EXIT=<code>
```

Wait for each step's log to end with `EXIT=0` before starting the next. `run.sh` settings (tree, log and ccache directories, memory cap) are environment variables; see the header of [docker/run.sh](docker/run.sh).

Rebuild after a change: `$R build "make -j3"`. If a build fails, find the error with `$R build "make -j1 V=s"`.

`CONFIG_CCACHE` gets dropped by `make defconfig` unless `CONFIG_DEVEL` is set, so the reference build ran without ccache.

## Output

In `openwrt/bin/targets/ramips/mt76x8/`:

| File | Use |
|---|---|
| `openwrt-ramips-mt76x8-edup_sf810-v11-initramfs-kernel.bin` | RAM boot test via U-Boot TFTP |
| `openwrt-ramips-mt76x8-edup_sf810-v11-squashfs-sysupgrade.bin` | Flash: `sysupgrade`, or U-Boot menu option 2 |
| `openwrt-ramips-mt76x8-edup_sf810-v11.manifest` | Full package list |

The sysupgrade image is a plain uImage (lzma kernel, magic `27051956`, load and entry `0x80000000`) followed by squashfs, so U-Boot boots it as-is from flash 0x50000.

Reference sizes and sha256 values for the v25.12.6 build: [../docs/openwrt-build.md](../docs/openwrt-build.md#reference-build). Images are not committed to this repo.
