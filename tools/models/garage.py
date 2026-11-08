"""Floor 2, the Garage: its room (Shell) and its 10 items, after the reference picture Filip gave on
2026-11-08 (docs/concept/grow-a-club/10-garage-ref.webp): one room, a real sectional garage door, cinder
block walls, red steel, a workbench DJ booth under a pegboard, tool shelves, an old pickup in its bay, tyre
seats on a rug, a soda fridge and a painted dance floor with hazard stripes. Semi-realistic: real proportions
and Roblox materials (Concrete, Metal, WoodPlanks, Fabric) carry the surfaces.

Numbers are the room's own (Config/Blockouts/FloorKit with the garage theme, 64 x 18 x 52): the origin is the
middle of the floor, the floor's top at y = 0.2, the walls' inner faces at x = +-32 and z = +-26, the ceiling at
18.2. The booth is at the back (+z), the elevator doorway in the front wall at x 22.5..29.5. The reference is
mirrored to fit the kit's slots: the shelves are on the left of the room (-x, with the counter), the lounge
and the pickup on the right (+x). Each item is built around its blockout's anchor (ANCHORS, worked out from
FloorKit with Bounds.anchor), and the blockout's solid parts stay invisibly where they were.
"""
import math
import random

import bmesh
import kit
from kit import rgb

lc = kit.lc

TOP = 0.2
HX, HZ = 32, 26
CEIL = 18.2
DOOR_X = 26  # the elevator doorway's middle, in the front wall
GARAGE_HALF = 11.4  # the garage door's opening, centred in the front wall
GARAGE_TOP = 12.2

# Colours. Neon blooms at night, so glowing parts are much darker than they end up looking.
CONCRETE = rgb(122, 114, 106)
BLOCK = rgb(176, 170, 160)
BLOCK_LOW = rgb(112, 116, 124)
MORTAR = rgb(96, 92, 88)
STEEL_RED = rgb(150, 50, 38)
DECK = rgb(70, 68, 70)
GALV = rgb(150, 154, 160)
STEEL = rgb(96, 100, 108)
CHROME = rgb(200, 204, 210)
DOOR = rgb(198, 198, 194)
DARK = rgb(28, 28, 32)
TYRE = rgb(34, 32, 34)
TAPE = rgb(232, 182, 36)
WOOD = rgb(178, 130, 82)
WOOD_DARK = rgb(108, 74, 48)
PEGBOARD = rgb(198, 142, 84)
RUST = rgb(164, 64, 42)
CREAM = rgb(224, 208, 176)
ORANGE = rgb(228, 118, 40)
YELLOW = rgb(240, 182, 48)
PURPLE = rgb(104, 54, 146)
PINK = rgb(196, 68, 148)
TEAL = rgb(56, 186, 168)
RED = rgb(186, 40, 40)
BLUE = rgb(48, 96, 196)
GREEN = rgb(60, 140, 76)
WARM_GLOW = rgb(190, 120, 55)
CYAN_GLOW = rgb(20, 130, 124)
SCREEN_GLOW = rgb(60, 110, 210)
FRIDGE_GLOW = rgb(150, 160, 150)
METAL = {"roughness": 0.35, "metallic": 0.7}
PAINTED = {"roughness": 0.5, "metallic": 0.2}

# Pivots of the items: Bounds.anchor of each garage blockout (FloorKit with hx 32, hz 26, ceiling 18.2), checked
# against the game on 2026-11-08: Bounds ignores rotation, so the speakers' turned cones reach to z 17.3.
ANCHORS = {
    "garage_booth": (0, 0.2, 19),
    "garage_speakers": (0, 0.2, 19.4),
    "garage_propA": (-26, 0.2, 24),
    "garage_lights": (0, 15.4, 23.425),
    "garage_lounge": (28.15, 0.2, 2),
    "garage_dancefloor": (0, 0.2, 0),
    "garage_counter": (-28.45, 0.2, 2),
    "garage_gear": (0, 3.9, 18.6),
    "garage_propB": (26, 0.2, 22.925),
    "garage_disco": (0, 13.3, 0),
}


# --- helpers ---------------------------------------------------------------------------------------------


def _mesh(name, bm, colour, bevel=0.0, **look):
    """Finishes a bmesh built in Blender numbers: an optional bevel on every edge, then triangles."""
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=bevel, offset_type="OFFSET", segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    return kit._finish(name, bm, colour, **look)


def _prism_faces(bm, low, high):
    """Caps and sides between two loops of verts."""
    bm.faces.new(high)
    bm.faces.new(list(reversed(low)))
    n = len(low)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((low[i], low[j], high[j], high[i]))


def _ccw(points):
    area = sum(points[i][0] * points[(i + 1) % len(points)][1] - points[(i + 1) % len(points)][0] * points[i][1] for i in range(len(points)))
    return points if area > 0 else list(reversed(points))


def flats(s, name, outlines, y0, y1, colour, **look):
    """Flat shapes on the floor: each outline is a list of Roblox (x, z) points, from y0 up to y1."""
    bm = bmesh.new()
    for outline in outlines:
        low = [bm.verts.new(s.at((x, y0, z))) for x, z in outline]
        high = [bm.verts.new(s.at((x, y1, z))) for x, z in outline]
        _prism_faces(bm, low, high)
    return _mesh(name, bm, colour, **look)


def side(s, name, outlines, colour, bevel=0.0, **look):
    """Solids seen from the side: each entry is (outline of Roblox (z, y) points, x0, x1), pushed along x."""
    bm = bmesh.new()
    for outline, x0, x1 in outlines:
        outline = _ccw(outline)
        a = [bm.verts.new(s.at((x0, y, z))) for z, y in outline]
        b = [bm.verts.new(s.at((x1, y, z))) for z, y in outline]
        _prism_faces(bm, a, b)
    return _mesh(name, bm, colour, bevel=bevel, **look)


def tyres(s, name, specs, colour=TYRE, steps=20, **look):
    """Rings with a rounded section: each spec is (centre, radius to the section's middle, half width across
    the ring, half height along its axis, axis "y" (lying flat) or "x" (a wheel turning about x))."""
    obs = []
    for centre, r, half_w, half_h, axis in specs:
        c = s.at(centre)
        if axis == "y":
            path = [(c[0] + r * math.cos(2 * math.pi * i / steps), c[1] + r * math.sin(2 * math.pi * i / steps), c[2]) for i in range(steps)]
            up = (0, 0, 1)
        else:
            path = [(c[0], c[1] + r * math.cos(2 * math.pi * i / steps), c[2] + r * math.sin(2 * math.pi * i / steps)) for i in range(steps)]
            up = (1, 0, 0)
        ob = lc.sweep(name, path, profile=lc.ellipse(10, half_w, half_h), radius=1.0, closed=True, segments=steps, cls="hero", up=up)
        kit.bake(ob)
        kit.material(ob, colour, **{"roughness": 0.85, **look})
        obs.append(ob)
    ob = kit.join(name, obs) if len(obs) > 1 else obs[0]
    return kit.style(ob)


def lathes(s, name, profile, places, colour, facing=None, steps=12, **look):
    """The same turned shape at several places, as one object."""
    obs = [kit.lathe(name, profile, colour, at=s.at(p), facing=facing, steps=steps, **look) for p in places]
    return kit.join(name, obs) if len(obs) > 1 else obs[0]


def ibeam(s, name, start, end, depth, width, colour, **look):
    """An I-beam between two points on one axis; `depth` across the flanges, `width` of the flanges."""
    axis = next(i for i in range(3) if abs(end[i] - start[i]) > 1e-6)
    length = abs(end[axis] - start[axis])
    mid = tuple((start[i] + end[i]) / 2 for i in range(3))
    # The web stands along y for a beam on x or z, and along z for a column.
    web_dir = 2 if axis == 1 else 1
    flange_dir = 0 if axis != 0 else 2
    if axis == 1:
        flange_dir = 0
    specs = []
    for sign in (-1, 1):
        size = [0, 0, 0]
        size[axis], size[web_dir], size[flange_dir] = length, 0.14, width
        centre = list(mid)
        centre[web_dir] += sign * (depth / 2 - 0.07)
        specs.append((tuple(size), tuple(centre)))
    size = [0, 0, 0]
    size[axis], size[web_dir], size[flange_dir] = length, depth - 0.2, 0.12
    specs.append((tuple(size), mid))
    return specs


def tape_rect(x0, z0, x1, z1, w=0.25):
    """A floor-tape rectangle's four strips, as (x, z) outlines."""
    return [
        [(x0, z0), (x1, z0), (x1, z0 + w), (x0, z0 + w)],
        [(x0, z1 - w), (x1, z1 - w), (x1, z1), (x0, z1)],
        [(x0, z0 + w), (x0 + w, z0 + w), (x0 + w, z1 - w), (x0, z1 - w)],
        [(x1 - w, z0 + w), (x1, z0 + w), (x1, z1 - w), (x1 - w, z1 - w)],
    ]


def bottle_profile(h=1.0, r=0.2):
    return [(r, 0), (r, h * 0.62), (r * 0.45, h * 0.86), (r * 0.42, h), (0.001, h * 1.01)]


def can_profile(h=0.8, r=0.35):
    return [(r, 0), (r, h), (r * 0.9, h + 0.03), (0.001, h + 0.03)]


# --- the room --------------------------------------------------------------------------------------------

BW, BH, GAP, BD = 2.6, 1.3, 0.1, 0.22


def _row_pieces(a, b, row_low, openings):
    """What's left of a block [a, b] after the openings it overlaps."""
    pieces = [(a, b)]
    for u0, u1, top in openings:
        if row_low >= top:
            continue
        cut = []
        for p, q in pieces:
            if q <= u0 or p >= u1:
                cut.append((p, q))
                continue
            if p < u0 - 0.15:
                cut.append((p, u0))
            if q > u1 + 0.15:
                cut.append((u1, q))
        pieces = cut
    return pieces


def _wall(axis, face, inward, length, openings):
    """Cinder blocks on one wall's inner face. axis "z": the wall spans x at z = face; "x": spans z at x = face."""
    low_band, high = [], []
    rows = math.ceil((CEIL - TOP) / BH)
    for r in range(rows):
        y0, y1 = TOP + r * BH + GAP / 2, min(TOP + (r + 1) * BH - GAP / 2, CEIL)
        if y1 - y0 < 0.2:
            continue
        u = -length / 2 - (r % 2) * BW / 2
        while u < length / 2:
            a, b = max(u + GAP / 2, -length / 2), min(u + BW - GAP / 2, length / 2)
            u += BW
            for p, q in _row_pieces(a, b, TOP + r * BH, openings):
                if q - p < 0.2:
                    continue
                depth = face + inward * BD / 2
                if axis == "z":
                    spec = ((q - p, y1 - y0, BD), ((p + q) / 2, (y0 + y1) / 2, depth))
                else:
                    spec = ((BD, y1 - y0, q - p), (depth, (y0 + y1) / 2, (p + q) / 2))
                (low_band if r < 3 else high).append(spec)
    return low_band, high


def shell(s):
    s.boxes("Floor__Concrete", [((HX * 2 + 1.6, 0.2, HZ * 2 + 1.6), (0, 0.1, 0))], CONCRETE, bevel=0, roughness=0.8)
    # Saw-cut joints in the slab, and old oil stains (shiny, darker).
    joints = [((0.08, 0.02, HZ * 2), (x, TOP + 0.01, 0)) for x in (-16, 16)]
    joints += [((HX * 2, 0.02, 0.08), (0, TOP + 0.01, z)) for z in (-13, 13)]
    s.boxes("Joints", joints, rgb(80, 74, 70), bevel=0)
    rng = random.Random(8)
    stains = []
    for x, z, r in ((26, 19, 2.6), (24, 15, 1.4), (-4, -22, 1.6), (8, -20, 1.0), (-22, -12, 1.8), (18, -14, 1.2), (-14, 20, 1.3), (13, 22, 1.0), (-8, -18, 0.8), (29, -6, 1.1), (-26, 16, 1.0)):
        for _ in range(2):
            rx, rz, ox, oz = r * rng.uniform(0.6, 1.0), r * rng.uniform(0.5, 0.9), x + rng.uniform(-0.6, 0.6), z + rng.uniform(-0.6, 0.6)
            stains.append([(ox + rx * math.cos(a) * rng.uniform(0.8, 1.0), oz + rz * math.sin(a) * rng.uniform(0.8, 1.0)) for a in (k * math.pi / 6 for k in range(12))])
    flats(s, "Stains", [_ccw(p) for p in stains], TOP, TOP + 0.01, rgb(70, 62, 56), roughness=0.15)

    # Mortar behind, cinder blocks on it; the front wall keeps the garage door's and the elevator's openings.
    h, y = CEIL - TOP, (CEIL + TOP) / 2
    door_l, door_r = DOOR_X - 3.5, DOOR_X + 3.5
    mortar = [
        ((HX * 2, h, 0.1), (0, y, HZ - 0.05)),
        ((0.1, h, HZ * 2), (-HX + 0.05, y, 0)),
        ((0.1, h, HZ * 2), (HX - 0.05, y, 0)),
        ((HX - GARAGE_HALF, h, 0.1), (-(HX + GARAGE_HALF) / 2, y, -HZ + 0.05)),
        ((GARAGE_HALF * 2, CEIL - GARAGE_TOP, 0.1), (0, (CEIL + GARAGE_TOP) / 2, -HZ + 0.05)),
        ((door_l - GARAGE_HALF, h, 0.1), ((door_l + GARAGE_HALF) / 2, y, -HZ + 0.05)),
        ((7, CEIL - 9.2, 0.1), (DOOR_X, (CEIL + 9.2) / 2, -HZ + 0.05)),
        ((HX - door_r, h, 0.1), ((HX + door_r) / 2, y, -HZ + 0.05)),
    ]
    s.boxes("Mortar__Concrete", mortar, MORTAR, bevel=0, roughness=0.95)
    low, high = [], []
    for args in (
        ("z", HZ - 0.1, -1, HX * 2, []),
        ("z", -HZ + 0.1, 1, HX * 2, [(-GARAGE_HALF, GARAGE_HALF, GARAGE_TOP), (door_l, door_r, 9.2)]),
        ("x", -HX + 0.1, 1, HZ * 2 - 0.64, []),
        ("x", HX - 0.1, -1, HZ * 2 - 0.64, []),
    ):
        a, b = _wall(*args)
        low += a
        high += b
    s.boxes("BlocksLow__Concrete", low, BLOCK_LOW, bevel=0, roughness=0.85)
    s.boxes("Blocks__Concrete", high, BLOCK, bevel=0, roughness=0.9)

    # The ceiling: a ribbed steel deck on red I-beams, with columns at the back and front walls.
    s.boxes("Ceiling__Metal", [((HX * 2 + 0.6, 0.3, HZ * 2 + 0.6), (0, CEIL + 0.15, 0))], DECK, bevel=0, roughness=0.6)
    ribs = [((0.4, 0.22, HZ * 2), (x, CEIL - 0.11, 0)) for x in [i * 1.6 - HX + 0.8 for i in range(40)]]
    s.boxes("DeckRibs__Metal", ribs, rgb(84, 82, 84), bevel=0, roughness=0.6)
    steel = []
    for x in (-16, 16):
        steel += ibeam(s, "", (x, CEIL - 0.7, -HZ + 0.6), (x, CEIL - 0.7, HZ - 0.6), 1.0, 0.7, STEEL_RED)
        for z in (-HZ + 0.6, HZ - 0.6):
            steel += ibeam(s, "", (x, TOP, z), (x, CEIL - 1.2, z), 0.8, 0.8, STEEL_RED)
    steel += ibeam(s, "", (-HX + 0.4, CEIL - 0.7, 0), (HX - 0.4, CEIL - 0.7, 0), 1.0, 0.7, STEEL_RED)
    for z in (-HZ + 0.55, HZ - 0.55):
        steel += ibeam(s, "", (-HX + 0.4, CEIL - 0.6, z), (HX - 0.4, CEIL - 0.6, z), 0.8, 0.6, STEEL_RED)
    for x in (-HX + 0.55, HX - 0.55):
        steel += ibeam(s, "", (x, CEIL - 0.6, -HZ + 0.4), (x, CEIL - 0.6, HZ - 0.4), 0.8, 0.6, STEEL_RED)
        for z in (-HZ + 0.6, HZ - 0.6):
            steel += ibeam(s, "", (x, TOP, z), (x, CEIL - 1.0, z), 0.7, 0.7, STEEL_RED)
    s.boxes("Steel__Metal", steel, STEEL_RED, bevel=0.02, roughness=0.55, metallic=0.3)
    # Knee braces from the back and front columns up to the long beams.
    braces = []
    for x in (-16, 16):
        for z, d in ((HZ - 0.6, -1), (-HZ + 0.6, 1)):
            braces.append(((0.3, 3.6, 0.3), (x, CEIL - 2.6, z + d * 1.25), (d * 45, 0, 0)))
    s.boxes("Braces__Metal", braces, STEEL_RED, bevel=0.02, roughness=0.55, metallic=0.3)
    # Base plates and bolts under the columns.
    plates = [((1.4, 0.12, 1.2), (x, TOP + 0.06, z)) for x in (-16, 16, -HX + 0.7, HX - 0.7) for z in (-HZ + 0.7, HZ - 0.7)]
    s.boxes("BasePlates__Metal", plates, STEEL, bevel=0.02, **METAL)

    _garage_door(s)
    _elevator_frame(s)
    _hood_sign(s)

    # A conduit run round the top of the walls, an electric panel by the elevator and an extinguisher.
    conduit = [(HX - 0.35, 16.4, -HZ + 0.4), (HX - 0.35, 16.4, HZ - 0.4), (-HX + 0.35, 16.4, HZ - 0.4), (-HX + 0.35, 16.4, -HZ + 0.4)]
    s.tube("Conduit__Metal", conduit, 0.08, GALV, corner=0.4, profile=lc.circle(6), **METAL)
    s.tube("ConduitDrop__Metal", [(HX - 0.35, 16.4, -16), (HX - 0.35, 8.6, -16)], 0.08, GALV, profile=lc.circle(6), **METAL)
    s.boxes("Panel__Metal", [((0.5, 3.6, 2.4), (HX - 0.47, 6.6, -16))], rgb(130, 134, 138), bevel=0.05, **METAL)
    s.boxes("PanelDoor", [((0.06, 3.2, 2.0), (HX - 0.75, 6.6, -16))], rgb(150, 154, 156), bevel=0.01, roughness=0.5)
    s.boxes("PanelSticker", [((0.04, 0.6, 0.6), (HX - 0.8, 7.6, -16))], YELLOW, bevel=0)
    ex = (-HX + 0.7, TOP + 2.2, -13)
    s.lathe("Extinguisher", [(0.36, 0), (0.38, 1.9), (0.22, 2.2), (0.08, 2.35), (0.001, 2.36)], ex, RED, steps=12, roughness=0.3)
    s.boxes("ExtinguisherHead", [((0.6, 0.25, 0.18), (ex[0] + 0.2, ex[1] + 2.45, ex[2])), ((0.14, 0.12, 0.6), (ex[0], ex[1] + 2.5, ex[2]))], DARK, bevel=0.03)
    s.boxes("ExtinguisherBracket__Metal", [((0.3, 0.3, 0.9), (-HX + 0.3, ex[1] + 1.4, ex[2]))], STEEL, bevel=0.03, **METAL)


def _garage_door(s):
    """The sectional roll-up door in the front wall, shut but for a warm gap under it, as in the reference."""
    z = -HZ + 0.35
    w = GARAGE_HALF * 2 + 0.4
    bottom, top = TOP + 0.9, GARAGE_TOP
    sections = 5
    sh = (top - bottom) / sections
    panels, ribs, frames, windows = [], [], [], []
    for i in range(sections):
        y0 = bottom + i * sh
        panels.append(((w, sh - 0.06, 0.18), (0, y0 + sh / 2, z)))
        if i < sections - 1:
            ribs += [((w - 0.4, 0.12, 0.08), (0, y0 + sh * f, z + 0.12)) for f in (0.33, 0.66)]
        else:
            for k in range(6):
                x = -w / 2 + (k + 0.5) * w / 6
                frames.append(((2.7, 1.2, 0.08), (x, y0 + sh / 2, z + 0.12)))
                windows.append(((2.3, 0.85, 0.04), (x, y0 + sh / 2, z + 0.17)))
    s.boxes("DoorPanels__Metal", panels, DOOR, bevel=0.04, roughness=0.45, metallic=0.4)
    s.boxes("DoorRibs__Metal", ribs, rgb(184, 184, 180), bevel=0.02, roughness=0.45, metallic=0.4)
    s.boxes("DoorWindowFrames", frames, rgb(80, 82, 88), bevel=0.02)
    s.boxes("GlowDoorWindows", windows, WARM_GLOW, bevel=0, glow=6)
    # The street light behind the gap under the door.
    s.boxes("GlowDoorGap", [((w, 0.9, 0.08), (0, TOP + 0.45, -HZ - 0.2))], WARM_GLOW, bevel=0, glow=8)
    s.boxes("DoorSeal", [((w, 0.12, 0.24), (0, bottom - 0.04, z))], DARK, bevel=0.03)
    s.boxes("DoorHandle__Metal", [((1.4, 0.14, 0.14), (0, bottom + 0.9, z + 0.25)), ((0.12, 0.12, 0.16), (-0.6, bottom + 0.9, z + 0.15)), ((0.12, 0.12, 0.16), (0.6, bottom + 0.9, z + 0.15))], CHROME, bevel=0.03, **METAL)
    # Wooden jambs and header, the steel tracks running up and back under the ceiling, and the opener.
    jambs = [((0.6, GARAGE_TOP - TOP + 0.6, 0.5), (sx * (GARAGE_HALF + 0.3), (GARAGE_TOP + TOP + 0.6) / 2, -HZ + 0.3)) for sx in (-1, 1)]
    jambs.append(((GARAGE_HALF * 2 + 1.2, 0.8, 0.5), (0, GARAGE_TOP + 0.4, -HZ + 0.3)))
    s.boxes("Jambs__Wood", jambs, WOOD_DARK, bevel=0.04)
    tracks = []
    for sx in (-1, 1):
        x = sx * (GARAGE_HALF - 0.1)
        tracks.append(((0.18, top - bottom + 0.6, 0.3), (x, (top + bottom) / 2 + 0.3, z + 0.3)))
        tracks.append(((0.18, 0.3, 13.6), (x, GARAGE_TOP + 0.7, -HZ + 7.6)))
        tracks.append(((0.18, 1.2, 0.3), (x, GARAGE_TOP + 0.25, -HZ + 0.9), (40, 0, 0)))
        tracks.append(((0.12, CEIL - GARAGE_TOP - 0.85, 0.12), (x, (CEIL + GARAGE_TOP + 0.85) / 2, -HZ + 14)))
    s.boxes("Tracks__Metal", tracks, STEEL, bevel=0.02, **METAL)
    s.boxes("OpenerRail__Metal", [((0.3, 0.3, 14.5), (0, GARAGE_TOP + 1.3, -HZ + 7.8))], STEEL, bevel=0.03, **METAL)
    s.boxes("OpenerArm__Metal", [((0.14, 1.4, 0.14), (0, GARAGE_TOP + 0.6, -HZ + 1.1), (-30, 0, 0))], STEEL, bevel=0.02, **METAL)
    s.boxes("Opener", [((1.8, 0.9, 2.4), (0, GARAGE_TOP + 1.2, -HZ + 16.0))], rgb(210, 210, 206), bevel=0.12, segments=2, roughness=0.4)
    s.boxes("OpenerHangers__Metal", [((0.1, CEIL - GARAGE_TOP - 1.4, 0.1), (sx * 0.8, (CEIL + GARAGE_TOP + 1.4) / 2, -HZ + 16.0)) for sx in (-1, 1)], STEEL, bevel=0, **METAL)
    s.boxes("GlowOpener", [((1.2, 0.08, 0.8), (0, GARAGE_TOP + 0.72, -HZ + 16.0))], WARM_GLOW, bevel=0.02, glow=6)


def _elevator_frame(s):
    """A steel frame round the elevator's doorway, so the door reads from across the room."""
    z = -HZ + 0.35
    frame = [
        ((0.7, 9.4, 0.5), (DOOR_X - 3.85, TOP + 4.7, z)),
        ((0.7, 9.4, 0.5), (DOOR_X + 3.85, TOP + 4.7, z)),
        ((8.4, 0.7, 0.5), (DOOR_X, TOP + 9.35, z)),
    ]
    s.boxes("DoorFrame__Metal", frame, STEEL, bevel=0.06, **METAL)
    s.boxes("GlowDoorFrame", [((7.2, 0.15, 0.15), (DOOR_X, TOP + 9.0, z + 0.3))], CYAN_GLOW, bevel=0, glow=8)
    # Yellow steel bollards either side, a garage's way of saying "door here".
    bollards = [(DOOR_X + sx * 4.8, TOP, -HZ + 1.2) for sx in (-1, 1)]
    lathes(s, "Bollards__Metal", [(0.32, 0), (0.32, 2.6), (0.24, 2.85), (0.001, 2.9)], bollards, YELLOW, steps=12, roughness=0.4, metallic=0.3)
    s.boxes("BollardBands", [((0.68, 0.25, 0.68), (x, TOP + 2.0, z2)) for x, _, z2 in bollards], DARK, bevel=0.02)


def _hood_sign(s):
    """An old car hood on the back wall over the pickup, painted with the room's name (the art carries its own
    words: the blockout's name sign goes when this arrives)."""
    cx, cy, z = 23.5, 11.6, HZ - 0.32
    hood = [(-4.2, -2.4), (4.2, -2.4), (4.0, 1.6), (3.0, 2.4), (-3.0, 2.4), (-4.0, 1.6)]
    s.slab("Hood__CorrodedMetal", hood, 0.25, (cx, cy, z), RUST, roughness=0.6)
    s.slab("HoodRim__Metal", [(x * 1.04, y * 1.06) for x, y in hood], 0.1, (cx, cy, z + 0.12), rgb(110, 46, 34), roughness=0.6)
    burst = []
    for i in range(24):
        a = math.pi * 2 * i / 24
        r = 2.9 if i % 2 == 0 else 2.1
        burst.append((math.cos(a) * r * 1.3, math.sin(a) * r * 0.82))
    s.slab("Burst", burst, 0.06, (cx, cy - 0.1, z - 0.15), PURPLE)
    s.text("LettersTop", "LOUD", 1.2, (cx, cy + 0.65, z - 0.22), YELLOW)
    s.text("LettersBottom", "GARAGE", 1.0, (cx, cy - 0.75, z - 0.22), YELLOW)
    s.boxes("HoodBolts__Metal", [((0.18, 0.18, 0.2), (cx + x, cy + y, z - 0.12)) for x, y in ((-3.6, 1.7), (3.6, 1.7), (-3.8, -2.0), (3.8, -2.0))], STEEL, bevel=0.04, **METAL)


# --- the items -------------------------------------------------------------------------------------------


def garage_booth(s):
    """A heavy workbench as the DJ booth: butcher-block top, steel legs, bins below, a vice, a clamp lamp and
    the laptop; behind it the pegboard of tools from the reference."""
    z0, top = 19, 3.7
    s.boxes("BenchTop__WoodPlanks", [((12.4, 0.35, 3.4), (0, top - 0.175, z0))], WOOD, bevel=0.05, roughness=0.7)
    legs = [((0.35, top - 0.35 - TOP, 0.35), (sx * 5.8, (top - 0.35 + TOP) / 2, z0 + sz * 1.35)) for sx in (-1, 1) for sz in (-1, 1)]
    rails = [((11.6, 0.3, 0.3), (0, TOP + 0.7, z0 + sz * 1.35)) for sz in (-1, 1)]
    rails += [((0.3, 0.3, 2.7), (sx * 5.8, TOP + 0.7, z0)) for sx in (-1, 1)]
    rails += [((11.6, 0.35, 0.3), (0, top - 0.55, z0 - 1.35))]
    s.boxes("Frame__Metal", legs + rails, rgb(54, 70, 96), bevel=0.03, roughness=0.5, metallic=0.4)
    s.boxes("Shelf__WoodPlanks", [((11.6, 0.15, 2.9), (0, TOP + 0.93, z0))], WOOD_DARK, bevel=0.02)
    # Bins on the shelf, open at the top.
    bins = {"BinsRed": (RED, (-4.3, 1.4)), "BinsGrey": (rgb(120, 122, 128), (-1.4, 1.6)), "BinsBlue": (BLUE, (1.5, 1.2))}
    for name, (colour, (x, width)) in bins.items():
        y0, h, d = TOP + 1.0, 1.3, 2.2
        walls = [
            ((width, 0.1, d), (x, y0 + 0.05, z0)),
            ((width, h, 0.1), (x, y0 + h / 2, z0 - d / 2 + 0.05)),
            ((width, h, 0.1), (x, y0 + h / 2, z0 + d / 2 - 0.05)),
            ((0.1, h, d), (x - width / 2 + 0.05, y0 + h / 2, z0)),
            ((0.1, h, d), (x + width / 2 - 0.05, y0 + h / 2, z0)),
        ]
        s.boxes(name, walls, colour, bevel=0.02, roughness=0.5)
    s.boxes("Crate__WoodPlanks", [((2.2, 1.2, 2.2), (4.2, TOP + 1.6, z0))], WOOD, bevel=0.04)
    s.boxes("CrateCables", [((1.6, 0.3, 1.6), (4.2, TOP + 2.3, z0))], rgb(20, 20, 24), bevel=0.1)
    s.boxes("Glow_led", [((11.6, 0.12, 0.08), (0, top - 0.75, z0 - 1.55))], CYAN_GLOW, bevel=0, glow=10)
    # The vice on the left end, the laptop at the back and a clamp lamp on the right.
    vx = -5.3
    s.boxes("Vice__Metal", [((0.9, 0.5, 1.2), (vx, top + 0.25, z0 - 0.9)), ((0.9, 0.6, 0.25), (vx, top + 0.55, z0 - 1.55)), ((0.9, 0.6, 0.25), (vx, top + 0.55, z0 - 0.75))], rgb(60, 90, 120), bevel=0.05, roughness=0.4, metallic=0.5)
    s.boxes("ViceHandle__Metal", [((1.4, 0.08, 0.08), (vx, top + 0.45, z0 - 1.8))], CHROME, bevel=0, **METAL)
    s.boxes("LaptopBase__Metal", [((2.6, 0.1, 1.7), (0, top + 0.05, 20.0))], rgb(190, 192, 200), bevel=0.03, **METAL)
    s.boxes("LaptopLid__Metal", [((2.6, 1.7, 0.08), (0, top + 0.9, 20.9), (12, 0, 0))], rgb(190, 192, 200), bevel=0.02, **METAL)
    s.boxes("Glow_screen", [((2.36, 1.48, 0.03), (0, top + 0.9, 20.84), (12, 0, 0))], SCREEN_GLOW, bevel=0, glow=5)
    lx = 5.3
    s.boxes("LampClamp__Metal", [((0.5, 0.6, 0.4), (lx, top + 0.1, 20.4))], DARK, bevel=0.04, **METAL)
    s.tube("LampArm__Metal", [(lx, top + 0.3, 20.4), (lx, top + 2.4, 20.6), (lx - 0.8, top + 3.0, 19.8)], 0.06, DARK, corner=0.3, profile=lc.circle(6), **METAL)
    s.lathe("LampShade__Metal", [(0.12, 0), (0.55, 0.7), (0.001, 0.72)], (lx - 0.9, top + 2.3, 19.7), rgb(40, 110, 100), steps=14, roughness=0.4, metallic=0.4)
    s.balls("GlowLampBulb", [((0.22, 0.22, 0.22), (lx - 0.9, top + 2.35, 19.7))], WARM_GLOW, subdivisions=1, glow=10)
    s.lathe("Mug", [(0.22, 0), (0.24, 0.5), (0.001, 0.5)], (-3.3, top, 20.1), rgb(230, 220, 200), steps=10)
    _pegboard(s)


def _pegboard(s):
    """The pegboard on the back wall behind the booth, with its tools, as in the reference."""
    z = HZ - 0.32
    x0, x1, y0, y1 = -5.2, 5.2, 5.0, 9.6
    s.boxes("Pegboard__Wood", [((x1 - x0, y1 - y0, 0.12), ((x0 + x1) / 2, (y0 + y1) / 2, z))], PEGBOARD, bevel=0.02, roughness=0.8)
    s.boxes("PegFrame__Wood", [((x1 - x0 + 0.3, 0.2, 0.2), ((x0 + x1) / 2, y, z - 0.02)) for y in (y0, y1)] + [((0.2, y1 - y0, 0.2), (x, (y0 + y1) / 2, z - 0.02)) for x in (x0, x1)], WOOD_DARK, bevel=0.03)
    holes = [((0.09, 0.09, 0.02), (x0 + 0.35 + i * 0.5, y0 + 0.3 + j * 0.5, z - 0.065)) for i in range(20) for j in range(9)]
    s.boxes("PegHoles", holes, rgb(60, 40, 26), bevel=0)
    # Wrenches, small to big; a hammer; a saw; screwdrivers; pliers; a coil of cable.
    wrenches, heads = [], []
    for k in range(7):
        length = 0.9 + k * 0.12
        x = -4.6 + k * 0.42
        wrenches.append(((0.12, length, 0.06), (x, 8.4 - length / 2, z - 0.12)))
        heads.append(((0.24, 0.28, 0.06), (x, 8.45, z - 0.12)))
    s.boxes("Wrenches__Metal", wrenches + heads, CHROME, bevel=0.02, **METAL)
    s.boxes("HammerHandle__Wood", [((0.16, 1.6, 0.12), (-1.1, 7.2, z - 0.13))], WOOD, bevel=0.04)
    s.boxes("HammerHead__Metal", [((0.8, 0.3, 0.22), (-1.1, 8.1, z - 0.15))], STEEL, bevel=0.04, **METAL)
    saw = [(-1.0, 0.25), (1.1, 0.12), (1.1, -0.12), (-1.0, -0.35)]
    s.slab("SawBlade__Metal", saw, 0.04, (1.0, 8.1, z - 0.1), CHROME, **METAL)
    s.boxes("SawHandle", [((0.5, 0.75, 0.12), (-0.1, 8.05, z - 0.12))], RED, bevel=0.06)
    drivers = [(2.4 + i * 0.32, colour) for i, colour in enumerate((RED, YELLOW, BLUE, RED))]
    s.boxes("DriverShafts__Metal", [((0.06, 0.7, 0.06), (x, 6.3, z - 0.12)) for x, _ in drivers], CHROME, bevel=0, **METAL)
    s.boxes("DriverGrips", [((0.18, 0.5, 0.18), (x, 6.9, z - 0.14)) for x, _ in drivers], ORANGE, bevel=0.05)
    s.boxes("Pliers", [((0.12, 0.9, 0.08), (-3.2 + d * 0.12, 6.3, z - 0.12), (0, 0, d * 8)) for d in (-1, 1)], RED, bevel=0.03)
    kit.ring("CableCoil", 0.75, 0.12, s.at((4.2, 7.9, z - 0.2)), DARK, steps=20, roughness=0.6)
    kit.ring("CableCoilB", 0.6, 0.12, s.at((4.25, 7.85, z - 0.32)), DARK, steps=20, roughness=0.6)


def garage_gear(s):
    """A two-deck controller on the bench, jog wheels catching the light."""
    y, z = 3.72, 18.6
    s.boxes("Body", [((6.0, 0.32, 2.1), (0, y + 0.16, z))], rgb(34, 34, 40), bevel=0.06)
    s.boxes("BodyPlate__Metal", [((5.8, 0.03, 1.9), (0, y + 0.33, z))], rgb(70, 72, 80), bevel=0.01, **METAL)
    for name, x in (("WheelLeft", -1.85), ("WheelRight", 1.85)):
        s.lathe(name + "__Metal", [(0.8, 0), (0.78, 0.08), (0.55, 0.12), (0.001, 0.12)], (x, y + 0.34, z + 0.05), rgb(120, 122, 132), steps=20, **METAL)
        s.lathe(name + "Cap", [(0.25, 0), (0.22, 0.05), (0.001, 0.06)], (x, y + 0.46, z + 0.05), DARK, steps=12)
    s.boxes("Mixer", [((1.4, 0.06, 1.7), (0, y + 0.37, z))], rgb(24, 24, 28), bevel=0.02)
    s.boxes("Faders", [((0.14, 0.12, 0.5), (a, y + 0.44, z - 0.25)) for a in (-0.35, 0, 0.35)], rgb(220, 220, 228), bevel=0.02)
    s.balls("Knobs", [((0.12, 0.1, 0.12), (a, y + 0.44, z + 0.2 + b)) for a in (-0.4, 0, 0.4) for b in (0, 0.4)], rgb(200, 200, 210), subdivisions=1)
    s.boxes("Glow_led", [((5.6, 0.1, 0.1), (0, y + 0.12, z - 1.06))], CYAN_GLOW, bevel=0, glow=10)
    s.balls("Glow_led_pads", [((0.16, 0.05, 0.16), (sx * 1.85 + a, y + 0.36, z - 0.78)) for sx in (-1, 1) for a in (-0.45, -0.15, 0.15, 0.45)], rgb(170, 40, 130), subdivisions=1, glow=8)
    s.tube("Cable", [(1.2, y + 0.2, z + 1.05), (1.3, y + 0.06, z + 1.6), (0.6, y + 0.06, z + 1.9)], 0.05, DARK, corner=0.2, profile=lc.circle(6))


def _speaker_front(s, side, x, z, cones, ring_colour):
    from kit import ring

    for part, cy, r in cones:
        profile = [(0.001, 0.0), (r, 0.0), (r, 0.06), (r * 0.82, 0.06), (r * 0.3, 0.02), (0.001, 0.02)]
        s.lathe(side + part + "Cone", profile, (x, cy, z - 0.04), rgb(52, 52, 60), facing="-Y", steps=20, roughness=0.8)
        s.lathe(side + part + "Cap", [(r * 0.3, 0.0), (r * 0.24, 0.05), (0.001, 0.09)], (x, cy, z - 0.06), rgb(70, 70, 78), facing="-Y", steps=12)
        ring(side + part + "Surround__Metal", r + 0.08, 0.06, s.at((x, cy, z - 0.06)), rgb(110, 112, 118), steps=24, **METAL)
        ring("Glow_speaker_" + side + part, r + 0.2, 0.05, s.at((x, cy, z - 0.08)), ring_colour, steps=24, glow=10)


def garage_speakers(s):
    """Two worn, mismatched speakers either side of the bench: an old wooden cabinet on the left (as the
    room is seen), a battered black one with a torn grille on the right."""
    z = 20
    # Left as seen from the room is +x. Wooden cabinet with steel corners, on a low pallet.
    x = 9.5
    s.boxes("PalletLeft__WoodPlanks", [((3.8, 0.5, 3.4), (x, TOP + 0.25, z))], rgb(170, 132, 90), bevel=0.04)
    s.boxes("CabinetLeft__WoodPlanks", [((3.4, 6.0, 3.0), (x, TOP + 3.5, z))], rgb(110, 72, 46), bevel=0.08, roughness=0.6)
    corners = [((0.5, 0.5, 0.5), (x + a * 1.55, TOP + 3.5 + b * 2.85, z - 1.35)) for a in (-1, 1) for b in (-1, 1)]
    s.boxes("CornersLeft__CorrodedMetal", corners, rgb(120, 100, 84), bevel=0.06)
    s.boxes("BaffleLeft", [((3.0, 5.6, 0.06), (x, TOP + 3.5, z - 1.52))], rgb(40, 38, 40), bevel=0.01, roughness=0.9)
    _speaker_front(s, "Left", x, z - 1.52, (("Woofer", TOP + 2.3, 1.15), ("Mid", TOP + 4.7, 0.6)), CYAN_GLOW)
    s.boxes("TweeterLeft", [((1.1, 0.45, 0.1), (x, TOP + 5.95, z - 1.58))], rgb(58, 58, 66), bevel=0.05)
    s.boxes("TapeLeft", [((1.2, 0.3, 0.04), (x + 0.6, TOP + 6.25, z - 1.53), (0, 0, 10))], rgb(200, 190, 160), bevel=0)
    # Right as seen from the room is -x. Black cabinet, scuffed corners, the grille torn over the woofer.
    x = -9.5
    s.boxes("CabinetRight", [((3.2, 6.4, 2.8), (x, TOP + 3.2, z))], rgb(30, 30, 34), bevel=0.12, segments=2, roughness=0.75)
    corners = [((0.45, 0.45, 0.45), (x + a * 1.45, TOP + 3.2 + b * 3.05, z - 1.25)) for a in (-1, 1) for b in (-1, 1)]
    s.boxes("CornersRight__Metal", corners, rgb(150, 150, 156), bevel=0.06, **METAL)
    s.boxes("BaffleRight", [((2.9, 6.0, 0.06), (x, TOP + 3.2, z - 1.42))], rgb(46, 46, 52), bevel=0.01)
    _speaker_front(s, "Right", x, z - 1.42, (("Woofer", TOP + 2.2, 1.15), ("Mid", TOP + 4.6, 0.75)), CYAN_GLOW)
    grille = [
        ((2.9, 3.0, 0.05), (x, TOP + 4.7, z - 1.62)),
        ((2.9, 0.7, 0.05), (x, TOP + 0.55, z - 1.62)),
        ((1.2, 2.5, 0.05), (x - 0.85, TOP + 2.05, z - 1.62)),
    ]
    s.boxes("GrilleRight__Fabric", grille, rgb(24, 24, 28), bevel=0.01, roughness=0.95)
    s.boxes("GrilleFlap__Fabric", [((1.6, 1.2, 0.04), (x + 0.75, TOP + 1.1, z - 1.85), (-30, 0, 18))], rgb(24, 24, 28), bevel=0.01, roughness=0.95)
    s.boxes("GrilleFrame__Metal", [((3.0, 0.08, 0.06), (x, TOP + y, z - 1.64)) for y in (0.2, 6.2)] + [((0.08, 6.0, 0.06), (x + a, TOP + 3.2, z - 1.64)) for a in (-1.46, 1.46)], rgb(90, 90, 96), bevel=0, **METAL)
    s.boxes("TweeterRight", [((1.2, 0.5, 0.1), (x, TOP + 5.9, z - 1.66))], rgb(58, 58, 66), bevel=0.05)


def garage_lights(s):
    """Warm string lights scalloped round the top of the walls, caged work lamps on brackets, and four yellow
    work spots clamped to a strut over the booth (the light show drives the spots)."""
    z = 23.425
    s.boxes("Strut__Metal", [((56, 0.35, 0.35), (0, 17.0, z + 1.2))], GALV, bevel=0.03, **METAL)
    s.boxes("StrutHangers__Metal", [((0.1, 0.9, 0.1), (x, 17.6, z + 1.2)) for x in (-24, -8, 8, 24)], GALV, bevel=0, **METAL)
    for i, x in enumerate((-22, -22 + 44 / 3, 22 - 44 / 3, 22)):
        s.boxes(f"Yoke{i}__Metal", [((0.12, 1.0, 0.12), (x + a, 16.35, z + 1.2)) for a in (-0.6, 0.6)] + [((1.3, 0.12, 0.12), (x, 16.85, z + 1.2))], DARK, bevel=0.02, **METAL)
        s.boxes(f"Head{i}", [((1.1, 0.9, 0.8), (x, 15.9, z + 0.9), (-40, 0, 0))], YELLOW, bevel=0.12, segments=2, roughness=0.4)
        s.boxes(f"Guard{i}__Metal", [((1.0, 0.06, 0.06), (x, 15.9 + d * 0.3, z + 0.45 - d * 0.25), (-40, 0, 0)) for d in (-1, 0, 1)], DARK, bevel=0, **METAL)
        s.boxes(f"Glow_spot_{i}", [((0.9, 0.7, 0.06), (x, 15.75, z + 0.55), (-40, 0, 0))], WARM_GLOW, bevel=0.02, glow=12)
    # Wall lanterns: a bracket, a bulb and a wire cage, as in the reference.
    lanterns = [((-14, 12.6, HZ - 0.3), (0, 0, -1)), ((14, 12.6, HZ - 0.3), (0, 0, -1)), ((-HX + 0.3, 11.6, -12), (1, 0, 0)), ((-HX + 0.3, 11.6, 14), (1, 0, 0)), ((HX - 0.3, 11.6, -12), (-1, 0, 0)), ((HX - 0.3, 11.6, 14), (-1, 0, 0))]
    arms, bulbs, cage, caps = [], [], [], []
    for (x, y, zz), (dx, _, dz) in lanterns:
        cx, cz = x + dx * 1.1, zz + dz * 1.1
        arms.append(((max(abs(dx) * 1.2, 0.12), 0.12, max(abs(dz) * 1.2, 0.12)), (x + dx * 0.6, y + 0.9, zz + dz * 0.6)))
        arms.append(((0.4, 0.4, 0.4), (x + dx * 0.1, y + 0.9, zz + dz * 0.1)))
        bulbs.append(((0.3, 0.42, 0.3), (cx, y, cz)))
        caps.append(((0.7, 0.25, 0.7), (cx, y + 0.72, cz)))
        caps.append(((0.6, 0.12, 0.6), (cx, y - 0.62, cz)))
        for k in range(6):
            a = k * math.pi / 3
            cage.append(((0.05, 1.2, 0.05), (cx + math.cos(a) * 0.36, y, cz + math.sin(a) * 0.36)))
    s.boxes("LanternArms__Metal", arms, DARK, bevel=0.02, **METAL)
    s.boxes("LanternCaps__Metal", caps, rgb(40, 40, 44), bevel=0.04, **METAL)
    s.boxes("LanternCage__Metal", cage, rgb(40, 40, 44), bevel=0, **METAL)
    s.balls("GlowLanterns", bulbs, WARM_GLOW, subdivisions=1, glow=12)
    # String lights: scallops between hooks every 4 studs, round all four walls.
    hooks_y = 17.3
    runs = [
        [(-HX + 0.4, z_) for z_ in _span(-HZ + 0.6, HZ - 0.6)],
        [(x_, HZ - 0.4) for x_ in _span(-HX + 0.6, HX - 0.6)],
        [(HX - 0.4, z_) for z_ in _span(HZ - 0.6, -HZ + 0.6)],
        [(x_, -HZ + 0.4) for x_ in _span(HX - 0.6, -HX + 0.6)],
    ]
    bulb_specs = []
    for n, run in enumerate(runs):
        path = []
        for (ax, az), (bx, bz) in zip(run, run[1:]):
            for k in range(6):
                t = k / 6
                path.append((ax + (bx - ax) * t, hooks_y - 0.9 * 4 * t * (1 - t), az + (bz - az) * t))
            for k in (1, 3, 5):
                t = k / 6
                bulb_specs.append(((0.13, 0.18, 0.13), (ax + (bx - ax) * t, hooks_y - 0.9 * 4 * t * (1 - t) - 0.2, az + (bz - az) * t)))
        path.append((run[-1][0], hooks_y, run[-1][1]))
        s.tube(f"Wire{n}", path, 0.03, DARK, profile=lc.circle(4))
    s.boxes("GlowBulbs", bulb_specs, WARM_GLOW, bevel=0, glow=10)


def _span(a, b, step=4.0):
    count = max(1, round(abs(b - a) / step))
    return [a + (b - a) * i / count for i in range(count + 1)]


def _tyre_chair(s, x, z, facing, cushion):
    """A seat of two stacked tyres with a cushion and a backrest; `facing` is the (dx, dz) it looks along."""
    dx, dz = facing
    tyres_ = [((x, TOP + 0.45, z), 1.15, 0.38, 0.45, "y"), ((x, TOP + 1.35, z), 1.15, 0.38, 0.45, "y")]
    seat = s.lathe(f"Seat{x:.0f}{z:.0f}__Fabric", [(1.25, 0), (1.3, 0.25), (1.1, 0.45), (0.001, 0.5)], (x, TOP + 1.75, z), cushion, steps=16, roughness=0.9)
    back = s.soft(f"Back{x:.0f}{z:.0f}__Fabric", (2.2 if dz else 0.7, 1.9, 0.7 if dz else 2.2), (x - dx * 0.9, TOP + 3.05, z - dz * 0.9), cushion, round=0.3, puff=0.06, cuts=5, roughness=0.9)
    return tyres_, [seat, back]


def garage_lounge(s):
    """Tyre seats round a tyre table on an old red rug, against the right wall, in a taped bay."""
    flats(s, "Tape", tape_rect(19.8, -8.6, 31.6, 12.6), TOP, TOP + 0.02, TAPE, roughness=0.6)
    s.soft("Rug__Fabric", (10.6, 0.06, 18), (25.6, TOP + 0.03, 2), rgb(132, 38, 42), round=0.03, cuts=3, roughness=0.95)
    s.soft("RugBorder__Fabric", (9.4, 0.07, 16.8), (25.6, TOP + 0.04, 2), rgb(196, 146, 72), round=0.03, cuts=3, roughness=0.95)
    s.soft("RugField__Fabric", (8.6, 0.08, 16.0), (25.6, TOP + 0.05, 2), rgb(146, 44, 46), round=0.03, cuts=3, roughness=0.95)
    flats(s, "RugMedallion__Fabric", [[(25.6, -3.5), (28.6, 2), (25.6, 7.5), (22.6, 2)]], TOP + 0.09, TOP + 0.1, rgb(52, 40, 72), roughness=0.95)
    flats(s, "RugCentre__Fabric", [[(25.6, 0), (26.7, 2), (25.6, 4), (24.5, 2)]], TOP + 0.1, TOP + 0.11, rgb(206, 156, 80), roughness=0.95)
    all_tyres = []
    for x, z, facing, colour in (
        (29.6, 2, (-1, 0), ORANGE),
        (25.6, -2.6, (0, 1), YELLOW),
        (25.6, 6.6, (0, -1), ORANGE),
        (21.6, 2, (1, 0), YELLOW),
        (29.6, -6.4, (-1, 0), YELLOW),
        (29.6, 10.4, (-1, 0), ORANGE),
    ):
        t, _ = _tyre_chair(s, x, z, facing, colour)
        all_tyres += t
    # The table: two tyres, a round wooden top and a little potted plant.
    all_tyres += [((25.6, TOP + 0.45, 2), 1.1, 0.36, 0.45, "y"), ((25.6, TOP + 1.35, 2), 1.1, 0.36, 0.45, "y")]
    tyres(s, "Tyres__Rubber", all_tyres)
    s.lathe("TableTop__WoodPlanks", [(1.6, 0), (1.62, 0.2), (0.001, 0.22)], (25.6, TOP + 1.8, 2), WOOD, steps=20, roughness=0.6)
    s.lathe("Pot", [(0.35, 0), (0.45, 0.5), (0.001, 0.5)], (25.6, TOP + 2.02, 2.4), rgb(230, 226, 216), steps=12)
    s.balls("Succulent", [((0.18, 0.4, 0.1), (25.6 + math.cos(a) * 0.18, TOP + 2.75, 2.4 + math.sin(a) * 0.18)) for a in (0, 1.3, 2.6, 3.9, 5.2)], GREEN, subdivisions=1, roughness=0.6)
    lathes(s, "Cans", can_profile(0.5, 0.17), [(25.0, TOP + 2.02, 1.3), (26.3, TOP + 2.02, 1.6)], TEAL, steps=10, roughness=0.3)


def garage_counter(s):
    """The snack counter on the left wall: a corrugated steel front, a butcher-block top, oil-drum stools, sodas
    and snacks, and the old red soda fridge at its front end (soda and juice only: GDD content rules)."""
    x, z0, length = -29.6, 2, 18
    s.boxes("Body__Wood", [((3.0, 3.3, length), (x, TOP + 1.65, z0))], WOOD_DARK, bevel=0.04)
    ribs = [((0.12, 3.1, 0.18), (x + 1.55, TOP + 1.7, z0 - length / 2 + 0.3 + i * 0.36)) for i in range(int((length - 0.4) / 0.36))]
    s.boxes("Corrugated__Metal", ribs, GALV, bevel=0, roughness=0.4, metallic=0.6)
    s.boxes("Kick__Metal", [((0.2, 0.3, length), (x + 1.6, TOP + 0.15, z0))], STEEL, bevel=0.02, **METAL)
    s.boxes("Top__WoodPlanks", [((3.6, 0.3, length + 0.4), (x + 0.2, TOP + 3.45, z0))], WOOD, bevel=0.05, roughness=0.6)
    s.boxes("Glow_led_counter", [((0.1, 0.12, length - 1), (x + 1.95, TOP + 3.15, z0))], CYAN_GLOW, bevel=0, glow=10)
    # Oil-drum stools with padded tops.
    drums, rims, pads = [], [], []
    colours = (BLUE, YELLOW, RED, TEAL)
    for i, sz in enumerate((-5, -1, 3, 7)):
        sx = -26.3
        drum = s.lathe(f"Drum{i}__Metal", [(0.72, 0), (0.75, 0.1), (0.75, 2.15), (0.001, 2.2)], (sx, TOP, sz), colours[i], steps=16, roughness=0.45, metallic=0.4)
        drums.append(drum)
        rims += [((sx, TOP + h, sz), 0.75, 0.05, 0.05, "y") for h in (0.7, 1.45)]
        pads.append(s.lathe(f"Pad{i}__Leather", [(0.78, 0), (0.8, 0.2), (0.6, 0.38), (0.001, 0.4)], (sx, TOP + 2.2, sz), DARK, steps=16, roughness=0.6))
    tyres(s, "DrumRims__Metal", rims, colour=STEEL, steps=16, roughness=0.4, metallic=0.6)
    top = TOP + 3.6
    for name, colour, places in (
        ("BottlesOrange", ORANGE, [(x + 0.5 - j * 0.45, top, -4.6) for j in range(3)]),
        ("BottlesGreen", GREEN, [(x + 0.5 - j * 0.45, top, -3.9) for j in range(3)]),
        ("BottlesBlue", BLUE, [(x + 0.5 - j * 0.45, top, -3.2) for j in range(3)]),
    ):
        lathes(s, name, bottle_profile(1.0, 0.2), places, colour, steps=10, roughness=0.25)
    lathes(s, "CupsRed", [(0.24, 0), (0.32, 0.6), (0.001, 0.6)], [(x + 0.5, top, 5.2), (x + 0.5, top + 0.1, 5.2), (x + 0.5, top + 0.2, 5.2)], RED, steps=10)
    s.lathe("Basket", [(0.4, 0), (0.6, 0.4), (0.55, 0.42), (0.001, 0.1)], (x + 0.3, top, 1.5), rgb(200, 60, 50), steps=12)
    s.balls("Snacks", [((0.5, 0.18, 0.5), (x + 0.3, top + 0.38, 1.5))], rgb(240, 196, 80), subdivisions=1)
    s.boxes("Straws", [((0.04, 0.9, 0.04), (x + 0.5 + a, top + 0.75, 8.0 + b), (a * 40, 0, b * 40)) for a, b in ((-0.1, 0), (0.1, 0.05), (0, -0.1))], PINK, bevel=0)
    s.lathe("StrawCup", [(0.22, 0), (0.25, 0.6), (0.001, 0.6)], (x + 0.5, top, 8.0), CREAM, steps=10)
    _fridge(s)


def _fridge(s):
    """A rounded retro soda fridge against the left wall, its glass door lit from inside, facing the room (+x)."""
    x, z, w, h, d = -30.6, -9.8, 2.8, 6.2, 2.4
    s.boxes("FridgeBody__Metal", [((d, h, w), (x, TOP + h / 2 + 0.3, z))], RED, bevel=0.3, segments=2, roughness=0.3, metallic=0.3)
    s.boxes("FridgeFeet__Metal", [((0.3, 0.3, 0.3), (x + a, TOP + 0.15, z + b)) for a in (-0.9, 0.9) for b in (-1.1, 1.1)], DARK, bevel=0.04, **METAL)
    face = x + d / 2
    s.boxes("FridgeDoorFrame__Metal", [((0.14, h - 0.9, 0.22), (face + 0.05, TOP + h / 2 + 0.25, z + b)) for b in (-1.15, 1.15)] + [((0.14, 0.24, w - 0.3), (face + 0.05, TOP + y, z)) for y in (0.95, h - 0.2)], CHROME, bevel=0.04, **METAL)
    s.boxes("GlowFridge", [((0.05, h - 1.5, w - 0.6), (face - 1.6, TOP + h / 2 + 0.3, z))], FRIDGE_GLOW, bevel=0, glow=4)
    shelves = [((1.7, 0.06, w - 0.6), (face - 0.8, TOP + y, z)) for y in (1.6, 2.9, 4.2, 5.5)]
    s.boxes("FridgeShelves", shelves, rgb(220, 222, 226), bevel=0)
    rows = {"Orange": ORANGE, "Green": GREEN, "Red": RED, "Teal": TEAL}
    for (name, colour), y in zip(rows.items(), (1.66, 2.96, 4.26, 5.56)):
        places = [(face - 0.6 - (k % 2) * 0.5, TOP + y, z - 0.95 + (k // 2) * 0.38) for k in range(12)]
        lathes(s, "FridgeBottles" + name, bottle_profile(0.85, 0.15), places, colour, steps=8, roughness=0.25)
    s.boxes("FridgeGlass__Glass", [((0.04, h - 1.3, w - 0.5), (face + 0.04, TOP + h / 2 + 0.3, z))], rgb(200, 220, 230), bevel=0)
    s.boxes("FridgeHandle__Metal", [((0.2, 1.8, 0.16), (face + 0.25, TOP + h / 2 + 0.4, z + 1.0))], CHROME, bevel=0.05, **METAL)
    s.boxes("FridgeTopPanel", [((0.05, 0.6, w - 0.6), (face + 0.04, TOP + h + 0.05, z))], CREAM, bevel=0)
    s.boxes("GlowFridgeStripe", [((0.04, 0.12, w - 0.8), (face + 0.07, TOP + h + 0.05, z))], CYAN_GLOW, bevel=0, glow=8)


def garage_dancefloor(s):
    """Paint on the concrete: a purple field with pink rays, teal lightning and a big yellow star, ringed by
    hazard stripes, as in the reference; a thin teal LED line inside the stripes for the light show."""
    w, d, band = 38.0, 27.0, 1.2
    hx, hz = w / 2, d / 2
    y = TOP
    flats(s, "PaintBase__Concrete", [[(-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)]], y, y + 0.02, rgb(76, 42, 110), roughness=0.55)
    ring_ = [
        [(-hx - band, -hz - band), (hx + band, -hz - band), (hx + band, -hz), (-hx - band, -hz)],
        [(-hx - band, hz), (hx + band, hz), (hx + band, hz + band), (-hx - band, hz + band)],
        [(-hx - band, -hz), (-hx, -hz), (-hx, hz), (-hx - band, hz)],
        [(hx, -hz), (hx + band, -hz), (hx + band, hz), (hx, hz)],
    ]
    flats(s, "HazardBlack__Concrete", ring_, y, y + 0.02, rgb(30, 28, 30), roughness=0.6)
    stripes = []
    step, sw = 1.3, 0.6
    u = -hx + 0.2
    while u + sw + band < hx:
        for z0, z1 in ((-hz - band, -hz), (hz, hz + band)):
            stripes.append([(u, z0), (u + sw, z0), (u + sw + band, z1), (u + band, z1)])
        u += step
    v = -hz + 0.2
    while v + sw + band < hz:
        for x0, x1 in ((-hx - band, -hx), (hx, hx + band)):
            stripes.append([(x0, v), (x1, v + band), (x1, v + band + sw), (x0, v + sw)])
        v += step
    flats(s, "HazardYellow__Concrete", stripes, y + 0.02, y + 0.04, YELLOW, roughness=0.6)
    # Pink rays from the middle out to the edges.
    rays = []
    for i in range(10):
        a = math.pi * 2 * i / 10 + 0.15
        b = a + 0.22
        r = 30
        p, q = (math.cos(a) * r, math.sin(a) * r), (math.cos(b) * r, math.sin(b) * r)
        rays.append(_clip([(0, 0), p, q], hx - 0.05, hz - 0.05))
    flats(s, "PaintRays__Concrete", [r_ for r_ in rays if len(r_) >= 3], y + 0.02, y + 0.04, rgb(150, 52, 112), roughness=0.55)
    # Teal lightning bolts in the four quadrants, each three slanted pieces.
    bolts = []
    for sx, sz, turn in ((-1, -1, 0.5), (1, -1, -0.4), (-1, 1, -0.3), (1, 1, 0.6)):
        cx, cz = sx * 11.5, sz * 7.5
        pieces = [[(-2.6, -1.4), (0.6, -0.4), (0.4, 0.4), (-2.8, -0.6)], [(0.6, -0.4), (0.9, 1.4), (0.1, 1.4), (-0.2, 0.4)], [(-0.2, 1.0), (3.0, 2.2), (2.8, 3.0), (-0.4, 1.8)]]
        c, s_ = math.cos(turn), math.sin(turn)
        for piece in pieces:
            bolts.append([(cx + (px * c - pz * s_) * 1.3 * sx, cz + (px * s_ + pz * c) * 1.3) for px, pz in piece])
    flats(s, "PaintBolts__Concrete", [_ccw(b) for b in bolts], y + 0.04, y + 0.06, rgb(44, 148, 136), roughness=0.55)
    # The star: a yellow one, then a purple one a little smaller on top, which leaves a yellow outline.
    for name, r, colour, y0 in (("StarYellow__Concrete", 9.0, YELLOW, y + 0.06), ("StarInner__Concrete", 7.2, rgb(96, 50, 132), y + 0.08)):
        pts = []
        for i in range(10):
            a = math.pi / 2 + i * math.pi / 5
            rr = r if i % 2 == 0 else r * 0.42
            pts.append((math.cos(a) * rr, -math.sin(a) * rr))
        pieces = [[(0, 0), pts[i], pts[(i + 1) % 10]] for i in range(10)]
        flats(s, name, [_ccw(p) for p in pieces], y0, y0 + 0.02, colour, roughness=0.5)
    edge = [
        ((w - 0.6, 0.06, 0.18), (0, y + 0.05, -hz + 0.35)),
        ((w - 0.6, 0.06, 0.18), (0, y + 0.05, hz - 0.35)),
        ((0.18, 0.06, d - 0.6), (-hx + 0.35, y + 0.05, 0)),
        ((0.18, 0.06, d - 0.6), (hx - 0.35, y + 0.05, 0)),
    ]
    s.boxes("Glow_led_edge", edge, CYAN_GLOW, bevel=0, glow=8)


def _clip(poly, hx, hz):
    """Clips a convex polygon to the box |x| <= hx, |z| <= hz (Sutherland-Hodgman)."""
    def cut(points, inside, cross):
        out = []
        for i, p in enumerate(points):
            q = points[(i + 1) % len(points)]
            if inside(p):
                out.append(p)
                if not inside(q):
                    out.append(cross(p, q))
            elif inside(q):
                out.append(cross(p, q))
        return out

    def at_x(xv):
        return lambda p, q: (xv, p[1] + (q[1] - p[1]) * (xv - p[0]) / (q[0] - p[0]))

    def at_z(zv):
        return lambda p, q: (p[0] + (q[0] - p[0]) * (zv - p[1]) / (q[1] - p[1]), zv)

    for inside, cross in (
        (lambda p: p[0] <= hx, at_x(hx)),
        (lambda p: p[0] >= -hx, at_x(-hx)),
        (lambda p: p[1] <= hz, at_z(hz)),
        (lambda p: p[1] >= -hz, at_z(-hz)),
    ):
        poly = cut(poly, inside, cross)
        if not poly:
            return []
    return _ccw(poly)


def garage_propA(s):
    """Slotted-steel tool shelves in the back-left corner and along the left wall, full of paint cans,
    toolboxes, crates, a hose and boxes, with a rolling red tool chest next to them."""
    units = [
        # (centre x, centre z, width along the wall, depth, wall axis "z" = against the back wall)
        (-26.0, HZ - 1.45, 8.0, 2.4, "z"),
        (-HX + 1.45, 17.6, 8.0, 2.4, "x"),
    ]
    posts, lips, boards = [], [], []
    for cx, cz, width, depth, axis in units:
        for a in (-1, 1):
            for b in (-1, 1):
                px, pz = (cx + a * (width / 2 - 0.1), cz + b * (depth / 2 - 0.1)) if axis == "z" else (cx + b * (depth / 2 - 0.1), cz + a * (width / 2 - 0.1))
                posts.append(((0.16, 8.4, 0.16), (px, TOP + 4.2, pz)))
        for y in (0.6, 2.6, 4.6, 6.6, 8.4):
            if axis == "z":
                lips += [((width, 0.22, 0.08), (cx, TOP + y, cz + b * (depth / 2 - 0.06))) for b in (-1, 1)]
                boards.append(((width - 0.2, 0.1, depth - 0.2), (cx, TOP + y + 0.06, cz)))
            else:
                lips += [((0.08, 0.22, width), (cx + b * (depth / 2 - 0.06), TOP + y, cz)) for b in (-1, 1)]
                boards.append(((depth - 0.2, 0.1, width - 0.2), (cx, TOP + y + 0.06, cz)))
    # The side unit isn't in the blockout, so its frame collides (Solid...); the back one has the blockout's.
    s.boxes("SolidPosts__Metal", posts, rgb(120, 126, 134), bevel=0.02, roughness=0.4, metallic=0.5)
    s.boxes("Lips__Metal", lips, rgb(120, 126, 134), bevel=0.01, roughness=0.4, metallic=0.5)
    s.boxes("Boards__WoodPlanks", boards, rgb(176, 140, 96), bevel=0.02, roughness=0.8)
    # What's on the shelves, in shelf (along the wall, height) slots for each unit.
    rng = random.Random(22)
    cans = {"CansWhite": rgb(226, 226, 222), "CansYellow": YELLOW, "CansPurple": PURPLE, "CansTeal": TEAL}
    can_places = {k: [] for k in cans}
    boxes_ = {"Toolboxes__Metal": [], "CratesGreen": [], "CratesBlue": [], "Boxes__Cardboard": [], "JerryCans": []}

    def put(unit, along, y, kind):
        cx, cz, width, depth, axis = unit
        u = -width / 2 + 0.6 + along
        px, pz = (cx + u, cz) if axis == "z" else (cx, cz + u)
        return px, TOP + y + 0.11, pz, axis

    for unit in units:
        for y in (0.6, 2.6, 4.6, 6.6, 8.4):
            along = 0.0
            while along < unit[2] - 1.4:
                kind = rng.choice(["cans", "cans", "toolbox", "crate", "box", "jerry"]) if y < 8 else rng.choice(["box", "box", "cans"])
                px, py, pz, axis = put(unit, along, y, kind)
                if kind == "cans":
                    colour = rng.choice(list(cans))
                    for k in range(rng.randint(2, 3)):
                        offset = k * 0.75
                        can_places[colour].append((px + offset, py, pz) if axis == "z" else (px, py, pz + offset))
                    along += 2.4
                elif kind == "toolbox":
                    size = (1.6, 0.8, 0.9) if axis == "z" else (0.9, 0.8, 1.6)
                    boxes_["Toolboxes__Metal"].append((size, (px + (0.5 if axis == "z" else 0), py + 0.4, pz + (0 if axis == "z" else 0.5))))
                    along += 1.9
                elif kind == "crate":
                    size = (1.6, 1.0, 1.4) if axis == "z" else (1.4, 1.0, 1.6)
                    boxes_[rng.choice(["CratesGreen", "CratesBlue"])].append((size, (px + (0.5 if axis == "z" else 0), py + 0.5, pz + (0 if axis == "z" else 0.5))))
                    along += 1.9
                elif kind == "box":
                    size = (1.5, 1.1, 1.6) if axis == "z" else (1.6, 1.1, 1.5)
                    boxes_["Boxes__Cardboard"].append((size, (px + (0.4 if axis == "z" else 0), py + 0.55, pz + (0 if axis == "z" else 0.4))))
                    along += 1.8
                else:
                    size = (1.2, 1.3, 0.5) if axis == "z" else (0.5, 1.3, 1.2)
                    boxes_["JerryCans"].append((size, (px + (0.3 if axis == "z" else 0), py + 0.65, pz + (0 if axis == "z" else 0.3))))
                    along += 1.5
    for name, places in can_places.items():
        if places:
            lathes(s, name, can_profile(0.75, 0.32), places, cans[name], steps=12, roughness=0.4)
    colours = {"Toolboxes__Metal": (RED, PAINTED), "CratesGreen": (GREEN, {}), "CratesBlue": (BLUE, {}), "Boxes__Cardboard": (rgb(176, 136, 90), {"roughness": 0.9}), "JerryCans": (rgb(170, 40, 34), {})}
    for name, specs in boxes_.items():
        if specs:
            colour, look = colours[name]
            s.boxes(name, specs, colour, bevel=0.06, **look)
    # A coil of orange hose hanging on the side unit's end.
    hx_, hy, hz_ = -HX + 1.45, 5.6, 17.6 - 4.15
    kit.ring("Hose", 0.8, 0.12, s.at((hx_, hy, hz_)), ORANGE, steps=20, roughness=0.6)
    kit.ring("HoseB", 0.65, 0.12, s.at((hx_ + 0.15, hy - 0.1, hz_ - 0.1)), ORANGE, steps=20, roughness=0.6)
    # The rolling tool chest beside the back unit, and floor tape round the shelf corner.
    tx, tz = -19.4, HZ - 1.3
    s.boxes("SolidToolChest__Metal", [((3.6, 4.0, 2.0), (tx, TOP + 0.6 + 2.0, tz))], RED, bevel=0.08, **PAINTED)
    s.boxes("ChestDrawers__Metal", [((3.3, 0.5, 0.06), (tx, TOP + 1.2 + i * 0.62, tz - 1.02)) for i in range(6)], rgb(196, 54, 48), bevel=0.02, **PAINTED)
    s.boxes("ChestHandles__Metal", [((2.4, 0.08, 0.1), (tx, TOP + 1.38 + i * 0.62, tz - 1.1)) for i in range(6)], CHROME, bevel=0.02, **METAL)
    s.boxes("ChestTop__Metal", [((3.7, 0.12, 2.1), (tx, TOP + 4.66, tz))], DARK, bevel=0.03, **METAL)
    wheels = [((0.3, 0.4, 0.4), (tx + a * 1.5, TOP + 0.3, tz + b * 0.7)) for a in (-1, 1) for b in (-1, 1)]
    s.boxes("ChestWheels", wheels, DARK, bevel=0.1, segments=2)
    flats(s, "Tape", tape_rect(-HX + 0.2, 12.8, -16.8, HZ - 0.2, w=0.25), TOP, TOP + 0.02, TAPE, roughness=0.6)


def garage_propB(s):
    """An old two-tone pickup parked nose-out in its taped bay in the back-right corner, roof lights on, as in
    the reference."""
    cx = 26.0
    hw = 3.1  # half the body's width
    flats(s, "Tape", tape_rect(cx - 4.4, 12.6, HX - 0.3, HZ - 0.3), TOP, TOP + 0.02, TAPE, roughness=0.6)
    s.boxes("WheelStops__Concrete", [((1.6, 0.4, 0.6), (cx + a * 1.8, TOP + 0.2, HZ - 1.0)) for a in (-1, 1)], YELLOW, bevel=0.06)
    zf, zb = 13.3, 25.0  # nose and tail
    front_axle, rear_axle, wr = 15.9, 22.6, 1.25
    ground = TOP + 0.55

    def arch(zc, r, steps=8):
        return [(zc + r * math.cos(math.pi - math.pi * i / steps), ground + 0.3 + r * math.sin(math.pi * i / steps)) for i in range(steps + 1)]

    # The lower body, wheel arches cut in its side profile: fenders, hood and bed in one solid.
    outline = [(zf, ground + 0.5)] + arch(front_axle, wr + 0.25) + arch(rear_axle, wr + 0.25) + [(zb, ground + 0.5), (zb, ground + 3.1), (17.9, ground + 3.1), (17.9, ground + 3.45), (zf + 0.3, ground + 3.3), (zf, ground + 2.9)]
    side(s, "SolidBody__Metal", [(outline, cx - hw, cx + hw)], RUST, bevel=0.08, roughness=0.45, metallic=0.35)
    # The cab: windscreen leaning back, a flat roof, the rear window upright.
    cab = [(17.9, ground + 3.1), (17.9, ground + 3.45), (18.6, ground + 5.6), (21.0, ground + 5.6), (21.2, ground + 3.1)]
    side(s, "Cab__Metal", [(cab, cx - hw + 0.15, cx + hw - 0.15)], CREAM, bevel=0.1, roughness=0.45, metallic=0.3)
    glass = [
        ([(18.05, ground + 3.55), (18.68, ground + 5.45), (18.78, ground + 5.45), (18.15, ground + 3.55)], cx - hw + 0.4, cx + hw - 0.4),
        ([(18.7, ground + 3.6), (19.2, ground + 5.35), (20.85, ground + 5.35), (20.85, ground + 3.6)], cx - hw + 0.1, cx - hw + 0.14),
        ([(18.7, ground + 3.6), (19.2, ground + 5.35), (20.85, ground + 5.35), (20.85, ground + 3.6)], cx + hw - 0.14, cx + hw - 0.1),
        ([(21.15, ground + 3.7), (21.15, ground + 5.2), (21.25, ground + 5.2), (21.25, ground + 3.7)], cx - hw + 0.6, cx + hw - 0.6),
    ]
    side(s, "Windows", glass, rgb(40, 50, 60), roughness=0.08, metallic=0.4)
    # The bed: thin walls and a tailgate on the lower body, open at the top.
    bed = [
        ((2 * hw, 1.0, 0.25), (cx, ground + 3.6, zb - 0.12)),
        ((0.25, 1.0, zb - 21.3), (cx - hw + 0.12, ground + 3.6, (zb + 21.3) / 2)),
        ((0.25, 1.0, zb - 21.3), (cx + hw - 0.12, ground + 3.6, (zb + 21.3) / 2)),
    ]
    s.boxes("BedWalls__Metal", bed, RUST, bevel=0.06, roughness=0.45, metallic=0.35)
    s.boxes("BedFloor__WoodPlanks", [((2 * hw - 0.5, 0.06, zb - 21.6), (cx, ground + 3.13, (zb + 21.6) / 2))], WOOD_DARK, bevel=0)
    s.boxes("BedLoad__Cardboard", [((1.6, 1.0, 1.4), (cx - 1.0, ground + 3.66, 23.6)), ((1.2, 0.8, 1.2), (cx + 1.2, ground + 3.56, 22.6))], rgb(176, 136, 90), bevel=0.05)
    # A cream stripe along both sides, chrome bumpers, the grille, headlights and the roof light bar.
    stripe = [((0.06, 0.35, zb - zf - 1.0), (cx + sx * (hw + 0.02), ground + 2.3, (zf + zb) / 2 + 0.4)) for sx in (-1, 1)]
    s.boxes("Stripe", stripe, CREAM, bevel=0)
    s.boxes("Bumpers__Metal", [((2 * hw + 0.4, 0.55, 0.45), (cx, ground + 0.75, zf - 0.15)), ((2 * hw + 0.3, 0.45, 0.4), (cx, ground + 0.75, zb + 0.15))], CHROME, bevel=0.1, segments=2, **METAL)
    s.boxes("Grille__Metal", [((3.4, 1.5, 0.12), (cx, ground + 2.0, zf - 0.04))], CHROME, bevel=0.06, **METAL)
    s.boxes("GrilleSlots", [((3.0, 0.14, 0.06), (cx, ground + 1.45 + i * 0.28, zf - 0.11)) for i in range(5)], DARK, bevel=0)
    for sx in (-1, 1):
        s.lathe(f"HeadlightRim{sx}__Metal", [(0.001, 0), (0.48, 0), (0.48, 0.12), (0.001, 0.12)], (cx + sx * 2.35, ground + 2.1, zf - 0.02), CHROME, facing="-Y", steps=16, **METAL)
    s.balls("GlowHeadlights", [((0.38, 0.38, 0.08), (cx + sx * 2.35, ground + 2.1, zf - 0.16)) for sx in (-1, 1)], rgb(200, 170, 110), subdivisions=2, glow=10)
    s.boxes("TailLights", [((0.4, 0.6, 0.06), (cx + sx * (hw - 0.4), ground + 2.6, zb + 0.02)) for sx in (-1, 1)], RED, bevel=0.03)
    s.boxes("RoofBar__Metal", [((2 * hw - 0.6, 0.18, 0.3), (cx, ground + 5.75, 18.9))], DARK, bevel=0.03, **METAL)
    s.boxes("RoofHousings", [((0.75, 0.6, 0.55), (cx + a, ground + 6.1, 18.9)) for a in (-1.5, -0.5, 0.5, 1.5)], DARK, bevel=0.1)
    s.balls("GlowRoofLights", [((0.28, 0.24, 0.06), (cx + a, ground + 6.12, 18.6)) for a in (-1.5, -0.5, 0.5, 1.5)], rgb(210, 160, 70), subdivisions=1, glow=10)
    s.boxes("Mirrors", [((0.2, 0.6, 0.45), (cx + sx * (hw + 0.4), ground + 4.1, 18.4)) for sx in (-1, 1)], DARK, bevel=0.06)
    s.boxes("Handles__Metal", [((0.06, 0.12, 0.5), (cx + sx * (hw + 0.03), ground + 3.3, 20.2)) for sx in (-1, 1)], CHROME, bevel=0, **METAL)
    s.tube("Exhaust__Metal", [(cx + 1.8, ground + 0.15, 21.0), (cx + 1.8, ground + 0.15, zb + 0.4)], 0.12, STEEL, profile=lc.circle(8), **METAL)
    # Wheels: tyres turning about x, steel rims and hubcaps.
    centres = [(cx + sx * (hw - 0.35), TOP + wr, z) for sx in (-1, 1) for z in (front_axle, rear_axle)]
    tyres(s, "Wheels__Rubber", [(c, wr - 0.38, 0.38, 0.45, "x") for c in centres], steps=20)
    # A lathe facing "X" runs from its base towards Roblox -x, so each rim starts on its +x face.
    lathes(s, "Rims__Metal", [(0.001, 0), (0.78, 0), (0.78, 0.9), (0.001, 0.9)], [(x + 0.45, y, z) for x, y, z in centres], CREAM, facing="X", steps=16, **METAL)
    caps = [((0.32, 0.32, 0.32), (x + (0.45 if x > cx else -0.45), y, z)) for x, y, z in centres]
    s.balls("Hubcaps__Metal", caps, CHROME, subdivisions=1, **METAL)


def garage_disco(s):
    """A mirror ball on a short chain under the middle beam, with its little motor."""
    s.boxes("Motor__Metal", [((0.8, 0.5, 0.8), (0, CEIL - 0.95, 0))], DARK, bevel=0.06, **METAL)
    s.boxes("Chain__Metal", [((0.08, 0.32, 0.08), (0, CEIL - 1.4 - i * 0.3, 0), (0, 45 * (i % 2), 0)) for i in range(5)], CHROME, bevel=0, **METAL)
    s.balls("Ball__Foil", [((1.3, 1.3, 1.3), (0, 14.6, 0))], rgb(220, 220, 230), subdivisions=2, flat=True, metallic=1.0, roughness=0.15)


ITEMS = {
    "garage_booth": garage_booth,
    "garage_gear": garage_gear,
    "garage_speakers": garage_speakers,
    "garage_lounge": garage_lounge,
    "garage_lights": garage_lights,
    "garage_counter": garage_counter,
    "garage_dancefloor": garage_dancefloor,
    "garage_propA": garage_propA,
    "garage_propB": garage_propB,
    "garage_disco": garage_disco,
}
