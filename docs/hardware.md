# Hardware

All facts on this page were verified on one unit unless marked **unverified** or **unknown**.

## Identification

| Item | Value |
|---|---|
| Marketing name | EDUP 4G Wi-Fi router |
| PCB silkscreen | `SF810_V11` |
| Stock web UI | MediaTek/Ralink SDK UI (`/cgi-bin/adm.cgi`, `*.shtml` pages) |
| Stock login prompt | `4G-WIFI login:` |

No existing OpenWrt support or public documentation for `SF810_V11` was found.

## Main chips

| Ref | Part | Notes |
|---|---|---|
| (under heatsink) | MediaTek MT7628AN, ver 1 eco 2 | MIPS 24KEc, 580 MHz. Heatsink is glued on. |
| U6 | Winbond W9751G6JB-25 | DDR2, 512 Mbit = 64 MB, 16-bit bus |
| (8-pin SOIC, top left, next to R88) | Macronix MX25L6433F | 8 MB SPI NOR, JEDEC ID `c2 20 17`. Stock U-Boot and kernel name it MX25L6405D (same ID). |
| U3 | 40 MHz crystal | |
| (LGA module) | Fibocom L716-CN | LTE, soldered. `-CN` = China-band variant. |
| CN4 | SIM slot | |

## Board description

![Whole board, top view](img/board-overview.jpg)

*Top view. SIM slot CN4 and the UART header at top left, SoC under the heatsink, RAM U6 below it, Fibocom module at the bottom. The module's S/N, IMEI and its 2D codes are blacked out.*

From the inspected board:

- The SoC sits under a glued heatsink in the middle of the board; U6 (RAM) is below it.
- The SPI flash is an 8-pin SOIC at the top left, next to R88. A SOIC-8 clip fits it.
- The 4-pin UART header is at the top left, through-hole, labelled `GND`, `TXD`, `RXD`, `VCC` on the silkscreen.
- The Fibocom L716-CN is a soldered LGA module. It connects to the SoC over the internal USB 2.0 host port.
- Two u.FL leads go from the Wi-Fi section to the antennas (2x2 MIMO on the MT7628 built-in 2.4 GHz radio).
- RJ45 ports: LAN1, LAN2, WAN.

![RAM chip U6 and the SF810_V11 silkscreen](img/board-ram-u6-silkscreen.jpg)

*RAM U6 (Winbond W9751G6JB-25) and the `SF810_V11` silkscreen.*

![SPI flash next to R88, UART header, 40 MHz crystal U3, u.FL leads](img/board-flash-and-uart-header.jpg)

*SPI flash (marked 25L6433F) next to R88, the 4-pin UART header with its `GND` / `TXD` / `RXD` / `VCC` legend, the 40 MHz crystal U3 at the top, and two u.FL Wi-Fi leads.*

## UART header

| Pin (silkscreen) | Function | Connect to adapter |
|---|---|---|
| GND | Ground | GND |
| TXD | Router transmit | Adapter RX |
| RXD | Router receive | Adapter TX |
| VCC | 3.3 V supply | **Do not connect** |

- Logic level 3.3 V. Settings 57600 8N1, no flow control.
- In the photo above, one end pad of the header is square and sits next to the legend block, whose first entry is `GND`. That suggests the square pad is GND, but the legend is a list rather than one label per pin. **Unverified**: check with a multimeter (continuity to a shield or the RJ45 housing) before wiring.
- Stock kernel console is `ttyS1` (MMIO 0x10000c00); this header is the console for both U-Boot and Linux.

See [serial-console.md](serial-console.md) for wiring and capture.

## LEDs and LTE module photo

![Fibocom L716-CN module and the LED silkscreen](img/lte-module-and-leds.jpg)

*Fibocom L716-CN module, with the LED legend along the top edge: WIFI (D8), 3G/4G, SYSTEM (D9) and POWRE (D28, as printed). S/N, IMEI and the 2D codes are blacked out; the model and CMIIT ID are left visible.*

## Ethernet and switch

The MT7628 internal switch (esw) has 5 ports. The stock firmware configures it as `LLLLW`: ports 0–3 LAN (VLAN 1, `eth2.1`), port 4 WAN (VLAN 2, `eth2.2`).

| Physical port | esw port | State |
|---|---|---|
| LAN1 | 2 | Verified (link up seen on port 2 in OpenWrt) |
| LAN2 | 1 | Verified with the custom OpenWrt image |
| WAN | 4 | Verified with the custom OpenWrt image (matches stock `LLLLW`) |

## LEDs

| Ref | Label | GPIO | Polarity | MT7628 pin group | Notes |
|---|---|---|---|---|---|
| D4 | LAN1 | 42 | active low | `p1led_an` | |
| D5 | LAN2 | 41 | active low | `p2led_an` | |
| D6 | 3G/4G | 37 | active low | `refclk` | |
| D7 | WAN | 39 | active low | `p4led_an` | |
| D8 | WIFI | none (WLED pin) | n/a | `wled_an` | Not a GPIO. Driven by the MT7628 Wi-Fi block (verified: blinks with traffic under mt76, trigger `phy0tpt`). |
| D9 | SYSTEM | unknown | unknown | unknown | Not found. Not GPIO 1 alone. |
| D28 | POWER | none | n/a | n/a | Hard-wired to power. |

Note that the LAN1 LED sits on pin `p1led_an` while LAN1 is switch port 2. To show link state, use these pins as GPIO LEDs with switch port triggers rather than relying on the switch's own LED outputs.

## Buttons

| Button | GPIO | Polarity | MT7628 pin group |
|---|---|---|---|
| Reset | 38 | active low | `wdt` |

## GPIO and pinmux summary

| GPIO | Group | Use |
|---|---|---|
| 37 | `refclk` | 3G/4G LED |
| 38 | `wdt` | Reset button |
| 39 | `p4led_an` | WAN LED |
| 41 | `p2led_an` | LAN2 LED |
| 42 | `p1led_an` | LAN1 LED |
| unknown | unknown | SYSTEM LED |
| unknown | unknown | LTE modem power/reset |

These groups must be set to the `gpio` function in the DTS. Leave `wled_an` as `wled`. How the map was found: [gpio-mapping.md](gpio-mapping.md).

## Flash layout

Identical in the stock firmware and in OpenWrt's `mt7628an-eval-board` / `jotale_js76x8-8m` device trees.

| Offset | Size | Stock name | OpenWrt name | Contents |
|---|---|---|---|---|
| 0x000000–0x030000 | 192 KiB | Bootloader | `u-boot` | U-Boot 1.1.3. Never write. |
| 0x030000–0x040000 | 64 KiB | Config | `u-boot-env` | Stock settings (may contain credentials). U-Boot reports a bad env CRC and uses defaults. Never write. |
| 0x040000–0x050000 | 64 KiB | Factory | `factory` | Wi-Fi calibration and MACs. Never write. |
| 0x050000–0x800000 | 7872 KiB | Kernel | `firmware` | Stock kernel + rootfs; OpenWrt goes here. |

The stock kernel declares the Kernel partition as 0x50000–0x1000000, which runs past the 8 MB chip; it truncates it to 0x7b0000.

## `factory` partition contents

| Offset | Length | Contents |
|---|---|---|
| 0x0 | 0x400 | MT7628 EEPROM / Wi-Fi calibration. Starts with chip id bytes `28 76`. |
| 0x4 | 6 | Wi-Fi MAC, `e8:4e:06:xx:xx:26` (stock `ra0` BSSID) |
| 0x28 | 6 | LAN MAC, `e8:4e:06:xx:xx:27` (stock GMAC1 address) |
| 0x2e | 6 | Another MAC-like value (`44:10:94:xx:xx:xx`). Purpose unknown. |

MAC addresses here are masked; each unit has its own. The 0x4 and 0x28 cells are the same as in OpenWrt's `jotale_js76x8` DTS.

## LTE module

| Item | Value |
|---|---|
| Module | Fibocom L716-CN, soldered LGA |
| Bus | Internal USB 2.0 (OpenWrt sees it as `usb 1-1`) |
| USB ID | `2cb7:0001`, product "Fibocom Mobile Boardband", manufacturer "Fibocom,Incorporated" |
| Interfaces | Interface 0: CDC-Ethernet (`cdc_ether`; `eth1` in OpenWrt); interfaces 2–6: five serial ports (`option`, `ttyUSB0`–`ttyUSB4`; AT commands on `ttyUSB2`) |
| Stock drivers | `cdc_ether` and `option`; `qmi_wwan` also registered |
| Power/reset GPIO | unknown (the modem stayed up through all GPIO tests) |
| Bands | China-band variant; support for other regions not checked |
