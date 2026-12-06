# TFTP RAM boot and full flash backup

This procedure boots a stock OpenWrt initramfs from RAM (nothing is written to flash) and uses it to dump all four flash partitions over the network.

It was done with OpenWrt **25.12.6**, image `mediatek_mt7628an-eval-board` initramfs, which has the same flash layout as this board. The outputs that show each step worked are in [findings.md](findings.md).

## Addresses used in this guide

| Placeholder | Meaning | Example |
|---|---|---|
| `HOST_IP` | Your computer: TFTP server and backup receiver | `192.168.10.1` |
| `ROUTER_IP` | The router (in U-Boot, then in the RAM-booted OpenWrt) | `192.168.10.250` |
| `TFTP_DIR` | Directory served by the TFTP server | e.g. `/srv/tftp` or `/private/tftpboot` |

**Recommended setup:** one Ethernet cable directly between your computer and the router's **LAN1** port, nothing else on that link. Give your computer a static `HOST_IP` (netmask 255.255.255.0) on that interface.

**Simplest path:** U-Boot's built-in defaults are `ipaddr 10.10.10.123` (router) and `serverip 10.10.10.3` (TFTP server). If you give your computer `10.10.10.3/24` on the direct cable, you can skip the `setenv` lines below. Everything else stays the same with `HOST_IP=10.10.10.3` and `ROUTER_IP=10.10.10.123`.

## 1. Get the initramfs

Download the OpenWrt 25.12.6 `ramips/mt76x8` initramfs for `mediatek_mt7628an-eval-board` (file name ends in `-initramfs-kernel.bin`) from downloads.openwrt.org and copy it into `TFTP_DIR`. The examples below call it `initramfs.bin`.

## 2. Run a TFTP server

Any TFTP server works. Pick one.

**dnsmasq (Linux), TFTP only** (`--port=0` turns DNS off; no `--dhcp-range` means no DHCP):

```sh
sudo dnsmasq --no-daemon --port=0 --enable-tftp --tftp-root=TFTP_DIR \
  --listen-address=HOST_IP --bind-interfaces
```

**tftpd-hpa (Debian/Ubuntu):**

```sh
sudo apt install tftpd-hpa
# set TFTP_DIRECTORY="TFTP_DIR" in /etc/default/tftpd-hpa, then:
sudo systemctl restart tftpd-hpa
```

**macOS built-in tftpd** (serves `/private/tftpboot`):

```sh
sudo cp initramfs.bin /private/tftpboot/
sudo chmod 644 /private/tftpboot/initramfs.bin
sudo launchctl load -F /System/Library/LaunchDaemons/tftp.plist
# when finished:
sudo launchctl unload -F /System/Library/LaunchDaemons/tftp.plist
```

**Optional: dnsmasq in a container** (Linux, host networking):

```sh
docker run --rm -it --network host -v TFTP_DIR:/tftp:ro alpine sh -c \
  'apk add --no-cache dnsmasq && dnsmasq --no-daemon --port=0 --enable-tftp \
   --tftp-root=/tftp --listen-address=HOST_IP --bind-interfaces --user=root'
```

Allow UDP port 69 through the computer's firewall.

## 3. Boot the initramfs from U-Boot

Open the serial console ([serial-console.md](serial-console.md)). Power on, press `4` repeatedly when `Please choose the operation` appears, then at `MT7628 #`:

```
setenv ipaddr ROUTER_IP
setenv serverip HOST_IP
tftpboot 0x80a00000 initramfs.bin
bootm 0x80a00000
```

With the example addresses:

```
setenv ipaddr 192.168.10.250
setenv serverip 192.168.10.1
tftpboot 0x80a00000 initramfs.bin
bootm 0x80a00000
```

Do **not** run `saveenv`. A successful transfer ends with `Bytes transferred = ...`; the 25.12.6 eval-board initramfs is 6008945 bytes and loads in a few seconds.

U-Boot menu option 1 does the same interactively (it prompts for the IPs and file name). [tools/send.py](../tools/send.py) can type these commands for you.

## 4. Give the RAM-booted OpenWrt an address

A fresh OpenWrt sets LAN to `192.168.1.1` and starts a DHCP server (dnsmasq) and odhcpd.

- **On a direct cable** this does not matter.
- **If the router shares a LAN with other devices**, unplug it first and stop the DHCP servers over serial before reconnecting, or it will hand out addresses on that LAN.

Over the serial console:

```sh
/etc/init.d/dnsmasq stop
/etc/init.d/odhcpd stop
uci set network.lan.ipaddr='ROUTER_IP'
uci set network.lan.netmask='255.255.255.0'
uci commit network
/etc/init.d/network restart
```

Everything lives in RAM and is gone at the next power cycle.

## 5. Dump the flash

Check the partitions:

```sh
cat /proc/mtd
```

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

For each partition N (0–3), first start a listener on the computer, then send from the router.

Computer (OpenBSD netcat: the macOS `nc`, or `netcat-openbsd` on Debian/Ubuntu):

```sh
nc -l -d HOST_IP 9000 > mtd0.bin
```

Router:

```sh
cat /dev/mtd0 | nc HOST_IP 9000
```

Repeat with ports 9001–9003 and `mtd1`–`mtd3`.

Use `-d` on the listener (do not read stdin). With `-N` instead, the socket closed after about 1 KB.

Verify on the computer (`md5 mtd*.bin` on macOS):

```sh
md5sum mtd0.bin mtd1.bin mtd2.bin mtd3.bin
```

All four must match the router's output. Then build the full 8 MB image:

```sh
cat mtd0.bin mtd1.bin mtd2.bin mtd3.bin > full-8M.bin
ls -l full-8M.bin   # must be 8388608 bytes
```

[tools/backup-mtd.sh](../tools/backup-mtd.sh) wraps these same commands (`host`, `router` and `verify` modes). On this board the backup was done by hand as shown above.

## 6. Store the backup safely

- Keep the dumps **local only**, with a checksum file, in at least two places. Never commit them: `mtd1` (Config) and `mtd3` (firmware) can contain the stock admin password and Wi-Fi credentials. This repo's `.gitignore` blocks `*.bin`, `*.img` and `backups/`.
- `mtd2.bin` (`factory`) is the one file you cannot recreate.

## Alternative: SOIC-8 clip

With a CH341A programmer and a SOIC-8 clip on the MX25L6433F (top left, next to R88), read the whole chip with the router unpowered:

```sh
flashrom -p ch341a_spi -r full-8M.bin
flashrom -p ch341a_spi -r full-8M-2.bin
cmp full-8M.bin full-8M-2.bin
```

Not tried on this board; the network method above was used instead. Check that your CH341A outputs 3.3 V on the data lines before clipping on.
