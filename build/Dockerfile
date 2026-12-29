# LineageOS 24 build container for the LG G7 ThinQ (g710ulm) port.
#
# Base + package set follow the proven ubuntu:24.04 environment from LineageOS
# community CI (lineageos4microg/docker-lineage-cicd). We trimmed it to what
# lineage-24.0 needs. We also add openjdk-17 as a system fallback. The build
# uses the prebuilt JDK shipped in the source tree as well.
#
# Runs under podman or docker. Sync and build need no privileged mode.
#   make image     # builds this image
#   make sync      # full repo init+sync inside a container from this image
#
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive \
    SRC_DIR=/src \
    USE_CCACHE=1 \
    CCACHE_MAXSIZE=100G \
    CCACHE_DIR=/srv/ccache \
    CCACHE_EXEC=/usr/bin/ccache

RUN apt-get update && apt-get install -y --no-install-recommends \
        bc bison build-essential ccache curl erofs-utils flex g++-multilib \
        gcc-multilib git git-lfs gnupg gperf imagemagick kmod protobuf-compiler \
        python3 python3-cryptography python-is-python3 python3-protobuf lib32readline-dev lib32z1-dev \
        libdw-dev libelf-dev libgnutls28-dev lz4 libsdl1.2-dev libssl-dev \
        libxml2 libxml2-utils lzop pngcrush rsync schedtool squashfs-tools \
        xsltproc xxd unzip zip zlib1g-dev openjdk-17-jdk-headless wget ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# repo tool
RUN curl -sL https://storage.googleapis.com/git-repo-downloads/repo > /usr/local/bin/repo \
    && chmod a+x /usr/local/bin/repo

# The source tree arrives as a bind mount from the host, under a different uid.
# This setting stops git from refusing mounted checkouts with its
# "dubious ownership" error.
RUN git config --system --add safe.directory '*'

COPY build/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

VOLUME ["/src", "/srv/ccache"]
WORKDIR /src
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
