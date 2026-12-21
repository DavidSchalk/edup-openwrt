# OpenWrt build environment (Debian trixie) used for the EDUP SF810 V11 build.
# Build:  docker build -t openwrt-builder:trixie \
#           --build-arg BUILDER_UID=$(id -u) --build-arg BUILDER_GID=$(id -g) openwrt/docker/
# The builder user gets your uid/gid so files in the bind-mounted tree stay yours.
FROM debian:trixie-slim
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential clang flex bison gawk gettext git libncurses-dev libssl-dev \
      python3 python3-dev python3-setuptools rsync swig unzip zlib1g-dev file wget curl \
      ca-certificates zstd xz-utils bzip2 patch perl time quilt libelf-dev ccache \
      procps less nano diffutils findutils bc cpio \
    && rm -rf /var/lib/apt/lists/*
ARG BUILDER_UID=1000
ARG BUILDER_GID=1000
RUN groupadd -g "${BUILDER_GID}" builder 2>/dev/null || true; \
    useradd -m -u "${BUILDER_UID}" -g "${BUILDER_GID}" -s /bin/bash builder
USER builder
WORKDIR /src
