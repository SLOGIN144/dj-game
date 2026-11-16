"""Writes art/textures/beam_soft.png: the soft gradient every light beam wears (Config/LightCues.beamTexture).

White, with the shape in the alpha channel, so a Beam's Color tints it. Roblox lays a beam's texture along its
length (the Beams guide: "renders that texture across the length of the beam"), so the image's width (U) runs along
the beam and its height (V) across it: a soft gaussian core across, with a few faint streaks that run the whole
length, like light through haze. Nothing changes along the length; the beam's Transparency fades it out.
Plain Python, no packages:  py tools/textures/beam_soft.py
"""

import math
import os
import struct
import zlib

WIDTH, HEIGHT = 32, 128  # along the beam, across the beam
CORE = 0.17  # the core's spread across the beam, as a share of its width
STREAKS = [(0.36, 0.05, 0.22), (0.57, 0.035, 0.18), (0.44, 0.025, 0.25), (0.66, 0.04, 0.12)]  # centre, spread, strength


def alpha(v: float) -> float:
    a = math.exp(-((v - 0.5) ** 2) / (2 * CORE**2))
    for centre, spread, strength in STREAKS:
        a += strength * math.exp(-((v - centre) ** 2) / (2 * spread**2))
    edge = min(v, 1 - v) / 0.08  # fully clear at the very edges, so the beam has no hard border
    return max(0.0, min(1.0, a)) * max(0.0, min(1.0, edge))


def chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def main() -> None:
    rows = bytearray()
    for y in range(HEIGHT):
        a = round(255 * alpha((y + 0.5) / HEIGHT))
        rows.append(0)  # filter: none
        rows.extend(bytes((255, 255, 255, a)) * WIDTH)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(rows), 9))
    png += chunk(b"IEND", b"")
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    path = os.path.join(root, "art", "textures", "beam_soft.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as out:
        out.write(png)
    print(f"wrote {path} ({len(png)} bytes)")


if __name__ == "__main__":
    main()
