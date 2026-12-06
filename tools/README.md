# tools/

The scripts used on the SF810_V11, cleaned up so the serial device, baud rate and addresses are arguments. The logic is unchanged from what was run.

| Script | Runs on | Purpose |
|---|---|---|
| [cap.py](cap.py) | computer | Raw read-only serial capture to a file for N seconds (boot log) |
| [uboot.py](uboot.py) | computer | Wait for the U-Boot menu, send `4` to enter the command line, run `printenv` |
| [send.py](send.py) | computer | Send one command line over serial, print output until a prompt or timeout, append to a log |
| [backup-mtd.sh](backup-mtd.sh) | both | Wrapper for the netcat flash backup (`router`, `host`, `verify` modes). The backup itself was done by hand with the same commands. |
| [gpio-snapshot.sh](gpio-snapshot.sh) | router | Export GPIOs and diff input values with a button released and held |
| [round.sh](round.sh) | router | One round of the LED binary search |

The Python scripts need only the standard library (`termios`, so macOS or Linux). Serial devices: `/dev/cu.usbserial-XXXX` on macOS, `/dev/ttyUSB0` on Linux.

Typical flow:

```sh
# boot log, read-only
python3 tools/cap.py /dev/cu.usbserial-XXXX 57600 60 boot.log

# U-Boot env (start the script, then power on the router)
python3 tools/uboot.py /dev/cu.usbserial-XXXX uboot.log 60

# drive U-Boot or the OpenWrt shell
export SERIAL_DEV=/dev/cu.usbserial-XXXX
python3 tools/send.py 'setenv ipaddr 192.168.10.250' 5
python3 tools/send.py 'cat /proc/mtd' 5
```

Getting the router-side scripts onto a RAM-booted OpenWrt: `scp -O tools/*.sh root@ROUTER_IP:/tmp/`, or paste them over the serial console.
