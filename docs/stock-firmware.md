# Stock firmware

Source: [stock-boot-log.txt](stock-boot-log.txt) (serial capture, 57600 8N1).

## U-Boot

| Item | Value |
|---|---|
| Version | U-Boot 1.1.3 (Jan 13 2020 - 10:42:20) |
| SDK | Ralink UBoot Version 5.0.0.0 |
| Target | `ASIC 7628_MP (Port5<->None)` |
| DRAM | 512 Mbit DDR, width 16, 16-bit bus, 64 MB total |
| CPU clock | 580 MHz |
| Flash | `flash manufacture id: c2, device id 20 17`, reported as MX25L6405D |
| Environment | `*** Warning - bad CRC, using default environment` (normal on this board) |
| Prompt | `MT7628 #` |

### Boot menu

```
Please choose the operation:
   1: Load system code to SDRAM via TFTP.
   2: Load system code then write to Flash via TFTP.
   3: Boot system code via Flash (default).
   4: Entr boot command line interface.
   7: Load Boot Loader code then write to Flash via Serial.
   9: Load Boot Loader code then write to Flash via TFTP.
default: 3
```

| Option | Effect | Use |
|---|---|---|
| 1 | TFTP an image to RAM and boot it. No flash write. | Safe for testing |
| 2 | TFTP an image and write it to the firmware partition (0x50000) | Flashing / rollback, see [flashing-and-recovery.md](flashing-and-recovery.md) |
| 3 | Boot from flash (default after 2 s) | Normal boot |
| 4 | U-Boot command line | Manual `tftpboot` + `bootm` |
| 7 | Write the bootloader from serial | **Never use** |
| 9 | Write the bootloader from TFTP | **Never use** |

### Default environment

| Variable | Value |
|---|---|
| `ipaddr` | 10.10.10.123 |
| `serverip` | 10.10.10.3 |
| `bootdelay` | 2 |
| `baudrate` | 57600 |
| `ethaddr` | `00:AA:BB:CC:DD:10` (placeholder; Linux uses the MAC from `factory`) |

Because the stored environment has a bad CRC, U-Boot always starts with these defaults. Values set with `setenv` last until reset unless you run `saveenv` (don't).

### Flash boot

Option 3 boots the uImage at flash 0x50000 (`bc050000`):

```
## Booting image at bc050000 ...
   Image Name:   Linux Kernel Image
   Image Type:   MIPS Linux Kernel Image (lzma compressed)
   Data Size:    4450543 Bytes =  4.2 MB
   Load Address: 80000000
   Entry Point:  803e8050
```

## Stock Linux

| Item | Value |
|---|---|
| Kernel | Linux 3.10.14, MediaTek SDK 5.0.S.0 |
| Toolchain | gcc 4.6.3 (Buildroot 2012.11.1) |
| Built | Fri Mar 5 18:40:12 CST 2021 |
| Command line | `console=ttyS1,57600n8 root=/dev/ram0 rootfstype=squashfs,jffs2` |
| Console | `ttyS1` (MMIO 0x10000c00) |
| Hostname / prompt | `4G-WIFI login:` |
| Web server | `webs` (Ralink SDK UI: `/cgi-bin/adm.cgi`, `*.shtml`) |

### Stock MTD partitions

```
Creating 5 MTD partitions on "raspi":
0x000000000000-0x000000800000 : "ALL"
0x000000000000-0x000000030000 : "Bootloader"
0x000000030000-0x000000040000 : "Config"
0x000000040000-0x000000050000 : "Factory"
0x000000050000-0x000001000000 : "Kernel"
mtd: partition "Kernel" extends beyond the end of device "raspi" -- size truncated to 0x7b0000
```

### Interfaces

| Interface | What it is |
|---|---|
| `eth2` | MT7628 GMAC to the internal switch (Raeth v3.1 driver) |
| `eth2.1` | LAN VLAN (switch ports 0–3), bridged into `br0` with `ra0` |
| `eth2.2` | WAN VLAN (switch port 4) |
| `eth0` | LTE modem, `cdc_ether` on USB `1-1` |
| `ttyUSB0`–`ttyUSB4` | LTE modem serial ports (`option` driver, interfaces 1.2–1.6) |
| `ra0` | Wi-Fi AP, MediaTek proprietary driver (`rt2860apd`), firmware 20151201, `NVM is FLASH mode` (calibration from `factory`) |

The switch setup from the log:

```
##### config Ralink ESW vlan partition (LLLLW) #####
```

The startup script reports `wanmode:DHCP wan_if:eth2.2 wan_link:0 lte_if:eth0`.

### Other boot log notes

- `PCIE0 no card, disable it` – no PCIe device on this board.
- USB: one EHCI and one OHCI root hub, one port each. The modem is the only USB device.
- `Country Region from e2p = ffff` – no country region set in the EEPROM.
- The many `iptables ... Couldn't load target` errors are from the stock firewall scripts and are harmless for this purpose.
