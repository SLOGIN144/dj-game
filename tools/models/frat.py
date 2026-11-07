"""Floor 1, the Frat Club: its room (Shell) and its 10 items, after the reference picture Filip gave on
2026-11-07 (brick loft, string lights, pallet DJ booth, leather couches, snack bar, pool table).

Numbers are the room's own (Config/Blockouts/FloorKit with the frat theme): the origin is the middle of the
floor, the floor's top at y = 0.2, walls' inner faces at x = +-30 and z = +-24, the ceiling at 18.2. The
booth is at the back (+z), the elevator door in the front wall at x = 24. Each item is built around its
blockout's anchor (ANCHORS), read from the game; an item may reach past its blockout (the banner hangs over
the booth), the blockout's solid parts stay invisibly where they were.
"""
import math
import random

from kit import rgb

TOP = 0.2
HX, HZ = 30, 24
CEIL = 18.2

BRICK = rgb(150, 82, 62)
MORTAR_DARK = rgb(70, 44, 36)
FLOOR_WOOD = rgb(140, 94, 62)
DARK_WOOD = rgb(78, 52, 38)
CEILING_WOOD = rgb(92, 62, 44)
PALLET = rgb(196, 150, 100)
PALLET_DARK = rgb(150, 108, 70)
LEATHER = rgb(112, 66, 48)
LEATHER_DARK = rgb(88, 50, 38)
CREAM = rgb(232, 220, 200)
DARK = rgb(26, 26, 32)
STEEL = rgb(70, 72, 82)
LEAF = rgb(56, 124, 70)
LEAF_DARK = rgb(40, 96, 56)
POT = rgb(206, 200, 192)
FELT = rgb(40, 130, 70)
NIGHT = rgb(26, 30, 80)
CITY = rgb(14, 16, 34)
# Neon blooms at night, so glowing parts are much darker than they end up looking (docs/art-pipeline.md).
ORANGE_GLOW = rgb(200, 96, 28)
PINK_GLOW = rgb(170, 40, 130)
WARM_GLOW = rgb(190, 120, 55)
FIRE_GLOW = rgb(210, 90, 20)
SCREEN_GLOW = rgb(60, 110, 210)
METAL = {"roughness": 0.4, "metallic": 0.6}

# Pivots of the items: Bounds.anchor of each frat blockout, read from the game on 2026-11-07.
ANCHORS = {
    "frat_booth": (0, 0.2, 17),
    "frat_speakers": (0, 0.2, 17.4),
    "frat_lounge": (26.15, 0.2, 2),
    "frat_lights": (0, 15.4, 21.425),
    "frat_counter": (-26.45, 0.2, 2),
    "frat_dancefloor": (0, 0.2, 0),
    "frat_propA": (-24, 0.2, 22.5),
    "frat_gear": (0, 3.9, 16.6),
    "frat_register": (-25, 0.2, -14.575),
    "frat_neon": (0, 10.7, 23.8),
}


# --- pieces used more than once ------------------------------------------------------------------------


def _plant(s, prefix, x, z, scale=1.0, y=TOP):
    """A tall pot with a fern of long leaves arching out, as in the reference's corners."""
    pot = [(0.62 * scale, 0), (0.78 * scale, 1.9 * scale), (0.84 * scale, 2.0 * scale), (0.001, 2.0 * scale)]
    s.lathe(prefix + "Pot", pot, (x, y, z), POT, steps=12)
    rng = random.Random(len(prefix) * 7 + int(x * 3 + z))
    leaves, dark = [], []
    for i in range(11):
        angle = i * 2.39996
        reach = (0.7 + 0.25 * (i % 3)) * scale
        height = (2.6 + 0.35 * (i % 4)) * scale
        lean = (0.36 * scale, 0.12 * scale, 1.15 * scale)
        tip = (x + math.cos(angle) * reach * 1.5, y + height - 0.4 * scale, z + math.sin(angle) * reach * 1.5)
        mid = (x + math.cos(angle) * reach * 0.7, y + height, z + math.sin(angle) * reach * 0.7)
        (leaves if i % 2 else dark).append((lean, mid))
        (dark if i % 2 else leaves).append(((0.28 * scale, 0.1 * scale, 0.8 * scale), tip))
        rng.random()
    s.balls(prefix + "Leaves", leaves, LEAF, subdivisions=1, roughness=0.7)
    s.balls(prefix + "LeavesDark", dark, LEAF_DARK, subdivisions=1, roughness=0.7)


def _city(s, prefix, wall_x, centre_z, low_y, width, height, seed):
    """Towers and lit windows behind a side window; `wall_x` is the wall's inner face, lights towards the room."""
    rng = random.Random(seed)
    inward = -1 if wall_x > 0 else 1
    towers, lights = [], []
    z = -width / 2 + 0.3
    while z < width / 2 - 0.9:
        w, h = rng.uniform(0.9, 1.7), rng.uniform(height * 0.3, height * 0.75)
        along = centre_z + z + w / 2
        towers.append(((0.04, h, w), (wall_x + inward * 0.04, low_y + h / 2, along)))
        for _ in range(rng.randint(2, 4)):
            lights.append(((0.04, 0.26, 0.2), (wall_x + inward * 0.08, low_y + rng.uniform(0.4, max(0.5, h - 0.3)), along + rng.uniform(-w / 2 + 0.25, w / 2 - 0.25))))
        z += w + rng.uniform(0.15, 0.5)
    s.boxes(prefix + "Towers", towers, CITY, bevel=0)
    s.boxes(prefix + "GlowCity", lights, WARM_GLOW, bevel=0, glow=5)


def _windows(s, prefix, wall_x, zs):
    """Tall arched windows on a side wall, looking out on the night city."""
    inward = -1 if wall_x > 0 else 1
    low, top, half = 5.2, 12.0, 2.6
    frames, mullions, glass, arch_glass = [], [], [], []
    for z in zs:
        frames.append(((0.5, top - low, 0.4), (wall_x + inward * 0.25, (low + top) / 2, z - half - 0.2)))
        frames.append(((0.5, top - low, 0.4), (wall_x + inward * 0.25, (low + top) / 2, z + half + 0.2)))
        frames.append(((0.9, 0.35, half * 2 + 1.2), (wall_x + inward * 0.4, low - 0.15, z)))
        mullions.append(((0.16, top - low + half, 0.16), (wall_x + inward * 0.2, (low + top + half) / 2, z)))
        mullions.append(((0.16, 0.16, half * 2), (wall_x + inward * 0.2, 9.2, z)))
        glass.append(((0.04, top - low, half * 2), (wall_x + inward * 0.02, (low + top) / 2, z)))
        arch_glass.append(((0.03, half, half), (wall_x + inward * 0.01, top, z)))
        arc = [(wall_x + inward * 0.25, top + (half + 0.2) * math.sin(math.pi * i / 12), z + (half + 0.2) * math.cos(math.pi * i / 12)) for i in range(13)]
        s.tube(prefix + f"Arch{int(z)}", arc, 0.24, DARK_WOOD)
        _city(s, prefix + f"W{int(z)}", wall_x, z, low, half * 2 - 0.2, (top - low) + half - 0.4, int(z * 13 + wall_x))
    s.boxes(prefix + "Frames", frames, DARK_WOOD, bevel=0.05)
    s.boxes(prefix + "Mullions", mullions, DARK_WOOD, bevel=0.02)
    s.boxes(prefix + "GlowNight", glass, NIGHT, bevel=0, glow=1.5)
    s.balls(prefix + "GlowNightArch", arch_glass, NIGHT, subdivisions=2, glow=1.5)


def _crown(width, height):
    """A crown's outline, centred, x right and y up."""
    w, h = width / 2, height / 2
    return [(-w, -h), (w, -h), (w, h * 0.55), (w * 0.5, -h * 0.05), (0, h), (-w * 0.5, -h * 0.05), (-w, h * 0.55)]


# --- the room --------------------------------------------------------------------------------------------


def shell(s):
    s.boxes("Floor__WoodPlanks", [((HX * 2 + 1.6, 0.2, HZ * 2 + 1.6), (0, 0.1, 0))], FLOOR_WOOD, bevel=0, roughness=0.6)

    # Brick on the inner face of every wall; the front wall keeps the elevator's doorway (x 20.5..27.5).
    h, y = CEIL - TOP, (CEIL + TOP) / 2
    bricks = [
        ((HX * 2, h, 0.3), (0, y, HZ)),
        ((0.3, h, HZ * 2), (-HX, y, 0)),
        ((0.3, h, HZ * 2), (HX, y, 0)),
        ((50.5, h, 0.3), (-4.75, y, -HZ)),
        ((2.5, h, 0.3), (28.75, y, -HZ)),
        ((7, CEIL - 9.2, 0.3), (24, (CEIL + 9.2) / 2, -HZ)),
    ]
    s.boxes("Bricks__Brick", bricks, BRICK, bevel=0, roughness=0.9)
    # Brick piers between the windows, to break the long side walls.
    piers = [((0.9, h, 2.2), (sx * (HX - 0.6), y, z)) for sx in (-1, 1) for z in (-6, 9)]
    piers += [((2.2, h, 0.9), (x, y, HZ - 0.6)) for x in (-19, 19)]
    s.boxes("Piers__Brick", piers, rgb(138, 74, 56), bevel=0.06, roughness=0.9)

    skirting = [
        ((HX * 2 - 0.4, 0.6, 0.2), (0, TOP + 0.3, HZ - 0.25)),
        ((0.2, 0.6, HZ * 2 - 0.4), (-HX + 0.25, TOP + 0.3, 0)),
        ((0.2, 0.6, HZ * 2 - 0.4), (HX - 0.25, TOP + 0.3, 0)),
        ((50.1, 0.6, 0.2), (-4.95, TOP + 0.3, -HZ + 0.25)),
        ((2.1, 0.6, 0.2), (28.75, TOP + 0.3, -HZ + 0.25)),
    ]
    cornice = [
        ((HX * 2, 0.7, 0.5), (0, CEIL - 0.35, HZ - 0.3)),
        ((HX * 2, 0.7, 0.5), (0, CEIL - 0.35, -HZ + 0.3)),
        ((0.5, 0.7, HZ * 2), (-HX + 0.3, CEIL - 0.35, 0)),
        ((0.5, 0.7, HZ * 2), (HX - 0.3, CEIL - 0.35, 0)),
    ]
    s.boxes("Trim", skirting + cornice, DARK_WOOD, bevel=0.04)
    # The elevator doorway's frame, so the door reads from across the room.
    door = [
        ((0.7, 9.4, 0.6), (20.3, TOP + 4.7, -HZ + 0.3)),
        ((0.7, 9.4, 0.6), (27.7, TOP + 4.7, -HZ + 0.3)),
        ((8.1, 0.7, 0.6), (24, TOP + 9.35, -HZ + 0.3)),
    ]
    s.boxes("DoorFrame", door, STEEL, bevel=0.06, **METAL)
    s.boxes("GlowDoorFrame", [((7.2, 0.15, 0.15), (24, TOP + 9.0, -HZ + 0.62))], ORANGE_GLOW, bevel=0, glow=6)

    # The ceiling, with dark beams across it.
    s.boxes("Ceiling__WoodPlanks", [((HX * 2 + 0.6, 0.4, HZ * 2 + 0.6), (0, CEIL + 0.2, 0))], CEILING_WOOD, bevel=0)
    beams = [((1.2, 1.0, HZ * 2 - 0.6), (x, CEIL - 0.5, 0)) for x in (-21, -7, 7, 21)]
    s.boxes("Beams", beams, DARK_WOOD, bevel=0.06)

    _windows(s, "Left", -HX + 0.15, (-14, 1.5))
    _windows(s, "Right", HX - 0.15, (-15, 1.5, 16))

    # Warm sconces on the piers.
    sconces = [((0.5, 0.9, 0.7), (sx * (HX - 1.25), 9.6, z)) for sx in (-1, 1) for z in (-6, 9)]
    sconces += [((0.7, 0.9, 0.5), (x, 9.6, HZ - 1.25)) for x in (-19, 19)]
    s.boxes("GlowSconces", sconces, WARM_GLOW, bevel=0.1, glow=8)

    # The fireplace on the left wall, its chimney breast up to the ceiling, as in the reference.
    fx, fz = -HX + 1.0, 17
    s.boxes("SolidFireplace__Brick", [((2.4, 6.2, 7.4), (fx + 0.2, TOP + 3.1, fz))], rgb(128, 70, 54), bevel=0.08, roughness=0.9)
    s.boxes("Chimney__Brick", [((1.4, CEIL - 6.4, 6.2), (-HX + 0.7, 6.4 + (CEIL - 6.4) / 2, fz))], rgb(128, 70, 54), bevel=0.06, roughness=0.9)
    s.boxes("Mantel", [((2.9, 0.4, 8.2), (fx + 0.35, TOP + 6.4, fz))], DARK_WOOD, bevel=0.06)
    s.boxes("Hearth", [((1.4, 3.2, 4.2), (fx + 0.82, TOP + 1.8, fz))], rgb(24, 18, 16), bevel=0.04)
    s.balls("GlowFire", [((0.4, 1.0, 0.6), (fx + 1.2, TOP + 1.0, fz + dz)) for dz in (-1.0, 0, 1.0)], FIRE_GLOW, subdivisions=1, glow=10)
    s.boxes("Logs", [((0.5, 0.45, 3.4), (fx + 1.3, TOP + 0.45, fz), (0, d, 0)) for d in (-12, 12)], rgb(70, 46, 32), bevel=0.15)
    s.lathe("TrophyCup", [(0.3, 0), (0.12, 0.2), (0.1, 0.5), (0.42, 1.1), (0.001, 1.0)], (fx + 0.4, TOP + 6.6, fz - 2.5), rgb(220, 170, 60), steps=10, **METAL)
    s.lathe("Candles", [(0.18, 0), (0.18, 0.7), (0.001, 0.72)], (fx + 0.4, TOP + 6.6, fz + 2.6), CREAM, steps=8)
    s.boxes("GlowFlame", [((0.12, 0.2, 0.12), (fx + 0.4, TOP + 7.45, fz + 2.6))], WARM_GLOW, bevel=0.04, glow=10)

    # A dartboard on the back wall, left of the booth.
    s.lathe("Dartboard", [(0.001, 0), (1.2, 0), (1.2, 0.2), (0.001, 0.2)], (-18, 9.0, HZ - 0.15), DARK, facing="-Y", steps=20)
    s.lathe("DartRings", [(0.001, 0), (0.85, 0), (0.85, 0.05), (0.001, 0.05)], (-18, 9.0, HZ - 0.36), rgb(200, 50, 50), facing="-Y", steps=20)
    s.lathe("DartBull", [(0.001, 0), (0.3, 0), (0.3, 0.05), (0.001, 0.05)], (-18, 9.0, HZ - 0.42), rgb(230, 220, 190), facing="-Y", steps=12)

    # The pool table in the back-right corner, with its lamp. It collides (Solid...), the camera passes.
    px, pz = 21, 16.6
    s.boxes("SolidPoolTable", [((9.4, 0.9, 5.2), (px, TOP + 2.75, pz))], DARK_WOOD, bevel=0.15, segments=2)
    s.boxes("Felt__Fabric", [((8.2, 0.12, 4.0), (px, TOP + 3.22, pz))], FELT, bevel=0, roughness=0.95)
    legs = [((0.7, 2.3, 0.7), (px + a, TOP + 1.15, pz + b)) for a in (-4, 4) for b in (-2, 2)]
    s.boxes("SolidPoolLegs", legs, DARK_WOOD, bevel=0.1)  # solid too, so the table stands (MapCheck)
    pockets = [((0.5, 0.06, 0.5), (px + a, TOP + 3.24, pz + b)) for a in (-4.05, 0, 4.05) for b in (-1.95, 1.95)]
    s.boxes("Pockets", pockets, DARK, bevel=0)
    balls = {"Red": rgb(210, 40, 40), "Yellow": rgb(240, 200, 40), "Blue": rgb(40, 80, 200), "White": rgb(240, 240, 240)}
    spots = {"Red": [(1.2, 0.3), (1.6, -0.2)], "Yellow": [(1.6, 0.4), (2.0, 0)], "Blue": [(2.0, -0.4), (1.2, -0.5)], "White": [(-2.5, 0.2)]}
    for colour, places in spots.items():
        s.balls("Ball" + colour, [((0.17, 0.17, 0.17), (px + a, TOP + 3.45, pz + b)) for a, b in places], balls[colour], subdivisions=1, roughness=0.2)
    s.tube("Cue", [(px - 3.4, TOP + 3.4, pz - 1.0), (px + 1.6, TOP + 3.42, pz - 1.6)], (0.07, 0.04), rgb(210, 170, 110))
    s.boxes("PoolLampRod", [((0.08, CEIL - 9.6, 0.08), (px + a, (CEIL + 9.6) / 2, pz)) for a in (-2.5, 2.5)], DARK, bevel=0)
    s.boxes("PoolLampShade", [((7.0, 0.9, 1.6), (px, 9.3, pz))], rgb(40, 90, 60), bevel=0.2, segments=2, roughness=0.5)
    s.boxes("GlowPoolLamp", [((6.4, 0.08, 1.1), (px, 8.84, pz))], WARM_GLOW, bevel=0, glow=8)

    # An arcade cabinet in the back-right corner, facing the room.
    ax, az = 27.6, 21.6
    s.boxes("SolidArcade", [((3.0, 6.6, 2.6), (ax, TOP + 3.3, az))], rgb(150, 30, 50), bevel=0.12, segments=2)
    s.boxes("ArcadeFace", [((2.6, 2.4, 0.3), (ax, TOP + 4.6, az - 1.25), (-8, 0, 0))], DARK, bevel=0.05)
    s.boxes("Glow_screen_arcade", [((2.1, 1.8, 0.05), (ax, TOP + 4.6, az - 1.42), (-8, 0, 0))], SCREEN_GLOW, bevel=0, glow=5)
    s.boxes("ArcadeDeck", [((2.8, 0.4, 1.2), (ax, TOP + 3.0, az - 1.6), (20, 0, 0))], DARK, bevel=0.06)
    s.balls("ArcadeButtons", [((0.14, 0.08, 0.14), (ax + a, TOP + 3.25, az - 1.75)) for a in (0.2, 0.6, 1.0)], rgb(255, 210, 60), subdivisions=1)
    s.boxes("GlowMarquee", [((2.6, 0.7, 0.1), (ax, TOP + 6.25, az - 1.32))], PINK_GLOW, bevel=0, glow=8)

    # Plants in the corners and beside the booth, as in the reference.
    for name, x, z, scale in (
        ("PlantFrontLeft", -28.2, -22.2, 1.2),
        ("PlantDoor", 18.2, -22.4, 1.1),
        ("PlantArrival", 28.4, -12.4, 1.1),
        ("PlantBackLeft", -28.2, 22.2, 1.2),
        ("PlantBoothLeft", -13.4, 22.4, 1.0),
        ("PlantBoothRight", 13.4, 22.4, 1.0),
    ):
        _plant(s, name, x, z, scale)


# --- the items -------------------------------------------------------------------------------------------


def frat_booth(s):
    """Pallets stacked into a booth, an orange LED cross on its front, and the laptop on a stand."""
    z0, front = 17, 15.35
    s.boxes("Core", [((11.6, 3.1, 2.8), (0, TOP + 1.75, z0))], PALLET_DARK, bevel=0.04)
    planks = [((12.2, 0.62, 0.22), (0, TOP + 0.45 + i * 0.82, front)) for i in range(4)]
    planks += [((0.22, 0.62, 3.2), (sx * 6.0, TOP + 0.45 + i * 0.82, z0)) for sx in (-1, 1) for i in range(4)]
    s.boxes("Planks__WoodPlanks", planks, PALLET, bevel=0.04, roughness=0.8)
    blocks = [((0.9, 3.3, 0.34), (x, TOP + 1.65, front - 0.2)) for x in (-5.8, 0, 5.8)]
    s.boxes("Blocks", blocks, PALLET_DARK, bevel=0.05)
    s.boxes("Top__WoodPlanks", [((12.4, 0.3, 3.4), (0, TOP + 3.45, z0))], PALLET, bevel=0.05)
    angle = math.degrees(math.atan2(2.6, 5.0))
    cross = [((5.4, 0.22, 0.12), (sx * 2.9, TOP + 1.8, front - 0.42), (0, 0, d)) for sx in (-1, 1) for d in (angle, -angle)]
    s.boxes("Glow_led_cross", cross, ORANGE_GLOW, bevel=0, glow=10)
    # The laptop, raised on a stand behind the controller.
    s.boxes("LaptopStand", [((0.12, 0.6, 0.12), (sx, TOP + 3.9, 18.0)) for sx in (-0.9, 0.9)], STEEL, bevel=0.02, **METAL)
    s.boxes("LaptopBase", [((2.6, 0.1, 1.7), (0, TOP + 4.25, 18.0))], rgb(190, 192, 200), bevel=0.03, **METAL)
    s.boxes("LaptopLid", [((2.6, 1.7, 0.08), (0, TOP + 5.1, 18.9), (12, 0, 0))], rgb(190, 192, 200), bevel=0.02, **METAL)
    s.boxes("Glow_screen", [((2.36, 1.48, 0.03), (0, TOP + 5.1, 18.84), (12, 0, 0))], SCREEN_GLOW, bevel=0, glow=5)
    # Soda cans either side, never anything else (GDD content rules).
    s.lathe("CanRed", [(0.2, 0), (0.2, 0.62), (0.001, 0.64)], (-5.3, TOP + 3.6, 17.8), rgb(210, 40, 50), steps=10)
    s.lathe("CanBlue", [(0.2, 0), (0.2, 0.62), (0.001, 0.64)], (5.2, TOP + 3.6, 17.6), rgb(40, 110, 220), steps=10)


def frat_gear(s):
    """A two-deck controller across the front of the booth."""
    y, z = 3.9, 16.5
    s.boxes("Body", [((6.0, 0.32, 2.1), (0, y + 0.16, z))], rgb(34, 34, 40), bevel=0.06)
    for name, x in (("WheelLeft", -1.85), ("WheelRight", 1.85)):
        s.lathe(name, [(0.8, 0), (0.78, 0.08), (0.55, 0.12), (0.001, 0.12)], (x, y + 0.32, z + 0.05), rgb(120, 122, 132), steps=18, **METAL)
    s.boxes("Mixer", [((1.4, 0.06, 1.7), (0, y + 0.35, z))], rgb(24, 24, 28), bevel=0.02)
    s.boxes("Faders", [((0.14, 0.12, 0.5), (a, y + 0.42, z - 0.25)) for a in (-0.35, 0, 0.35)], rgb(220, 220, 228), bevel=0.02)
    s.balls("Knobs", [((0.12, 0.1, 0.12), (a, y + 0.42, z + 0.45)) for a in (-0.4, 0, 0.4)], rgb(200, 200, 210), subdivisions=1)
    s.boxes("Glow_led", [((5.6, 0.1, 0.1), (0, y + 0.12, z - 1.06))], ORANGE_GLOW, bevel=0, glow=10)
    s.balls("Glow_led_pads", [((0.16, 0.05, 0.16), (sx * 1.85 + a, y + 0.34, z - 0.75)) for sx in (-1, 1) for a in (-0.3, 0.3)], PINK_GLOW, subdivisions=1, glow=8)


def frat_speakers(s):
    """Two tall black cabinets with orange-lit cones, as in the reference."""
    from kit import ring

    z = 17.4
    for side, x in (("Left", -9.5), ("Right", 9.5)):
        s.boxes(side + "Cabinet", [((3.6, 7.2, 3.2), (x, TOP + 3.7, z))], DARK, bevel=0.12, segments=2, roughness=0.5)
        s.boxes(side + "Feet", [((0.5, 0.1, 0.5), (x + a, TOP + 0.05, z + b)) for a in (-1.3, 1.3) for b in (-1.1, 1.1)], DARK, bevel=0.02)
        s.boxes(side + "Baffle", [((3.2, 6.8, 0.08), (x, TOP + 3.7, z - 1.6))], rgb(38, 38, 46), bevel=0.02, roughness=0.7)
        for part, cy, r in (("Woofer", TOP + 2.6, 1.25), ("Mid", TOP + 5.3, 0.75)):
            profile = [(0.001, 0.0), (r, 0.0), (r, 0.06), (r * 0.82, 0.06), (r * 0.3, 0.02), (0.001, 0.02)]
            s.lathe(side + part + "Cone", profile, (x, cy, z - 1.64), rgb(58, 58, 68), facing="-Y", steps=20, roughness=0.8)
            s.lathe(side + part + "Cap", [(r * 0.3, 0.0), (r * 0.24, 0.05), (0.001, 0.09)], (x, cy, z - 1.66), rgb(70, 70, 80), facing="-Y", steps=12)
            ring("Glow_speaker_" + side + part, r + 0.1, 0.07, s.at((x, cy, z - 1.68)), ORANGE_GLOW, glow=10)
        s.boxes(side + "Tweeter", [((1.0, 0.45, 0.1), (x, TOP + 6.65, z - 1.66))], rgb(58, 58, 68), bevel=0.05)


def frat_lounge(s):
    """A long leather sofa against the right wall, a pallet coffee table and a rug, as in the reference."""
    x = 26.4
    s.soft("Rug__Fabric", (9.4, 0.06, 19), (24.9, TOP + 0.03, 2), rgb(120, 96, 84), round=0.03, cuts=3, roughness=0.95)
    s.soft("RugBorder__Fabric", (8.4, 0.07, 18), (24.9, TOP + 0.04, 2), rgb(150, 124, 104), round=0.03, cuts=3, roughness=0.95)
    s.boxes("Base", [((3.8, 1.0, 20.4), (x + 0.6, TOP + 0.6, 2))], LEATHER_DARK, bevel=0.15, segments=2)
    for i in range(3):
        cz = 2 - 6.6 + i * 6.6
        s.soft(f"Seat{i}__Leather", (3.4, 0.8, 6.4), (x + 0.3, TOP + 1.45, cz), LEATHER, round=0.3, puff=0.08, cuts=6, roughness=0.55)
        s.soft(f"Back{i}__Leather", (1.2, 2.6, 6.4), (x + 2.35, TOP + 2.5, cz), LEATHER, round=0.4, puff=0.1, cuts=6, roughness=0.55)
    for side, cz in (("Near", 2 - 10.6), ("Far", 2 + 10.6)):
        s.soft(f"Arm{side}__Leather", (4.0, 2.2, 1.0), (x + 0.6, TOP + 1.3, cz), LEATHER_DARK, round=0.35, cuts=5, roughness=0.55)
    s.soft("Pillows__Fabric", (0.6, 1.5, 1.6), (x + 1.5, TOP + 2.6, -5.5), CREAM, round=0.3, puff=0.1, cuts=5, roughness=0.95)
    s.soft("PillowsB__Fabric", (0.6, 1.5, 1.6), (x + 1.5, TOP + 2.6, 8.8), CREAM, round=0.3, puff=0.1, cuts=5, roughness=0.95)
    # The pallet coffee table and its cube lamp.
    tx = 22.3
    s.boxes("Table__WoodPlanks", [((2.4, 0.3, 5.0), (tx, TOP + 1.25, 2)), ((2.2, 0.3, 4.8), (tx, TOP + 0.25, 2))], PALLET, bevel=0.04)
    s.boxes("TableBlocks", [((0.5, 0.75, 0.5), (tx + a, TOP + 0.75, 2 + b)) for a in (-0.8, 0.8) for b in (-2.0, 0, 2.0)], PALLET_DARK, bevel=0.04)
    s.boxes("GlowCube", [((0.8, 0.8, 0.8), (tx, TOP + 1.8, 0.6))], WARM_GLOW, bevel=0.06, glow=8)
    s.lathe("Bowl", [(0.25, 0), (0.55, 0.3), (0.5, 0.32), (0.001, 0.1)], (tx, TOP + 1.4, 3.3), rgb(200, 200, 210), steps=12)
    s.balls("Chips", [((0.42, 0.14, 0.42), (tx, TOP + 1.65, 3.3))], rgb(240, 190, 70), subdivisions=1)


def frat_lights(s):
    """String lights criss-crossing under the ceiling, and four spot cans on a truss over the booth."""
    z = 21.425
    s.boxes("Truss", [((52, 0.25, 0.25), (0, 16.9 + dy, z + dz)) for dy in (0, 0.7) for dz in (-0.35, 0.35)], STEEL, bevel=0.03, **METAL)
    s.boxes("TrussDiagonals", [((0.12, 0.95, 0.12), (x, 17.25, z), (0, 0, 40 if i % 2 else -40)) for i, x in enumerate(range(-25, 26, 2))], STEEL, bevel=0, **METAL)
    for i, x in enumerate((-25, -25 + 50 / 3, 25 - 50 / 3, 25)):
        colour = ORANGE_GLOW if x < 0 else PINK_GLOW
        s.boxes(f"Yoke{i}", [((0.15, 0.9, 0.15), (x + a, 16.2, z)) for a in (-0.55, 0.55)], DARK, bevel=0.02)
        s.boxes(f"Can{i}", [((1.0, 1.2, 1.0), (x, 15.8, z - 0.1), (-35, 0, 0))], DARK, bevel=0.2, segments=2)
        s.boxes(f"Glow_spot_{i}", [((0.8, 0.8, 0.08), (x, 15.6, z - 0.62), (-35, 0, 0))], colour, bevel=0.03, glow=12)
    # Strands of bulbs, sagging, from wall to wall.
    strands = [
        ((-29.4, 16.6, 22.8), (29.4, 16.6, 22.8), 1.2),
        ((-29.4, 16.4, -22.8), (-29.4, 16.4, 22.8), 1.6),
        ((29.4, 16.4, -22.8), (29.4, 16.4, 22.8), 1.6),
        ((-29.4, 16.8, -22.8), (29.4, 16.8, 22.8), 3.2),
        ((-29.4, 16.8, 22.8), (29.4, 16.8, -22.8), 3.2),
        ((-29.4, 16.6, -2), (29.4, 16.6, -2), 2.6),
    ]
    bulbs = []
    for i, (a, b, sag) in enumerate(strands):
        path = []
        for k in range(17):
            t = k / 16
            path.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - sag * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t))
        s.tube(f"Wire{i}", path, 0.04, DARK)
        length = math.dist(a, b)
        count = int(length / 2.2)
        for k in range(1, count):
            t = k / count
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - sag * 4 * t * (1 - t) - 0.22, a[2] + (b[2] - a[2]) * t)
            bulbs.append(((0.26, 0.34, 0.26), p))
    s.boxes("GlowBulbs", bulbs, WARM_GLOW, bevel=0, glow=10)


def frat_counter(s):
    """The snack bar along the left wall: pallet-front counter, stools, sodas, chips and popcorn."""
    x, z0, length = -27.2, 2, 18
    s.boxes("Body", [((3.0, 3.3, length), (x, TOP + 1.65, z0))], DARK_WOOD, bevel=0.06)
    planks = [((0.2, 0.7, length - 0.4), (x + 1.55, TOP + 0.5 + i * 0.85, z0)) for i in range(4)]
    s.boxes("Front__WoodPlanks", planks, PALLET, bevel=0.04, roughness=0.8)
    s.boxes("Top__WoodPlanks", [((3.6, 0.3, length + 0.4), (x + 0.2, TOP + 3.45, z0))], PALLET_DARK, bevel=0.06)
    s.boxes("Glow_led_counter", [((0.12, 0.14, length - 1), (x + 1.75, TOP + 3.1, z0))], ORANGE_GLOW, bevel=0, glow=10)
    for i, sz in enumerate(range(-5, 10, 4)):
        s.lathe(f"Stool{i}Seat", [(0.75, 0), (0.78, 0.25), (0.001, 0.3)], (-24.2, TOP + 2.5, sz), rgb(150, 100, 60), steps=14)
        s.boxes(f"Stool{i}Legs", [((0.14, 2.5, 0.14), (-24.2 + a, TOP + 1.25, sz + b)) for a, b in ((0.45, 0), (-0.45, 0), (0, 0.45), (0, -0.45))], DARK, bevel=0.02)
        s.boxes(f"Stool{i}Ring", [((1.0, 0.08, 0.08), (-24.2, TOP + 0.9, sz + b)) for b in (-0.45, 0.45)] + [((0.08, 0.08, 1.0), (-24.2 + a, TOP + 0.9, sz)) for a in (-0.45, 0.45)], DARK, bevel=0)
    top = TOP + 3.6
    bottles = {"Red": rgb(200, 40, 50), "Blue": rgb(60, 150, 230), "Water": rgb(180, 220, 240)}
    for k, (name, colour) in enumerate(bottles.items()):
        for j in range(3):
            s.lathe(f"Bottle{name}{j}", [(0.22, 0), (0.22, 0.75), (0.1, 1.0), (0.1, 1.15), (0.001, 1.16)], (x + 0.5 - j * 0.45, top, -4.5 + k * 0.7), colour, steps=10, roughness=0.3)
    for i, bz in enumerate((0.5, 3.5)):
        s.lathe(f"Bowl{i}", [(0.3, 0), (0.7, 0.35), (0.64, 0.37), (0.001, 0.12)], (x + 0.4, top, bz), rgb(230, 230, 236), steps=12)
        s.balls(f"Snacks{i}", [((0.56, 0.18, 0.56), (x + 0.4, top + 0.38, bz))], rgb(240, 196, 80), subdivisions=1)
    # The popcorn machine at the far end.
    pz = 8.6
    s.boxes("PopcornCart", [((2.0, 0.3, 2.0), (x + 0.2, top + 0.15, pz)), ((2.0, 0.4, 2.0), (x + 0.2, top + 2.5, pz))], rgb(200, 30, 40), bevel=0.08)
    s.boxes("PopcornPosts", [((0.12, 2.1, 0.12), (x + 0.2 + a, top + 1.35, pz + b)) for a in (-0.9, 0.9) for b in (-0.9, 0.9)], rgb(230, 190, 60), bevel=0.02, **METAL)
    s.boxes("GlowPopcornGlass", [((1.7, 1.9, 1.7), (x + 0.2, top + 1.35, pz))], rgb(150, 110, 50), bevel=0.04, glow=2)
    s.balls("Popcorn", [((0.75, 0.45, 0.75), (x + 0.2, top + 0.7, pz))], rgb(250, 236, 190), subdivisions=2, flat=True)
    s.lathe("JuiceJug", [(0.35, 0), (0.4, 0.9), (0.25, 1.15), (0.001, 1.2)], (x + 0.4, top, 6.0), rgb(250, 160, 40), steps=12, roughness=0.3)


def frat_dancefloor(s):
    """A dark varnished square with an orange neon border, as in the reference."""
    w, d = 37.6, 26.8
    s.boxes("Floor__WoodPlanks", [((w, 0.06, d), (0, TOP + 0.03, 0))], rgb(92, 58, 40), bevel=0, roughness=0.3)
    edge = [
        ((w + 0.3, 0.12, 0.3), (0, TOP + 0.09, d / 2)),
        ((w + 0.3, 0.12, 0.3), (0, TOP + 0.09, -d / 2)),
        ((0.3, 0.12, d), (w / 2, TOP + 0.09, 0)),
        ((0.3, 0.12, d), (-w / 2, TOP + 0.09, 0)),
    ]
    s.boxes("Glow_led_edge", edge, ORANGE_GLOW, bevel=0, glow=10)
    inner = [((w - 3, 0.1, 0.12), (0, TOP + 0.08, sz * (d / 2 - 1.5))) for sz in (-1, 1)]
    inner += [((0.12, 0.1, d - 3), (sx * (w / 2 - 1.5), TOP + 0.08, 0)) for sx in (-1, 1)]
    s.boxes("Glow_led_inner", inner, PINK_GLOW, bevel=0, glow=6)


def frat_propA(s):
    """The FRAT CLUB banner over the booth: a cloth on two ropes, its name, a crown and a brush stroke."""
    z, y = HZ - 0.35, 14.4
    s.soft("Cloth__Fabric", (17, 4.2, 0.12), (0, y, z), rgb(236, 226, 210), round=0.05, rumple=0.0, cuts=6, roughness=0.95)
    s.boxes("Rod", [((17.6, 0.18, 0.18), (0, y + 2.2, z - 0.05))], DARK_WOOD, bevel=0.04)
    s.tube("Ropes", [(-8.6, y + 2.2, z - 0.05), (-6, CEIL - 0.9, z), (6, CEIL - 0.9, z), (8.6, y + 2.2, z - 0.05)], 0.05, rgb(180, 150, 110))
    # Facing the room from the back wall, the viewer's left is +x.
    s.text("Letters", "FRAT CLUB", 1.5, (-1.0, y + 0.15, z - 0.12), rgb(36, 24, 26))
    s.boxes("Stroke", [((10.5, 0.3, 0.04), (-1.2, y - 1.2, z - 0.09), (0, 0, 3))], rgb(200, 40, 40), bevel=0)
    s.slab("Crown", _crown(1.9, 1.3), 0.06, (7.3, y + 0.6, z - 0.1), rgb(36, 24, 26))


def frat_neon(s):
    """A pink neon crown on the brick over the pool table."""
    cx, cy, z = 16.5, 11.6, HZ - 0.35
    w, h = 5.0, 3.4
    outline = _crown(w, h)
    path = [(cx - x, cy + y, z - 0.25) for x, y in outline]  # outline x is the viewer's right: Roblox -x here
    s.loop("Glow_neon", path, 0.11, PINK_GLOW, corner=0.2, glow=12)
    s.boxes("Clips", [((0.25, 0.25, 0.3), (cx - x, cy + y, z - 0.12)) for x, y in outline], DARK, bevel=0.04)
    s.balls("Glow_neon_jewels", [((0.28, 0.28, 0.1), (cx - x, cy + h / 2 * (1.08 if x == 0 else 0.62), z - 0.25)) for x in (-w / 2, 0, w / 2)], PINK_GLOW, subdivisions=1, glow=12)


def frat_register(s):
    """The front counter: wood, a glowing crown on its front, and the till's screen, facing the doorway side (-z)."""
    x, z = -25, -14.575
    s.boxes("Counter", [((4.0, 3.0, 2.3), (x, TOP + 1.6, z))], DARK_WOOD, bevel=0.06)
    planks = [((3.9, 0.62, 0.15), (x, TOP + 0.55 + i * 0.75, z - 1.18)) for i in range(4)]
    s.boxes("Front__WoodPlanks", planks, PALLET, bevel=0.03)
    s.boxes("Top", [((4.5, 0.3, 2.7), (x, TOP + 3.25, z))], PALLET_DARK, bevel=0.06)
    s.slab("Glow_led_crown", _crown(1.8, 1.2), 0.08, (x, TOP + 1.8, z - 1.3), ORANGE_GLOW, glow=10)
    s.boxes("Glow_led_base", [((3.8, 0.12, 0.12), (x, TOP + 0.15, z - 1.22))], ORANGE_GLOW, bevel=0, glow=10)
    s.boxes("ScreenStand", [((0.2, 0.6, 0.2), (x + 0.6, TOP + 3.7, z + 0.3)), ((0.8, 0.08, 0.6), (x + 0.6, TOP + 3.44, z + 0.3))], STEEL, bevel=0.02, **METAL)
    s.boxes("Screen", [((1.6, 1.1, 0.12), (x + 0.6, TOP + 4.4, z + 0.2), (-10, 0, 0))], DARK, bevel=0.04)
    s.boxes("Glow_screen", [((1.36, 0.88, 0.03), (x + 0.6, TOP + 4.4, z + 0.12), (-10, 0, 0))], rgb(70, 160, 110), bevel=0, glow=5)
    s.boxes("CashBox", [((1.4, 0.45, 1.0), (x - 0.9, TOP + 3.62, z + 0.1))], rgb(40, 42, 50), bevel=0.06)
    _plant(s, "RegisterPlant", x - 3.1, z + 0.2, 0.75)


ITEMS = {
    "frat_booth": frat_booth,
    "frat_gear": frat_gear,
    "frat_speakers": frat_speakers,
    "frat_lounge": frat_lounge,
    "frat_lights": frat_lights,
    "frat_counter": frat_counter,
    "frat_dancefloor": frat_dancefloor,
    "frat_propA": frat_propA,
    "frat_neon": frat_neon,
    "frat_register": frat_register,
}
