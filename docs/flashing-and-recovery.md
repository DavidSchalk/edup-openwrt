# Flashing and recovery

> **Status: not yet done.** No OpenWrt image has been written to this board's flash yet. This page is the plan. Do it only after the custom initramfs passes the test plan in [openwrt-build.md](openwrt-build.md), and only with a verified backup from [backup-and-ram-boot.md](backup-and-ram-boot.md).

## Never overwrite

| Partition | Offset | Why |
|---|---|---|
| `u-boot` | 0x000000–0x030000 | Bootloader. If it is lost the board only recovers with a SOIC-8 clip programmer. |
| `u-boot-env` | 0x030000–0x040000 | Stock config area. Not needed by OpenWrt; leave it alone. |
| `factory` | 0x040000–0x050000 | This unit's Wi-Fi calibration and MAC addresses. Cannot be regenerated. |

Also never use U-Boot menu options **7** or **9**, which rewrite the bootloader.

Only the `firmware` partition (0x050000–0x800000, 7872 KiB) is written.

## Option A: sysupgrade from the RAM-booted OpenWrt

1. RAM-boot the custom initramfs (see [backup-and-ram-boot.md](backup-and-ram-boot.md), step 3, with the new file).
2. Copy the sysupgrade image to the router (`/tmp` is RAM):

   ```sh
   scp -O openwrt-ramips-mt76x8-edup_sf810-v11-squashfs-sysupgrade.bin root@ROUTER_IP:/tmp/
   ```

3. On the router:

   ```sh
   sysupgrade -T /tmp/openwrt-ramips-mt76x8-edup_sf810-v11-squashfs-sysupgrade.bin   # test only
   sysupgrade -n /tmp/openwrt-ramips-mt76x8-edup_sf810-v11-squashfs-sysupgrade.bin
   ```

   `-n` discards the RAM-boot configuration. The router writes `firmware` and reboots from flash.

## Option B: U-Boot menu option 2

U-Boot option 2 fetches a file over TFTP and writes it to the firmware partition at 0x50000.

1. Put the sysupgrade image in the TFTP root (see [backup-and-ram-boot.md](backup-and-ram-boot.md), step 2).
2. Power on, press `2` at `Please choose the operation`.
3. Answer the prompts with the router IP (`ROUTER_IP`), the TFTP server IP (`HOST_IP`) and the file name. See the address table in [backup-and-ram-boot.md](backup-and-ram-boot.md).
4. Wait for the write to finish and the board to boot.

The exact prompt wording of option 2 on this U-Boot has not been recorded yet.

## After the first flash boot

- Expect the first boot to take longer while the overlay is formatted.
- LAN gets OpenWrt's default `192.168.1.1` with a DHCP server. Connect one computer directly to a LAN port, or, if the router shares a LAN with other devices, stop dnsmasq/odhcpd first as in [backup-and-ram-boot.md](backup-and-ram-boot.md), step 4.
- Set a root password before connecting it to anything else.

## Rollback to stock

### With U-Boot working

Use U-Boot option 2 with the backed-up stock firmware partition, `mtd3.bin` (0x7b0000 bytes, from [backup-and-ram-boot.md](backup-and-ram-boot.md)). It starts with the stock uImage header, so U-Boot writes it to 0x50000 and boots it as before.

From a running OpenWrt you can also write it directly:

```sh
mtd -r write /tmp/mtd3.bin firmware
```

### With U-Boot broken (or as a last resort)

Write the full 8 MB dump (`full-8M.bin`) with a CH341A and a SOIC-8 clip on the MX25L6433F, router unpowered:

```sh
flashrom -p ch341a_spi -w full-8M.bin
```

This restores `u-boot`, `u-boot-env`, `factory` and `firmware` exactly as dumped. Check that the programmer drives 3.3 V on the data lines first.

## If the board does not boot after flashing

1. Connect the serial console ([serial-console.md](serial-console.md)) and watch the boot.
2. If U-Boot appears, stop autoboot with `4` and RAM-boot a known-good initramfs, or reflash with option 2 (OpenWrt sysupgrade image or stock `mtd3.bin`).
3. If U-Boot does not appear, use the SOIC-8 clip method above.
