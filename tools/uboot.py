#!/usr/bin/env python3
"""Catch the U-Boot menu, enter the U-Boot command line and run printenv.

Start this script, then power on the router. It waits for
"Please choose the operation", sends "4" six times (menu option 4 = U-Boot
command line), waits for the "MT7628 #" prompt, then sends "printenv".
Everything received is written to OUTFILE. printenv is read-only; the script
never writes to flash.

Usage:
    python3 uboot.py DEVICE OUTFILE SECONDS [--baud 57600]
Example:
    python3 uboot.py /dev/cu.usbserial-XXXX uboot.log 60
"""
import argparse
import os
import select
import termios
import time

BAUDS = {57600: termios.B57600, 115200: termios.B115200}

p = argparse.ArgumentParser(description="Enter U-Boot CLI (option 4) and run printenv.")
p.add_argument("device", help="serial device, e.g. /dev/cu.usbserial-XXXX or /dev/ttyUSB0")
p.add_argument("out", help="log file (overwritten)")
p.add_argument("seconds", type=int, help="overall timeout; power the router on within this time")
p.add_argument("--baud", type=int, default=57600, choices=sorted(BAUDS), help="baud rate (default 57600)")
args = p.parse_args()

fd = os.open(args.device, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
a = termios.tcgetattr(fd)
a[0] = 0; a[1] = 0; a[2] = termios.CS8 | termios.CREAD | termios.CLOCAL; a[3] = 0
a[4] = a[5] = BAUDS[args.baud]
termios.tcsetattr(fd, termios.TCSANOW, a)


def send(s):
    for ch in s:
        os.write(fd, ch.encode()); time.sleep(0.05)


buf = b""; stage = 0; end = time.time() + args.seconds
with open(args.out, "wb") as f:
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.2)
        if r:
            try:
                d = os.read(fd, 4096)
            except BlockingIOError:
                d = b""
            f.write(d); f.flush(); buf += d
        if stage == 0 and b"Please choose the operation" in buf:
            for _ in range(6):
                send("4"); time.sleep(0.2)
            stage = 1; t1 = time.time()
        elif stage == 1 and (b"MT7628 #" in buf or b"# " in buf[-200:]) and time.time() - t1 > 1:
            send("\r"); time.sleep(0.5); send("printenv\r"); stage = 2; t2 = time.time()
        elif stage == 2 and time.time() - t2 > 3:
            print("done: printenv sent"); break
print("stage", stage, "bytes", len(buf))
