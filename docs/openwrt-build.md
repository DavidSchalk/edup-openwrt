# OpenWrt build

> **Status: build done, not yet tested on the hardware.** OpenWrt v25.12.6 builds for this board and the image fits. The next step is a RAM-boot test of the custom initramfs ([below](#test-plan-ram-boot-first)). Do not flash until it passes.

The files are in [../openwrt/](../openwrt/). How to build: [../openwrt/README.md](../openwrt/README.md).

## Source

| Item | Value |
|---|---|
| OpenWrt | tag `v25.12.6`, commit `64900e756efa667774214f9c6b17c113222e01f7` (revision `r33311-981c978eff`) |
| Kernel | 6.12.112 |
| Feeds | the tag's `feeds.conf.default`: packages `093d5516`, luci `75a306df`, routing `48c80803`, telephony `2618106d`, video `094bf58d` |
| Target / subtarget | `ramips` / `mt76x8` |
| Device | `edup_sf810-v11`, compatible `edup,sf810-v11` |
| Patch | [../openwrt/patches/0001-ramips-add-edup-sf810-v11.patch](../openwrt/patches/0001-ramips-add-edup-sf810-v11.patch) |
| Config | [../openwrt/sf810.config](../openwrt/sf810.config) |

## What the patch adds

### DTS: `target/linux/ramips/dts/mt7628an_edup_sf810-v11.dts`

Readable copy: [../openwrt/files/mt7628an_edup_sf810-v11.dts](../openwrt/files/mt7628an_edup_sf810-v11.dts). Based on the Jotale JS76x8 dtsi and its -8m variant.

| Part | Content |
|---|---|
| Identity | compatible `"edup,sf810-v11", "mediatek,mt7628an-soc"`, model `EDUP SF810 V11`, bootargs `console=ttyS0,57600` |
| Flash (SPI, 40 MHz) | `u-boot` 0x0–0x30000 (ro), `u-boot-env` 0x30000–0x40000 (ro), `factory` 0x40000–0x50000 (ro), `firmware` (`denx,uimage`) 0x50000 size 0x7b0000 |
| nvmem | `eeprom_factory_0` (factory 0x0, len 0x400) to `&wmac`; `macaddr_factory_28` (factory 0x28) to `&ethernet` |
| LEDs (`gpio-leds`, all active low) | `green:wwan` GPIO 37 (D6, 3G/4G), `green:wan` GPIO 39 (D7), `green:lan2` GPIO 41 (D5), `green:lan1` GPIO 42 (D4) |
| LED aliases | `led-boot`, `led-failsafe`, `led-running`, `led-upgrade` all point at `green:wwan` (the 3G/4G LED), because the SYSTEM LED's GPIO is unknown. The 3G/4G LED is therefore the status LED (blinks during boot, failsafe and upgrade, on when running) and is not also used as a modem LED. |
| Reset key | GPIO 38, active low, `KEY_RESTART` (the Jotale uses active high; this board tested low) |
| Pinmux | `&state_default` gpio groups `refclk`, `wdt`, `p4led_an`, `p2led_an`, `p1led_an` (GPIO 37, 38, 39, 41, 42). `wled_an` stays `wled`. spi, spi cs1, uart0 and i2s untouched. |
| USB | `&ehci`, `&ohci`, `&usbphy` enabled; PCIe left disabled |
| Not enabled | i2c, i2s, uart1, uart2, sdhci (nothing attached on this board) |

The DTS compiles with `dtc` without warnings (DTB 9053 bytes).

### Image: `target/linux/ramips/image/mt76x8.mk`

```make
define Device/edup_sf810-v11
  IMAGE_SIZE := 7872k
  DEVICE_VENDOR := EDUP
  DEVICE_MODEL := SF810
  DEVICE_VARIANT := V11
  DEVICE_PACKAGES := kmod-usb2 kmod-usb-ohci kmod-usb-net-cdc-ether \
	kmod-usb-serial-option
endef
TARGET_DEVICES += edup_sf810-v11
```

The default ramips recipe is used (lzma uImage kernel + squashfs). The sysupgrade image is a plain uImage (magic `27051956`, load and entry `0x80000000`) and boots as-is from flash 0x50000, so it also works with U-Boot menu option 2.

### `board.d`

| File | Change |
|---|---|
| `02_network` | Added to the `"0:lan" "1:lan" "2:lan" "3:lan" "4:wan" "6@eth0"` group (`eth0.1` lan, `eth0.2` wan), and to the group that sets `wan_mac` = factory 0x28 + 1 (like `rakwireless,rak633`) |
| `01_leds` | Switch link LEDs: `lan1` on switch0 mask `0x04` (port 2), `lan2` mask `0x02` (port 1, a guess), `wan` mask `0x10` (port 4) |

## Package set

[../openwrt/sf810.config](../openwrt/sf810.config) is a single-device config.

| Package | Why |
|---|---|
| `wpad-mbedtls` (replaces `wpad-basic-mbedtls`) | Full hostapd: RADIUS, PPSK (`ppsk` option in wifi-scripts) and full dynamic VLAN support, which `wpad-basic` lacks |
| `luci-ssl` | LuCI web UI over HTTPS (luci-light, uhttpd, px5g-mbedtls, libustream-mbedtls, luci-app-package-manager) |
| `ip-full` | Full iproute2 |
| `kmod-usb2`, `kmod-usb-ohci` | Internal USB host for the modem |
| `kmod-usb-net-cdc-ether` | Modem data interface |
| `kmod-usb-serial-option` (+ `kmod-usb-serial-wwan`) | Modem serial ports |

`CONFIG_TARGET_ROOTFS_INITRAMFS=y` is set so the initramfs image is built too. Nothing had to be left out for space.

## Reference build

Values from the reference build of v25.12.6 with the patch and config above. Use them to check your own build, or a downloaded image.

| File | Bytes | sha256 |
|---|---|---|
| `openwrt-ramips-mt76x8-edup_sf810-v11-initramfs-kernel.bin` | 6,262,968 | `f39a2697da6a410d43be5154d407b941c4c787c5f4f7abbadf728f72bc8610d8` |
| `openwrt-ramips-mt76x8-edup_sf810-v11-squashfs-sysupgrade.bin` | 6,357,261 | `ee922defe904c37864e0a992885db312d8263dae07364385061302545a49dadf` |

Space: the sysupgrade image uses 6,357,261 of 8,060,928 bytes (7872k) = **78.9%**, leaving 1,703,667 bytes (about 1.6 MiB) for the jffs2 overlay. Kernel part 1,959,074 bytes; squashfs rootfs 4,347,336 bytes.

OpenWrt builds are not always bit-for-bit reproducible across hosts, so a different hash from your own build is not by itself an error; sizes should be close.

## Test plan (RAM boot first)

Use the TFTP setup from [backup-and-ram-boot.md](backup-and-ram-boot.md) and copy the initramfs to the TFTP directory as `sf810-initramfs.bin`. At the `MT7628 #` prompt:

```
setenv ipaddr ROUTER_IP
setenv serverip HOST_IP
tftpboot 0x81000000 sf810-initramfs.bin
bootm 0x81000000
```

Stage at `0x81000000`. The kernel loads at 0x80000000 and decompresses to 10,696,349 bytes (up to about 0x80A3361D), which runs about 205 KB past `0x80a00000`. Staging at `0x80a00000` also works in practice: the overlap only hits the start of the staged image, which the LZMA decoder has already read, and the stock eval-board initramfs (larger when decompressed) booted on this board that way. `0x81000000` avoids any overlap.

If the router shares a LAN with other devices, stop dnsmasq/odhcpd first (step 4 in [backup-and-ram-boot.md](backup-and-ram-boot.md)); on a direct cable it doesn't matter.

| Check | How | Pass |
|---|---|---|
| Board detected | `cat /tmp/sysinfo/board_name` | `edup,sf810-v11` |
| MACs | `ip link` | `eth0` = factory 0x28 (`...:27`); wan VLAN = +1 (`...:28`) |
| Wi-Fi | `iw phy`; `cat /sys/class/ieee80211/phy0/macaddress`; bring up an AP and check TX power and range | MAC = factory 0x4 (`...:26`), sane TX power |
| WIFI LED | watch D8 during Wi-Fi traffic | Blinks with traffic (unverified, see below) |
| LEDs | `ls /sys/class/leds`; plug each port | LAN1/LAN2/WAN LEDs follow link; 3G/4G LED blinks at boot, steady when running |
| Ports | `swconfig dev switch0 show` with each port plugged in turn | LAN1 = port 2; record LAN2 and WAN |
| Reset button | `logread -f`, press reset | Key event logged |
| Modem | `lsusb`; `dmesg \| grep -i -e option -e cdc`; `ls /dev/ttyUSB*`; `ip link` | `2cb7:0001` present; CDC-Ethernet netdev (`usb0` or `eth1`); serial ports |

If not all of the modem's serial ports appear as `ttyUSB*`:

```sh
echo 2cb7 0001 > /sys/bus/usb-serial/drivers/option1/new_id
```

No `wwan` interface is preconfigured. To use the modem for data:

```sh
uci set network.wwan=interface
uci set network.wwan.proto='dhcp'
uci set network.wwan.device='usb0'     # or eth1, see ip link
uci commit network
# then add wwan to the wan firewall zone (LuCI: Network > Firewall, or uci)
/etc/init.d/network reload
```

When all checks pass, see [flashing-and-recovery.md](flashing-and-recovery.md).

## Unverified items and assumptions

| # | Item | Assumption | If wrong |
|---|---|---|---|
| 1 | LAN2 switch port | esw port 1 (LED mask `0x02`); could be port 3 | Networking still works (ports 0–3 are all lan); only the LAN2 LED follows the wrong port. Change the mask in `01_leds` (`0x08` for port 3). |
| 2 | WAN switch port | esw port 4 (stock `LLLLW`) | Edit the port list in `02_network` |
| 3 | LED colours | all labelled `green:*` | Rename the labels (cosmetic) |
| 4 | Status LED | boot/failsafe/running/upgrade aliases use the 3G/4G LED (GPIO 37) because the SYSTEM LED GPIO is unknown | Point the aliases at the SYSTEM LED once found |
| 5 | WIFI LED (D8) | MT7628 WLED pin, `wled_an` left in `wled` mode, driven by mt76 | Not confirmed that mt76 drives it on this board |
| 6 | Modem serial ports | `2cb7:0001` is in mainline `drivers/usb/serial/option.c` (6.12.112) as "Fibocom L716-EU (ECM/RNDIS mode)" with `USB_DEVICE_AND_INTERFACE_INFO(0x2cb7, 0x0001, 0xff, 0xff, 0xff)`, so it binds only interfaces with class/subclass/protocol ff/ff/ff | Add the ID at runtime with `new_id` (above). The kernel is not patched. |
| 7 | Modem netdev name | `usb0`, or `eth1` if the modem reports a globally administered MAC | Use the name `ip link` shows |
| 8 | WAN MAC | LAN MAC + 1 (factory 0x28 + 1) | Change the `02_network` MAC group |
| 9 | Modem power/reset GPIO | unknown, not defined | n/a |
| 10 | factory 0x2e | ignored | n/a |
