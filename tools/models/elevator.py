"""The glass elevator up the outside of every tower, after docs/concept/grow-a-club/07-elevator-closeup.webp:
a steel and glass shaft with blue neon tubes up its corners, and an octagonal glass cabin with warm ceiling
lights, a handrail and an arrow display under its floor.

The shaft grows with the tower, so it comes in pieces (World/Tower places them): `elevator_base` for the
first floor (its front is open below 9.5 studs for the plaza door), `elevator_segment` for every floor above,
`elevator_cap` on top, and `elevator_cabin`, which rides. Numbers from Config/PlotLayout: the shaft is 9 x 9,
a floor 16 high. Every piece's pivot is the shaft's centre at its bottom; the front (-z) faces the plaza, the
tower stands against its -x side. The floor numbers stay text from the code (they change).
"""
import math

from kit import rgb

H = 4.5  # half the shaft
FLOOR = 16
DOOR_TOP = 9.5  # the plaza door's opening at the bottom of the front (World/Tower)
STEEL = rgb(150, 156, 170)
STEEL_DARK = rgb(70, 74, 86)
GLASS = rgb(150, 190, 230)
# Neon blooms at night: glowing parts are darker than they end up looking (docs/art-pipeline.md).
BLUE_GLOW = rgb(30, 120, 220)
WARM_GLOW = rgb(200, 140, 70)
METAL = {"roughness": 0.3, "metallic": 0.8}


def _shaft(s, open_front):
    # Corner posts, and a blue neon tube on the outer side of each of the three open corners.
    posts = [((0.8, FLOOR, 0.8), (x, FLOOR / 2, z)) for x in (-H, H) for z in (-H, H)]
    s.boxes("Posts", posts, STEEL, bevel=0.08, **METAL)
    tubes = [((0.45, FLOOR, 0.45), (x, FLOOR / 2, z)) for x, z in ((H + 0.55, -H), (H + 0.55, H), (-H, -H - 0.55), (H, -H - 0.55))]
    s.boxes("GlowTubes", tubes, BLUE_GLOW, bevel=0.18, segments=2, glow=12)
    # The band at each floor, with a dark inner lip.
    band = [
        ((2 * H + 1.2, 0.7, 0.6), (0, 0.35, -H)),
        ((2 * H + 1.2, 0.7, 0.6), (0, 0.35, H)),
        ((0.6, 0.7, 2 * H), (H, 0.35, 0)),
        ((0.6, 0.7, 2 * H), (-H, 0.35, 0)),
    ]
    s.boxes("Band", band, STEEL, bevel=0.1, **METAL)
    s.boxes("GlowBand", [((2 * H - 0.4, 0.14, 0.1), (0, 0.75, -H - 0.32))], BLUE_GLOW, bevel=0, glow=10)
    # Glass on the three open sides (the tower closes -x); the front is open below the door's top on
    # the first floor.
    glass = [
        ((0.12, FLOOR - 0.8, 2 * H - 0.8), (H, FLOOR / 2 + 0.35, 0)),
        ((2 * H - 0.8, FLOOR - 0.8, 0.12), (0, FLOOR / 2 + 0.35, H)),
    ]
    low = DOOR_TOP if open_front else 0.75
    glass.append(((2 * H - 0.8, FLOOR - low, 0.12), (0, (FLOOR + low) / 2, -H)))
    s.boxes("Panes__Glass", glass, GLASS, bevel=0, roughness=0.05)
    # Mullions and a transom on each glass side.
    frame = [
        ((0.18, FLOOR - 0.7, 0.18), (H + 0.05, FLOOR / 2 + 0.35, 0)),
        ((0.18, FLOOR - 0.7, 0.18), (0, FLOOR / 2 + 0.35, H + 0.05)),
        ((0.18, 0.18, 2 * H), (H + 0.05, DOOR_TOP, 0)),
        ((2 * H, 0.18, 0.18), (0, DOOR_TOP, H + 0.05)),
        ((2 * H, 0.25, 0.25), (0, DOOR_TOP, -H - 0.05)),
    ]
    if not open_front:
        frame.append(((0.18, DOOR_TOP - 0.7, 0.18), (0, (DOOR_TOP + 0.7) / 2, -H - 0.05)))
    frame.append(((0.18, FLOOR - DOOR_TOP, 0.18), (0, (FLOOR + DOOR_TOP) / 2, -H - 0.05)))
    s.boxes("Mullions", frame, STEEL_DARK, bevel=0.03, **METAL)
    # The frame the code's floor number sits in (a 2.6 x 2 sign at y 12 on the front).
    housing = [
        ((3.4, 0.35, 0.5), (0, 13.15, -H - 0.25)),
        ((3.4, 0.35, 0.5), (0, 10.85, -H - 0.25)),
        ((0.35, 2.6, 0.5), (-1.55, 12, -H - 0.25)),
        ((0.35, 2.6, 0.5), (1.55, 12, -H - 0.25)),
    ]
    s.boxes("NumberFrame", housing, STEEL, bevel=0.06, **METAL)
    # A warm light under each band inside the shaft, as in the reference.
    s.boxes("GlowShaftLights", [((1.4, 0.14, 0.6), (x, FLOOR - 0.3, H - 0.6)) for x in (-2, 2)], WARM_GLOW, bevel=0, glow=8)


def elevator_base(s):
    _shaft(s, open_front=True)
    # The plinth the shaft stands on.
    s.boxes("Plinth", [((2 * H + 1.6, 0.5, 2 * H + 1.6), (0, 0.25, 0))], STEEL_DARK, bevel=0.08)


def elevator_segment(s):
    _shaft(s, open_front=False)


def elevator_cap(s):
    """The top of the shaft: a steel crown with a blue rim and a beacon."""
    s.boxes("Crown", [((2 * H + 1.6, 1.0, 2 * H + 1.6), (0, 0.5, 0))], STEEL, bevel=0.15, segments=2, **METAL)
    s.boxes("Lid", [((2 * H + 0.4, 0.4, 2 * H + 0.4), (0, 1.2, 0))], STEEL_DARK, bevel=0.08)
    rim = [
        ((2 * H + 1.7, 0.2, 0.15), (0, 0.5, -H - 0.82)),
        ((2 * H + 1.7, 0.2, 0.15), (0, 0.5, H + 0.82)),
        ((0.15, 0.2, 2 * H + 1.7), (H + 0.82, 0.5, 0)),
        ((0.15, 0.2, 2 * H + 1.7), (-H - 0.82, 0.5, 0)),
    ]
    s.boxes("GlowRim", rim, BLUE_GLOW, bevel=0, glow=12)
    s.lathe("Beacon", [(0.5, 0), (0.5, 0.3), (0.001, 0.3)], (0, 1.4, 0), STEEL_DARK, steps=10)
    s.lathe("GlowBeacon", [(0.35, 0), (0.3, 0.6), (0.001, 0.75)], (0, 1.7, 0), rgb(200, 40, 50), steps=10, glow=10)


def _octagon(r, cut):
    """A square of half-size r with its corners cut by `cut`, as (x, z) points."""
    return [(r, -r + cut), (r, r - cut), (r - cut, r), (-r + cut, r), (-r, r - cut), (-r, -r + cut), (-r + cut, -r), (r - cut, -r)]


def elevator_cabin(s):
    """The octagonal glass cabin. Its floor's top is at 0.4 (the code's CabinFloor), its roof at 8.6-9."""
    r, cut = 3.7, 1.1
    s.prism("Floor", _octagon(r, cut), -0.2, 0.4, STEEL, **METAL)
    s.prism("GlowFloorEdge", _octagon(r - 0.1, cut - 0.05), 0.4, 0.48, WARM_GLOW, glow=8)
    s.prism("Deck", _octagon(r - 0.4, cut - 0.15), 0.42, 0.52, rgb(60, 60, 70))
    s.prism("Under", _octagon(r + 0.2, cut + 0.05), -1.8, -0.2, STEEL_DARK, **METAL)
    # The display under the floor: arrows either side of a dark screen (the reference's "12").
    s.boxes("Display", [((4.4, 1.2, 0.12), (0, -1.0, -r - 0.2))], rgb(16, 20, 32), bevel=0.04)
    left = [(-0.3, -0.35), (0.3, 0), (-0.3, 0.35)]
    right = [(0.3, -0.35), (-0.3, 0), (0.3, 0.35)]
    s.slab("GlowArrowLeft", left, 0.06, (1.6, -1.0, -r - 0.29), rgb(60, 150, 230), glow=10)
    s.slab("GlowArrowRight", right, 0.06, (-1.6, -1.0, -r - 0.29), rgb(60, 150, 230), glow=10)
    s.boxes("GlowDisplayLine", [((2.0, 0.12, 0.05), (0, -1.0, -r - 0.28))], rgb(60, 150, 230), bevel=0, glow=8)
    # Glass all round, posts at the corners, a handrail at waist height.
    corners = _octagon(r - 0.15, cut - 0.06)
    panes, posts = [], []
    for i in range(8):
        a, b = corners[i], corners[(i + 1) % 8]
        mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        length = math.dist(a, b)
        yaw = math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))
        panes.append(((0.1, 8.0, length - 0.3), (mx, 4.5, mz), (0, -yaw, 0)))
        posts.append(((0.28, 8.2, 0.28), (a[0], 4.5, a[1])))
    s.boxes("Glass__Glass", panes, rgb(170, 200, 230), bevel=0, roughness=0.05)
    s.boxes("CabinPosts", posts, STEEL, bevel=0.05, **METAL)
    rail = [(x * 0.9, 3.6, z * 0.9) for x, z in _octagon(r - 0.3, cut - 0.1)]
    s.loop("Handrail", rail, 0.07, rgb(210, 214, 222), corner=0.25, **METAL)
    # The roof, and warm panels in the ceiling.
    s.prism("Roof", _octagon(r + 0.1, cut), 8.5, 9.1, STEEL, **METAL)
    s.prism("RoofTop", _octagon(r - 0.6, cut - 0.2), 9.1, 9.5, STEEL_DARK)
    s.boxes("GlowCeiling", [((1.6, 0.08, 1.6), (x, 8.44, z)) for x, z in ((-1.3, -1.3), (1.3, -1.3), (-1.3, 1.3), (1.3, 1.3))], WARM_GLOW, bevel=0, glow=10)
    s.prism("GlowRoofEdge", _octagon(r + 0.15, cut), 8.42, 8.5, BLUE_GLOW, glow=10)


MODELS = {
    "elevator_base": ("tower", elevator_base),
    "elevator_segment": ("tower", elevator_segment),
    "elevator_cap": ("tower", elevator_cap),
    "elevator_cabin": ("tower", elevator_cabin),
}
