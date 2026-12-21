# Flashing and recovery

> **Status: done.** The board was flashed on 2026-12-06 with Option A below and boots OpenWrt 25.12.6 from flash. Do this only after the custom initramfs passes the test plan in [openwrt-build.md](openwrt-build.md), and only with a verified backup from [backup-and-ram-boot.md](backup-and-ram-boot.md).

## Never overwrite

| Partition | Offset | Why |
|---|---|---|
| `u-boot` | 0x000000–0x030000 | Bootloader. If it is lost the board only recovers with a SOIC-8 clip programmer. |
| `u-boot-env` | 0x030000–0x040000 | Stock config area. Not needed by OpenWrt; leave it alone. |
| `factory` | 0x040000–0x050000 | This unit's Wi-Fi calibration and MAC addresses. Cannot be regenerated. |

Also never use U-Boot menu options **7** or **9**, which rewrite the bootloader.

Only the `firmware` partition (0x050000–0x800000, 7872 KiB) is written.

## Option A: sysupgrade from the RAM-booted OpenWrt (used)

This is the procedure that was used on this board.

1. RAM-boot the custom initramfs (see [openwrt-build.md](openwrt-build.md#test-plan-ram-boot-first)).
2. Copy the sysupgrade image to the router's `/tmp` (RAM). Netcat works without needing an SSH password:

   Computer (OpenBSD netcat; `-N` closes the connection at end of file):

   ```sh
   nc -l -N HOST_IP 9100 < sf810-sysupgrade.bin
   ```

   Router:

   ```sh
   nc HOST_IP 9100 > /tmp/sf810-sysupgrade.bin
   ```

   Or with SSH, once a root password is set: `scp -O sf810-sysupgrade.bin root@ROUTER_IP:/tmp/`.

3. On the router, check the image and flash it:

   ```sh
   sha256sum /tmp/sf810-sysupgrade.bin      # compare with the reference build in openwrt-build.md
   sysupgrade -T /tmp/sf810-sysupgrade.bin  # test only
   sysupgrade -n -v /tmp/sf810-sysupgrade.bin
   ```

   `-n` discards the RAM-boot configuration. The router writes `firmware`, prints `Upgrade completed` and reboots. U-Boot then boots the image from flash (`## Booting image at bc050000 ...`, checksum OK).

`sf810-sysupgrade.bin` is `openwrt-ramips-mt76x8-edup_sf810-v11-squashfs-sysupgrade.bin` renamed.

## Option B: U-Boot menu option 2

U-Boot option 2 fetches a file over TFTP and writes it to the firmware partition at 0x50000.

1. Put the sysupgrade image in the TFTP root (see [backup-and-ram-boot.md](backup-and-ram-boot.md), step 2).
2. Power on, press `2` at `Please choose the operation`.
3. Answer the prompts with the router IP (`ROUTER_IP`), the TFTP server IP (`HOST_IP`) and the file name. See the address table in [backup-and-ram-boot.md](backup-and-ram-boot.md).
4. Wait for the write to finish and the board to boot.

The exact prompt wording of option 2 on this U-Boot has not been recorded yet.

## After the first flash boot

- **If the LAN is shared, keep the cable in WAN (or unplugged) on the first boot.** OpenWrt starts a DHCP server on LAN with `192.168.1.1`. On a direct cable to your computer this does not matter.
- **Wait about 2 minutes before making persistent changes.** The first boot formats the jffs2 overlay in the background. You will see `jffs2 not ready yet, using temporary tmpfs overlay`, and possibly `failed to sync jffs2 overlay` once; both are harmless on a fresh flash. Changes made before the overlay is ready may be lost.
- Set a root password (`passwd`) before connecting it to anything else.
- Wi-Fi is disabled by default; see the test tips in [openwrt-build.md](openwrt-build.md#test-tips).

Flash layout after flashing the reference image:

| Part | Size | Notes |
|---|---|---|
| `kernel` | 0x1de4a2 | lzma uImage |
| `rootfs` | 0x5d1b5e | squashfs |
| `rootfs_data` | 0x1a0000 (1.6 MB) | jffs2 overlay; about 1.4 MB free after first boot |

A reboot test passed: the board boots from flash unattended and settings persist.

## Rollback to stock

### With U-Boot working

Use U-Boot option 2 with the backed-up stock firmware partition, `mtd3.bin` (0x7b0000 bytes, from [backup-and-ram-boot.md](backup-and-ram-boot.md)):

1. Copy `mtd3.bin` into the TFTP directory and start the TFTP server ([backup-and-ram-boot.md](backup-and-ram-boot.md), step 2).
2. Power on with the serial console open and press `2` at `Please choose the operation`.
3. Give `ROUTER_IP`, `HOST_IP` and the file name `mtd3.bin`.
4. U-Boot writes it to 0x50000. The image starts with the stock uImage header, so the board then boots the stock firmware as before.

The `u-boot`, `u-boot-env` and `factory` partitions are never touched by OpenWrt, so restoring `firmware` alone returns the board to stock. (Not yet carried out on this board.)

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
