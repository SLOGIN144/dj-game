"""The Frat Club's front desk with its tip jar (docs/superpowers/specs/2026-11-16-front-desk-design.md, section 2).

A folding table with a guest list, a desk lamp and a big glass tip jar, and a red rope on two short posts at the
queue end. Five fill levels sit in the jar together; the game shows exactly one of them (or none).

    "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python art/frat_front_desk.py

Writes art/models/frat_front_desk.glb, review renders to art/review/, and adds the model's colours to
art/models/looks.json and art/install.luau. Uses the shared kit in tools/models (read only).

Numbers are Roblox studs, built around the pivot: the bottom centre of the table, the front (-z in Roblox,
-Y in Blender) facing the room. Seen from the front, the viewer's left is +x.

Contract part names (the code builds the same names as a blockout): Desk, Clipboard, Lamp, RopePost1,
RopePost2, Rope, Jar, Fill1..Fill5, AmountSign. The other parts are detail in other colours.
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.append(os.path.join(REPO, "tools", "models"))
import bpy  # noqa: E402
import kit  # noqa: E402
from kit import Space, Vector, rgb  # noqa: E402
from mathutils import Matrix  # noqa: E402

import fwjelaa_bpy as lf  # noqa: E402  (kit put the skill's scripts on the path)
import fwjelaa_curves as lc  # noqa: E402

MODEL_ID = "frat_front_desk"
FOLDER = "frat"
BUDGET = (6000, 10000)  # the spec's range for the whole desk

# Desk size (spec: about 6 x 3 studs, top at about 3).
W, D, TOP_Y = 6.0, 3.0, 3.0
BOARD = 0.22

# Jar (spec: about 1.6 wide and 2.4 tall), on the right half seen from the front: -x.
JAR_X, JAR_Z = -1.55, 0.15
JAR_R, JAR_H = 0.8, 2.4
GLASS = 0.06
JAR_FLOOR = 0.1  # thickness of the glass base

# Palette: cream plastic and navy cloth dominate, gold and red accent; the money is green.
PLASTIC = rgb(236, 230, 214)
STEEL = rgb(78, 80, 92)
NAVY = rgb(34, 40, 92)
CREAM = rgb(240, 228, 200)
GOLD = rgb(222, 170, 60)
RED = rgb(196, 30, 46)
GLASS_TINT = rgb(206, 232, 238)
MONEY = rgb(132, 196, 108)
BOARD_BROWN = rgb(150, 104, 62)
PAPER = rgb(246, 244, 236)
INK = rgb(40, 40, 52)
SIGN = rgb(30, 26, 44)
LAMP_GLOW = rgb(230, 170, 90)
METAL = {"roughness": 0.35, "metallic": 0.7}


def _turn_xz(dx, dz, deg):
    """Turns a Roblox (x, z) offset about the up axis, the same way Space.turn((0, deg, 0)) turns a box."""
    a = math.radians(deg)
    return dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a)


def _lathe_tilted(name, profile, at, axis, colour, steps=16, **look):
    """A turned shape whose up axis points along `axis` (Roblox numbers), its profile's origin at `at`."""
    ob = lc.lathe(name, profile, steps=steps, cls="hero")
    s = Space()
    target = Vector(s.at(axis)).normalized()
    turn = Vector((0, 0, 1)).rotation_difference(target).to_matrix().to_4x4()
    ob.data.transform(Matrix.Translation(Vector(s.at(at))) @ turn)
    ob.data.update()
    kit.material(ob, colour, **look)
    return kit.style(ob)


def text(name, body, height, at, colour, depth=0.08):
    """kit.text with a coarser curve: Arial Black at the default resolution costs about 380 tris a letter.
    Raised letters facing -Y, centred on `at` (Blender numbers), `height` tall."""
    import bmesh

    bpy.ops.object.text_add(location=(0, 0, 0))
    ob = bpy.context.object
    ob.data.body = body
    if os.path.exists(kit.FONT):
        ob.data.font = bpy.data.fonts.load(kit.FONT, check_existing=True)
    ob.data.align_x = "CENTER"
    ob.data.align_y = "CENTER"
    ob.data.extrude = depth / 2
    ob.data.size = 1.0
    ob.data.resolution_u = 3
    lf._activate(ob)
    bpy.ops.object.convert(target="MESH")
    ob = bpy.context.object
    xs = [v.co.x for v in ob.data.vertices]
    ys = [v.co.y for v in ob.data.vertices]
    scale = height / max(max(ys) - min(ys), 1e-6)
    ob.data.transform(Matrix.Translation(-Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, 0))))
    ob.data.transform(Matrix.Scale(scale, 4, Vector((1, 0, 0))) @ Matrix.Scale(scale, 4, Vector((0, 1, 0))))
    ob.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
    ob.data.transform(Matrix.Translation(Vector(at)))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.name = name
    ob.data.name = name
    return kit.material(ob, colour)


# --- the table ---------------------------------------------------------------------------------------------


def desk(s):
    """Folding table: a thick plastic top with rounded edges, steel leg frames, and a navy cloth on the front."""
    s.boxes("Desk", [((W, BOARD, D), (0, TOP_Y - BOARD / 2, 0))], PLASTIC, bevel=0.09, segments=2, roughness=0.45)

    legs = []
    under = TOP_Y - BOARD - 0.07
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.45)
        legs.append(s.tube("LegFrame", [(x, 0.0, -1.12), (x, under, -1.12), (x, under, 1.12), (x, 0.0, 1.12)], 0.07, STEEL, corner=0.18, **METAL))
        legs.append(s.tube("LegBar", [(x, 0.75, -1.12), (x, 0.75, 1.12)], 0.05, STEEL, **METAL))
        legs.append(s.tube("LegBrace", [(x, 0.75, 0), (sx * 0.9, under, 0)], 0.045, STEEL, **METAL))
    for sz in (-1, 1):
        legs.append(s.tube("Rail", [(-(W / 2 - 0.45), under, sz * 1.12), (W / 2 - 0.45, under, sz * 1.12)], 0.05, STEEL, **METAL))
    feet = [((0.12, 0.08, 0.12), (sx * (W / 2 - 0.45), 0.08, sz * 1.12)) for sx in (-1, 1) for sz in (-1, 1)]
    legs.append(s.balls("Feet", feet, STEEL, subdivisions=1))
    kit.join("DeskLegs", legs)

    # The cloth hangs from under the top's front edge, with the club's crown and name printed on it.
    cloth_top, cloth_low = TOP_Y - BOARD + 0.02, 1.15
    cz = -D / 2 + 0.07
    s.soft("DeskCloth__Fabric", (W - 0.5, cloth_top - cloth_low, 0.08), (0, (cloth_top + cloth_low) / 2, cz), NAVY, round=0.035, cuts=6, roughness=0.95)
    from frat import _crown  # read only: the club's crown outline, as on the banner and the register

    mid = (cloth_top + cloth_low) / 2
    letters = text("DeskClothLetters", "FRAT CLUB", 0.36, s.at((0, mid - 0.22, cz - 0.055)), CREAM, depth=0.04)
    crown = s.slab("DeskClothCrown", _crown(0.7, 0.45), 0.04, (0, mid + 0.33, cz - 0.055), CREAM)
    kit.join("DeskClothPrint", [letters, crown])


def clipboard(s):
    """The guest list: a hardboard clipboard lying on the left half, a sheet with names, a steel clip and a pen."""
    cx, cz, yaw = 1.25, -0.35, 12.0
    y = TOP_Y

    def at(dx, dy, dz):
        ox, oz = _turn_xz(dx, dz, yaw)
        return (cx + ox, y + dy, cz + oz)

    t = (0, yaw, 0)
    s.boxes("Clipboard", [((1.05, 0.06, 1.4), at(0, 0.03, 0), t)], BOARD_BROWN, bevel=0.025, roughness=0.7)
    s.boxes("ClipboardPaper", [((0.9, 0.02, 1.15), at(0, 0.07, -0.06), t)], PAPER, bevel=0.005, roughness=0.9)
    lines = [((0.62 if i % 3 else 0.45, 0.012, 0.045), at(-0.05 + (0.08 if i % 3 == 0 else 0), 0.085, 0.32 - i * 0.15), t) for i in range(6)]
    ticks = [((0.07, 0.012, 0.07), at(-0.36, 0.085, 0.32 - i * 0.15), t) for i in range(6)]
    s.boxes("ClipboardInk", lines + ticks, INK, bevel=0)
    clip = [((0.46, 0.09, 0.16), at(0, 0.1, 0.6), t), ((0.22, 0.05, 0.08), at(0, 0.16, 0.66), t)]
    s.boxes("ClipboardClip", clip, STEEL, bevel=0.02, **METAL)
    pen_a, pen_b = at(0.62, 0.05, -0.5), at(0.66, 0.05, 0.3)
    s.tube("ClipboardPen", [pen_a, pen_b], 0.045, RED, roughness=0.4)


def lamp(s):
    """A small gold desk lamp in the back left corner, its shade looking down at the guest list."""
    bx, bz = 2.4, 0.95
    y = TOP_Y
    base = s.lathe("LampBase", [(0, 0), (0.34, 0), (0.36, 0.05), (0.3, 0.12), (0.1, 0.16), (0, 0.17)], (bx, y, bz), GOLD, steps=16, **METAL)
    elbow = (bx - 0.05, y + 1.25, bz + 0.15)
    head = (bx - 0.4, y + 1.55, bz - 0.35)
    arm = s.tube("LampArm", [(bx, y + 0.12, bz), elbow, head], 0.045, GOLD, corner=0.15, **METAL)
    joints = s.balls("LampJoints", [((0.09, 0.09, 0.09), elbow), ((0.08, 0.08, 0.08), head)], GOLD, subdivisions=2, **METAL)
    # The shade's axis points away from where it shines: up and back from the clipboard.
    aim = Vector((1.2, TOP_Y, -0.3)) - Vector(head)
    axis = (-aim).normalized()
    inner_apex = 0.3
    shade_origin = Vector(head) - axis * 0.34
    profile = [(0, inner_apex), (0.36, 0.0), (0.4, 0.0), (0.14, 0.34), (0, 0.36)]
    shade = _lathe_tilted("LampShade", profile, tuple(shade_origin), tuple(axis), GOLD, steps=18, **METAL)
    kit.join("Lamp", [base, arm, joints, shade])
    bulb = shade_origin + axis * 0.13
    s.balls("LampGlow", [((0.11, 0.11, 0.11), tuple(bulb))], LAMP_GLOW, subdivisions=2, glow=8)


def rope(s):
    """A red rope on two short gold posts beyond the desk's +x end, where the queue runs to."""
    z = -0.6
    # The desk stands in the room turned 180 degrees, so the queue end (towards the room's middle) is model +x.
    xs = (W / 2 + 0.75, W / 2 + 2.95)
    profile = [(0, 0), (0.4, 0), (0.42, 0.05), (0.36, 0.12), (0.12, 0.2), (0.09, 0.3), (0.08, 2.15), (0.12, 2.22), (0.15, 2.32), (0.16, 2.42), (0.12, 2.54), (0, 2.58)]
    for i, x in enumerate(xs):
        s.lathe(f"RopePost{i + 1}", profile, (x, 0, z), GOLD, steps=16, **METAL)
    hook = 2.12
    sag = 0.55
    path = []
    for k in range(13):
        t = k / 12
        x = xs[0] + (xs[1] - xs[0]) * t
        path.append((x, hook - sag * (1 - (2 * t - 1) ** 2) * 1.0, z))
    s.tube("Rope", path, 0.09, RED, smooth=2, roughness=0.9)
    rings = [((0.1, 0.1, 0.1), (x + (0.06 if i == 0 else -0.06), hook, z)) for i, x in enumerate(xs)]
    s.balls("RopeHooks", rings, GOLD, subdivisions=2, **METAL)


# --- the tip jar -------------------------------------------------------------------------------------------

NECK_Y = 2.12  # where the shoulder ends, above the jar's base
NECK_R = 0.7


def jar_profile():
    """Outer wall up to the rim, then the inner wall back down: one hollow, watertight glass shell."""
    r, g = JAR_R, GLASS
    outer = [(0, 0), (r - 0.08, 0), (r - 0.01, 0.05), (r, 0.15), (r, 1.92), (NECK_R, NECK_Y), (NECK_R, 2.3), (NECK_R + 0.06, 2.33), (NECK_R + 0.06, JAR_H)]
    inner = [(NECK_R - g, JAR_H), (NECK_R - g, NECK_Y), (r - g, 1.95), (r - g, 0.17), (r - g - 0.06, JAR_FLOOR), (0, JAR_FLOOR)]
    return outer + inner


def jar(s):
    glass = s.lathe("Jar", jar_profile(), (JAR_X, TOP_Y, JAR_Z), GLASS_TINT, steps=28, roughness=0.05)
    node = next(n for n in glass.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Transmission Weight"].default_value = 0.95  # see-through in the review renders only
    node.inputs["Roughness"].default_value = 0.02

    # The sign plate for the amount, on the jar's front near the top of the body: the fill shows below it.
    # Its edges rest on the glass; a gold frame around a dark face the SurfaceGui draws on.
    sw, sh = 0.92, 0.42
    sy = TOP_Y + 1.62
    touch = math.sqrt(JAR_R**2 - (sw / 2 + 0.05) ** 2)
    sz = JAR_Z - touch - 0.03
    s.boxes("AmountSign", [((sw, sh, 0.04), (JAR_X, sy, sz))], SIGN, bevel=0.01, roughness=0.6)
    frame = [
        ((sw + 0.1, 0.06, 0.06), (JAR_X, sy + sh / 2 + 0.02, sz + 0.005)),
        ((sw + 0.1, 0.06, 0.06), (JAR_X, sy - sh / 2 - 0.02, sz + 0.005)),
        ((0.06, sh, 0.06), (JAR_X + sw / 2 + 0.02, sy, sz + 0.005)),
        ((0.06, sh, 0.06), (JAR_X - sw / 2 - 0.02, sy, sz + 0.005)),
    ]
    s.boxes("AmountSignFrame", frame, GOLD, bevel=0.015, **METAL)


def _inside(points, floor_y):
    """Whether every point is inside the jar's cavity, with a little room to spare."""
    for p in points:
        x, y, z = p[0] - JAR_X, p[1] - TOP_Y, p[2] - JAR_Z
        r = math.hypot(x, z)
        if y < floor_y:
            return False
        limit = (JAR_R - GLASS - 0.05) if y < 1.9 else (NECK_R - GLASS - 0.06)
        if r > limit:
            return False
    return True


def _box_corners(size, centre, turn):
    m = Space.turn(turn)
    s = Space()
    out = []
    for sx in (-0.5, 0.5):
        for sy in (-0.5, 0.5):
            for sz in (-0.5, 0.5):
                local = Vector(Space.dims((size[0] * sx, size[1] * sy, size[2] * sz)))
                b = Vector(s.at(centre)) + (m.to_3x3() @ local)
                out.append((-b.x, b.z, b.y))  # back to Roblox numbers
    return out


FILL_HEIGHTS = (0.32, 0.68, 1.04, 1.4, 1.78)  # pile tops above the glass base, each fuller than the last
BRICK = (0.56, 0.14, 0.27)  # a banded stack of bills
LAYER = 0.15


def fill(s, level):
    """Fill level 1..5: banded stacks of bills laid in rings, layer on layer, a ragged top layer and loose bills
    tipped on top. A plain core fills the gaps between the rings."""
    rng = random.Random(level * 101)
    h = FILL_HEIGHTS[level - 1]
    base = TOP_Y + JAR_FLOOR + 0.005
    layers = max(2, round(h / LAYER))
    core_top = max(0.08, (layers - 1) * LAYER)
    core = s.lathe("FillCore", [(0, 0), (0.5, 0), (0.5, core_top), (0, core_top)], (JAR_X, base, JAR_Z), MONEY, steps=12, roughness=0.85)

    bricks, bands, loose = [], [], []
    for k in range(layers):
        y = base + k * LAYER + BRICK[1] / 2
        spin = k * 45 + rng.uniform(-12, 12)
        spots = [(0.0, None)] + [(0.37, spin + i * 90) for i in range(4)]
        if k == layers - 1:  # the top layer is ragged
            rng.shuffle(spots)
            spots = spots[: rng.randint(2, 4)]
        for radius, angle in spots:
            for _ in range(20):
                if angle is None:
                    cx, cz, yaw = JAR_X, JAR_Z, rng.uniform(0, 180)
                else:
                    a = math.radians(angle + rng.uniform(-6, 6))
                    cx, cz = JAR_X + math.cos(a) * radius, JAR_Z + math.sin(a) * radius
                    yaw = -math.degrees(a) - 90 + rng.uniform(-8, 8)
                tilt = (rng.uniform(-3, 3), yaw, rng.uniform(-3, 3)) if k else (0, yaw, 0)
                centre = (cx, y, cz)
                if _inside(_box_corners(BRICK, centre, tilt), JAR_FLOOR):
                    bricks.append((BRICK, centre, tilt))
                    band = (0.1, BRICK[1] + 0.012, BRICK[2] + 0.02)
                    bands.append((band, centre, tilt))
                    break
    top = base + layers * LAYER
    tries = 0
    while len(loose) < 1 + level and tries < 4000:
        tries += 1
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.0, 0.3)
        size = (0.5, 0.02, 0.24)
        turn = (rng.uniform(-60, 60), rng.uniform(0, 180), rng.uniform(25, 60) * rng.choice((-1, 1)))
        centre = (JAR_X + math.cos(a) * r, top + 0.02, JAR_Z + math.sin(a) * r)
        if _inside(_box_corners(size, centre, turn), JAR_FLOOR):
            loose.append((size, centre, turn))
    pieces = [core]
    pieces.append(s.boxes("FillBricks", bricks, MONEY, bevel=0))
    pieces.append(s.boxes("FillBands", bands, MONEY, bevel=0))
    pieces.append(s.boxes("FillLoose", loose, MONEY, bevel=0))
    kit.join(f"Fill{level}", pieces)


def build(s):
    desk(s)
    clipboard(s)
    lamp(s)
    rope(s)
    jar(s)
    for level in range(1, 6):
        fill(s, level)


# --- checks, export, renders -------------------------------------------------------------------------------

CONTRACT = ["Desk", "Clipboard", "Lamp", "RopePost1", "RopePost2", "Rope", "Jar", "Fill1", "Fill2", "Fill3", "Fill4", "Fill5", "AmountSign"]


def contract_names():
    """Part names as they arrive in Roblox: the installer keeps a mesh's name as it is."""
    return {ob.name for ob in kit.parts()}


def write_installer(looks):
    """Adds this model's colours to art/models/looks.json and art/install.luau, as tools/models/build.py does."""
    path = os.path.join(kit.OUT, "looks.json")
    if os.path.exists(path):
        with open(path, encoding="utf-8") as file:
            looks = {**json.load(file), **looks}
    with open(path, "w", encoding="utf-8") as file:
        json.dump(looks, file, indent=0, sort_keys=True)
    rows = []
    for model_id, parts in sorted(looks.items()):
        cells = ", ".join(f'["{name}"] = {{ {v[0]}, {v[1]}, {v[2]}, {v[3]} }}' for name, v in sorted(parts.items()))
        rows.append(f'	["{model_id}"] = {{ {cells} }},')
    table = "{\n" + "\n".join(rows) + "\n}"
    with open(os.path.join(REPO, "tools", "models", "install.luau"), encoding="utf-8") as file:
        source = file.read()
    with open(os.path.join(REPO, "art", "install.luau"), "w", encoding="utf-8") as file:
        file.write(source.replace("{} --[[LOOKS]]", table))


def show_only_fill(level):
    for ob in kit.parts():
        if ob.name.startswith("Fill"):
            ob.hide_render = ob.name != f"Fill{level}"


def renders():
    review = kit.REVIEW
    low, high = kit.extents()
    centre = (low + high) / 2
    reach = max(max(high - low), 3)
    kit.stage(figure_at=(high.x + 2.2, 0.8))
    kit.light((reach, -reach * 1.2, reach * 1.6), rgb(255, 196, 150), 40 * reach**2, size=reach)
    kit.light((-reach * 1.4, -reach * 0.3, reach), rgb(150, 90, 255), 16 * reach**2, size=reach)
    kit.point(Space().at((0, 7, -3)), rgb(255, 220, 180), 250, radius=1)
    show_only_fill(3)
    eye = centre + Vector((reach * 0.55, -reach * 1.25, reach * 0.55))
    kit.render(os.path.join(review, MODEL_ID + ".png"), eye, centre, size=(960, 640), samples=64)
    kit.render(os.path.join(review, MODEL_ID + "_front.png"), centre + Vector((0, -reach * 1.5, reach * 0.25)), centre, size=(960, 640), samples=64)
    # The jar at each fill level, side by side.
    target = Vector(Space().at((JAR_X, TOP_Y + 1.1, JAR_Z)))
    shots = []
    for level in range(0, 6):
        show_only_fill(level)
        path = os.path.join(review, f"_{MODEL_ID}_fill{level}.png")
        kit.render(path, target + Vector((0.5, -4.2, 1.2)), target, lens=50, size=(320, 420), samples=48)
        shots.append(path)
    strip(shots, os.path.join(review, MODEL_ID + "_fills.png"))
    for path in shots:
        os.remove(path)
    show_only_fill(3)


def strip(paths, out):
    """Puts renders side by side in one PNG."""
    import numpy as np

    images = [bpy.data.images.load(p) for p in paths]
    w, h = images[0].size
    tiles = []
    for img in images:
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        tiles.append(px.reshape(h, w, 4))
    sheet = bpy.data.images.new("Strip", w * len(images), h, alpha=True)
    sheet.pixels.foreach_set(np.concatenate(tiles, axis=1).ravel())
    sheet.filepath_raw = out
    sheet.file_format = "PNG"
    sheet.save()


def review_views():
    """The skill's Workbench views (front, three-quarter, top, silhouette, close-ups) on a joined copy."""
    copies = []
    for ob in kit.parts():
        if ob.name.startswith("Fill") and ob.name != "Fill3":
            continue
        dup = ob.copy()
        dup.data = ob.data.copy()
        bpy.context.scene.collection.objects.link(dup)
        copies.append(dup)
    whole = kit.join(MODEL_ID, copies)
    whole.name = "Review_" + MODEL_ID
    s = Space()
    features = [
        ("jar", s.at((JAR_X, TOP_Y + 1.2, JAR_Z)), 1.5),
        ("lamp", s.at((2.1, TOP_Y + 0.8, 0.6)), 1.1),
        ("clipboard", s.at((1.25, TOP_Y, -0.35)), 0.9),
        ("rope", s.at((W / 2 + 1.85, 1.5, -0.6)), 1.7),
    ]
    out = lf.render_review(whole, os.path.join(kit.REVIEW, MODEL_ID), size=640, features=features)
    bpy.data.objects.remove(whole, do_unlink=True)
    return out


def main():
    kit.clear()
    build(Space())
    fails, total = kit.check({})
    missing = [n for n in CONTRACT if n not in contract_names()]
    if missing:
        fails.append(f"contract parts missing: {missing}")
    if total > BUDGET[1]:
        fails.append(f"{total} tris > budget {BUDGET[1]}")
    low, high = kit.extents()
    print(f"EXTENTS (Blender) low {tuple(round(v, 3) for v in low)} high {tuple(round(v, 3) for v in high)}")
    looks = {MODEL_ID: kit.looks()}
    kit.export(MODEL_ID, FOLDER)
    write_installer(looks)
    out = review_views()
    print("REVIEW", out)
    renders()
    print(f"== {MODEL_ID}: {total} tris {'ok' if not fails else fails}")
    print(f"FAILED: {fails}" if fails else "ALL PASSED")


main()
