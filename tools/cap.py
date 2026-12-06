#!/usr/bin/env python3
"""Raw serial capture to a file for a fixed number of seconds.

Used to capture the stock boot log of the SF810_V11 (57600 8N1). Opens the
port read-only, so it never sends anything to the router.

Usage:
    python3 cap.py DEVICE BAUD SECONDS OUTFILE
Example:
    python3 cap.py /dev/cu.usbserial-XXXX 57600 60 boot.log
"""
import argparse
import os
import select
import termios
import time

BAUDS = {57600: termios.B57600, 115200: termios.B115200}

p = argparse.ArgumentParser(description="Raw serial capture to a file.")
p.add_argument("device", help="serial device, e.g. /dev/cu.usbserial-XXXX or /dev/ttyUSB0")
p.add_argument("baud", type=int, choices=sorted(BAUDS), help="baud rate (the router uses 57600)")
p.add_argument("seconds", type=int, help="how long to capture")
p.add_argument("out", help="output file (overwritten)")
args = p.parse_args()

fd = os.open(args.device, os.O_RDONLY | os.O_NOCTTY | os.O_NONBLOCK)
a = termios.tcgetattr(fd)
a[0] = 0; a[1] = 0; a[2] = termios.CS8 | termios.CREAD | termios.CLOCAL; a[3] = 0
a[4] = a[5] = BAUDS[args.baud]
termios.tcsetattr(fd, termios.TCSANOW, a)

end = time.time() + args.seconds
with open(args.out, "wb") as f:
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.5)
        if r:
            try:
                d = os.read(fd, 4096)
            except BlockingIOError:
                continue
            f.write(d); f.flush()
print("bytes", os.path.getsize(args.out))
