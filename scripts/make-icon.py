#!/usr/bin/env python3
"""Draw the 64x64 feed icon (a terminal prompt with a key-ish lock) as a PNG, no dependencies."""
import struct, sys, zlib
N = 64
S = 4                      # supersampling for anti-aliasing
W = N * S
px = [[(0, 0, 0, 0)] * W for _ in range(W)]

def inside_rounded(x, y, x0, y0, x1, y1, r):
    cx = min(max(x, x0 + r), x1 - r); cy = min(max(y, y0 + r), y1 - r)
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r and x0 <= x <= x1 and y0 <= y <= y1

def seg_dist(x, y, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
    return ((x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2) ** 0.5

green = (80, 220, 120, 255)
for y in range(W):
    for x in range(W):
        fx, fy = (x + 0.5) / S, (y + 0.5) / S
        c = (0, 0, 0, 0)
        if inside_rounded(fx, fy, 2, 2, 62, 62, 11):
            g = int(52 - 22 * fy / 64)            # dark slate, lighter at the top
            c = (g, g + 4, g + 10, 255)
            if fy < 13 and inside_rounded(fx, fy, 2, 2, 62, 62, 11):
                c = (70, 76, 88, 255)             # title bar
                for i, col in enumerate([(237, 106, 94), (244, 191, 79), (98, 197, 84)]):
                    if (fx - (11 + 8 * i)) ** 2 + (fy - 7.5) ** 2 <= 6.5:
                        c = col + (255,)
            # ">" chevron and "_" cursor
            if seg_dist(fx, fy, 13, 24, 25, 33) <= 2.6 or seg_dist(fx, fy, 25, 33, 13, 42) <= 2.6:
                c = green
            if 30 <= fx <= 46 and 40 <= fy <= 44.5:
                c = green
        px[y][x] = c

rows = []
for y in range(N):
    row = bytearray([0])
    for x in range(N):
        acc = [0, 0, 0, 0]
        for sy in range(S):
            for sx in range(S):
                r, g, b, a = px[y * S + sy][x * S + sx]
                acc[0] += r * a; acc[1] += g * a; acc[2] += b * a; acc[3] += a
        a = acc[3]
        row += bytes([acc[0] // a, acc[1] // a, acc[2] // a, a // (S * S)] if a else [0, 0, 0, 0])
    rows.append(bytes(row))

def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 6, 0, 0, 0)) \
    + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
