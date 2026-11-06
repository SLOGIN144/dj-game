"""The street's props and buildings, in the numbers of World/StreetProps, World/Truck and Config/Buildings.

Every model stands around its pivot with its front towards -z, as the code places it.
"""
import random

import kit
from kit import rgb

WOOD = rgb(138, 98, 68)
IRON = rgb(46, 46, 58)
LEAF = rgb(47, 94, 62)
LEAF_LIGHT = rgb(55, 107, 70)
CONCRETE = rgb(74, 74, 86)
WHITE = rgb(236, 236, 244)
PURPLE = rgb(150, 90, 255)
DARK = rgb(30, 30, 38)
SODIUM = rgb(255, 186, 110)
WARM = rgb(190, 120, 55)  # Neon with bloom turns anything brighter white in the game
GLASS = rgb(28, 32, 50)
METAL = {"roughness": 0.45, "metallic": 0.5}


def street_tree(s):
    s.boxes("Planter", [((3.4, 1.2, 3.4), (0, 0.6, 0))], CONCRETE, bevel=0.1)
    s.boxes("Soil", [((2.8, 0.06, 2.8), (0, 1.22, 0))], rgb(40, 32, 28), bevel=0)
    s.lathe("Trunk", [(0.55, 1.1), (0.34, 2), (0.3, 5.2), (0.001, 5.6)], (0, 0, 0), rgb(90, 64, 48), steps=8)
    s.balls("Crown", [((3, 2.7, 3), (0, 8, 0)), ((2.2, 1.9, 2.2), (0, 9.8, 0.3))], LEAF, subdivisions=2, flat=True, roughness=0.8)
    s.balls("CrownLight", [((2, 1.9, 2), (-1.9, 7, 0.8)), ((2.1, 2, 2.1), (1.9, 7.3, -0.6))], LEAF_LIGHT, subdivisions=2, flat=True, roughness=0.8)


def street_bench(s):
    slats = [((5, 0.14, 0.45), (0, 1.55, z)) for z in (-0.52, 0, 0.52)]
    slats += [((5, 0.4, 0.14), (0, y, 0.78)) for y in (2.1, 2.65)]
    s.boxes("Slats", slats, WOOD, bevel=0.03, roughness=0.7)
    frames = []
    for x in (-2, 2):
        frames += [((0.2, 1.5, 0.2), (x, 0.75, z)) for z in (-0.6, 0.6)]
        frames += [((0.2, 0.14, 1.5), (x, 1.42, 0)), ((0.2, 1.5, 0.14), (x, 2.2, 0.72)), ((0.2, 0.12, 1.1), (x, 2.05, 0.1))]
    s.boxes("Frames", frames, IRON, bevel=0.02, **METAL)


def street_bin(s):
    s.boxes("Body", [((1.8, 2.3, 1.7), (0, 1.35, 0))], rgb(51, 92, 72), bevel=0.08, segments=2, roughness=0.5)
    s.boxes("Lid", [((2, 0.22, 1.9), (0, 2.62, 0))], rgb(42, 74, 58), bevel=0.06, roughness=0.5)
    s.boxes("Handle", [((1.5, 0.12, 0.12), (0, 2.5, 1.0))], rgb(42, 74, 58), bevel=0.02)
    for name, x in (("WheelL", -0.8), ("WheelR", 0.8)):
        s.lathe(name, [(0.001, -0.1), (0.3, -0.1), (0.3, 0.1), (0.001, 0.1)], (x, 0.3, 0.65), DARK, facing="X", steps=10)


def street_billboard(s):
    s.boxes("Frame", [((19, 10.5, 1), (0, 12, 0.4))], rgb(26, 26, 40), bevel=0.08)
    s.boxes("Posts", [((0.8, 7, 0.8), (x, 3.5, 0.4)) for x in (-6, 6)], IRON, bevel=0.06, **METAL)
    s.boxes("Plates", [((1.6, 0.14, 1.6), (x, 0.07, 0.4)) for x in (-6, 6)], IRON, bevel=0.03, **METAL)
    s.boxes("Panel", [((18, 9.6, 0.06), (0, 12, -0.12))], rgb(14, 14, 26), bevel=0)
    edge = [
        ((19.4, 0.3, 0.3), (0, 17.4, -0.05)),
        ((19.4, 0.3, 0.3), (0, 6.6, -0.05)),
        ((0.3, 10.5, 0.3), (-9.7, 12, -0.05)),
        ((0.3, 10.5, 0.3), (9.7, 12, -0.05)),
    ]
    s.boxes("GlowEdge", edge, rgb(60, 160, 255), bevel=0.03, glow=8)


def street_gate(s):
    width = 32
    pillars = [((3, 9, 3), (x, 4.5, 0)) for x in (-width / 2 - 1.5, width / 2 + 1.5)]
    s.boxes("Pillars", pillars, rgb(84, 80, 92), bevel=0.1, roughness=0.8)
    caps = [((3.5, 0.3, 3.5), (x, 9.15, 0)) for x in (-width / 2 - 1.5, width / 2 + 1.5)]
    s.boxes("Caps", caps, rgb(62, 58, 72), bevel=0.06)
    s.boxes("GlowLamps", [((1.2, 1.2, 1.2), (x, 9.95, 0)) for x in (-width / 2 - 1.5, width / 2 + 1.5)], rgb(255, 210, 160), bevel=0.2, segments=2, glow=10)
    bars = [((0.26, 6.5, 0.26), (-width / 2 + 1 + i * 1.0, 4, 0)) for i in range(31)]
    rails = [((width, 0.5, 0.4), (0, y, 0)) for y in (7.1, 1)]
    s.boxes("Bars", bars, IRON, bevel=0.03, **METAL)
    s.boxes("Rails", rails, IRON, bevel=0.05, **METAL)
    s.boxes("GlowLock", [((0.6, 1.6, 0.3), (0, 4, -0.4))], rgb(255, 60, 90), bevel=0.05, glow=10)


def street_jet(s):
    y = 5
    hull = [(0.001, 22), (0.9, 21), (2.1, 17), (2.8, 13), (2.8, -13), (2.5, -16), (1.5, -18.8), (0.001, -19.8)]
    # Tail first: the lathe runs along +Blender X, which is Roblox -X, towards the nose.
    s.lathe("Fuselage", [(r, -x) for r, x in hull], (0, y, 0), WHITE, facing="X", steps=20, roughness=0.3)
    s.boxes("Fin", [((5, 7, 0.5), (19, y + 5, 0), (0, 0, -25))], rgb(220, 220, 232), bevel=0.15, roughness=0.3)
    s.boxes("Tailplane", [((3.2, 0.35, 11), (21, y + 8, 0))], rgb(220, 220, 232), bevel=0.12, roughness=0.3)
    wings = [((6, 0.45, 14), (1, y - 1.6, side * 9), (0, side * 18, 0)) for side in (-1, 1)]
    s.boxes("Wings", wings, rgb(224, 224, 234), bevel=0.14, roughness=0.3)
    for side, name in ((-1, "EngineL"), (1, "EngineR")):
        s.lathe(name, [(0.001, -2.8), (0.8, -2.6), (1.15, -1), (1.15, 1.4), (0.9, 2.5), (0.001, 2.5)], (14, y + 1.6, side * 4), rgb(200, 200, 212), facing="X", steps=12, metallic=0.5, roughness=0.3)
    s.boxes("GlowStripe", [((27, 0.35, 5.66), (0, y - 0.8, 0))], PURPLE, bevel=0, glow=4)
    s.boxes("GlowWindows", [((0.9, 0.9, 5.66), (-10 + i * 3.4, y + 1, 0)) for i in range(7)], rgb(255, 214, 150), bevel=0.1, glow=6)
    s.boxes("GlowWingRed", [((0.6, 0.6, 0.6), (3, y - 1.4, -16))], rgb(255, 60, 60), bevel=0.1, glow=10)
    s.boxes("GlowWingGreen", [((0.6, 0.6, 0.6), (3, y - 1.4, 16))], rgb(60, 255, 120), bevel=0.1, glow=10)
    s.boxes("Airstair", [((2.6, 0.3, 6.4), (-11, y - 2.6, -5.2), (40, 0, 0))], rgb(200, 200, 210), bevel=0.05)
    gear = [((0.6, 2.8, 0.6), (x, y - 3.6, z)) for x, z in ((-12, 0), (4, 2.4), (4, -2.4))]
    s.boxes("Gear", gear, IRON, bevel=0.05, **METAL)
    for name, x, z in (("TyreN", -12, 0), ("TyreL", 4, 2.4), ("TyreR", 4, -2.4)):
        s.lathe(name, [(0.001, -0.35), (0.65, -0.35), (0.65, 0.35), (0.001, 0.35)], (x, 0.65, z), DARK, steps=10, facing="-Y")


def street_truck(s):
    s.boxes("Cargo", [((6.36, 6.4, 9.6), (0, 4.2, 2.6))], WHITE, bevel=0.12, roughness=0.5)
    s.boxes("Cab", [((6.36, 4.4, 4.2), (0, 3.2, -4.3))], WHITE, bevel=0.28, segments=2, roughness=0.4)
    s.boxes("Chassis", [((6, 0.8, 14), (0, 1.3, 0.4))], DARK, bevel=0.06)
    s.boxes("Bumper", [((6.2, 0.6, 0.4), (0, 1.2, -6.5))], rgb(90, 90, 100), bevel=0.08, metallic=0.5)
    s.boxes("Windscreen", [((5.4, 1.8, 0.1), (0, 4.0, -6.42))], rgb(60, 90, 130), bevel=0.02, roughness=0.15)
    side_windows = [((0.1, 1.5, 2.2), (x, 4.1, -4.6)) for x in (-3.19, 3.19)]
    s.boxes("SideWindows", side_windows, rgb(60, 90, 130), bevel=0.02, roughness=0.15)
    s.boxes("GlowStripe", [((6.42, 0.5, 9.66), (0, 2.7, 2.6))], PURPLE, bevel=0, glow=4)
    s.boxes("GlowHead", [((0.8, 0.6, 0.1), (x, 2.2, -6.42)) for x in (-2.2, 2.2)], rgb(255, 240, 200), bevel=0.02, glow=10)
    s.boxes("GlowTail", [((0.8, 0.6, 0.1), (x, 2.2, 7.42)) for x in (-2.4, 2.4)], rgb(255, 60, 60), bevel=0.02, glow=8)
    wheels = []
    for side in (-1, 1):
        for z in (-4.2, 5.4):
            wheels.append(
                s.lathe("Wheel", [(0.001, -0.45), (1.1, -0.45), (1.1, 0.45), (0.001, 0.45)], (side * 3.2, 1.1, z), rgb(24, 24, 30), facing="X", steps=14)
            )
    kit.join("Wheels", wheels)


def street_lamp(s):
    post = [(0.62, 0.0), (0.62, 0.22), (0.42, 0.34), (0.3, 1.1), (0.22, 1.4), (0.17, 13.4), (0.001, 13.6)]
    s.lathe("Post", post, (0, 0, 0), IRON, steps=12, **METAL)
    arm = kit.lc.bezier_path([((0, 13.2, 0), (0, 14.5, 0), (0, 14.9, -1.6), (0, 14.7, -3.4))], samples=20)
    s.tube("Arm", arm, (0.13, 0.09), IRON, **METAL)
    s.boxes("Hood", [((1.2, 0.28, 2.5), (0, 14.68, -4.1))], IRON, bevel=0.1, segments=2, **METAL)
    s.boxes("GlowLamp", [((0.95, 0.08, 2.2), (0, 14.5, -4.1))], SODIUM, bevel=0.02, glow=30)


def _windows(face, span, floors, floor_height, lowest, lit_share, rng, lit, dark, frames, skip=None):
    """Windows along one face. `face(u, y, out)` gives a point: u along the face, `out` towards the outside."""
    columns = max(1, int((span - 2) / 6))
    first = -(columns - 1) * 3
    for floor in range(floors):
        y = floor * floor_height + floor_height / 2 + 0.5
        if y - 2 < lowest:
            continue
        for column in range(columns):
            u = first + column * 6
            if skip and skip(u, y):
                continue
            (lit if rng.random() < lit_share else dark).append((u, y, face))
            frames.append((u, y, face))


def building(s, width, depth, floors, colour, trim, lit_share, lowest, seed, door=False, roof_neon=None):
    """A block whose front face is at z = 0, running back along +z."""
    rng = random.Random(seed)
    floor_height = 9
    height = floors * floor_height
    s.boxes("WallBody__Concrete", [((width, height, depth), (0, height / 2, depth / 2))], colour, bevel=0.1, roughness=0.9)

    lit, dark, frames = [], [], []
    skip = (lambda u, y: abs(u) < 6 and y < floor_height) if door else None
    _windows("front", width, floors, floor_height, lowest, lit_share, rng, lit, dark, frames, skip)
    _windows("left", depth, floors, floor_height, lowest, lit_share, rng, lit, dark, frames)
    _windows("right", depth, floors, floor_height, lowest, lit_share, rng, lit, dark, frames)

    def spec(u, y, face, size, out):
        if face == "front":
            return ((size[0], size[1], size[2]), (u, y, -out))
        x = width / 2 + out
        return ((size[2], size[1], size[0]), (x if face == "left" else -x, y, depth / 2 + u))

    s.boxes("WindowFrames", [spec(u, y, f, (3.6, 4.6, 0.3), 0.1) for u, y, f in frames], trim, bevel=0.03)
    s.boxes("Sills", [spec(u, y - 2.45, f, (4.2, 0.25, 0.5), 0.2) for u, y, f in frames], trim, bevel=0.03)
    if lit:
        s.boxes("GlowWindowsLit", [spec(u, y, f, (3, 4, 0.1), 0.28) for u, y, f in lit], WARM, bevel=0, glow=5)
    if dark:
        s.boxes("WindowsDark__Glass", [spec(u, y, f, (3, 4, 0.1), 0.28) for u, y, f in dark], GLASS, bevel=0, roughness=0.15)

    bands = [((width + 0.4, 0.5, 0.4), (0, f * floor_height, -0.1)) for f in range(1, floors) if f * floor_height > lowest]
    if bands:
        s.boxes("Bands", bands, trim, bevel=0.04)

    z = depth / 2
    edge = [
        ((width + 0.6, 1.2, 0.6), (0, height + 0.6, 0.3)),
        ((width + 0.6, 1.2, 0.6), (0, height + 0.6, depth - 0.3)),
        ((0.6, 1.2, depth), (width / 2 - 0.0, height + 0.6, z)),
        ((0.6, 1.2, depth), (-width / 2 + 0.0, height + 0.6, z)),
    ]
    s.boxes("Parapet", edge, trim, bevel=0.06)
    s.boxes("AirCon", [((3, 2, 2.4), (-width / 4, height + 1, z))], rgb(150, 150, 160), bevel=0.1, metallic=0.4)
    s.boxes("AirConFan", [((1.8, 0.1, 1.5), (-width / 4, height + 2.03, z))], rgb(70, 70, 80), bevel=0.02)
    s.lathe("WaterTank", [(0.001, 0), (1.7, 0), (1.7, 3.2), (1.4, 3.8), (0.001, 4)], (width / 4, height, z), rgb(96, 80, 70), steps=12)
    if door:
        s.boxes("Awning", [((10, 0.4, 3.2), (0, 10.4, -1.5), (-10, 0, 0))], trim, bevel=0.06)
        s.boxes("Step", [((10, 0.2, 2.4), (0, 0.1, -1.2))], rgb(90, 90, 98), bevel=0.04)
    if roof_neon:
        s.boxes("GlowRoof", [((width, 0.4, 0.4), (0, height + 0.2, -0.3))], roof_neon, bevel=0, glow=8)
        corners = [((0.4, height - lowest, 0.4), (x * (width / 2 - 0.2), lowest + (height - lowest) / 2, -0.3)) for x in (-1, 1)]
        s.boxes("GlowCorners", corners, roof_neon, bevel=0, glow=8)


def building_free(s):
    building(s, 40, 26, 3, rgb(88, 82, 92), rgb(62, 58, 68), 0.12, 0, 31, door=True)


def building_dorm(s):
    building(s, 40, 26, 3, rgb(118, 104, 112), rgb(82, 72, 82), 0.35, 0, 62, door=True)


def block_4(s):
    building(s, 36, 24, 4, rgb(84, 80, 98), rgb(62, 58, 72), 0.5, 8, 159)


def block_5(s):
    building(s, 36, 24, 5, rgb(96, 86, 104), rgb(62, 58, 72), 0.5, 8, 53)


def block_6(s):
    building(s, 36, 24, 6, rgb(90, 84, 104), rgb(62, 58, 72), 0.5, 8, 106, roof_neon=rgb(170, 90, 25))


MODELS = {
    "street_tree": street_tree,
    "street_bench": street_bench,
    "street_bin": street_bin,
    "street_billboard": street_billboard,
    "street_gate": street_gate,
    "street_jet": street_jet,
    "street_truck": street_truck,
    "street_lamp": street_lamp,
    "building_free": building_free,
    "building_dorm": building_dorm,
    "block_4": block_4,
    "block_5": block_5,
    "block_6": block_6,
}
