#!/bin/sh
# backup-mtd.sh - dump mtd0..mtd3 from a RAM-booted OpenWrt to a computer over netcat.
#
# On the SF810_V11 this procedure was run BY HAND, one partition at a time, with
# exactly the commands below. This script is only a convenience wrapper around
# them. See docs/backup-and-ram-boot.md.
#
# Partition N goes over TCP port 900N (9000..9003).
#
# 1. On the computer (HOST_IP = the computer's address on the link to the router):
#      sh backup-mtd.sh host HOST_IP [OUTDIR]
#    It listens for each partition in turn:  nc -l -d HOST_IP 900N > mtdN.bin
#    Needs OpenBSD netcat (macOS nc, Debian/Ubuntu netcat-openbsd). Use -d,
#    not -N: with -N the socket closed after about 1 KB.
#
# 2. On the router (copy this script to /tmp, or paste the commands):
#      sh backup-mtd.sh router HOST_IP
#    It prints md5sum of each partition, then sends: cat /dev/mtdN | nc HOST_IP 900N
#
# 3. Back on the computer, compare the md5 lines (the host step prints its own),
#    or save the router's md5sum output to a file and run:
#      sh backup-mtd.sh verify router-md5.txt [OUTDIR]
#    When all four match it builds full-8M.bin = mtd0..mtd3 concatenated (8388608 bytes).
#
# Never commit the .bin files: Config and firmware can contain credentials.

set -e
MODE=$1; ARG=$2

md5_of() { if command -v md5sum >/dev/null 2>&1; then md5sum "$1" | cut -d' ' -f1; else md5 -q "$1"; fi; }

case "$MODE" in
router)
	[ -n "$ARG" ] || { echo "usage: sh backup-mtd.sh router HOST_IP" >&2; exit 1; }
	cat /proc/mtd
	md5sum /dev/mtd0 /dev/mtd1 /dev/mtd2 /dev/mtd3 | tee /tmp/mtd.md5
	for N in 0 1 2 3; do
		echo "sending mtd$N to $ARG:900$N"
		cat /dev/mtd$N | nc "$ARG" 900$N
		sleep 2   # give the host time to start the next listener
	done
	echo "done; md5 list in /tmp/mtd.md5"
	;;
host)
	[ -n "$ARG" ] || { echo "usage: sh backup-mtd.sh host HOST_IP [OUTDIR]" >&2; exit 1; }
	OUT=${3:-.}; mkdir -p "$OUT"
	for N in 0 1 2 3; do
		echo "listening on $ARG:900$N for mtd$N ..."
		nc -l -d "$ARG" 900$N > "$OUT/mtd$N.bin"
		echo "mtd$N: $(wc -c < "$OUT/mtd$N.bin" | tr -d " ") bytes, md5 $(md5_of "$OUT/mtd$N.bin")"
	done
	;;
verify)
	[ -f "$ARG" ] || { echo "usage: sh backup-mtd.sh verify ROUTER_MD5_FILE [OUTDIR]" >&2; exit 1; }
	OUT=${3:-.}; ok=1
	for N in 0 1 2 3; do
		want=$(grep "/dev/mtd$N\$" "$ARG" | cut -d' ' -f1 || true)
		have=$(md5_of "$OUT/mtd$N.bin")
		if [ -n "$want" ] && [ "$want" = "$have" ]; then echo "mtd$N OK"; else echo "mtd$N MISMATCH (router $want, host $have)"; ok=0; fi
	done
	[ $ok = 1 ] || { echo "not building full image" >&2; exit 1; }
	cat "$OUT/mtd0.bin" "$OUT/mtd1.bin" "$OUT/mtd2.bin" "$OUT/mtd3.bin" > "$OUT/full-8M.bin"
	echo "full-8M.bin: $(wc -c < "$OUT/full-8M.bin" | tr -d " ") bytes (expect 8388608)"
	;;
*)
	echo "usage: sh backup-mtd.sh host HOST_IP [OUTDIR] | router HOST_IP | verify ROUTER_MD5_FILE [OUTDIR]" >&2; exit 1 ;;
esac
