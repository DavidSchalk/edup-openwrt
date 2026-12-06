# Serial console

| Setting | Value |
|---|---|
| Header | 4-pin, top left: GND / TXD / RXD / VCC |
| Level | 3.3 V |
| Baud | **57600** |
| Format | 8N1, no flow control |
| VCC | **Never connect** |

Any 3.3 V USB-UART adapter works: router TXD to adapter RX, router RXD to adapter TX, GND to GND. If you have no adapter, a Wemos D1 mini can stand in (below).

## Connecting to the header

On this unit, wires were soldered into the four header holes (no pin header fitted), then run to the adapter with jumper leads.

![Wires soldered to the UART header holes](img/serial-solder-wires.jpg)

*Wires soldered into the UART header holes at the edge of the board (legend `GND` / `TXD` / `RXD` next to them).*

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

![Wemos D1 mini wired to the router's UART header](img/serial-d1-mini-wiring.jpg)

*The D1 mini connected to the router's UART wires, powered and read over its micro-USB port.*

![D1 mini pins with the wires attached](img/serial-d1-mini-pins.jpg)

*Close-up of the D1 mini. One lead goes to the `RST` pin on the top row; the others go to pins on the bottom row (`G`, `RX`, `TX`). The wiring that worked is the table above: router TXD to `TX`, router RXD to `RX`, GND to `G`, `RST` to `G`.*

![Router open and running with serial and Ethernet attached](img/router-open-running.jpg)

*The router open and running during the work, with the serial leads and an Ethernet cable attached. The module label is covered with tape.*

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

To log to a file, use `screen -L`, or the scripts in [tools/](../tools/) (Python standard library only):

```sh
# read-only raw capture for 60 s, e.g. a full boot
python3 tools/cap.py /dev/cu.usbserial-XXXX 57600 60 boot.log

# start, then power on: catches the menu, enters the U-Boot CLI (4), runs printenv
python3 tools/uboot.py /dev/cu.usbserial-XXXX uboot.log 60

# send one command and print the output until the prompt (log appended to ./console.log)
python3 tools/send.py --device /dev/cu.usbserial-XXXX 'printenv' 5
```

On Linux the CH340 shows up as `/dev/ttyUSB0`; use `screen /dev/ttyUSB0 57600` or `picocom -b 57600 /dev/ttyUSB0`.

## Getting into U-Boot

Power the router on with the console open. U-Boot prints a menu ending in `Please choose the operation:` and waits `bootdelay` = 2 seconds. Press `4` repeatedly as soon as the menu appears to get the `MT7628 #` prompt ([tools/uboot.py](../tools/uboot.py) does this automatically). See [stock-firmware.md](stock-firmware.md) for the menu.

A full stock log: [stock-boot-log.txt](stock-boot-log.txt).
