# GPIO mapping

The button and LED GPIOs were found from the RAM-booted OpenWrt 25.12.6 eval-board initramfs (see [backup-and-ram-boot.md](backup-and-ram-boot.md)), by reading and driving GPIOs through sysfs while watching the board.

## Results

| Function | GPIO | Polarity | Pin group |
|---|---|---|---|
| Reset button | 38 | active low | `wdt` |
| LAN1 LED (D4) | 42 | active low | `p1led_an` |
| LAN2 LED (D5) | 41 | active low | `p2led_an` |
| 3G/4G LED (D6) | 37 | active low | `refclk` |
| WAN LED (D7) | 39 | active low | `p4led_an` |
| WIFI LED (D8) | none | n/a | probably `wled_an` (driven by the Wi-Fi block) |
| SYSTEM LED (D9) | unknown | unknown | unknown (not GPIO 1 alone) |
| POWER LED (D28) | none | n/a | hard-wired |
| LTE modem power/reset | unknown | unknown | unknown (modem stayed up during all tests) |

## sysfs numbering

On OpenWrt 25.12 (kernel 6.12) the MT7628 GPIO chip has base **512**, so SoC GPIO `n` is sysfs GPIO `512 + n`. Check with:

```sh
cat /sys/class/gpio/gpiochip*/base /sys/class/gpio/gpiochip*/ngpio
```

Exporting all GPIOs 0–46 through sysfs did not break the SPI flash or the serial console on this board; the `spi` and `uart0` pins were released afterwards. Still, avoid driving pins you have not identified for longer than needed.

## Helper functions

```sh
B=512
exp()   { [ -d /sys/class/gpio/gpio$((B+$1)) ] || echo $((B+$1)) > /sys/class/gpio/export; }
unexp() { echo $((B+$1)) > /sys/class/gpio/unexport; }
rd()    { echo in > /sys/class/gpio/gpio$((B+$1))/direction; cat /sys/class/gpio/gpio$((B+$1))/value; }
drv()   { echo out > /sys/class/gpio/gpio$((B+$1))/direction; echo $2 > /sys/class/gpio/gpio$((B+$1))/value; }
```

If an export fails with `Device or resource busy`, a driver owns that pin; leave it out of the candidate list.

## Finding the reset button: input diff

Take an input snapshot, then a second one while holding the button, and compare.

```sh
for n in $(seq 0 46); do exp $n 2>/dev/null; done
for n in $(seq 0 46); do echo "$n $(rd $n 2>/dev/null)"; done > /tmp/idle
# hold the reset button now
for n in $(seq 0 46); do echo "$n $(rd $n 2>/dev/null)"; done > /tmp/pressed
diff /tmp/idle /tmp/pressed
```

GPIO 38 read 1 idle and 0 pressed: active low.

## Finding the LEDs: binary search

Testing pins one at a time is slow. A binary search over the candidate list finds every LED's pin in six observations.

1. Make a list of candidate GPIOs (exported, not the button). Each pin gets an index `i` (0, 1, 2, ...) in that list. Five bits cover up to 32 candidates; add a round per extra bit if you have more.
2. **Round 0:** drive every candidate low and note which LEDs light. An LED that lights is active low (all LEDs here were).
3. **Rounds 1–5:** in round `r`, drive low only the pins whose index has bit `k = r-1` set, and drive the rest high. For each LED write down 1 if it is on, 0 if off.
4. For each LED, the five bits (round 1 = bit 0 ... round 5 = bit 4) give the list index of its pin.
5. Confirm each result individually.

```sh
PINS="..."   # space-separated candidate GPIO numbers, in a fixed order

all_low() { for p in $PINS; do drv $p 0; done; }

bit_round() {  # $1 = bit k (0..4): pins with index bit k set go low, others high
  i=0
  for p in $PINS; do
    if [ $(( (i >> $1) & 1 )) -eq 1 ]; then drv $p 0; else drv $p 1; fi
    i=$((i+1))
  done
}

all_low        # round 0: note which LEDs light (polarity)
bit_round 0    # round 1: note LEDs on/off
bit_round 1    # round 2
bit_round 2    # round 3
bit_round 3    # round 4
bit_round 4    # round 5
```

Example: an LED that is on in rounds 2 and 4 only has bits 1 and 3 set, so its pin is at index 0b01010 = 10 in `PINS`.

Confirm one pin:

```sh
drv 42 0; sleep 2; drv 42 1   # LAN1 LED on for 2 s, then off
```

Clean up:

```sh
for n in $(seq 0 46); do unexp $n 2>/dev/null; done
```

## What could not be found

- **WIFI LED (D8):** stayed in the same state whatever the GPIOs did. Most likely wired to the MT7628 `wled_an` pin, which the Wi-Fi driver controls. Leave the `wled_an` group as `wled` in the DTS.
- **SYSTEM LED (D9):** not found; GPIO 1 alone did not drive it. Not needed for the AP use case.
- **Modem power/reset:** no GPIO was observed to reset the modem.
