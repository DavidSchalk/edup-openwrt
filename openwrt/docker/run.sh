#!/bin/sh
# run.sh NAME "command"
#   Runs "command" in a detached container named owrt-NAME, with the OpenWrt
#   tree mounted at /src. Output goes to $LOG_DIR/NAME.log, which ends with a
#   line EXIT=<exit code>.
#
# Examples (from the directory that contains the openwrt/ tree):
#   openwrt/docker/run.sh feeds "./scripts/feeds update -a && ./scripts/feeds install -a"
#   openwrt/docker/run.sh defconfig "make defconfig"
#   openwrt/docker/run.sh build "make -j4 download && make -j3"
#   tail -f logs/build.log
#
# Settings (environment variables):
#   OPENWRT_DIR   OpenWrt source tree     (default: $PWD/openwrt)
#   LOG_DIR       log directory           (default: $PWD/logs)
#   CCACHE_DIR    ccache directory        (default: $PWD/ccache)
#   IMAGE         builder image tag       (default: openwrt-builder:trixie)
#   MEMORY        container memory cap    (default: 4500m)
#   MEMORY_SWAP   memory + swap cap       (default: 6g)
set -e
[ -n "$1" ] && [ -n "$2" ] || { echo "usage: run.sh NAME \"command\"" >&2; exit 1; }

OPENWRT_DIR=${OPENWRT_DIR:-$PWD/openwrt}
LOG_DIR=${LOG_DIR:-$PWD/logs}
CCACHE_DIR=${CCACHE_DIR:-$PWD/ccache}
IMAGE=${IMAGE:-openwrt-builder:trixie}
MEMORY=${MEMORY:-4500m}
MEMORY_SWAP=${MEMORY_SWAP:-6g}

mkdir -p "$LOG_DIR" "$CCACHE_DIR"
docker rm -f "owrt-$1" >/dev/null 2>&1 || true
docker run -d --name "owrt-$1" --user "$(id -u):$(id -g)" --memory "$MEMORY" --memory-swap "$MEMORY_SWAP" \
  -v "$OPENWRT_DIR":/src \
  -v "$CCACHE_DIR":/home/builder/.ccache \
  -v "$LOG_DIR":/logs \
  -w /src "$IMAGE" bash -c "( $2 ) > /logs/$1.log 2>&1; echo EXIT=\$? >> /logs/$1.log" >/dev/null
echo "started owrt-$1; log: $LOG_DIR/$1.log"
