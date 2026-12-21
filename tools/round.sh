#!/bin/sh
# round.sh - one round of the LED binary search. Run ON THE ROUTER (OpenWrt,
# kernel 6.12: sysfs GPIO n = 512 + n). Export the candidate GPIOs first
# (see gpio-snapshot.sh).
#
# Usage: sh round.sh N
#   N=0     all candidates low (LEDs here are active low, so all their LEDs light)
#   N=1..5  candidates whose list index has bit (N-1) set go low, the rest high
#
# After each round, write down which LEDs are lit. An LED's pin is at the list
# index whose bits are the rounds (1..5 = bit 0..4) in which that LED was lit.
# See docs/gpio-mapping.md and docs/findings.md for the decode.
#
# Override the candidate list with: CANDIDATES="..." sh round.sh N
# (keep the order fixed across all rounds). Five rounds cover 32 candidates.
#
# Default: the list used on the SF810_V11 (indices 0..29). It leaves out
# 6-10 and 12-13 (SPI / CS1 and UART0), 30-36, 38 (reset button), 45 and 46.

C=${CANDIDATES:-"0 1 2 3 4 5 11 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 37 39 40 41 42 43 44"}

case "$1" in
	[0-5]) ;;
	*) echo "usage: sh round.sh N   (N = 0..5)" >&2; exit 1 ;;
esac

n=0; for p in $C; do
  g=/sys/class/gpio/gpio$((512+p))
  if [ "$1" = 0 ]; then v=0; else v=$(( (n >> ($1-1)) & 1 ? 0 : 1 )); fi
  echo out > $g/direction; echo $v > $g/value; n=$((n+1))
done; echo ROUND$1-SET
