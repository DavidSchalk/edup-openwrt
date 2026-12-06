# edup-openwrt

An unofficial OpenWrt port for an **EDUP 4G Wi-Fi router** built on the **SF810_V11** PCB (MediaTek MT7628AN, 8 MB SPI NOR, 64 MB DDR2, Fibocom L716-CN LTE module).

This board is not supported by OpenWrt. This repo records everything learned about the hardware, the exact procedures used to get a serial console, back up the flash, boot OpenWrt from RAM and map the GPIOs, and the plan for a custom device tree and image.

> **Your own risk.** Nothing here is official. A wrong write to the `u-boot` or `factory` partition can brick the board or lose its Wi-Fi calibration for good. Read [Safety](#safety) first.

## Status

| Step | State |
|---|---|
| Identify SoC, RAM, flash, LTE module | Done |
| Serial console (57600 8N1) | Done |
| Stock boot log captured | Done ([docs/stock-boot-log.txt](docs/stock-boot-log.txt)) |
| Non-destructive TFTP RAM boot of OpenWrt 25.12.6 (`mt7628an-eval-board` initramfs) | Done |
| Full 8 MB flash backup, md5 verified per partition | Done (kept locally, not in this repo) |
| Flash layout and `factory` contents decoded | Done |
| Reset button and LED GPIOs mapped | Done (SYSTEM LED not found) |
| Switch port mapping | Partial: LAN1 = port 2; LAN2 and WAN unverified |
| Custom DTS `mt7628an_edup_sf810-v11.dts` | Next (not yet done) |
| OpenWrt v25.12.6 build for `ramips/mt76x8` | In progress (patch will land in [openwrt/](openwrt/)) |
| RAM-boot test of the custom image (ports, Wi-Fi, LEDs, button, modem) | Not yet done |
| Flash to the `firmware` partition | Not yet done |

## Hardware summary

| Item | Value |
|---|---|
| Marketing name | EDUP 4G Wi-Fi router |
| PCB silkscreen | `SF810_V11` |
| SoC | MediaTek MT7628AN (ver 1 eco 2), MIPS 24KEc, 580 MHz, under a glued heatsink |
| RAM | Winbond W9751G6JB-25, DDR2, 512 Mbit = 64 MB (U6) |
| Flash | Macronix MX25L6433F, 8 MB SPI NOR, JEDEC `c2 20 17` (U-Boot calls it MX25L6405D) |
| Crystal | 40 MHz (U3) |
| Wi-Fi | MT7628 built-in 2.4 GHz, 2x2, two u.FL leads |
| LTE | Fibocom L716-CN (soldered LGA, China-band variant), internal USB `2cb7:0001` |
| SIM | Slot CN4 |
| Ethernet | LAN1, LAN2, WAN (MT7628 internal switch) |
| Serial | 4-pin header GND / TXD / RXD / VCC, 3.3 V, 57600 8N1 |
| Stock firmware | MediaTek/Ralink SDK: U-Boot 1.1.3, Linux 3.10.14 |

Full details: [docs/hardware.md](docs/hardware.md).

## Documents

| Document | Contents |
|---|---|
| [docs/hardware.md](docs/hardware.md) | Chips, board layout, UART pinout, LEDs and GPIOs, switch ports, `factory` layout |
| [docs/serial-console.md](docs/serial-console.md) | Getting a console, including a Wemos D1 mini used as a USB-UART adapter, and pitfalls |
| [docs/stock-firmware.md](docs/stock-firmware.md) | U-Boot menu and environment, stock MTD layout, boot log highlights |
| [docs/backup-and-ram-boot.md](docs/backup-and-ram-boot.md) | TFTP RAM boot of OpenWrt and full flash backup, exact commands |
| [docs/gpio-mapping.md](docs/gpio-mapping.md) | How the button and LED GPIOs were found, and the results |
| [docs/openwrt-build.md](docs/openwrt-build.md) | Planned DTS, image definition and build steps (in progress) |
| [docs/flashing-and-recovery.md](docs/flashing-and-recovery.md) | Flashing OpenWrt, rollback to stock, what never to overwrite |
| [docs/stock-boot-log.txt](docs/stock-boot-log.txt) | Full stock serial boot log (MACs masked) |
| [openwrt/](openwrt/) | Placeholder for the DTS and OpenWrt patch |

## Safety

- **Never write** the `u-boot` (0x0–0x30000), `u-boot-env` (0x30000–0x40000) or `factory` (0x40000–0x50000) partitions. `factory` holds this unit's Wi-Fi calibration and MAC addresses and cannot be regenerated.
- **Never use U-Boot menu options 7 or 9.** They rewrite the bootloader.
- Back up the full flash before writing anything. See [docs/backup-and-ram-boot.md](docs/backup-and-ram-boot.md).
- **Never connect VCC** on the serial header. Use 3.3 V logic only.
- Prefer a RAM boot (U-Boot option 1 or `tftpboot` + `bootm`) for testing. It changes nothing on the flash.
- Do not run `saveenv` in U-Boot unless you mean to.
- Flash dumps can contain the stock admin and Wi-Fi credentials. Never commit them. The [.gitignore](.gitignore) blocks `*.bin`, `*.img` and `backups/`.

## Intended use

An OpenWrt access point for a lab: three or more SSIDs, PPSK authenticated by a lab FreeRADIUS server, with users or SSIDs mapped to VLANs (hostapd `ppsk '1'`, `auth_server`, `dynamic_vlan`), uplinked to a lab server. That needs full `wpad-mbedtls` instead of `wpad-basic`.

## Known limits

- 8 MB flash and 64 MB RAM: the package set must stay small. LuCI only if it fits.
- The LTE module is the CN-band variant. Band support for other regions has not been checked.
- SYSTEM LED (D9) GPIO unknown.
- Modem power/reset GPIO unknown.
- LAN2 and WAN switch port numbers unverified.
