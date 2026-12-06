# Serial console

| Setting | Value |
|---|---|
| Header | 4-pin, top left: GND / TXD / RXD / VCC |
| Level | 3.3 V |
| Baud | **57600** |
| Format | 8N1, no flow control |
| VCC | **Never connect** |

Any 3.3 V USB-UART adapter works: router TXD to adapter RX, router RXD to adapter TX, GND to GND. If you have no adapter, a Wemos D1 mini can stand in (below).

## Using a Wemos D1 mini as a USB-UART adapter

A Wemos D1 mini (ESP8266 with a CH340 USB-serial chip) works as a 3.3 V USB-serial bridge if the ESP8266 is held in reset. With the ESP in reset its UART pins go high-impedance, and the board's `TX`/`RX` pins connect straight to the CH340.

### Wiring

| Router header | D1 mini pin |
|---|---|
| TXD | `TX` |
| RXD | `RX` |
| GND | `G` |
| VCC | not connected |
| (none) | `RST` wired to `G` |

TX to TX is correct here. The D1 mini labels its pins from the ESP8266's point of view: the pin marked `TX` is the ESP's transmit, which is wired to the CH340's receive line. With the ESP held in reset, that pin is the CH340's RX input.

### Pitfalls seen

| Symptom | Cause | Fix |
|---|---|---|
| No `/dev/cu.usbserial-*` appears on macOS | Charge-only micro-USB cable | Use a data cable |
| Garbage starting with `rl…`, or the D1's own sketch output | `RST` to `G` not making firm contact, so the ESP boots (its boot ROM prints at 74880 baud) | Make the RST-GND connection solid |
| Garbage made of repeating byte pairs | Wrong baud (115200) | Use 57600 |

## Capturing on macOS

The adapter appears as `/dev/cu.usbserial-XXXX`.

```sh
ls /dev/cu.usbserial-*
screen /dev/cu.usbserial-XXXX 57600
```

Quit `screen` with `Ctrl-a` then `k`, then `y`.

To log to a file, either use `screen -L` or a small Python script:

```python
#!/usr/bin/env python3
# Usage: python3 capture.py /dev/cu.usbserial-XXXX boot.log
import os, sys, termios, tty, select

dev, out = sys.argv[1], sys.argv[2]
fd = os.open(dev, os.O_RDWR | os.O_NOCTTY)
attrs = termios.tcgetattr(fd)
tty.setraw(fd)
attrs = termios.tcgetattr(fd)
attrs[4] = attrs[5] = termios.B57600  # ispeed, ospeed
attrs[2] &= ~(termios.PARENB | termios.CSTOPB | termios.CSIZE | termios.CRTSCTS)
attrs[2] |= termios.CS8 | termios.CLOCAL | termios.CREAD
termios.tcsetattr(fd, termios.TCSANOW, attrs)

with open(out, "ab") as f:
    while True:
        r, _, _ = select.select([fd], [], [], 1.0)
        if r:
            data = os.read(fd, 4096)
            f.write(data); f.flush()
            sys.stdout.buffer.write(data); sys.stdout.flush()
```

On Linux the CH340 shows up as `/dev/ttyUSB0`; use `screen /dev/ttyUSB0 57600` or `picocom -b 57600 /dev/ttyUSB0`.

## Getting into U-Boot

Power the router on with the console open. U-Boot prints a menu ending in `Please choose the operation:` and waits `bootdelay` = 2 seconds. Press `4` repeatedly as soon as the menu appears to get the `MT7628 #` prompt. See [stock-firmware.md](stock-firmware.md) for the menu.

A full stock log: [stock-boot-log.txt](stock-boot-log.txt).
