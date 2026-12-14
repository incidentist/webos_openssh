#!/bin/bash
# Serve dist/ as an ipkg feed on port 8000. On the TouchPad, add a feed with:
#   echo "src/gz binkonomics-local http://<mac-ip>:8000" > /media/cryptofs/apps/etc/ipkg/binkonomics-local.conf
cd "$(dirname "$0")/dist" && exec python3 -m http.server 8000
