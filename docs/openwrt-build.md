# OpenWrt build

> **Status: built, tested on the hardware, flashed.** The custom initramfs passed every RAM-boot check below on 2026-12-06, and the sysupgrade image was then flashed and boots from flash. See [flashing-and-recovery.md](flashing-and-recovery.md) and the evidence in [findings.md](findings.md#custom-image-test-ram-boot).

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

Results on the real board (all passed):

| Check | How | Result |
|---|---|---|
| Board detected | `dmesg \| grep machine`; `cat /tmp/sysinfo/board_name` | `MIPS: machine is EDUP SF810 V11`; `edup,sf810-v11` |
| Partitions | `cat /proc/mtd` | 4 fixed partitions as in the DTS |
| MACs | `ip link` | LAN `...:27` (factory 0x28), WAN `...:28` (LAN + 1) |
| Wi-Fi | `cat /sys/class/ieee80211/phy0/macaddress`; `iwinfo` with an AP up | MAC `...:26` (factory 0x4); `Hardware: embedded [MediaTek MT7628]`; AP on channel 6, HT20, 20 dBm; strong signal on a phone |
| WIFI LED (D8) | watch it during Wi-Fi traffic | Blinks with traffic (trigger `phy0tpt`, driven by mt76) |
| Ports | `swconfig dev switch0 show` with each port plugged in turn | LAN1 = port 2, LAN2 = port 1, WAN = port 4 |
| Port LEDs | plug each port | LAN1, LAN2 and WAN LEDs follow link (switch0 masks `0x04`, `0x02`, `0x10`) |
| Reset button | event logger (below), press and release | `pressed` and `released` events for GPIO 38 |
| Modem | `lsusb`; `dmesg`; `ls /dev/ttyUSB*`; `ip link` | `2cb7:0001`; `option` bound all 5 ports `ttyUSB0`–`ttyUSB4` without `new_id`; CDC-Ethernet netdev `eth1` |
| Modem AT port | `ATI` on `/dev/ttyUSB2` | Answers with firmware date `Jun 5 2020` and `OK` |

### Test tips

**Wi-Fi is off by default.** In 25.12 both the radio and the default interface are disabled. Enable both:

```sh
uci set wireless.radio0.disabled='0'
uci set wireless.default_radio0.disabled='0'
uci commit wireless
wifi reload
```

**Reset button.** OpenWrt's `/etc/rc.button/reset` reboots the router on a short press (and factory-resets on a long one). To test the button safely in a RAM boot, replace the handler with a logger:

```sh
printf '#!/bin/sh\necho "$BUTTON $ACTION seen=$SEEN" >> /tmp/btn.log\nreturn 0\n' > /etc/rc.button/reset
chmod +x /etc/rc.button/reset
# press and release reset, then:
cat /tmp/btn.log
```

Don't try a polling loop instead: BusyBox `sleep` does not accept fractions, so `sleep 0.2` fails.

**Modem AT port without `timeout`.** BusyBox here has no `timeout`; read in the background and kill it:

```sh
cat /dev/ttyUSB2 & P=$!
printf 'ATI\r' > /dev/ttyUSB2
sleep 2; kill $P
```

**LAN and WAN in the same subnet.** If the RAM-booted image ends up with LAN and WAN addresses in the same subnet, the route via the (link-down) `br-lan` wins and outbound connections fail (`Operation not permitted`, or 0-byte transfers). Delete that route or keep the two in different subnets:

```sh
ip route del <subnet>/24 dev br-lan
```

**Using the modem for data.** No `wwan` interface is preconfigured:

```sh
uci set network.wwan=interface
uci set network.wwan.proto='dhcp'
uci set network.wwan.device='eth1'
uci commit network
# then add wwan to the wan firewall zone (LuCI: Network > Firewall, or uci)
/etc/init.d/network reload
```

If a future modem firmware shows fewer serial ports, add the ID at runtime: `echo 2cb7 0001 > /sys/bus/usb-serial/drivers/option1/new_id`.

## Verified on the hardware

| Item | Result |
|---|---|
| LAN2 switch port | esw port 1 (the `01_leds` mask `0x02` is correct) |
| WAN switch port | esw port 4 (`02_network` is correct) |
| WAN MAC | LAN MAC + 1 |
| WIFI LED (D8) | MT7628 WLED pin, driven by mt76 (`wled_an` left in `wled` mode is correct) |
| Modem serial ports | Mainline `option` (it lists `2cb7:0001` as "Fibocom L716-EU (ECM/RNDIS mode)" for ff/ff/ff interfaces) binds all 5 ports of the L716-CN; no `new_id` needed |
| Modem netdev name | `eth1` |

## Still unknown

| Item | State |
|---|---|
| LED colours | All labelled `green:*`; real colours not checked (cosmetic) |
| SYSTEM LED (D9) | GPIO unknown. The boot/failsafe/running/upgrade aliases use the 3G/4G LED (GPIO 37) instead. |
| Modem power/reset GPIO | Unknown, not defined |
| factory 0x2e | Purpose unknown; ignored |
