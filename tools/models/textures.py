"""Seamless PBR textures for the Frat Club's brick, wood and floor (Config/Materials), generated here so no
free pack is needed (CLAUDE.md: packs need Filip's OK). Run in Blender (it brings numpy):

  "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/models/textures.py

Writes colour, normal (OpenGL, +Y up, as Roblox reads it) and roughness maps, 512 x 512, to art/textures/.
Everything is seeded: the same files come out every run. The colours stay close to the plain materials
they replace (art/models/looks.json) so the room's mood does not change, only its surface. A colour
map is multiplied with the part's Color in Roblox, so the maps are mid-bright neutral-warm.
"""

import os

import bpy
import numpy as np

SIZE = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "textures")


def noise(rng, scale, size=SIZE):
    """Tileable value noise: random grid of `scale` cells, bicubic-ish by smoothstep, wraps at the edges."""
    grid = rng.random((scale, scale))
    xs = np.linspace(0, scale, size, endpoint=False)
    i = xs.astype(int)
    f = xs - i
    f = f * f * (3 - 2 * f)
    i1 = (i + 1) % scale
    top = grid[np.ix_(i, i)] * (1 - f)[None, :] + grid[np.ix_(i, i1)] * f[None, :]
    bottom = grid[np.ix_(i1, i)] * (1 - f)[None, :] + grid[np.ix_(i1, i1)] * f[None, :]
    return top * (1 - f)[:, None] + bottom * f[:, None]


def fbm(rng, base, octaves=4):
    out = np.zeros((SIZE, SIZE))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        out += amp * noise(rng, base * 2**o)
        total += amp
        amp *= 0.5
    return out / total


def normal_from_height(height, strength):
    """OpenGL-style tangent-space normal map from a height field (wraps, so it tiles)."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, 1, axis=0) - np.roll(height, -1, axis=0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(name, rgb):
    """Writes an (SIZE, SIZE, 3) float array in 0..1 as a PNG (rows top to bottom)."""
    os.makedirs(OUT, exist_ok=True)
    image = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    image.colorspace_settings.name = "Non-Color"  # written as is, no colour management curve
    rgba = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb[::-1], 0, 1)  # Blender's rows run bottom to top
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = os.path.join(OUT, name + ".png")
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    print("wrote", name)


def gray(values):
    return np.stack([values] * 3, axis=-1)


def brick(rng):
    """Running-bond brick: 4 per row, 8 rows per tile, mortar lines, each brick its own tone."""
    cols, rows, mortar = 4, 8, 0.07
    ys, xs = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    row = np.floor(ys * rows).astype(int)
    shifted = xs * cols + (row % 2) * 0.5
    col = np.floor(shifted).astype(int)
    fx = shifted - col
    fy = ys * rows - row
    edge = np.minimum.reduce([fx, 1 - fx, fy, 1 - fy])
    in_brick = (np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy) * (cols / rows) * 2) > mortar / 2).astype(float)
    # A smooth rim so the normal map has a bevel instead of a cliff.
    bevel = np.clip((np.minimum(fx, 1 - fx) * 2.0 - mortar) / 0.12, 0, 1) * np.clip((np.minimum(fy, 1 - fy) - mortar / 2) / 0.16, 0, 1)
    tone = rng.random((rows, cols * 2))[row, col % (cols * 2)]
    grain = fbm(rng, 16, 4)
    height = bevel * (0.75 + 0.25 * grain)
    light = 0.78 + 0.22 * tone + 0.12 * (grain - 0.5)
    brick_rgb = np.stack([light, light * 0.92, light * 0.9], axis=-1)
    mortar_rgb = gray(0.62 + 0.1 * grain)
    mask = (bevel > 0.02)[..., None].astype(float)
    rgb = brick_rgb * mask + mortar_rgb * (1 - mask)
    rough = np.where(bevel > 0.02, 0.92 - 0.1 * grain, 0.98)
    del in_brick, edge
    return rgb, normal_from_height(height, 6.0), gray(rough)


def planks(rng, count, polished):
    """Vertical-grained planks side by side (`count` per tile), with a seam, knots and growth rings."""
    ys, xs = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    plank = np.floor(xs * count).astype(int)
    fx = xs * count - plank
    seam = np.clip(np.minimum(fx, 1 - fx) / 0.035, 0, 1)  # 0 in the gap between planks
    offsets = rng.random(count)
    tone = (0.82 + 0.18 * rng.random(count))[plank]
    warp = fbm(rng, 3, 3)
    stretched = noise(rng, 2, SIZE)  # slow variation along the board
    # Grain: thin stripes along y, bent by low-frequency noise, different phase per plank.
    rings = np.sin((fx + 0.35 * warp + offsets[plank]) * 22 + 5 * stretched) * 0.5 + 0.5
    fine = fbm(rng, 24, 3)
    grain = 0.4 * rings + 0.6 * fine
    light = tone * (0.8 + 0.2 * grain) * (0.55 + 0.45 * seam)
    rgb = np.stack([light, light * 0.93, light * 0.86], axis=-1)
    height = seam * (0.85 + 0.15 * fine)
    rough = np.clip(0.5 + 0.25 * fine - (0.3 if polished else 0.0), 0.08, 1) * 1.0
    rough = np.where(seam < 0.5, 0.95, rough)
    return rgb, normal_from_height(height, 3.0 if polished else 5.0), gray(rough)


def main():
    rng = np.random.default_rng(20261114)
    for name, builder in (
        ("frat_brick", lambda: brick(rng)),
        ("frat_wood", lambda: planks(rng, 4, polished=False)),
        ("frat_floor", lambda: planks(rng, 6, polished=True)),
    ):
        color, normal, rough = builder()
        save(name + "_color", color)
        save(name + "_normal", normal)
        save(name + "_roughness", rough)


main()
