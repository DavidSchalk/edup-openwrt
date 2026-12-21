# Findings and evidence

The observed outputs behind each claim in this repo, step by step. Console excerpts are copied from the serial logs; MAC addresses are masked.

## Serial console works at 57600 8N1

The full stock boot was captured with [tools/cap.py](../tools/cap.py) at 57600 baud: [stock-boot-log.txt](stock-boot-log.txt). It contains clean U-Boot and Linux output, for example:

```
U-Boot 1.1.3 (Jan 13 2020 - 10:42:20)

Board: Ralink APSoC DRAM:  64 MB
relocate_code Pointer at: 83fa0000
flash manufacture id: c2, device id 20 17
find flash: MX25L6405D
```

At 115200 the output was garbage made of byte pairs.

## Hardware identification from the boot log

| Claim | Log line |
|---|---|
| MT7628, 580 MHz | `ASIC 7628_MP (Port5<->None)`, `##### The CPU freq = 580 MHZ ####` |
| 64 MB DDR2, 16-bit | `DRAM component: 512 Mbits DDR, width 16`, `Total memory: 64 MBytes` |
| Flash JEDEC `c2 20 17`, 8 MB | `flash manufacture id: c2, device id 20 17`, `MX25L6405D(c2 2017c220) (8192 Kbytes)` |
| 40 MHz crystal | `***** Xtal 40MHz *****` |
| MIPS 24KEc | `CPU0 revision is: 00019655 (MIPS 24KEc)` |
| LTE module on USB | `usb 1-1: New USB device found, idVendor=2cb7, idProduct=0001`, `Product: Fibocom Mobile Boardband` |
| Modem interfaces | `cdc_ether 1-1:1.0 eth0: register 'cdc_ether' ...`; `option 1-1:1.2` ... `1-1:1.6` attached to `ttyUSB0`–`ttyUSB4` |
| Switch layout | `##### config Ralink ESW vlan partition (LLLLW) #####` |
| Wi-Fi calibration from flash | `NVM is FLASH mode`; `Main bssid = e8:4e:06:xx:xx:26` |
| LAN MAC | `GMAC1_MAC_ADRL -- : 0x06xxxx27` (= `e8:4e:06:xx:xx:27`) |

## U-Boot TFTP RAM boot

At the `MT7628 #` prompt, after `setenv ipaddr` / `setenv serverip`, `tftpboot 0x80a00000 <initramfs>.bin` with the OpenWrt 25.12.6 `mediatek_mt7628an-eval-board` initramfs ended with:

```
Bytes transferred = 6008945
```

`bootm 0x80a00000` then booted OpenWrt 25.12.6 from RAM. Nothing was written to flash.

## OpenWrt sees the same four partitions

`cat /proc/mtd` on the RAM-booted OpenWrt:

| Device | Name | Range |
|---|---|---|
| mtd0 | `u-boot` | 0x000000–0x030000 |
| mtd1 | `u-boot-env` | 0x030000–0x040000 |
| mtd2 | `factory` | 0x040000–0x050000 |
| mtd3 | `firmware` | 0x050000–0x800000 |

Same boundaries as the stock kernel's Bootloader / Config / Factory / Kernel partitions (see [stock-firmware.md](stock-firmware.md)).

## Flash backup verified

`md5sum /dev/mtd0 /dev/mtd1 /dev/mtd2 /dev/mtd3` on the router was compared with `md5sum mtd0.bin ... mtd3.bin` on the receiving computer after the netcat transfer. **All four hashes matched.** The concatenated `full-8M.bin` is 8388608 bytes. The hashes are not listed: they only identify this unit's dump, which is not published.

## `factory` contents

From the `factory` dump (`mtd2.bin`):

| Offset | Value | Meaning |
|---|---|---|
| 0x0 | `28 76` | MT7628 EEPROM id |
| 0x4 | `e8:4e:06:xx:xx:26` | Wi-Fi MAC; equals the stock `Main bssid` |
| 0x28 | `e8:4e:06:xx:xx:27` | LAN MAC; equals the stock GMAC1 address |
| 0x2e | `44:10:94:xx:xx:xx` | Unknown |

## Switch: LAN1 is port 2

With LAN1 cabled, the RAM-booted OpenWrt's switch status (`swconfig dev switch0 show`) showed the link up on **port 2**. LAN2 (port 1) and WAN (port 4) were verified later with the custom image; see [Custom image test](#custom-image-test-ram-boot).

## GPIO: reset button

[tools/gpio-snapshot.sh](../tools/gpio-snapshot.sh): `snap` with the button released, then `diff` with it held:

```
CHANGED 38=0
```

Only GPIO 38 changed, from 1 to 0: reset = GPIO 38, active low.

## LEDs: binary search

Candidate list (index: GPIO), as in [tools/round.sh](../tools/round.sh):

| Index | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| GPIO | 0 | 1 | 2 | 3 | 4 | 5 | 11 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 21 |

| Index | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| GPIO | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 37 | 39 | 40 | 41 | 42 | 43 | 44 |

Observations (POWER is always on and not listed):

| Round | Pins driven low | LEDs lit | LEDs dark |
|---|---|---|---|
| 0 | all | all | none |
| 1 | index bit 0 set | SYSTEM, 3G/4G, WIFI, LAN1 | LAN2, WAN |
| 2 | index bit 1 set | 3G/4G, WIFI, LAN1, LAN2 | WAN, SYSTEM |
| 3 | index bit 2 set | WIFI, 3G/4G | SYSTEM, LAN1, LAN2, WAN |
| 4 | index bit 3 set | LAN1, LAN2, WAN, WIFI | SYSTEM, 3G/4G |
| 5 | index bit 4 set | all except SYSTEM | SYSTEM |

Round 0 lit everything, so the LEDs are active low.

Decode (lit = 1; round 1 = bit 0 ... round 5 = bit 4):

| LED | Rounds 5 4 3 2 1 | Index | GPIO | Confirmed |
|---|---|---|---|---|
| LAN1 | 1 1 0 1 1 | 27 | **42** | yes |
| LAN2 | 1 1 0 1 0 | 26 | **41** | yes |
| 3G/4G | 1 0 1 1 1 | 23 | **37** | yes |
| WAN | 1 1 0 0 0 | 24 | **39** | yes |
| WIFI | lit in every round | n/a | not GPIO-controlled | n/a |
| SYSTEM | 0 0 0 0 1 | 1 | (1) | **no**: unknown |

Confirmation checks (only the listed pins low, all other candidates high):

| Pins low | Lit | Not lit |
|---|---|---|
| 1 + 42 | LAN1 | SYSTEM |
| 37 + 39 + 41 | 3G/4G, WAN, LAN2 | |

SYSTEM: GPIO 1 low on its own, and blinking GPIO 1, had no effect. Driving GPIOs 30–36, 45 and 46 low did not light it either. Its GPIO is unknown.

## Exporting GPIOs is safe on this board

After exporting GPIO 0–46 (sysfs 512–558), the serial console and SPI flash kept working. GPIOs 6–10 and 12–13 (SPI / CS1 and UART0) were unexported again.

## Custom image test (RAM boot)

The custom initramfs ([openwrt-build.md](openwrt-build.md)) was RAM-booted with `tftpboot 0x81000000 sf810-initramfs.bin` and `bootm 0x81000000`.

| Check | Observed |
|---|---|
| TFTP | `Bytes transferred = 6262968` (the reference initramfs size) |
| Kernel | `MIPS: machine is EDUP SF810 V11`; 4 fixed partitions `u-boot`, `u-boot-env`, `factory`, `firmware` |
| Board name | `/tmp/sysinfo/board_name` = `edup,sf810-v11` |
| LAN MAC | `e8:4e:06:xx:xx:27` (factory 0x28) |
| WAN MAC | `e8:4e:06:xx:xx:28` (LAN + 1) |
| Wi-Fi MAC | `e8:4e:06:xx:xx:26` (factory 0x4) |
| Switch | `swconfig dev switch0 show`, one port at a time: LAN1 = port 2, LAN2 = port 1, WAN = port 4 |
| Port LEDs | LAN1, LAN2 and WAN LEDs follow link (switch0 masks `0x04`, `0x02`, `0x10`) |
| Reset | Logger in `/etc/rc.button/reset` recorded `pressed` and `released` events (GPIO 38, active low) |
| Wi-Fi | `Hardware: embedded [MediaTek MT7628]`; AP on channel 6, HT20, 20 dBm; strong signal on a phone |
| WIFI LED | Blinks with Wi-Fi traffic (mt76 `phy0tpt` trigger): the WLED-pin assumption holds |
| Modem | `option` bound all five ports `ttyUSB0`–`ttyUSB4` without `new_id`; `cdc_ether` netdev `eth1` (MAC `00:a0:c6:00:00:00`) |
| AT port | `ATI` on `ttyUSB2` answered with firmware date `Jun 5 2020` and `OK` |

## Flash

| Step | Observed |
|---|---|
| Image transfer | `sf810-sysupgrade.bin` copied to `/tmp` over netcat; `sha256sum` matched the reference build (`ee922def...`) |
| Test | `sysupgrade -T` OK |
| Flash | `sysupgrade -n -v` ended with `Upgrade completed`, then reboot |
| U-Boot | Booted the image at `0xbc050000`, checksum OK |
| OpenWrt | 25.12.6 `r33311` running from flash; `board_name` = `edup,sf810-v11` |
| Flash split | `kernel` 0x1de4a2, `rootfs` 0x5d1b5e, `rootfs_data` 0x1a0000 (jffs2, about 1.4 MB free after first boot) |
| First boot | `jffs2 not ready yet, using temporary tmpfs overlay`, then once `failed to sync jffs2 overlay` (harmless on a fresh flash) |
| Reboot test | Boots from flash unattended; settings persist |
