#!/usr/bin/env python3
"""Send one command line over serial and print the output.

Sends COMMAND followed by CR, then prints what comes back until a prompt
matches or the timeout expires. Default prompt regex matches the U-Boot
prompt ("MT7628 # ") and an OpenWrt root shell ("root@...# " or "# ").
All received output is appended to a log file.

Used to drive U-Boot (setenv / tftpboot / bootm) and the RAM-booted OpenWrt
shell (md5sum, GPIO tests) from a script.

Usage:
    python3 send.py [--device DEV] [--baud 57600] [--log ./console.log] COMMAND TIMEOUT [PROMPT_REGEX]
Examples:
    python3 send.py --device /dev/cu.usbserial-XXXX 'printenv' 5
    python3 send.py --device /dev/cu.usbserial-XXXX 'tftpboot 0x80a00000 initramfs.bin' 60
    python3 send.py --device /dev/cu.usbserial-XXXX 'cat /proc/mtd' 5
"""
import argparse
import os
import re
import select
import sys
import termios
import time

BAUDS = {57600: termios.B57600, 115200: termios.B115200}
DEFAULT_PROMPT = r"(MT7628 # |root@[^:]*:[^#]*# |^# )\s*$"

p = argparse.ArgumentParser(description="Send one line over serial, print output until prompt or timeout.")
p.add_argument("--device", default=os.environ.get("SERIAL_DEV"), help="serial device (or set SERIAL_DEV)")
p.add_argument("--baud", type=int, default=57600, choices=sorted(BAUDS), help="baud rate (default 57600)")
p.add_argument("--log", default="./console.log", help="log file, appended (default ./console.log)")
p.add_argument("command", help="command line to send")
p.add_argument("timeout", type=float, help="seconds to wait for the prompt")
p.add_argument("prompt", nargs="?", default=DEFAULT_PROMPT, help="prompt regex (default: U-Boot or OpenWrt shell)")
args = p.parse_args()
if not args.device:
    p.error("give --device or set SERIAL_DEV")

cmd, tmo = args.command, args.timeout
prompt = re.compile(args.prompt.encode(), re.M)

fd = os.open(args.device, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
a = termios.tcgetattr(fd)
a[0] = 0; a[1] = 0; a[2] = termios.CS8 | termios.CREAD | termios.CLOCAL; a[3] = 0
a[4] = a[5] = BAUDS[args.baud]
termios.tcsetattr(fd, termios.TCSANOW, a)
log = open(args.log, "ab")

# Drain anything already buffered.
time.sleep(0.2)
try:
    while True:
        os.read(fd, 4096)
except (BlockingIOError, OSError):
    pass

# Type slowly; the U-Boot console drops characters if sent too fast.
for ch in cmd + "\r":
    os.write(fd, ch.encode()); time.sleep(0.03)

buf = b""; end = time.time() + tmo
while time.time() < end:
    r, _, _ = select.select([fd], [], [], 0.2)
    if r:
        try:
            d = os.read(fd, 4096)
        except BlockingIOError:
            continue
        buf += d; log.write(d); log.flush()
        if len(buf) > len(cmd) + 3 and prompt.search(buf[len(cmd):]):
            break
sys.stdout.write(buf.decode("latin-1").replace("\r", ""))
