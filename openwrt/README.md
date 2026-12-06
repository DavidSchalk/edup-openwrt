# openwrt/

Placeholder. The OpenWrt support for this board is being built now and will be added here once it builds and passes a RAM-boot test:

- `mt7628an_edup_sf810-v11.dts` (device tree)
- a patch against OpenWrt v25.12.6 adding the DTS, the `edup_sf810-v11` entry in `target/linux/ramips/image/mt76x8.mk`, and the `board.d` network and LED setup
- the build `.config` / diffconfig used

The plan for all of these is in [../docs/openwrt-build.md](../docs/openwrt-build.md).

Built images (`*.bin`) are not committed.
