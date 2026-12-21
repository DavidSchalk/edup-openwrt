# edup-openwrt

An unofficial OpenWrt port for an **EDUP 4G Wi-Fi router** built on the **SF810_V11** PCB (MediaTek MT7628AN, 8 MB SPI NOR, 64 MB DDR2, Fibocom L716-CN LTE module).

This board is not supported by OpenWrt. The goal is to run OpenWrt on it. This repo is a tutorial for this specific hardware: what is on the board, how to get a serial console (even without a USB-UART adapter), how to boot OpenWrt from RAM without touching the flash, how to back up the flash, how the button and LED GPIOs were found, and how to build, flash and roll back. The scripts used are in [tools/](tools/); the outputs that prove each step are in [docs/findings.md](docs/findings.md).

![SF810_V11 board, top view: SoC under the heatsink, RAM U6, Fibocom L716-CN module, SIM slot CN4, UART header top left](docs/img/board-overview.jpg)

*The SF810_V11 board with the case open. Module serial numbers are blacked out.*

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
| Switch port mapping | Done: LAN1 = port 2, LAN2 = port 1, WAN = port 4 |
| Custom DTS `mt7628an_edup_sf810-v11.dts` + device entry + board.d | Done ([openwrt/](openwrt/)) |
| OpenWrt build | **Done**: v25.12.6 (commit `64900e756efa667774214f9c6b17c113222e01f7`), kernel 6.12.112. Sysupgrade 6,357,261 bytes = 78.9% of the 7872k limit; initramfs 6,262,968 bytes. Packages: full `wpad-mbedtls`, `luci-ssl`, `ip-full`, `kmod-usb2`, `kmod-usb-ohci`, `kmod-usb-net-cdc-ether`, `kmod-usb-serial-option`. See [docs/openwrt-build.md](docs/openwrt-build.md). |
| RAM-boot test of the custom image (ports, Wi-Fi, LEDs, button, modem) | **Done**, all checks passed ([docs/openwrt-build.md](docs/openwrt-build.md#test-plan-ram-boot-first)) |
| Flash to the `firmware` partition | **Done**: boots from flash unattended, settings persist ([docs/flashing-and-recovery.md](docs/flashing-and-recovery.md)) |
| Remaining unknowns | SYSTEM LED GPIO, modem power/reset GPIO, LED colours |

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
| [docs/findings.md](docs/findings.md) | Evidence: the real outputs behind each finding |
| [docs/openwrt-build.md](docs/openwrt-build.md) | What the patch adds, package set, reference build hashes, RAM-boot test and results, remaining unknowns |
| [docs/flashing-and-recovery.md](docs/flashing-and-recovery.md) | Flashing OpenWrt, rollback to stock, what never to overwrite |
| [docs/stock-boot-log.txt](docs/stock-boot-log.txt) | Full stock serial boot log (MACs masked) |
| [tools/](tools/) | Serial capture, U-Boot and console helpers, flash backup and GPIO scripts |
| [openwrt/](openwrt/) | OpenWrt v25.12.6 patch, DTS, build config, Docker build environment and build guide |

## Safety

- **Never write** the `u-boot` (0x0–0x30000), `u-boot-env` (0x30000–0x40000) or `factory` (0x40000–0x50000) partitions. `factory` holds this unit's Wi-Fi calibration and MAC addresses and cannot be regenerated.
- **Never use U-Boot menu options 7 or 9.** They rewrite the bootloader.
- Back up the full flash before writing anything. See [docs/backup-and-ram-boot.md](docs/backup-and-ram-boot.md).
- **Never connect VCC** on the serial header. Use 3.3 V logic only.
- Prefer a RAM boot (U-Boot option 1 or `tftpboot` + `bootm`) for testing. It changes nothing on the flash.
- Do not run `saveenv` in U-Boot unless you mean to.
- Flash dumps can contain the stock admin and Wi-Fi credentials. Never commit them. The [.gitignore](.gitignore) blocks `*.bin`, `*.img` and `backups/`.

## Known limits

- 8 MB flash and 64 MB RAM: the package set must stay small. The reference image with LuCI leaves about 1.6 MiB for the overlay.
- The LTE module is the CN-band variant. Band support for other regions has not been checked.
- SYSTEM LED (D9) GPIO unknown; the 3G/4G LED doubles as the status LED in the build.
- Modem power/reset GPIO unknown.
