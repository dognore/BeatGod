#!/usr/bin/env python3
"""Convert the simulator's ASCII PPM screenshots (P3) to PNG.

Standard library only - no pip install needed.
Usage:   python ppm2png.py *.ppm
         python ppm2png.py screen_boss.ppm --scale 2
"""
import glob
import struct
import sys
import zlib


def read_p3(path):
    with open(path) as fh:
        tokens = [t for line in fh for t in line.split("#")[0].split()]
    if tokens[0] != "P3":
        raise ValueError(f"{path}: not a P3 PPM")
    w, h, maxval = int(tokens[1]), int(tokens[2]), int(tokens[3])
    vals = tokens[4:]
    if len(vals) < w * h * 3:
        raise ValueError(f"{path}: file is incomplete ({len(vals) // 3} of {w * h} pixels) "
                         "- did the simulation finish?")
    scale = 255 / maxval
    px = bytes(int(int(v) * scale + 0.5) for v in vals[: w * h * 3])
    return w, h, px


def write_png(path, w, h, px, k=1):
    rows = []
    for y in range(h):
        line = px[y * w * 3:(y + 1) * w * 3]
        if k > 1:
            line = b"".join(line[i:i + 3] * k for i in range(0, len(line), 3))
        rows.extend([b"\x00" + line] * k)
    raw = b"".join(rows)

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data +
                struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n")
        fh.write(chunk(b"IHDR", struct.pack(">IIBBBBB", w * k, h * k, 8, 2, 0, 0, 0)))
        fh.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        fh.write(chunk(b"IEND", b""))


def main(argv):
    k = 1
    if "--scale" in argv:
        i = argv.index("--scale")
        k = int(argv[i + 1])
        argv = argv[:i] + argv[i + 2:]
    files = [f for a in argv for f in (glob.glob(a) or [a])]
    if not files:
        print(__doc__)
        return 1
    for f in files:
        w, h, px = read_p3(f)
        out = f.rsplit(".", 1)[0] + ".png"
        write_png(out, w, h, px, k)
        print(f"{f} -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
