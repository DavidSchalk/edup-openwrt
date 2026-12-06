# TFTP RAM boot and full flash backup

This procedure boots a stock OpenWrt initramfs from RAM (nothing is written to flash) and uses it to dump all four flash partitions over the network.

It was done with OpenWrt **25.12.6**, image `mediatek_mt7628an-eval-board` initramfs, which has the same flash layout as this board.

## Lab setup used

| Item | Value |
|---|---|
| TFTP / backup host | Linux box at `192.168.50.1` |
| Router IP in U-Boot | `192.168.50.250` |
| Router port | LAN1 (switch port 2) |
| Serial | 57600 8N1, see [serial-console.md](serial-console.md) |

Any free addresses on your own subnet work. U-Boot's defaults are `ipaddr 10.10.10.123` and `serverip 10.10.10.3` if you prefer to put the host on that subnet instead.

## 1. Get the initramfs

Download the OpenWrt 25.12.6 `ramips/mt76x8` initramfs for `mediatek_mt7628an-eval-board` (file name ends in `-initramfs-kernel.bin`) from downloads.openwrt.org and put it in the TFTP root. The examples below call it `eval.bin`.

## 2. Run a throwaway TFTP server

dnsmasq with DHCP and DNS off (`--port=0` disables DNS; no `--dhcp-range` means no DHCP):

```sh
mkdir -p /srv/tftp && cp eval.bin /srv/tftp/
sudo dnsmasq --no-daemon --port=0 --enable-tftp --tftp-root=/srv/tftp \
  --listen-address=192.168.50.1 --bind-interfaces
```

Without sudo, run it in a container on the host network:

```sh
docker run --rm -it --network host --cap-add NET_ADMIN \
  -v /srv/tftp:/srv/tftp:ro alpine sh -c \
  'apk add --no-cache dnsmasq && dnsmasq --no-daemon --port=0 --enable-tftp \
   --tftp-root=/srv/tftp --listen-address=192.168.50.1 --bind-interfaces --user=root'
```

## 3. Boot the initramfs from U-Boot

Cable router LAN1 to the network with the TFTP host. Power on, press `4` repeatedly when `Please choose the operation` appears, then at `MT7628 #`:

```
setenv ipaddr 192.168.50.250
setenv serverip 192.168.50.1
tftpboot 0x80a00000 eval.bin
bootm 0x80a00000
```

Do **not** run `saveenv`. The 6008945-byte image transferred in a few seconds.

U-Boot menu option 1 does the same thing interactively (it prompts for the IPs and file name).

## 4. Before reconnecting to a shared LAN

A fresh OpenWrt sets LAN to `192.168.1.1` and runs a DHCP server. If the router shares a network with other devices, **unplug the cable first**, then over serial:

```sh
/etc/init.d/dnsmasq stop;  /etc/init.d/dnsmasq disable
/etc/init.d/odhcpd stop;   /etc/init.d/odhcpd disable
uci set network.lan.ipaddr='192.168.50.250'
uci set network.lan.netmask='255.255.255.0'
uci commit network
/etc/init.d/network restart
```

Pick an IP that is free on your subnet. Then reconnect the cable. Everything here lives in RAM and is gone at the next power cycle.

## 5. Dump the flash

Check the partitions:

```sh
cat /proc/mtd
```

Expected:

| mtd | Name | Size |
|---|---|---|
| mtd0 | `u-boot` | 0x30000 |
| mtd1 | `u-boot-env` | 0x10000 |
| mtd2 | `factory` | 0x10000 |
| mtd3 | `firmware` | 0x7b0000 |

On the router, note the checksums:

```sh
md5sum /dev/mtd0 /dev/mtd1 /dev/mtd2 /dev/mtd3
```

For each partition N (0–3), first start a listener on the host, then send from the router.

Host (OpenBSD netcat, as shipped on Debian/Ubuntu as `netcat-openbsd`):

```sh
nc -l -d 192.168.50.1 9000 > mtd0.bin
```

Router:

```sh
cat /dev/mtd0 | nc 192.168.50.1 9000
```

Repeat with ports 9001–9003 and `mtd1`–`mtd3`.

Use `-d` on the host listener (do not read stdin). Using `-N` instead closed the socket after about 1 KB.

Verify on the host:

```sh
md5sum mtd0.bin mtd1.bin mtd2.bin mtd3.bin
```

All four must match the router's output. Then build a full 8 MB image:

```sh
cat mtd0.bin mtd1.bin mtd2.bin mtd3.bin > full-8M.bin
ls -l full-8M.bin   # must be 8388608 bytes
```

## 6. Store the backup safely

- Keep the dumps **local only**. Never commit them: `mtd1` (Config) and `mtd3` (firmware) can contain the stock admin password and Wi-Fi credentials. This repo's `.gitignore` blocks `*.bin`, `*.img` and `backups/`.
- The author keeps them, with a `SHA256SUMS` file, on the lab Linux box and on a workstation outside any git repo.
- `mtd2.bin` (`factory`) is the one file you cannot recreate. Keep at least two copies.

## Alternative: SOIC-8 clip

With a CH341A programmer and a SOIC-8 clip on the MX25L6433F (top left, next to R88), read the whole chip with the router unpowered:

```sh
flashrom -p ch341a_spi -r full-8M.bin
flashrom -p ch341a_spi -r full-8M-2.bin
cmp full-8M.bin full-8M-2.bin
```

Not tried on this board; the network method above was used instead. Check that your CH341A outputs 3.3 V on the data lines before clipping on.
