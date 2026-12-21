# GPIO mapping

The button and LED GPIOs were found from the RAM-booted OpenWrt 25.12.6 eval-board initramfs (see [backup-and-ram-boot.md](backup-and-ram-boot.md)), by reading and driving GPIOs through sysfs while watching the board. The raw observations and the decode are in [findings.md](findings.md#gpio-reset-button).

## Results

| Function | GPIO | Polarity | Pin group |
|---|---|---|---|
| Reset button | 38 | active low | `wdt` |
| LAN1 LED (D4) | 42 | active low | `p1led_an` |
| LAN2 LED (D5) | 41 | active low | `p2led_an` |
| 3G/4G LED (D6) | 37 | active low | `refclk` |
| WAN LED (D7) | 39 | active low | `p4led_an` |
| WIFI LED (D8) | none | n/a | `wled_an` (driven by the Wi-Fi block; verified later under mt76) |
| SYSTEM LED (D9) | unknown | unknown | unknown |
| POWER LED (D28) | none | n/a | hard-wired |
| LTE modem power/reset | unknown | unknown | unknown (modem stayed up during all tests) |

## sysfs numbering

On OpenWrt 25.12 (kernel 6.12) the MT7628 GPIO chip has base **512**, so SoC GPIO `n` is sysfs GPIO `512 + n`. Check with:

```sh
cat /sys/class/gpio/gpiochip*/base /sys/class/gpio/gpiochip*/ngpio
```

Exporting all GPIOs 0–46 through sysfs did not break the SPI flash or the serial console on this board. GPIOs 6–10 and 12–13 (SPI / CS1 and UART0) were unexported again and never driven.

Copy the router-side scripts over first: `scp -O tools/gpio-snapshot.sh tools/round.sh root@ROUTER_IP:/tmp/` (or paste them over serial).

## Finding the reset button: input diff

[tools/gpio-snapshot.sh](../tools/gpio-snapshot.sh) exports the GPIOs, saves all input values, then reads them again while you hold the button and prints what changed.

```sh
sh /tmp/gpio-snapshot.sh export
sh /tmp/gpio-snapshot.sh snap      # button released
# hold the reset button, then:
sh /tmp/gpio-snapshot.sh diff
```

Result on this board: `CHANGED 38=0`. GPIO 38 reads 1 when released and 0 when pressed: active low.

## Finding the LEDs: binary search

Testing pins one at a time is slow. A binary search over a candidate list finds every LED's pin in six observations. [tools/round.sh](../tools/round.sh) sets one round.

1. Make a fixed-order list of candidate GPIOs. Each pin gets an index (0, 1, 2, ...). Five bit-rounds cover up to 32 candidates. The list used here had 30 pins: `0 1 2 3 4 5 11 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 37 39 40 41 42 43 44`. It leaves out the SPI/UART0 pins, the reset button (38), 30–36, 45 and 46.
2. **Round 0** (`sh /tmp/round.sh 0`): every candidate low. An LED that lights is active low.
3. **Rounds 1–5** (`sh /tmp/round.sh 1` ... `5`): in round `r`, the pins whose index has bit `r-1` set go low, the rest go high. For each LED write down 1 if lit, 0 if dark.
4. For each LED, the five bits (round 1 = bit 0 ... round 5 = bit 4) are the list index of its pin.
5. Confirm each result by driving only those pins low.

Example: LAN1 was lit in rounds 1, 2, 4 and 5 and dark in round 3. Bits 0, 1, 3, 4 = 0b11011 = 27. Index 27 in the list is GPIO 42. The full table is in [findings.md](findings.md#leds-binary-search).

An LED that is lit in every round, including when its own bit is 0, is not driven by any candidate (WIFI here). A decode can also point at the wrong pin if the LED is not a plain GPIO LED, so always confirm.

Confirm one pin by hand:

```sh
echo out > /sys/class/gpio/gpio554/direction   # 554 = 512 + 42
echo 0 > /sys/class/gpio/gpio554/value         # LAN1 LED on
echo 1 > /sys/class/gpio/gpio554/value         # off
```

Clean up:

```sh
sh /tmp/gpio-snapshot.sh release
```

## What could not be found

- **WIFI LED (D8):** lit in every round, whatever the GPIOs did. It is wired to the MT7628 `wled_an` pin, which the Wi-Fi driver controls: with the custom image it blinks with Wi-Fi traffic. Leave the `wled_an` group as `wled` in the DTS.
- **SYSTEM LED (D9):** the rounds decode to index 1 (GPIO 1), but GPIO 1 low on its own, or blinking, had no effect. Driving GPIOs 30–36, 45 and 46 low did not light it either. Unknown.
- **Modem power/reset:** no GPIO was seen to reset the modem.
