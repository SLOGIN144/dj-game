"""The dorm room and its 16 items, in the room's own numbers from Config/Blockouts/Dorm.luau.

Each builder takes a Space. Placed with the blockout's anchor it makes the model's GLB; placed at
the origin, all together, it makes the whole room for the review render.
"""
import math
import random

from kit import rgb

WALL = rgb(190, 168, 214)
TRIM = rgb(70, 62, 84)
WOOD = rgb(150, 106, 86)
DARK_WOOD = rgb(96, 66, 52)
LIGHT_WOOD = rgb(186, 140, 112)
DARK = rgb(26, 26, 32)
PURPLE = rgb(150, 90, 255)
PINK = rgb(255, 70, 200)
NIGHT = rgb(26, 34, 82)
CITY = rgb(14, 16, 34)
WINDOW_LIGHT = rgb(255, 196, 120)
LEAF = rgb(56, 124, 70)
POT = rgb(200, 200, 212)
LINEN = rgb(226, 222, 214)
PILLOW = rgb(236, 234, 242)
CONE = rgb(58, 58, 68)
BAFFLE = rgb(38, 38, 46)

# Pivots of the items: Bounds.anchor of each blockout, read from the game on 2026-11-06.
ANCHORS = {
    "dorm_discoball": (-2, 10.3, 10),
    "dorm_curtains": (-17.575, 4.5, 14),
    "dorm_partylights": (0, 11.8, 26.9),
    "dorm_laptop": (-2.2, 3.4, 25.525),
    "dorm_speaker": (6.4, 0.2, 26.04),
    "dorm_lamp": (-5.25, 3.405, 26.925),
    "dorm_posters": (17.9275, 6.4, 11.6),
    "dorm_register": (-15, 0.2, 1),
    "dorm_desk": (13.825, 0.1, 4.1),
    "dorm_bed": (14.5, 0.2, 11.6),
    "dorm_controller": (0.9, 3.17, 25),
    "dorm_neon": (-13.2, 8.6, 27.9),
    "dorm_fridge": (-16.1, 0.2, 21.2),
    "dorm_rug": (-2, 0.2, 10),
    "dorm_beanbags": (-12.2, -0.3, 5.5),
    "dorm_led": (0, 13.075, 12.0875),
}


def _bed(s, prefix, cx, cz, blanket, fold):
    """A bed with its headboard towards +z, on the floor at y = 0.2."""
    y = 0.2
    posts = [((0.5, 2.6, 0.5), (cx + x, y + 1.3, cz + 4.25)) for x in (-2.75, 2.75)]
    posts += [((0.5, 1.75, 0.5), (cx + x, y + 0.875, cz - 4.25)) for x in (-2.75, 2.75)]
    rails = [((0.35, 0.6, 8.2), (cx + x, y + 0.85, cz)) for x in (-2.82, 2.82)]
    boards = [((5.2, 1.5, 0.28), (cx, y + 1.65, cz + 4.3)), ((5.2, 0.95, 0.28), (cx, y + 1.1, cz - 4.3))]
    s.boxes(prefix + "Frame", posts + rails + boards, WOOD, roughness=0.55)
    s.boxes(prefix + "Slats", [((5.3, 0.14, 8.1), (cx, y + 1.02, cz))], DARK_WOOD, bevel=0.02)
    s.soft(prefix + "Mattress__Fabric", (5.3, 0.62, 7.7), (cx, y + 1.36, cz + 0.22), LINEN, round=0.16, roughness=0.9)
    s.soft(prefix + "Blanket__Fabric", (5.6, 0.82, 5.5), (cx, y + 1.36, cz - 1.28), blanket, round=0.2, puff=0.05, rumple=0.05, cuts=10, roughness=0.95)
    s.soft(prefix + "Fold__Fabric", (5.66, 0.9, 1.05), (cx, y + 1.38, cz + 1.75), fold, round=0.2, roughness=0.95)
    s.soft(prefix + "Pillow__Fabric", (3.3, 0.42, 1.6), (cx, y + 1.92, cz + 3.15), PILLOW, round=0.2, puff=0.1, cuts=8, roughness=0.95)


def _plant(s, prefix, x, z, scale, y=0.2):
    """A pot with broad leaves arching out, as in docs/concept/dorm.webp."""
    pot = [(0.5 * scale, 0), (0.68 * scale, 1.2 * scale), (0.74 * scale, 1.3 * scale), (0.001, 1.3 * scale)]
    s.lathe(prefix + "Pot", pot, (x, y, z), POT, steps=12)
    leaves = []
    for i in range(7):
        angle = i * 2.4
        reach = (0.55 + 0.1 * (i % 3)) * scale
        height = (1.9 + 0.28 * (i % 4)) * scale
        leaves.append(((0.32 * scale, 0.14 * scale, 0.32 * scale), (x, y + (1.4 + 0.1 * i) * scale, z)))
        leaves.append(
            ((0.42 * scale, 0.1 * scale + 0.06, 0.8 * scale), (x + math.cos(angle) * reach, y + height, z + math.sin(angle) * reach))
        )
    s.balls(prefix + "Leaves", leaves, LEAF, subdivisions=1, roughness=0.7)


def _chair(s, prefix, x, y, z, back_x=0.0, back_z=0.0):
    """An office chair; the back sits towards (back_x, back_z)."""
    star = [((1.9, 0.14, 0.26), (x, y, z)), ((0.26, 0.14, 1.9), (x, y, z))]
    s.boxes(prefix + "ChairBase", star + [((0.26, 1.5, 0.26), (x, y + 0.75, z))], DARK, bevel=0.03)
    s.soft(prefix + "ChairSeat__Fabric", (2, 0.32, 2), (x, y + 1.6, z), rgb(44, 44, 54), round=0.12, cuts=4)
    back = (2, 2.2, 0.3) if back_z else (0.3, 2.2, 2)
    s.soft(prefix + "ChairBack__Fabric", back, (x + back_x, y + 2.8, z + back_z), rgb(44, 44, 54), round=0.1, cuts=4)


def _city(s, prefix, centre, width, height, axis, seed):
    """Towers and lit windows behind a night window, as the blockout's skyline."""
    rng = random.Random(seed)
    towers, lights = [], []
    x = -width / 2 + 0.5
    base = centre[1] - height / 2
    while x < width / 2 - 1.3:
        w, h = rng.uniform(1.2, 2.2), rng.uniform(height * 0.35, height * 0.8)
        along = x + w / 2

        def spot(a, up, front=0.0):
            return (centre[0] + a, up, centre[2] - front) if axis == "z" else (centre[0] + front, up, centre[2] + a)

        size = (w, h, 0.05) if axis == "z" else (0.05, h, w)
        towers.append((size, spot(along, base + h / 2)))
        for _ in range(rng.randint(2, 4)):
            lit = (0.25, 0.3, 0.05) if axis == "z" else (0.05, 0.3, 0.25)
            lights.append((lit, spot(along + rng.uniform(-w / 2 + 0.3, w / 2 - 0.3), base + rng.uniform(0.5, max(0.6, h - 0.4)), 0.04)))
        x += w + rng.uniform(0.2, 0.7)
    s.boxes(prefix + "Towers", towers, CITY, bevel=0)
    s.boxes(prefix + "GlowCity", lights, WINDOW_LIGHT, bevel=0, glow=5)


def shell(s):
    s.boxes("Floor__WoodPlanks", [((37, 0.2, 33), (0, 0.1, 12.5))], LIGHT_WOOD, bevel=0, roughness=0.6)
    for name, size, at in (
        ("WallBack", (38, 14, 1), (0, 7, 28.5)),
        ("WallLeft", (1, 14, 33), (18.5, 7, 12)),
        ("WallRight", (1, 14, 33), (-18.5, 7, 12)),
        ("WallFrontLeft", (16, 14, 1), (10.5, 7, -4.5)),
        ("WallFrontRight", (16, 14, 1), (-10.5, 7, -4.5)),
        ("WallOverDoor", (5, 5.4, 1), (0, 11.3, -4.5)),
    ):
        s.boxes(name, [(size, at)], WALL, bevel=0.06, roughness=0.85)
    skirting = [
        ((36, 0.5, 0.14), (0, 0.45, 27.93)),
        ((0.14, 0.5, 32), (17.93, 0.45, 12)),
        ((0.14, 0.5, 32), (-17.93, 0.45, 12)),
        ((15.5, 0.5, 0.14), (10.25, 0.45, -3.93)),
        ((15.5, 0.5, 0.14), (-10.25, 0.45, -3.93)),
    ]
    s.boxes("Skirting", skirting, TRIM, bevel=0.03)
    s.soft("Mat__Fabric", (6, 0.08, 2.6), (0, 0.24, -2.4), rgb(96, 60, 150), round=0.03, cuts=3)

    # The night window over the desk.
    frame = [
        ((14.4, 0.4, 0.3), (-2, 11.5, 27.85)),
        ((14.4, 0.4, 0.3), (-2, 5.7, 27.85)),
        ((0.4, 6.2, 0.3), (-9, 8.6, 27.85)),
        ((0.4, 6.2, 0.3), (5, 8.6, 27.85)),
        ((0.3, 5.4, 0.2), (-2, 8.6, 27.72)),
        ((15, 0.3, 0.6), (-2, 5.4, 27.65)),
    ]
    s.boxes("WindowFrame", frame, TRIM, bevel=0.04)
    s.boxes("GlowNight", [((13.6, 5.4, 0.1), (-2, 8.6, 27.9))], NIGHT, bevel=0, glow=2)
    _city(s, "", (-2, 8.6, 27.84), 13.4, 5.2, "z", 11)

    # The desk under the window, with drawers on its left and a chair pushed aside.
    s.boxes("DeskTop", [((10, 0.4, 4), (-2, 3.2, 26))] + [((0.4, 3, 0.4), (2.6, 1.7, z)) for z in (24.4, 27.6)], WOOD, bevel=0.04)
    s.boxes("Drawers", [((2.8, 3, 3.6), (-5.6, 1.7, 26))], WOOD, bevel=0.04)
    fronts = [((2.4, 0.8, 0.1), (-5.6, y, 24.17)) for y in (0.75, 1.65, 2.55)]
    s.boxes("DrawerFronts", fronts, LIGHT_WOOD, bevel=0.02)
    s.boxes("Handles", [((0.8, 0.1, 0.1), (-5.6, y, 24.08)) for y in (0.75, 1.65, 2.55)], DARK, bevel=0.01)
    s.boxes("GlowDeskStrip", [((9.6, 0.12, 0.12), (-2, 2.9, 24.08))], PURPLE, bevel=0, glow=6)
    _chair(s, "", -8.1, 0.3, 21.9, back_z=0.8)
    s.lathe("Mug", [(0.2, 0), (0.22, 0.4), (0.17, 0.4), (0.15, 0.08), (0.001, 0.08)], (2.0, 3.4, 26.6), rgb(90, 50, 140), steps=10)

    # The bookshelf in the front-left corner, open towards the room (-x).
    sides = [((2, 9, 0.2), (17, 4.7, z)) for z in (-3.9, 0.9)]
    levels = [((2, 0.2, 5), (17, y, -1.5)) for y in (0.3, 2.7, 5.1, 7.5, 9.1)]
    s.boxes("Shelf", sides + levels + [((0.2, 9, 5), (17.9, 4.7, -1.5))], DARK_WOOD, bevel=0.02)
    rng = random.Random(7)
    for name, colour, y in (("BooksRed", rgb(110, 60, 90), 0.4), ("BooksBlue", rgb(60, 70, 120), 2.8), ("BooksGold", rgb(200, 180, 120), 5.2)):
        books, z = [], -3.5
        while z < 0.3:
            thick, tall = rng.uniform(0.28, 0.5), rng.uniform(1.2, 1.9)
            books.append(((1.2, tall, thick), (16.8, y + tall / 2, z + thick / 2)))
            z += thick + (0.6 if rng.random() < 0.15 else 0.03)
        s.boxes(name, books, colour, bevel=0.02)
    s.balls("ShelfPlant", [((0.6, 0.55, 0.6), (17, 9.7, -1.5)), ((0.4, 0.4, 0.4), (16.6, 9.5, -1.0))], LEAF, subdivisions=1)

    # A floating shelf on the right wall, as on the concept.
    s.boxes("WallShelf", [((1.2, 0.2, 4), (-17.3, 9.6, 24))], WOOD, bevel=0.03)
    s.boxes("WallBooks", [((0.9, 1.3, 0.35), (-17.3, 10.35, 23 + i * 0.42)) for i in range(4)], rgb(60, 70, 120), bevel=0.02)

    _bed(s, "", 14.5, 23.5, rgb(110, 70, 190), rgb(170, 140, 225))

    # The night stand and its lamp.
    s.boxes("NightStand", [((2.2, 2.4, 2.2), (16.8, 1.4, 17.3))], DARK_WOOD, bevel=0.05)
    s.boxes("NightDrawer", [((0.08, 0.8, 1.8), (15.68, 1.9, 17.3))], WOOD, bevel=0.01)
    s.lathe("LampBase", [(0.4, 0), (0.42, 0.1), (0.08, 0.16), (0.07, 0.3), (0.001, 0.3)], (16.8, 2.6, 17.3), DARK, steps=10)
    s.lathe("GlowLampShade", [(0.65, 0), (0.45, 1.05), (0.001, 1.1)], (16.8, 2.85, 17.3), rgb(255, 214, 160), steps=12, glow=6)

    _plant(s, "Door", -16.4, -2.8, 1)
    _plant(s, "Bed", 9.6, 26.6, 1.2)


def dorm_laptop(s):
    s.boxes("Base", [((3, 0.12, 2), (-2.2, 3.46, 25.4))], rgb(60, 62, 70), bevel=0.03, metallic=0.4, roughness=0.4)
    s.boxes("Keys", [((2.6, 0.03, 1.0), (-2.2, 3.53, 25.2))], rgb(30, 30, 36), bevel=0)
    s.boxes("Lid", [((3, 2, 0.08), (-2.2, 4.5, 26.62), (15, 0, 0))], rgb(60, 62, 70), bevel=0.02, metallic=0.4, roughness=0.4)
    s.boxes("Glow_screen", [((2.76, 1.76, 0.03), (-2.2, 4.5, 26.56), (15, 0, 0))], rgb(70, 110, 220), bevel=0, glow=4)


def dorm_lamp(s):
    s.lathe("Base", [(0.42, 0), (0.42, 0.08), (0.1, 0.14), (0.001, 0.14)], (-5.4, 3.41, 27.1), DARK, steps=12)
    s.tube("Arm", [(-5.4, 3.5, 27.1), (-5.5, 4.5, 27.2), (-5.4, 5.45, 27.1), (-5.25, 5.75, 26.85)], (0.05, 0.05), DARK)
    s.lathe("Shade", [(0.5, 0), (0.22, 0.42), (0.001, 0.46)], (-5.2, 5.5, 26.7), rgb(46, 44, 56), steps=12)
    s.lathe("Glow_bulb", [(0.001, 0), (0.42, 0.01), (0.001, 0.02)], (-5.2, 5.48, 26.7), rgb(255, 200, 130), steps=10, glow=12)


def dorm_desk(s):
    s.boxes("Top", [((4, 0.4, 5.8), (15.8, 3.2, 4.1))] + [((0.4, 3, 0.4), (14.2, 1.7, z)) for z in (1.5, 6.7)], WOOD, bevel=0.04)
    s.boxes("Drawers", [((2.2, 3, 2.6), (16.6, 1.7, 2.5))], WOOD, bevel=0.04)
    s.boxes("Fronts", [((0.08, 0.8, 2.2), (15.46, y, 2.5)) for y in (1.0, 1.9, 2.8)], LIGHT_WOOD, bevel=0.015)
    _chair(s, "", 11, 0.3, 4.1, back_x=-1.0)
    s.lathe("Mug", [(0.2, 0), (0.22, 0.4), (0.17, 0.4), (0.15, 0.08), (0.001, 0.08)], (14.6, 3.4, 5.2), rgb(220, 90, 140), steps=10)


def dorm_rug(s):
    s.soft("Rug__Fabric", (14, 0.05, 10), (-2, 0.225, 10), rgb(150, 112, 214), round=0.02, cuts=3)
    s.soft("Inner__Fabric", (12.4, 0.06, 8.4), (-2, 0.23, 10), rgb(196, 160, 250), round=0.02, cuts=3)


def dorm_speaker(s):
    y, x, z = 0.2, 6.4, 26.4
    feet = [((0.3, 0.16, 0.3), (x + a, y + 0.08, z + b)) for a in (-0.7, 0.7) for b in (-0.65, 0.65)]
    s.boxes("Feet", feet, DARK, bevel=0.02)
    s.boxes("Cabinet", [((1.9, 3.44, 1.7), (x, y + 1.88, z + 0.05))], DARK, bevel=0.07, segments=2, roughness=0.5)
    s.boxes("Baffle", [((1.66, 3.2, 0.06), (x, y + 1.88, z - 0.82))], BAFFLE, bevel=0.02, roughness=0.7)
    woofer, tweeter = y + 1.18, y + 2.78
    s.lathe("WooferCone", [(0.001, 0.0), (0.62, 0.0), (0.62, 0.05), (0.52, 0.05), (0.2, 0.015), (0.001, 0.015)], (x, woofer, z - 0.85), CONE, facing="-Y", roughness=0.8)
    s.lathe("TweeterCone", [(0.001, 0.0), (0.36, 0.0), (0.36, 0.05), (0.28, 0.05), (0.1, 0.015), (0.001, 0.015)], (x, tweeter, z - 0.85), CONE, facing="-Y", roughness=0.8)
    s.lathe("WooferCap", [(0.2, 0.0), (0.17, 0.04), (0.08, 0.07), (0.001, 0.08)], (x, woofer, z - 0.86), CONE, facing="-Y", steps=12, roughness=0.5)
    s.lathe("TweeterCap", [(0.1, 0.0), (0.08, 0.03), (0.001, 0.05)], (x, tweeter, z - 0.86), CONE, facing="-Y", steps=12, roughness=0.5)
    from kit import ring

    ring("Glow_speaker_woofer", 0.7, 0.045, s.at((x, woofer, z - 0.87)), PURPLE, glow=8)
    ring("Glow_speaker_tweeter", 0.44, 0.04, s.at((x, tweeter, z - 0.87)), PURPLE, glow=8)


def dorm_posters(s):
    frames = [((0.1, 3.2, 2.4), (17.95, 8, z)) for z in (8.6, 11.6, 14.6)]
    s.boxes("Frames", frames, rgb(30, 28, 40), bevel=0.02)
    s.balls("Disc", [((0.03, 0.9, 0.9), (17.88, 8.2, 8.6))], rgb(230, 60, 110))
    s.boxes("Waves", [((0.05, 0.3, 1.9), (17.88, y, 11.6), (15, 0, 0)) for y in (8.8, 8.1, 7.4)], rgb(140, 90, 220), bevel=0)
    s.boxes("Star", [((0.05, 1.3, 1.3), (17.88, 8.1, 14.6), (a, 0, 0)) for a in (0, 45)], PINK, bevel=0)


def dorm_led(s):
    strips = [
        ((35.6, 0.25, 0.25), (0, 13.2, 27.85)),
        ((0.25, 0.25, 31.6), (17.85, 13.2, 12)),
        ((0.25, 0.25, 31.6), (-17.85, 13.2, 12)),
    ]
    s.boxes("Glow_led", strips, PURPLE, bevel=0.03, glow=8)


def dorm_beanbags(s):
    s.balls("BagPurple__Fabric", [((1.75, 1.2, 1.75), (-13.4, 1.38, 7.2)), ((1.3, 0.75, 1.3), (-13.4, 1.95, 7.3))], rgb(130, 70, 170), roughness=0.95)
    s.balls("BagDark__Fabric", [((1.55, 1.05, 1.55), (-10.8, 1.23, 3.6)), ((1.15, 0.65, 1.15), (-10.8, 1.72, 3.7))], rgb(40, 38, 60), roughness=0.95)


def dorm_fridge(s):
    s.boxes("Body", [((3.4, 5.9, 3.2), (-16.2, 3.2, 21.2))], rgb(232, 232, 240), bevel=0.12, segments=2, roughness=0.35)
    s.boxes("Feet", [((0.3, 0.1, 0.3), (-16.2 + a, 0.25, 21.2 + b)) for a in (-1.2, 1.2) for b in (-1.2, 1.2)], DARK, bevel=0.01)
    s.boxes("GlowDoor", [((0.1, 5.1, 2.6), (-14.47, 3.2, 21.2))], rgb(120, 200, 255), bevel=0.01, glow=2)
    s.boxes("Handle", [((0.14, 2.4, 0.14), (-14.35, 3.2, 22.3))], rgb(120, 120, 130), bevel=0.03, metallic=0.8, roughness=0.3)
    cans = {"Red": rgb(255, 80, 120), "Blue": rgb(80, 160, 255), "Orange": rgb(255, 170, 60)}
    rows = [(4.7, ("Red", "Blue")), (3.2, ("Orange", "Red")), (1.7, ("Blue", "Orange"))]
    grouped = {name: [] for name in cans}
    for y, pair in rows:
        for z, name in zip((20.6, 21.4), pair):
            grouped[name].append(((0.2, 0.9, 0.5), (-14.38, y, z)))
    for name, specs in grouped.items():
        s.boxes("Can" + name, specs, cans[name], bevel=0.05)


def dorm_curtains(s):
    frame = [
        ((0.3, 0.4, 9.4), (-17.85, 11.5, 14)),
        ((0.3, 0.4, 9.4), (-17.85, 5.7, 14)),
        ((0.3, 6.2, 0.4), (-17.85, 8.6, 9.5)),
        ((0.3, 6.2, 0.4), (-17.85, 8.6, 18.5)),
        ((0.15, 5.4, 0.25), (-17.72, 8.6, 14)),
    ]
    s.boxes("Frame", frame, TRIM, bevel=0.04)
    s.boxes("GlowNight", [((0.1, 5.4, 8.6), (-17.9, 8.6, 14))], NIGHT, bevel=0, glow=2)
    _city(s, "", (-17.84, 8.6, 14), 8.4, 5.2, "x", 23)
    s.boxes("Rod", [((0.18, 0.18, 11), (-17.5, 12, 14))], rgb(64, 60, 74), bevel=0.04, metallic=0.5)
    folds = []
    for centre in (9.6, 18.4):
        for i in range(4):
            folds.append(((0.5 if i % 2 else 0.38, 7.4, 0.68), (-17.4, 8.2, centre - 1.02 + i * 0.68)))
    s.boxes("Curtains__Fabric", folds, rgb(150, 60, 200), bevel=0.12, segments=2, roughness=0.95)


def dorm_controller(s):
    s.boxes("Body", [((2.6, 0.2, 1.4), (0.9, 3.5, 25.0))], rgb(40, 40, 46), bevel=0.04)
    for name, x in (("WheelA", 1.5), ("WheelB", 0.3)):
        s.lathe(name, [(0.45, 0), (0.43, 0.06), (0.3, 0.09), (0.001, 0.09)], (x, 3.6, 25.05), rgb(90, 90, 100), steps=14, metallic=0.6, roughness=0.35)
    s.boxes("Faders", [((0.12, 0.08, 0.5), (0.9 + a, 3.63, 25.2)) for a in (-0.15, 0.15)], rgb(200, 200, 210), bevel=0.01)
    s.boxes("Glow_screen", [((2.4, 0.04, 0.1), (0.9, 3.61, 24.38))], rgb(80, 220, 255), bevel=0, glow=8)


def dorm_register(s):
    s.boxes("Counter", [((4, 2.8, 2.4), (-15, 1.6, 1.0))], rgb(50, 52, 62), bevel=0.05)
    s.boxes("CounterTop", [((4.4, 0.3, 2.8), (-15, 3.15, 1.0))], rgb(86, 90, 104), bevel=0.06)
    s.boxes("Till", [((1.8, 0.8, 1.4), (-15, 3.7, 1.0))], rgb(40, 42, 50), bevel=0.08)
    s.boxes("TillDrawer", [((0.06, 0.25, 1.1), (-14.1, 3.5, 1.0))], rgb(86, 90, 104), bevel=0.01)
    s.boxes("ScreenBack", [((1.6, 1.0, 0.1), (-14.3, 4.5, 1.0), (0, 0, 18))], rgb(30, 34, 40), bevel=0.03)
    s.boxes("GlowScreen", [((1.3, 0.7, 0.04), (-14.26, 4.5, 1.0), (0, 0, 18))], rgb(120, 255, 160), bevel=0, glow=5)


def dorm_discoball(s):
    s.boxes("Rod", [((0.1, 2.4, 0.1), (-2, 12.9, 10))], DARK, bevel=0.01)
    s.balls("Ball__Foil", [((0.9, 0.9, 0.9), (-2, 11.2, 10))], rgb(220, 220, 230), subdivisions=2, flat=True, metallic=1.0, roughness=0.15)


def dorm_partylights(s):
    for name, x, lens, colour, yaw in (("Left", 15.6, 15.35, PINK, 30), ("Right", -15.6, -15.35, rgb(60, 220, 255), -30)):
        s.boxes(name + "Bracket", [((0.2, 0.6, 0.2), (x, 12.95, 26.95))], DARK, bevel=0.02)
        s.boxes(name + "Head", [((1, 1, 0.9), (x, 12.4, 26.9), (-35, yaw, 0))], DARK, bevel=0.14, segments=2)
        s.boxes("Glow_spot_" + name, [((0.7, 0.7, 0.08), (lens, 12.15, 26.53), (-35, yaw, 0))], colour, bevel=0.03, glow=10)


def dorm_neon(s):
    s.boxes("Board", [((5, 1.6, 0.08), (-13.2, 9.4, 27.94))], DARK, bevel=0.02)
    edge = [
        ((5.1, 0.07, 0.07), (-13.2, 10.2, 27.88)),
        ((5.1, 0.07, 0.07), (-13.2, 8.6, 27.88)),
        ((0.07, 1.6, 0.07), (-15.72, 9.4, 27.88)),
        ((0.07, 1.6, 0.07), (-10.68, 9.4, 27.88)),
    ]
    s.boxes("Glow_neon", edge, PINK, bevel=0, glow=8)


def dorm_bed(s):
    _bed(s, "", 14.5, 11.6, rgb(70, 110, 220), rgb(150, 176, 236))


ITEMS = {
    "dorm_laptop": dorm_laptop,
    "dorm_lamp": dorm_lamp,
    "dorm_desk": dorm_desk,
    "dorm_rug": dorm_rug,
    "dorm_speaker": dorm_speaker,
    "dorm_posters": dorm_posters,
    "dorm_bed": dorm_bed,
    "dorm_led": dorm_led,
    "dorm_beanbags": dorm_beanbags,
    "dorm_fridge": dorm_fridge,
    "dorm_curtains": dorm_curtains,
    "dorm_controller": dorm_controller,
    "dorm_register": dorm_register,
    "dorm_discoball": dorm_discoball,
    "dorm_partylights": dorm_partylights,
    "dorm_neon": dorm_neon,
}
