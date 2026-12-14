#!/usr/bin/env python3
"""Write a Debian-style ar archive (member names without GNU's trailing '/', which ipkg expects)."""
import os, sys, time
out, members = sys.argv[1], sys.argv[2:]
with open(out, "wb") as f:
    f.write(b"!<arch>\n")
    for path in members:
        data = open(path, "rb").read()
        name = os.path.basename(path)
        assert len(name) <= 16, name
        hdr = f"{name:<16}{int(time.time()):<12}{0:<6}{0:<6}{0o100644:<8o}{len(data):<10}`\n"
        f.write(hdr.encode("ascii"))
        f.write(data)
        if len(data) % 2:
            f.write(b"\n")
