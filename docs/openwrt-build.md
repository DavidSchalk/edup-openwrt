# OpenWrt build (in progress)

> **Status: not yet done.** A build of OpenWrt v25.12.6 for `ramips/mt76x8` with a custom device tree is being prepared. The DTS and patch will be committed to [../openwrt/](../openwrt/) once they build and RAM-boot. Everything below is the plan; none of it has been tested on the board yet.

## Device definition

| Item | Plan |
|---|---|
| OpenWrt version | v25.12.6 |
| Target / subtarget | `ramips` / `mt76x8` |
| Device name | `edup_sf810-v11` |
| DTS file | `target/linux/ramips/dts/mt7628an_edup_sf810-v11.dts` |
| Compatible | `edup,sf810-v11`, `mediatek,mt7628an-soc` |
| Base | `mt7628an_jotale_js76x8.dtsi` / `-8m` variant (same 8 MB flash layout and `factory` cells) |
| Image size | `IMAGE_SIZE := 7872k` (firmware partition 0x50000–0x800000) |

## DTS contents

| Part | Content |
|---|---|
| Flash | `u-boot` 0x0 len 0x30000 (read-only), `u-boot-env` 0x30000 len 0x10000 (read-only), `factory` 0x40000 len 0x10000 (read-only), `firmware` 0x50000 len 0x7b0000 (`denx,uimage`) |
| nvmem cells in `factory` | `eeprom` at 0x0 len 0x400; `mac-address` at 0x28 len 6 |
| Wi-Fi (`&wmac`) | `nvmem-cells` = factory eeprom. mt76 reads the Wi-Fi MAC from EEPROM offset 0x4. |
| Ethernet (`&ethernet`) | `nvmem-cells` = factory 0x28 (`mac-address`) |
| Pinmux | groups `refclk`, `wdt`, `p1led_an`, `p2led_an`, `p4led_an` to function `gpio`. Leave `wled_an` as `wled`. |
| `gpio-keys` | reset: GPIO 38, `GPIO_ACTIVE_LOW`, `KEY_RESTART` |
| `gpio-leds` | lan1: GPIO 42; lan2: GPIO 41; wwan (3G/4G): GPIO 37; wan: GPIO 39; all `GPIO_ACTIVE_LOW`. LED colours: unverified. |
| USB | `&usbphy`, `&ehci`, `&ohci` enabled (LTE modem on the internal port) |
| SYSTEM LED | omitted (GPIO unknown) |

Draft sketch (not yet built; the committed DTS in `openwrt/` will replace it):

```dts
// SPDX-License-Identifier: GPL-2.0-or-later OR MIT
#include "mt7628an.dtsi"
#include <dt-bindings/gpio/gpio.h>
#include <dt-bindings/input/input.h>
#include <dt-bindings/leds/common.h>

/ {
	compatible = "edup,sf810-v11", "mediatek,mt7628an-soc";
	model = "EDUP SF810 V11";

	chosen {
		bootargs = "console=ttyS0,57600";
	};

	keys {
		compatible = "gpio-keys";
		reset {
			label = "reset";
			gpios = <&gpio 38 GPIO_ACTIVE_LOW>;
			linux,code = <KEY_RESTART>;
		};
	};

	leds {
		compatible = "gpio-leds";
		led_lan1: lan1 { function = LED_FUNCTION_LAN; function-enumerator = <1>; gpios = <&gpio 42 GPIO_ACTIVE_LOW>; };
		led_lan2: lan2 { function = LED_FUNCTION_LAN; function-enumerator = <2>; gpios = <&gpio 41 GPIO_ACTIVE_LOW>; };
		led_wwan: wwan { function = LED_FUNCTION_WAN; function-enumerator = <1>; gpios = <&gpio 37 GPIO_ACTIVE_LOW>; };
		led_wan:  wan  { function = LED_FUNCTION_WAN; gpios = <&gpio 39 GPIO_ACTIVE_LOW>; };
	};
};

&state_default {
	gpio {
		groups = "refclk", "wdt", "p1led_an", "p2led_an", "p4led_an";
		function = "gpio";
	};
};

&spi0 {
	status = "okay";

	flash@0 {
		compatible = "jedec,spi-nor";
		reg = <0>;
		spi-max-frequency = <40000000>;

		partitions {
			compatible = "fixed-partitions";
			#address-cells = <1>;
			#size-cells = <1>;

			partition@0 { label = "u-boot"; reg = <0x0 0x30000>; read-only; };
			partition@30000 { label = "u-boot-env"; reg = <0x30000 0x10000>; read-only; };
			partition@40000 {
				label = "factory";
				reg = <0x40000 0x10000>;
				read-only;

				nvmem-layout {
					compatible = "fixed-layout";
					#address-cells = <1>;
					#size-cells = <1>;

					eeprom_factory_0: eeprom@0 { reg = <0x0 0x400>; };
					macaddr_factory_28: macaddr@28 { reg = <0x28 0x6>; };
				};
			};
			partition@50000 { compatible = "denx,uimage"; label = "firmware"; reg = <0x50000 0x7b0000>; };
		};
	};
};

&ethernet {
	nvmem-cells = <&macaddr_factory_28>;
	nvmem-cell-names = "mac-address";
};

&wmac {
	status = "okay";
	nvmem-cells = <&eeprom_factory_0>;
	nvmem-cell-names = "eeprom";
};

&usbphy { status = "okay"; };
&ehci { status = "okay"; };
&ohci { status = "okay"; };
```

Things to check against the real v25.12.6 tree when writing the final DTS: the exact node names in `mt7628an.dtsi` (`gpio`, `usbphy`, `ehci`, `ohci`, `state_default`), how `jotale_js76x8` sets up the same cells, and the console: the stock kernel uses `ttyS1` because of the SDK's UART naming; mainline names the same UART (`uart0`, MMIO 0x10000c00) `ttyS0`.

## Image definition (`target/linux/ramips/image/mt76x8.mk`)

```make
define Device/edup_sf810-v11
  IMAGE_SIZE := 7872k
  DEVICE_VENDOR := EDUP
  DEVICE_MODEL := SF810
  DEVICE_VARIANT := V11
  DEVICE_PACKAGES := kmod-usb2 kmod-usb-ohci kmod-usb-net-cdc-ether kmod-usb-serial-option
endef
TARGET_DEVICES += edup_sf810-v11
```

## Board files (`target/linux/ramips/mt76x8/base-files/etc/board.d/`)

`02_network`: switch ports 0–3 LAN, 4 WAN, CPU port 6.

```sh
edup,sf810-v11)
	ucidef_add_switch "switch0" \
		"0:lan" "1:lan" "2:lan" "3:lan" "4:wan" "6@eth0"
	;;
```

`01_leds`: LAN LEDs follow switch port link. LAN1 = port 2 (mask `0x04`). LAN2's port is unverified; fill it in after testing. WAN expected port 4 (mask `0x10`).

```sh
edup,sf810-v11)
	ucidef_set_led_switch "lan1" "LAN1" "<lan1 led name>" "switch0" "0x04"
	ucidef_set_led_switch "lan2" "LAN2" "<lan2 led name>" "switch0" "<lan2 mask>"
	ucidef_set_led_switch "wan"  "WAN"  "<wan led name>"  "switch0" "0x10"
	;;
```

Use the LED names as they appear under `/sys/class/leds/` on the built image.

## Build steps

Planned: on a Linux build host, inside a Docker container with the OpenWrt build prerequisites installed, as a non-root user.

```sh
git clone https://git.openwrt.org/openwrt/openwrt.git
cd openwrt
git checkout v25.12.6
./scripts/feeds update -a
./scripts/feeds install -a
# apply the patch from this repo's openwrt/ directory (not yet available)
make menuconfig
#   Target System:  MediaTek Ralink MIPS
#   Subtarget:      MT76x8 based boards
#   Target Profile: EDUP SF810 V11
#   Network -> WirelessAPD: deselect wpad-basic-mbedtls, select wpad-mbedtls
#   LuCI: only if the image still fits (see below)
make -j"$(nproc)" download
make -j"$(nproc)"
```

Expected output in `bin/targets/ramips/mt76x8/`:

| File | Use |
|---|---|
| `openwrt-ramips-mt76x8-edup_sf810-v11-initramfs-kernel.bin` | RAM boot test |
| `openwrt-ramips-mt76x8-edup_sf810-v11-squashfs-sysupgrade.bin` | Flash |

## Package set

| Package | Why |
|---|---|
| `wpad-mbedtls` (replaces `wpad-basic-mbedtls`) | PPSK (`ppsk '1'`), RADIUS (`auth_server`), `dynamic_vlan` |
| `kmod-usb2`, `kmod-usb-ohci` | Internal USB host for the modem |
| `kmod-usb-net-cdc-ether` | Modem data interface |
| `kmod-usb-serial-option` | Modem AT/diag ports |
| LuCI | Only if it fits in the 7872 KiB firmware partition with room for an overlay |

With 8 MB flash and 64 MB RAM, keep everything else out.

## Test plan (RAM boot first)

Boot the custom initramfs with the same U-Boot commands as in [backup-and-ram-boot.md](backup-and-ram-boot.md), replacing `eval.bin` with the new `-initramfs-kernel.bin`. Do the shared-LAN precautions from step 4 there first.

| Check | How | Pass |
|---|---|---|
| LAN1 / LAN2 / WAN mapping | Plug each port in turn; `swconfig dev switch0 show` | LAN1 = port 2; record LAN2; WAN = port 4 |
| Wi-Fi MAC | `cat /sys/class/ieee80211/phy0/macaddress` | Matches `factory` 0x4 |
| Wi-Fi calibration | `iw phy phy0 info`, `iwinfo phy0-ap0 info` after bringing up an AP; check TX power and range | Sane TX power, normal range |
| Ethernet MAC | `ip link show eth0` | Matches `factory` 0x28 |
| LEDs | `echo 1 > /sys/class/leds/<name>/brightness` for each | Each LED lights |
| Reset button | `logread -f` and press reset | `reset` key events logged |
| Modem | `lsusb`, `dmesg`, `ls /dev/ttyUSB*`, `ip link` | `2cb7:0001` present, cdc_ether interface and five ttyUSB ports |

If `option` does not bind to the modem:

```sh
echo 2cb7 0001 > /sys/bus/usb-serial/drivers/option1/new_id
```

After everything passes, see [flashing-and-recovery.md](flashing-and-recovery.md).

## Lab AP configuration (after flashing)

The goal is three or more SSIDs with PPSK checked by a lab FreeRADIUS server and VLANs assigned per user or SSID. In `/etc/config/wireless`, per `wifi-iface`:

```
option encryption 'psk2'
option ppsk '1'
option auth_server '<radius-ip>'
option auth_secret '<radius-secret>'
option dynamic_vlan '1'
```

Details depend on the lab RADIUS setup and are out of scope here.
