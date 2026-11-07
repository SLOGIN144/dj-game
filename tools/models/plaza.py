"""The plaza's props (World/Plaza) and floor 1's outside on the tower (World/Tower, `shell_frat`), after
docs/concept/grow-a-club/00-plaza-far-view.webp and the frat reference of 2026-11-07.

Each model stands around its pivot (the bottom centre) with its front towards -z, as the code places it,
and matches its blockout's solid parts, which stay invisibly underneath (World/Art).
"""
import math

from kit import rgb

STONE = rgb(196, 190, 200)
STONE_DARK = rgb(120, 116, 132)
WOOD = rgb(150, 100, 64)
IRON = rgb(40, 40, 50)
LEAF = rgb(52, 120, 66)
LEAF_DARK = rgb(36, 92, 54)
TRUNK = rgb(120, 92, 66)
TRUNK_DARK = rgb(92, 70, 52)
SOIL = rgb(44, 34, 30)
BRICK = rgb(150, 82, 62)
BRICK_DARK = rgb(120, 64, 50)
TRIM = rgb(84, 60, 48)
DARK = rgb(24, 24, 32)
CREAM = rgb(236, 226, 210)
# Neon blooms at night: glowing parts are darker than they end up looking (docs/art-pipeline.md).
WARM_GLOW = rgb(190, 120, 55)
WATER_GLOW = rgb(110, 50, 170)
JET_GLOW = rgb(150, 110, 210)
PINK_GLOW = rgb(170, 40, 130)
BLUE_GLOW = rgb(40, 110, 200)
ORANGE_GLOW = rgb(200, 96, 28)
METAL = {"roughness": 0.4, "metallic": 0.6}


# --- the plaza ---------------------------------------------------------------------------------------------


def plaza_fountain(s):
    """Two tiers of pale stone, glowing violet water and arcs of spray (blockout: Plaza.fountain)."""
    s.lathe("Basin", [(0.001, 0), (12.0, 0), (12.0, 1.7), (12.5, 1.9), (12.5, 2.35), (11.3, 2.35), (11.1, 1.6), (0.001, 1.6)], (0, 0, 0), STONE, steps=48, roughness=0.7)
    s.lathe("GlowWater", [(0.001, 0), (11.15, 0), (11.15, 0.12), (0.001, 0.12)], (0, 1.78, 0), WATER_GLOW, steps=48, glow=3)
    s.lathe("GlowRing", [(13.0, 0), (13.6, 0), (13.6, 0.08), (13.0, 0.08)], (0, 0.02, 0), PINK_GLOW, steps=48, glow=8)
    column = [(2.2, 0), (2.2, 0.5), (1.4, 0.8), (1.25, 2.5), (1.5, 3.0), (1.25, 3.4), (1.25, 6.0), (1.7, 6.6), (0.001, 6.6)]
    s.lathe("Column", column, (0, 1.6, 0), STONE_DARK, steps=20, roughness=0.7)
    s.lathe("Bowl", [(0.001, 0), (1.6, 0), (4.0, 0.6), (4.7, 1.0), (4.7, 1.3), (4.2, 1.3), (0.001, 0.9)], (0, 8.3, 0), STONE, steps=32, roughness=0.7)
    s.lathe("GlowBowlWater", [(0.001, 0), (4.25, 0), (4.25, 0.1), (0.001, 0.1)], (0, 9.4, 0), WATER_GLOW, steps=32, glow=3)
    s.lathe("Top", [(0.7, 0), (0.55, 1.4), (1.7, 1.8), (1.8, 2.1), (0.001, 2.0)], (0, 9.4, 0), STONE_DARK, steps=16, roughness=0.7)
    s.lathe("GlowJet", [(0.35, 0), (0.25, 1.6), (0.001, 2.2)], (0, 11.4, 0), JET_GLOW, steps=10, glow=6)
    arcs, small = [], []
    for i in range(10):
        a = 2 * math.pi * i / 10
        c, d = math.cos(a), math.sin(a)
        path = [((4.6 + 5.6 * t) * c, 9.7 + 2.2 * math.sin(math.pi * t * 0.8) - 7.4 * t * t, (4.6 + 5.6 * t) * d) for t in (k / 8 for k in range(9))]
        s.tube(f"GlowArc{i}", path, (0.22, 0.08), JET_GLOW, smooth=4, glow=6)
    for i in range(10):
        a = 2 * math.pi * (i + 0.5) / 10
        c, d = math.cos(a), math.sin(a)
        small.append([((11.0 - 4.0 * t) * c, 2.3 + 2.6 * math.sin(math.pi * t), (11.0 - 4.0 * t) * d) for t in (k / 6 for k in range(7))])
    for i, path in enumerate(small):
        s.tube(f"GlowSpout{i}", path, (0.14, 0.06), JET_GLOW, smooth=4, glow=6)


def plaza_bench(s):
    """A park bench: wooden slats on black iron sides with curled arms. Its seat faces -z."""
    slats = [((5.2, 0.14, 0.42), (0, 1.55, z)) for z in (-0.5, 0, 0.5)]
    slats += [((5.2, 0.42, 0.12), (0, y, 0.82), (-12, 0, 0)) for y in (2.1, 2.65)]
    s.boxes("Slats", slats, WOOD, bevel=0.03, roughness=0.7)
    for x in (-2.2, 2.2):
        side = [(x, 0, -0.7), (x, 1.45, -0.6), (x, 1.5, 0.5), (x, 2.9, 0.95)]
        s.tube(f"Side{int(x * 10)}", side, 0.1, IRON, corner=0.3, smooth=3, **METAL)
        s.tube(f"Leg{int(x * 10)}", [(x, 0, 0.7), (x, 1.45, 0.6)], 0.1, IRON, **METAL)
        s.tube(f"Arm{int(x * 10)}", [(x, 1.5, 0.5), (x, 2.15, 0.2), (x, 2.2, -0.4), (x, 1.95, -0.62)], 0.08, IRON, smooth=4, **METAL)


def plaza_lamp(s):
    """A park lamp post with a warm lantern (blockout: Plaza.lamp, post 14 tall, head at 14.3)."""
    s.lathe("Base", [(0.9, 0), (0.9, 0.4), (0.6, 0.6), (0.45, 1.6), (0.001, 1.6)], (0, 0, 0), IRON, steps=12, **METAL)
    s.lathe("Post", [(0.32, 0), (0.24, 11.6), (0.36, 11.8), (0.36, 12.1), (0.001, 12.1)], (0, 1.6, 0), IRON, steps=10, **METAL)
    s.lathe("LanternBase", [(0.5, 0), (0.75, 0.3), (0.001, 0.3)], (0, 13.5, 0), IRON, steps=8, **METAL)
    s.lathe("GlowLantern", [(0.6, 0), (0.75, 1.3), (0.001, 1.3)], (0, 13.8, 0), WARM_GLOW, steps=8, glow=10)
    s.lathe("Cap", [(1.05, 0), (0.4, 0.55), (0.12, 0.8), (0.001, 0.8)], (0, 15.1, 0), IRON, steps=8, **METAL)
    s.boxes("Bars", [((0.08, 1.35, 0.08), (0.7 * math.cos(a), 14.45, 0.7 * math.sin(a))) for a in (k * math.pi / 4 for k in range(8))], IRON, bevel=0, **METAL)


def plaza_bollard(s):
    """A knee-high bollard with a warm glowing top, as round the concept's fountain."""
    s.boxes("Post", [((0.9, 2.2, 0.9), (0, 1.1, 0))], rgb(56, 54, 66), bevel=0.12, segments=2)
    s.boxes("GlowTop", [((0.8, 0.7, 0.8), (0, 2.55, 0))], WARM_GLOW, bevel=0.1, glow=10)
    s.boxes("Cap", [((1.1, 0.2, 1.1), (0, 3.0, 0))], rgb(56, 54, 66), bevel=0.06)


def plaza_planter(s):
    """A long stone planter with shrubs and pink, violet and yellow flowers. 8 x 2.4 at the base."""
    s.boxes("Box", [((8, 1.6, 2.4), (0, 0.8, 0))], STONE_DARK, bevel=0.12, segments=2, roughness=0.8)
    s.boxes("Rim", [((8.3, 0.2, 2.7), (0, 1.7, 0))], STONE, bevel=0.06)
    s.boxes("Soil", [((7.6, 0.1, 2.0), (0, 1.72, 0))], SOIL, bevel=0)
    s.balls("Shrubs", [((1.0, 0.75, 0.8), (x, 2.2, z)) for x, z in ((-3.0, 0.2), (-1.2, -0.3), (0.8, 0.3), (2.8, -0.2))], LEAF_DARK, subdivisions=2, flat=True, roughness=0.8)
    flowers = {"Pink": rgb(240, 90, 170), "Violet": rgb(160, 90, 230), "Yellow": rgb(250, 210, 80)}
    for k, (name, colour) in enumerate(flowers.items()):
        spots = [(-3.4 + k * 0.6 + j * 2.1, 2.55 + 0.15 * ((j + k) % 2), 0.55 * (1 if (j + k) % 2 else -1)) for j in range(4)]
        s.balls("Flowers" + name, [((0.32, 0.22, 0.32), p) for p in spots], colour, subdivisions=1, roughness=0.7)


def plaza_palm(s):
    """A palm in a round stone planter (blockout: the planter 3.4 x 1.2 x 3.4, which collides)."""
    s.lathe("Planter", [(1.9, 0), (2.1, 1.2), (2.2, 1.35), (0.001, 1.35)], (0, 0, 0), STONE_DARK, steps=16, roughness=0.8)
    s.lathe("Soil", [(0.001, 0), (1.85, 0), (1.85, 0.06), (0.001, 0.06)], (0, 1.3, 0), SOIL, steps=16)
    lean = lambda t: (0.9 * t * t, 1.3 + 13.5 * t, 0.4 * t * t)  # noqa: E731
    path = [lean(k / 10) for k in range(11)]
    s.tube("Trunk", path, (0.55, 0.32), TRUNK, roughness=0.9)
    rings = [((0.6 - 0.025 * k, 0.16, 0.6 - 0.025 * k), lean(k / 10 + 0.05)) for k in range(10)]
    s.balls("TrunkRings", rings, TRUNK_DARK, subdivisions=1, roughness=0.9)
    top = lean(1.0)
    s.balls("Coconuts", [((0.38, 0.38, 0.38), (top[0] + 0.45 * math.cos(a), top[1] - 0.45, top[2] + 0.45 * math.sin(a))) for a in (0.3, 2.4, 4.4)], rgb(90, 66, 40), subdivisions=1)
    from kit import lc

    blade = lc.ellipse(10, 1.0, 0.07)  # a broad, thin frond, drooping out from the crown
    for i in range(9):
        a = 2 * math.pi * i / 9 + 0.2
        c, d = math.cos(a), math.sin(a)
        reach = 6.4 if i % 2 else 5.4
        rise = 1.6 if i % 3 else 0.9
        spine = [(top[0] + c * reach * t, top[1] + rise * math.sin(math.pi * t * 0.7) - 3.4 * t * t, top[2] + d * reach * t) for t in (k / 8 for k in range(9))]
        s.tube(f"Frond{i}", spine, lambda t: max(0.05, math.sin(math.pi * (0.15 + 0.85 * t))), LEAF if i % 2 else LEAF_DARK, smooth=3, profile=blade, roughness=0.75)


def plaza_billboard(s):
    """The leaderboard: a dark frame with pink and blue neon, TOP CLUBS on a crest. The game draws the list on
    the blockout's Screen part, which stays in front of the frame (blockout: Plaza.billboard)."""
    s.boxes("Posts", [((1.0, 7.2, 1.0), (x, 3.6, 0.4)) for x in (-6, 6)], IRON, bevel=0.12, **METAL)
    s.boxes("Feet", [((2.0, 0.4, 2.0), (x, 0.2, 0.4)) for x in (-6, 6)], STONE_DARK, bevel=0.08)
    s.boxes("Frame", [((19.6, 11, 0.8), (0, 12, 0.5))], rgb(22, 22, 34), bevel=0.25, segments=2)
    edge = [
        ((19.8, 0.25, 0.25), (0, 17.45, 0.05)),
        ((19.8, 0.25, 0.25), (0, 6.55, 0.05)),
        ((0.25, 10.9, 0.25), (-9.85, 12, 0.05)),
        ((0.25, 10.9, 0.25), (9.85, 12, 0.05)),
    ]
    s.boxes("GlowEdge", edge, BLUE_GLOW, bevel=0.03, glow=10)
    s.boxes("Crest", [((11, 2.6, 0.7), (0, 18.9, 0.5))], rgb(22, 22, 34), bevel=0.25, segments=2)
    s.boxes("GlowCrestEdge", [((11.2, 0.18, 0.18), (0, 17.75, 0.12)), ((11.2, 0.18, 0.18), (0, 20.15, 0.12))], PINK_GLOW, bevel=0, glow=10)
    s.text("GlowTitle", "TOP CLUBS", 1.5, (0, 18.95, 0.1), PINK_GLOW, glow=10)


# --- floor 1's outside on the tower ------------------------------------------------------------------------

HW, HD, FH = 24, 20, 16  # half the footprint (Config/PlotLayout tower 48 x 40) and the floor's height


def _arch(s, prefix, face, along, low, top, half, inward, people):
    """An arched lit window on a face. `face` is ("z", z) or ("x", x); `along` the other coordinate."""

    def at(a, y, out):
        return (along + a, y, face[1] + out * inward) if face[0] == "z" else (face[1] + out * inward, y, along + a)

    def size(w, h, depth):
        return (w, h, depth) if face[0] == "z" else (depth, h, w)

    frame = [(size(0.5, top - low, 0.6), at(sx * (half + 0.25), (low + top) / 2, 0.3)) for sx in (-1, 1)]
    frame.append((size(half * 2 + 1.4, 0.4, 1.0), at(0, low - 0.2, 0.5)))
    s.boxes(prefix + "Frame", frame, CREAM, bevel=0.05)
    arc = [at((half + 0.25) * math.cos(math.pi * i / 12), top + (half + 0.25) * math.sin(math.pi * i / 12), 0.3) for i in range(13)]
    s.tube(prefix + "Arch", arc, 0.26, CREAM)
    s.boxes(prefix + "GlowPane", [(size(half * 2, top - low, 0.06), at(0, (low + top) / 2, 0.03))], WARM_GLOW, bevel=0, glow=4)
    s.balls(prefix + "GlowPaneArch", [(size(half, half, 0.03), at(0, top, 0.02))], WARM_GLOW, subdivisions=2, glow=4)
    s.boxes(prefix + "Mullions", [(size(0.14, top - low + half, 0.14), at(0, (low + top + half) / 2, 0.16)), (size(half * 2, 0.14, 0.14), at(0, (low + top) / 2 + 0.8, 0.16))], CREAM, bevel=0)
    if people:
        bodies, heads = [], []
        for k, a in enumerate((-half * 0.45, half * 0.4)):
            h = 2.2 + 0.4 * (k % 2)
            bodies.append((size(0.9, h, 0.05), at(a, low + h / 2 + 0.1, 0.07)))
            heads.append((size(0.35, 0.4, 0.03), at(a, low + h + 0.5, 0.07)))
            bodies.append((size(0.22, 1.1, 0.05), at(a + 0.55, low + h + 0.3, 0.07), (0, 0, -25) if face[0] == "z" else (25, 0, 0)))
        s.boxes(prefix + "Dancers", bodies, rgb(30, 20, 40), bevel=0)
        s.balls(prefix + "DancerHeads", heads, rgb(30, 20, 40), subdivisions=1)


def shell_frat(s):
    """Floor 1 from the plaza: a brick frat house with a wooden porch, lit arched windows with dancers, string
    lights and the FRAT CLUB banner. The code keeps a plain body (48 x 16 x 40) for collision."""
    out = 0.15
    walls = [
        ((HW * 2 + 0.3, FH - 1.6, 0.3), (0, 0.8 + (FH - 1.6) / 2, -HD - out)),
        ((HW * 2 + 0.3, FH - 1.6, 0.3), (0, 0.8 + (FH - 1.6) / 2, HD + out)),
        ((0.3, FH - 1.6, HD * 2 + 0.3), (-HW - out, 0.8 + (FH - 1.6) / 2, 0)),
        ((0.3, FH - 1.6, HD * 2 + 0.3), (HW + out, 0.8 + (FH - 1.6) / 2, 0)),
    ]
    s.boxes("Walls__Brick", walls, BRICK, bevel=0, roughness=0.9)
    corners = [((1.4, FH - 1.6, 1.4), (sx * (HW + 0.2), 0.8 + (FH - 1.6) / 2, sz * (HD + 0.2))) for sx in (-1, 1) for sz in (-1, 1)]
    s.boxes("Corners__Brick", corners, BRICK_DARK, bevel=0.08, roughness=0.9)
    # Flat top and bottom, so the next floor sits right on it.
    s.boxes("Plinth", [((HW * 2 + 1.0, 0.8, HD * 2 + 1.0), (0, 0.4, 0))], rgb(70, 66, 76), bevel=0.06)
    s.boxes("Cornice", [((HW * 2 + 1.4, 0.8, HD * 2 + 1.4), (0, FH - 0.4, 0))], TRIM, bevel=0.06)
    s.boxes("Band", [((HW * 2 + 0.8, 0.4, HD * 2 + 0.8), (0, FH - 1.2, 0))], CREAM, bevel=0.04)

    # The front, facing the plaza (-z): arched windows either side of the porch, small ones over its roof.
    front = -HD - 0.3
    for x in (-19.5, 19.5):
        _arch(s, f"Front{int(x)}", ("z", front), x, 2.2, 10.0, 2.2, -1, people=True)
    for x in (-9.5, 9.5):
        _arch(s, f"Porch{int(x)}", ("z", front), x, 2.0, 6.6, 2.0, -1, people=x < 0)
    for x in (-11.5, 11.5):
        s.boxes(f"Upper{int(x)}Frame", [((4.0, 3.6, 0.5), (x, 12.6, front - 0.1))], CREAM, bevel=0.05)
        s.boxes(f"Upper{int(x)}GlowPane", [((3.2, 2.8, 0.06), (x, 12.6, front - 0.42))], WARM_GLOW, bevel=0, glow=4)
    # The double door, a crown over it and lanterns either side.
    s.boxes("DoorFrame", [((6.4, 8.4, 0.6), (0, 4.6, front - 0.1))], TRIM, bevel=0.06)
    s.boxes("Doors", [((2.7, 7.6, 0.2), (x, 4.4, front - 0.42)) for x in (-1.4, 1.4)], rgb(70, 40, 30), bevel=0.05)
    s.boxes("GlowDoorPanes", [((1.6, 3.0, 0.05), (x, 5.6, front - 0.56)) for x in (-1.4, 1.4)], WARM_GLOW, bevel=0, glow=4)
    s.slab("GlowCrown", [(-1.0, -0.6), (1.0, -0.6), (1.0, 0.35), (0.5, 0.0), (0, 0.65), (-0.5, 0.0), (-1.0, 0.35)], 0.1, (0, 9.4, front - 0.45), ORANGE_GLOW, glow=10)
    for x in (-4.0, 4.0):
        s.boxes(f"Lantern{int(x)}", [((0.7, 1.2, 0.7), (x, 6.6, front - 0.6))], IRON, bevel=0.1, **METAL)
        s.boxes(f"GlowLantern{int(x)}", [((0.5, 0.8, 0.5), (x, 6.6, front - 0.62))], WARM_GLOW, bevel=0.05, glow=10)

    # The porch: deck, steps, posts, rails and a sloped roof (blockout numbers from World/Tower).
    deck_z = front - 3.5
    s.boxes("SolidPorchDeck__WoodPlanks", [((30, 0.5, 7), (0, 0.25, deck_z))], rgb(130, 90, 60), bevel=0.04)
    s.boxes("Steps__WoodPlanks", [((7, 0.25, 1.0), (0, 0.125, deck_z - 4.0))], rgb(120, 84, 56), bevel=0.03)
    posts = [((0.8, 9.2, 0.8), (x, 4.6, front - 6.4)) for x in (-14, -5, 5, 14)]
    s.boxes("SolidPorchPosts", posts, CREAM, bevel=0.08)
    rails = []
    for a, b in ((-14, -5), (5, 14)):
        rails.append(((b - a, 0.25, 0.25), ((a + b) / 2, 3.2, front - 6.4)))
        rails.append(((b - a, 0.2, 0.2), ((a + b) / 2, 1.0, front - 6.4)))
        rails += [((0.16, 2.2, 0.16), (x, 2.1, front - 6.4)) for x in range(int(a) + 1, int(b), 1)]
    for x in (-14, 14):
        rails.append(((0.25, 0.25, 6.4), (x, 3.2, front - 3.2)))
        rails += [((0.16, 2.2, 0.16), (x, 2.1, front - z)) for z in range(1, 6)]
    s.boxes("Rails", rails, CREAM, bevel=0.02)
    s.boxes("PorchRoof", [((31, 0.5, 7.6), (0, 9.7, front - 3.5), (-12, 0, 0))], rgb(70, 48, 40), bevel=0.06)
    s.boxes("PorchFascia", [((31, 0.6, 0.3), (0, 8.9, front - 7.2))], CREAM, bevel=0.04)
    # String lights along the porch roof's edge.
    path = [(-15 + 30 * k / 24, 8.4 - 0.5 * math.sin(math.pi * ((k % 6) / 6)), front - 7.3) for k in range(25)]
    s.tube("PorchWire", path, 0.04, DARK)
    s.boxes("GlowPorchBulbs", [((0.25, 0.32, 0.25), (p[0], p[1] - 0.25, p[2])) for p in path[1:-1]], WARM_GLOW, bevel=0, glow=10)
    # A worn couch and two potted plants on the porch.
    s.soft("PorchCouch__Fabric", (5.0, 1.0, 2.0), (-9.5, 1.15, front - 1.6), rgb(120, 70, 60), round=0.3, puff=0.08, cuts=5)
    s.soft("PorchCouchBack__Fabric", (5.0, 1.8, 0.7), (-9.5, 1.9, front - 0.6), rgb(120, 70, 60), round=0.3, cuts=5)
    for x in (-3.8, 3.8):
        s.lathe(f"Pot{int(x)}", [(0.6, 0), (0.75, 1.4), (0.001, 1.4)], (x, 0.5, front - 1.2), rgb(206, 200, 192), steps=10)
        s.balls(f"Bush{int(x)}", [((0.9, 1.2, 0.9), (x, 2.6, front - 1.2)), ((0.6, 0.8, 0.6), (x + 0.3, 3.5, front - 1.1))], LEAF, subdivisions=2, flat=True)

    # The banner over the porch roof.
    s.soft("BannerCloth__Fabric", (14, 2.8, 0.12), (0, 12.3, front - 0.2), CREAM, round=0.05, cuts=6, roughness=0.95)
    # Seen from the plaza (looking along +z) the viewer's left is +x.
    s.text("BannerLetters", "FRAT CLUB", 1.2, (-0.9, 12.4, front - 0.3), rgb(36, 24, 26))
    s.slab("BannerCrown", [(-0.75, -0.45), (0.75, -0.45), (0.75, 0.25), (0.37, 0.0), (0, 0.5), (-0.37, 0.0), (-0.75, 0.25)], 0.05, (5.6, 12.5, front - 0.3), rgb(200, 40, 40))

    # The sides and the back: arched windows (the right side's front is behind the elevator shaft).
    for z in (-10, 0, 10):
        _arch(s, f"Left{z}", ("x", -HW - 0.3), z, 3.0, 10.0, 2.0, -1, people=z == 0)
    for z in (-1, 10):
        _arch(s, f"Right{z}", ("x", HW + 0.3), z, 3.0, 10.0, 2.0, 1, people=z == 10)
    for x in (-15, -5, 5, 15):
        _arch(s, f"Back{x}", ("z", HD + 0.3), x, 3.0, 10.0, 2.0, 1, people=False)

    # Ivy over the corners, as on the concept.
    ivy = []
    for sx, sz in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        for k in range(6):
            ivy.append(((0.9 - 0.08 * k, 1.1, 0.9 - 0.08 * k), (sx * (HW + 0.7), FH - 1.4 - k * 1.3, sz * (HD + 0.7))))
    s.balls("Ivy", ivy, LEAF_DARK, subdivisions=1, flat=True)


MODELS = {
    "plaza_fountain": ("plaza", plaza_fountain),
    "plaza_bench": ("plaza", plaza_bench),
    "plaza_lamp": ("plaza", plaza_lamp),
    "plaza_bollard": ("plaza", plaza_bollard),
    "plaza_planter": ("plaza", plaza_planter),
    "plaza_palm": ("plaza", plaza_palm),
    "plaza_billboard": ("plaza", plaza_billboard),
    "shell_frat": ("tower", shell_frat),
}
