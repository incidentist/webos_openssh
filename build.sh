#!/bin/bash
# Build OpenSSH for the HP TouchPad and package it as an .ipk, in the webos-pdk Docker image.
# Usage: ./build.sh            -> dist/com.binkonomics.openssh_<ver>_armv7.ipk and dist/Packages(.gz)
set -euo pipefail
cd "$(dirname "$0")"
source ./versions.sh
mkdir -p build/src dist
for url in "https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-$OPENSSH_VERSION.tar.gz" \
           "https://zlib.net/fossils/zlib-$ZLIB_VERSION.tar.gz"; do
  f=build/src/$(basename "$url"); [ -f "$f" ] || curl --fail --location --silent --show-error --output "$f" "$url"
done
docker run --rm --env REBUILD="${REBUILD:-}" --volume "$PWD":/w webos-pdk:linaro-4.9.4 /w/scripts/container-build.sh
