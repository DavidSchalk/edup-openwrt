#!/bin/sh
# gpio-snapshot.sh - find a button's GPIO by diffing input values.
# Run ON THE ROUTER (OpenWrt, kernel 6.12: sysfs GPIO n = 512 + n).
#
# Usage:
#   sh gpio-snapshot.sh export    # export GPIO 0..46, release 6-10 and 12-13 (SPI / CS1, UART0)
#   sh gpio-snapshot.sh snap      # button released: save all input values to /tmp/s0
#   sh gpio-snapshot.sh diff      # button HELD: read again, print pins that changed
#   sh gpio-snapshot.sh release   # unexport everything again
#
# Output of "diff" is one line per changed pin: CHANGED <gpio>=<new value>
# On the SF810_V11 holding reset gave: CHANGED 38=0  (reset = GPIO 38, active low)
#
# Exporting all of 0..46 did not disturb the SPI flash or the serial console on
# this board, but the SPI and UART0 pins are released straight away so they are
# never switched to inputs.

BASE=512
LAST=46
SKIP=" 6 7 8 9 10 12 13 "

pins() { n=0; while [ $n -le $LAST ]; do case "$SKIP" in *" $n "*) ;; *) echo $n ;; esac; n=$((n+1)); done; }

read_all() {
	for n in $(pins); do
		g=/sys/class/gpio/gpio$((BASE+n))
		[ -d $g ] || continue
		echo in > $g/direction 2>/dev/null
		echo "$n=$(cat $g/value 2>/dev/null)"
	done
}

case "$1" in
export)
	n=0; while [ $n -le $LAST ]; do
		[ -d /sys/class/gpio/gpio$((BASE+n)) ] || echo $((BASE+n)) > /sys/class/gpio/export 2>/dev/null
		n=$((n+1))
	done
	for n in $SKIP; do echo $((BASE+n)) > /sys/class/gpio/unexport 2>/dev/null; done
	ls -d /sys/class/gpio/gpio* | wc -l | sed 's/^/exported: /'
	;;
snap)
	read_all > /tmp/s0
	echo "saved $(wc -l < /tmp/s0) values to /tmp/s0"
	;;
diff)
	[ -f /tmp/s0 ] || { echo "run 'snap' first" >&2; exit 1; }
	read_all > /tmp/s1
	while IFS='=' read -r n v; do
		v0=$(grep "^$n=" /tmp/s0 | cut -d= -f2)
		[ "$v" != "$v0" ] && echo "CHANGED $n=$v"
	done < /tmp/s1
	;;
release)
	n=0; while [ $n -le $LAST ]; do
		echo $((BASE+n)) > /sys/class/gpio/unexport 2>/dev/null
		n=$((n+1))
	done
	;;
*)
	echo "usage: sh gpio-snapshot.sh export|snap|diff|release" >&2; exit 1 ;;
esac
