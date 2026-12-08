#!/usr/bin/env python3
"""Turn video_frames.hex (from tb_video) into gameplay.gif (+ .mp4 if ffmpeg exists).

Standard library only. Usage:
    python frames2gif.py video_frames.hex
    python frames2gif.py video_frames.hex --fps 10 --scale 2
Options:
    --fps N     playback speed (default 10 = real speed with FPB = 6)
    --scale N   enlarge pixels N times (default 2 -> 640x480)
    --out NAME  output name without extension (default gameplay)
"""
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib

W, H = 320, 240


def load_frames(path):
    with open(path) as fh:
        rows = [ln.strip() for ln in fh if ln.strip()]
    n = len(rows) // H
    if n == 0:
        raise SystemExit("No complete frames found - did the simulation run to the end?")
    frames = []
    for f in range(n):
        idx = []
        for r in rows[f * H:(f + 1) * H]:
            r = r.rjust(W * 3, "0")[-W * 3:]
            idx.extend(int(r[i:i + 3], 16) for i in range(0, W * 3, 3))
        frames.append(idx)                      # 12-bit colours, row-major
    return frames


def scale_frame(px, k):
    if k == 1:
        return px
    out = []
    for y in range(H):
        line = px[y * W:(y + 1) * W]
        wide = [c for c in line for _ in range(k)]
        for _ in range(k):
            out.extend(wide)
    return out


# ---------------- GIF writer (LZW, no dependencies) ----------------
def lzw(indices, min_code=8):
    clear, eoi = 1 << min_code, (1 << min_code) + 1
    out = bytearray()
    bitbuf = nbits = 0

    def emit(code, size):
        nonlocal bitbuf, nbits
        bitbuf |= code << nbits
        nbits += size
        while nbits >= 8:
            out.append(bitbuf & 0xFF)
            bitbuf >>= 8
            nbits -= 8

    size = min_code + 1
    table = {(i,): i for i in range(clear)}
    nxt = eoi + 1
    emit(clear, size)
    w = (indices[0],)
    for c in indices[1:]:
        wc = w + (c,)
        if wc in table:
            w = wc
            continue
        emit(table[w], size)
        if nxt < 4096:
            table[wc] = nxt
            nxt += 1
            if nxt > (1 << size) and size < 12:
                size += 1
        else:
            emit(clear, size)
            table = {(i,): i for i in range(clear)}
            nxt, size = eoi + 1, min_code + 1
        w = (c,)
    emit(table[w], size)
    emit(eoi, size)
    if nbits:
        out.append(bitbuf & 0xFF)
    return bytes(out)


def write_gif(path, frames, w, h, fps):
    colours = sorted({c for f in frames for c in f})
    if len(colours) > 256:                       # fold 12-bit -> 3-3-2 if needed
        fold = lambda c: ((c >> 9) << 5) | (((c >> 5) & 7) << 2) | ((c >> 2) & 3)
        frames = [[fold(c) for c in f] for f in frames]
        colours = sorted({c for f in frames for c in f})
        to_rgb = lambda c: ((c >> 5) * 36, ((c >> 2) & 7) * 36, (c & 3) * 85)
    else:
        to_rgb = lambda c: ((c >> 8) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17)
    pal = {c: i for i, c in enumerate(colours)}
    table = b"".join(bytes(to_rgb(c)) for c in colours)
    table += b"\x00" * (768 - len(table))
    delay = max(2, round(100 / fps))

    with open(path, "wb") as fh:
        fh.write(b"GIF89a" + struct.pack("<HHBBB", w, h, 0xF7, 0, 0) + table)
        fh.write(b"\x21\xFF\x0BNETSCAPE2.0\x03\x01\x00\x00\x00")     # loop forever
        for i, f in enumerate(frames):
            fh.write(b"\x21\xF9\x04\x00" + struct.pack("<H", delay) + b"\x00\x00")
            fh.write(b"\x2C" + struct.pack("<HHHHB", 0, 0, w, h, 0) + b"\x08")
            data = lzw([pal[c] for c in f])
            for j in range(0, len(data), 255):
                blk = data[j:j + 255]
                fh.write(bytes([len(blk)]) + blk)
            fh.write(b"\x00")
            if (i + 1) % 25 == 0:
                print(f"  encoded {i + 1}/{len(frames)} frames")
        fh.write(b"\x3B")


# ---------------- optional MP4 via ffmpeg ----------------
def write_png(path, px, w, h):
    raw = b"".join(
        b"\x00" + bytes(v for c in px[y * w:(y + 1) * w]
                        for v in ((c >> 8) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17))
        for y in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                 + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def write_mp4(path, frames, w, h, fps):
    ff = shutil.which("ffmpeg")
    if not ff:
        print("(ffmpeg not found - skipping MP4, the GIF is ready)")
        return
    with tempfile.TemporaryDirectory() as tmp:
        for i, f in enumerate(frames):
            write_png(os.path.join(tmp, f"f{i:05d}.png"), f, w, h)
        subprocess.run([ff, "-y", "-loglevel", "error", "-framerate", str(fps),
                        "-i", os.path.join(tmp, "f%05d.png"),
                        "-c:v", "libx264", "-pix_fmt", "yuv420p", path], check=True)
    print(f"wrote {path}")


def main(argv):
    if not argv or argv[0].startswith("-"):
        print(__doc__)
        return 1
    opts = {"--fps": 10, "--scale": 2, "--out": "gameplay"}
    src, i = argv[0], 1
    while i < len(argv):
        opts[argv[i]] = argv[i + 1] if argv[i] == "--out" else int(argv[i + 1])
        i += 2
    k, fps, out = opts["--scale"], opts["--fps"], opts["--out"]

    frames = load_frames(src)
    print(f"loaded {len(frames)} frames")
    frames = [scale_frame(f, k) for f in frames]
    write_gif(out + ".gif", frames, W * k, H * k, fps)
    print(f"wrote {out}.gif  ({len(frames)} frames, {len(frames) / fps:.1f} s)")
    write_mp4(out + ".mp4", frames, W * k, H * k, fps)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
