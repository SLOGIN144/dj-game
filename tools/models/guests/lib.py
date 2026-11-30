"""Shared pieces of the 13 guest looks (docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md).

Every look is built around the R15 rig's rest pose (tools/models/guests/r15_proxy.json, measured in Studio):
1 Blender unit = 1 stud, the origin on the floor under the guest, the front towards -Y (Roblox -Z), built in
Roblox numbers through kit.Space. Objects are named for what the installer does with them:
  C_<Attachment>_<label>  a costume piece: becomes an Accessory whose Handle fits that R15 attachment
  O_<label>               an orbit mesh, built centred on the origin; the client spins `count` copies of it
"Glow" anywhere in a name is Neon in Roblox, like every model of the game.
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.append(os.path.join(REPO, "tools", "models"))
import bpy  # noqa: E402
import kit  # noqa: E402
from kit import Space, rgb  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import fwjelaa_bpy as lf  # noqa: E402  (kit put the skill's scripts on the path)

OUT = os.path.join(REPO, "art", "models", "guests")
REVIEW = os.path.join(REPO, "art", "review", "guests")
kit.OUT = OUT  # kit.export writes the GLB here

S = Space()
PROXY = None  # loaded by load_proxy()
WHICH = "default"

# From the contract (Config/GuestRarity is the truth): the size of the guest, the colour of the rarity, the
# triangles the guest may draw (the costume plus every copy of every orbit mesh the client draws).
TIERS = {
    "rare": {"scale": 1.0, "colour": (80, 160, 255), "glow": (30, 72, 115), "budget": 2000},
    "epic": {"scale": 1.2, "colour": (190, 100, 255), "glow": (85, 45, 115), "budget": 4000},
    "legendary": {"scale": 1.6, "colour": (255, 190, 60), "glow": (115, 85, 27), "budget": 6000},
    "secret": {"scale": 2.2, "colour": (255, 80, 200), "glow": (115, 36, 90), "budget": 10000},
}
DOOR_HEIGHT = 9  # studs: the floors' door (src/shared/Config/Blockouts/FloorKit.luau, DOOR_HEIGHT); the lineup draws a bar at this height
MESH_MAX = 10000  # no single mesh over this (spec; Roblox's own limit is 20,000)

# The R15 sockets a costume piece may use (vault: R15 Rig Anatomy and Attachments, section 3), and the part each is on.
ATTACHMENTS = {
    "HatAttachment": "Head",
    "HairAttachment": "Head",
    "FaceFrontAttachment": "Head",
    "FaceCenterAttachment": "Head",
    "NeckAttachment": "UpperTorso",
    "BodyFrontAttachment": "UpperTorso",
    "BodyBackAttachment": "UpperTorso",
    "LeftCollarAttachment": "UpperTorso",
    "RightCollarAttachment": "UpperTorso",
    "WaistFrontAttachment": "LowerTorso",
    "WaistBackAttachment": "LowerTorso",
    "WaistCenterAttachment": "LowerTorso",
    "LeftShoulderAttachment": "LeftUpperArm",
    "RightShoulderAttachment": "RightUpperArm",
    "LeftGripAttachment": "LeftHand",
    "RightGripAttachment": "RightHand",
    "LeftFootAttachment": "LeftFoot",
    "RightFootAttachment": "RightFoot",
}

# Poses for the fit check: joint -> (axis in Roblox numbers, degrees). A rotation of + degrees about an axis is
# counter-clockwise seen from the +axis side (Roblox is right-handed), and the left arm is at -x. Worked out from
# the measured rest pose, not guessed:
#   arms_out_up   left -150 about +Z lifts the left arm out sideways and overhead (+150 would swing it up across the
#                 chest, which no arm can do); the right arm is the mirror, +150
#   arms_forward  +90 about +X swings a hanging limb forward (-Z)
#   elbows        +100 about +X folds the forearm forward (the other sign would bend an elbow backwards)
#   sit           hips +90 about +X put the thighs forward, knees -90 fold the lower legs back
#   bend, turn_head  are as plausible both ways, so BOTH_WAYS poses are tried with both signs
POSES = {
    "arms_out_up": {"LeftShoulder": ((0, 0, 1), -150), "RightShoulder": ((0, 0, 1), 150)},
    "arms_forward": {"LeftShoulder": ((1, 0, 0), 90), "RightShoulder": ((1, 0, 0), 90)},
    "elbows": {"LeftElbow": ((1, 0, 0), 100), "RightElbow": ((1, 0, 0), 100)},
    "sit": {"LeftHip": ((1, 0, 0), 90), "RightHip": ((1, 0, 0), 90), "LeftKnee": ((1, 0, 0), -90), "RightKnee": ((1, 0, 0), -90)},
    "bend": {"Waist": ((1, 0, 0), 30)},
    "turn_head": {"Neck": ((0, 1, 0), 60)},
}
BOTH_WAYS = ("bend", "turn_head")


def signs(name):
    """The signs a pose is tried with: both for a movement that is as plausible either way, else only as written."""
    return (1, -1) if name in BOTH_WAYS else (1,)


FIT_SLACK = 0.25  # studs a piece may sink further into another body part than it does at rest. GUESS: calibrate on the first look
FIT_AREA = 0.8  # square studs of surface that may be SKIN_DEEP further inside than at rest. GUESS, calibrated on the promoter and a coat panel
# HumanoidRootPart is an invisible 2x2x1 box over the torso that never moves in a pose: it is not a body part to
# collide with, and it must not be drawn in the renders.
NOT_BODY = ("HumanoidRootPart",)


def variants():
    """Every measured body: the default R15 and the 20 guest looks (measure_r15.luau)."""
    return list(PROXY)


def load_proxy(which="default"):
    global PROXY, WHICH
    path = os.environ.get("GUEST_PROXY", os.path.join(HERE, "r15_proxy.json"))
    with open(path, encoding="utf-8") as file:
        PROXY = json.load(file)
    WHICH = which
    return PROXY


def body_parts(which=None):
    """The names of the body's parts that can be hit: every part but the invisible root."""
    return [name for name in PROXY[which or WHICH]["parts"] if name not in NOT_BODY]


GLOW = 6.0  # emission strength of glowing parts in the renders: Roblox's Neon brightens the dark glow colours, a plain render does not

# The stage body's colours (a plain Roblox-ish avatar, so a costume's colours stand out against it).
SKIN, SHIRT, JEANS, SHOES = rgb(232, 186, 146), rgb(112, 118, 134), rgb(64, 72, 104), rgb(40, 40, 52)
BODY_COLOURS = {
    "Head": SKIN, "LeftHand": SKIN, "RightHand": SKIN, "LeftLowerArm": SKIN, "RightLowerArm": SKIN,
    "UpperTorso": SHIRT, "LowerTorso": JEANS, "LeftUpperArm": SHIRT, "RightUpperArm": SHIRT,
    "LeftUpperLeg": JEANS, "RightUpperLeg": JEANS, "LeftLowerLeg": JEANS, "RightLowerLeg": JEANS,
    "LeftFoot": SHOES, "RightFoot": SHOES,
}  # fmt: skip


bloomed = False  # a look dressed like its picture also gets the room's bloom on its sheet (set by the look, like stage_body)
fit_accept = {}  # (piece, body part, pose) -> why a look may sink there; set by a look, printed by fit_check (see promoter.py)
stage_body = None  # a look may set {"colours": {part: rgb}, "face": "smile"}: the stage body then wears the look's own colours


def proxy(which="default", dx=0.0, prefix="StageProxy", colours=None, face=None):
    """The R15 body as coloured boxes with a face (Stage objects: never checked or exported), at x offset dx.
    `colours` (part -> rgb 0-255) and `face` ("smile": a smile only, for a look whose sunglasses cover the eyes) dress the
    body the way the picture does; the default is the plain stage body. Returns part -> the list of objects that move
    with that part."""
    out = {}
    own = {k: rgb(*v) for k, v in colours.items()} if colours else BODY_COLOURS
    # The measured boxes of a limb overlap at its joints (they are bounding boxes); drawn like that they show a dark
    # band where two bevelled boxes cut into each other. For the picture only, each lower part starts where the part
    # above it ends. The fit check uses the measured boxes.
    spans = {name: [p["pos"][1] - p["size"][1] / 2, p["pos"][1] + p["size"][1] / 2] for name, p in PROXY[which]["parts"].items()}
    for side in ("Left", "Right"):
        for chain in (("UpperArm", "LowerArm", "Hand"), ("UpperLeg", "LowerLeg", "Foot")):
            for above, below in zip(chain, chain[1:]):
                spans[side + below][1] = min(spans[side + below][1], spans[side + above][0])
    for name in body_parts(which):
        p = PROXY[which]["parts"][name]
        low, high = spans[name]
        at = (p["pos"][0] + dx, (low + high) / 2, p["pos"][2])
        size = (p["size"][0], high - low, p["size"][2])
        ob = kit.boxes(f"{prefix}_{name}", [(Space.dims(size), S.at(at))], own.get(name, SHIRT), bevel=0.06 if (not colours or name in ("Head", "UpperTorso", "LowerTorso")) else 0.0)
        ob["part"] = name
        out[name] = [ob]
    # A face, so the front is clear: two eyes and a mouth on the head's front (-z).
    hx, hy, hz = PROXY[which]["parts"]["Head"]["pos"]
    sx, sy, sz = PROXY[which]["parts"]["Head"]["size"]
    if face == "smile":
        width = sx * 0.2
        path = [S.at((hx + dx + width * t / 3, hy - sy * 0.2 - sy * 0.07 * (1 - (t / 3) ** 2), hz - sz / 2 - 0.02)) for t in range(-3, 4)]
        out["Head"].append(kit.tube(f"{prefix}_Head_smile", path, 0.022, rgb(24, 22, 30), smooth=3))
        return out
    face = kit.boxes(
        f"{prefix}_Head_face",
        [
            (Space.dims((sx * 0.1, sy * 0.14, 0.04)), S.at((hx + dx - sx * 0.2, hy + sy * 0.1, hz - sz / 2))),
            (Space.dims((sx * 0.1, sy * 0.14, 0.04)), S.at((hx + dx + sx * 0.2, hy + sy * 0.1, hz - sz / 2))),
            (Space.dims((sx * 0.34, sy * 0.06, 0.04)), S.at((hx + dx, hy - sy * 0.22, hz - sz / 2))),
        ],
        rgb(30, 30, 42),
        bevel=0,
    )
    out["Head"].append(face)
    return out


def costume(ob, attachment, label, symmetric=False):
    """Names an object a costume piece. `symmetric` pieces are gated for left-right symmetry."""
    if attachment not in ATTACHMENTS:
        raise ValueError(f"{attachment} is not an R15 socket: {sorted(ATTACHMENTS)}")
    ob.name = ob.data.name = f"C_{attachment}_{label}"
    ob["attachment"] = attachment
    ob["symmetric"] = symmetric
    return ob


def orbit(ob, label, count, radius, height, speed, tilt=0.0, spin=0.0, bob=0.0):
    """Names an object an orbit mesh: authored centred on the origin, at scale 1. The client spins `count` copies
    round the guest: radius and height in studs, speed and spin in radians per second (negative: the other way),
    tilt in degrees, bob in studs. The label must contain "Glow": the installer makes only such parts Neon, and
    an orbit that does not glow is lost against the room's lights."""
    if "Glow" not in label:
        raise ValueError(f"orbit label {label!r} must contain 'Glow'")
    ob.name = ob.data.name = f"O_{label}"
    ob["orbit"] = json.dumps({"count": count, "radius": radius, "height": height, "speed": speed, "tilt": tilt, "spin": spin, "bob": bob})
    return ob


def pieces():
    return [o for o in kit.parts() if o.name.startswith("C_")]


def orbits():
    return [o for o in kit.parts() if o.name.startswith("O_")]


def _tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def drawn_tris():
    """What a guest draws: the costume, plus every copy of every orbit mesh."""
    total = sum(_tris(o) for o in pieces())
    for o in orbits():
        total += _tris(o) * json.loads(o["orbit"])["count"]
    return total


# ---- the fit check -------------------------------------------------------------------------------------------


def pose_of(pose, sign):
    """A function part -> its transform in the pose (rotations about each joint's rest pivot, down the R15 chain)."""
    by_child = {j["child"]: j for j in PROXY[WHICH]["joints"]}
    cache = {}

    def of(part):
        if part in cache:
            return cache[part]
        joint = by_child.get(part)
        matrix = Matrix.Identity(4)
        if joint is not None:
            matrix = of(joint["parent"])
            if joint["name"] in pose:
                axis, degrees = pose[joint["name"]]
                about = Vector((-axis[0], axis[2], axis[1]))  # Roblox axis -> Blender axis (Space.at is a true rotation)
                pivot = Vector(S.at(joint["pos"]))
                matrix = matrix @ Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(degrees * sign), 4, about) @ Matrix.Translation(-pivot)
        cache[part] = matrix
        return matrix

    return of


def _lattice(n):
    """Barycentric weights (a, b, c), a + b + c = 1, in steps of 1/n: the points a triangle is sampled at."""
    return np.array([(i / n, j / n, (n - i - j) / n) for i in range(n + 1) for j in range(n + 1 - i)])


SAMPLE_STEP = 0.25  # studs between the sample points on a piece's surface (a big flat piece has no vertices in its middle)
_LATTICES = {}


class Solid:
    """A piece prepared for the fit check: points all over its surface (a lattice on every triangle, because a coat
    panel can be pushed through by a thigh far from its corners), each with the area it stands for, and its surface
    as a BVH tree, all in the piece's own frame (the poses only move it rigidly, so they are built once)."""

    def __init__(self, piece):
        mesh = piece.data
        mesh.calc_loop_triangles()
        coords = np.array([[v.co.x, v.co.y, v.co.z] for v in mesh.vertices])
        samples, weights = [], []
        for tri in mesh.loop_triangles:
            corners = coords[list(tri.vertices)]
            longest = max(np.linalg.norm(corners[i] - corners[(i + 1) % 3]) for i in range(3))
            n = int(min(12, max(1, math.ceil(longest / SAMPLE_STEP))))
            lattice = _LATTICES.setdefault(n, _lattice(n))
            samples.append(lattice @ corners)
            weights.append(np.full(len(lattice), tri.area / len(lattice)))
        points = np.concatenate(samples)
        self.points = np.concatenate([points, np.ones((len(points), 1))], axis=1)
        self.weights = np.concatenate(weights)
        self.tree = BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons])

    def inside(self, point):
        """True when `point` (in the piece's frame) is inside the closed mesh: rays along three axes each cross the
        surface a number of times, and at least two of them an odd number. (The sign of the nearest face's normal,
        the obvious test, is wrong near edges and for thin pieces such as a flat tie.)"""
        votes = 0
        for direction in (Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))):
            origin, crossings = point.copy(), 0
            while crossings < 64:
                hit, _, _, _ = self.tree.ray_cast(origin, direction)
                if hit is None:
                    break
                crossings += 1
                origin = hit + direction * 1e-4
            votes += crossings % 2
        return votes >= 2


SKIN_DEEP = 0.12  # studs: a patch of a piece must be at least this far inside a body part to count as cutting into it


def _depth(solid, piece_matrix, part, part_matrix):
    """How a piece sits inside a body part: (the deepest point in studs, the area in square studs of the piece's surface
    that is SKIN_DEEP or more inside). The deepest point is the deepest sample of the piece's surface inside the
    part's box, or the deepest of 27 points of the box (corners, edge and face middles, centre) inside the piece. The
    R15 parts are boxes in the proxy."""
    box = PROXY[WHICH]["parts"][part]
    centre = np.array(S.at(box["pos"]))
    half = np.array(Space.dims(box["size"])) / 2
    to_part = np.array(part_matrix.inverted() @ piece_matrix)  # the piece's frame -> the body part's frame
    local = (solid.points @ to_part.T)[:, :3] - centre
    inside = np.min(half - np.abs(local), axis=1)
    deepest = max(float(np.max(inside)), 0.0)
    area = float(np.sum(solid.weights[inside >= SKIN_DEEP]))
    to_piece = piece_matrix.inverted() @ part_matrix  # the body part's frame -> the piece's frame
    for ix in (-1, 0, 1):
        for iy in (-1, 0, 1):
            for iz in (-1, 0, 1):
                point = to_piece @ Vector(centre + half * np.array((ix, iy, iz)))
                if solid.inside(point):
                    _, _, _, distance = solid.tree.find_nearest(point)
                    deepest = max(deepest, distance)
    return deepest, area


def _socket_shift(attachment, which):
    """Where a piece moves when it is worn by body `which` instead of the default: the Accessory weld keeps the piece
    at the same offset from its socket, and the sockets of a taller or wider guest are elsewhere."""
    here = Vector(S.at(PROXY[which]["attachments"][attachment]["cf"][:3]))
    modelled = Vector(S.at(PROXY["default"]["attachments"][attachment]["cf"][:3]))
    return Matrix.Translation(here - modelled)


def fit_check():
    """Poses every piece (it moves with the body part of its socket) on EVERY measured body (the default R15 and
    the 20 guest looks) and measures how it sits inside the OTHER body parts, which are the R15 boxes of the proxy.
    It fails when the piece sinks further than at rest by more than FIT_SLACK studs AND has more than FIT_AREA
    square studs of surface that much deeper inside: the guest would cut into an arm or a leg when it dances or
    sits (the sit pose is what catches coat panels and skirts on the thighs). A deep corner alone passes: the body's
    own boxes overlap the same way (the proxy's upper arm sinks 0.4 studs into its head box with the arms up).
    One line per piece, part and pose: the worst body."""
    global WHICH
    worst = {}
    kept = WHICH
    solids = {piece.name: Solid(piece) for piece in pieces()}
    for which in variants():
        WHICH = which
        rest = pose_of({}, 1)
        for piece in pieces():
            solid = solids[piece.name]
            own = ATTACHMENTS[piece["attachment"]]
            shift = _socket_shift(piece["attachment"], which)
            base = {part: _depth(solid, rest(own) @ shift, part, rest(part)) for part in body_parts() if part != own}
            for name, pose in POSES.items():
                for sign in signs(name):
                    of = pose_of(pose, sign)
                    for part, (was, was_area) in base.items():
                        now, now_area = _depth(solid, of(own) @ shift, part, of(part))
                        if now > was + FIT_SLACK and now_area - was_area > FIT_AREA:
                            key = (piece.name, part, name + ("" if len(signs(name)) == 1 else ("+" if sign > 0 else "-")))
                            if key not in worst or now_area - was_area > worst[key][1]:
                                worst[key] = (now, now_area - was_area, was, which)
    WHICH = kept
    fails = []
    for k, v in sorted(worst.items()):
        line = f"{k[0]} sinks {v[0]:.2f} studs ({v[1]:.2f} sq studs) into {k[1]} in pose {k[2]} ({v[2]:.2f} at rest, worst on {v[3]})"
        if k in fit_accept:  # written down by the look, with the reason (and the pose render agrees)
            print(f"  accepted: {line}: {fit_accept[k]}")
        else:
            fails.append(line)
    return fails


def check_look(rarity):
    """The gate for one look. Returns (failures, drawn triangles)."""
    tier = TIERS[rarity]
    fails, names = [], set()
    bpy.context.view_layer.update()
    for ob in kit.parts():
        if ob.name in names:
            fails.append(f"duplicate name {ob.name}")
        names.add(ob.name)
        if not (ob.name.startswith("C_") or ob.name.startswith("O_")):
            fails.append(f"{ob.name}: a guest object must be named C_<Attachment>_<label> or O_<label>")
            continue
        passed, found, report = lf.gate(ob, "hero", symmetric="X" if ob.get("symmetric") else None)
        print(f"  {ob.name}: {report['tris']} tris, {report['dimensions']}, {'ok' if passed else found}")
        fails += [f"{ob.name}: {f}" for f in found]
        if report["tris"] > MESH_MAX:
            fails.append(f"{ob.name}: {report['tris']} tris, over {MESH_MAX}")
    drawn = drawn_tris()
    if drawn > tier["budget"]:
        fails.append(f"draws {drawn} tris, over the {rarity} budget {tier['budget']}")
    fails += fit_check()
    return fails, drawn


# ---- renders -------------------------------------------------------------------------------------------------


def place_orbits(scale=1.0):
    """Stage copies of every orbit mesh at their orbit positions (the originals sit at the origin and are hidden
    from the render). Returns the copies; remove_orbits puts everything back."""
    copies = []
    for ob in orbits():
        o = json.loads(ob["orbit"])
        ob.hide_render = True
        for i in range(o["count"]):
            angle = 2 * math.pi * i / o["count"]
            flat = Vector((o["radius"] * math.cos(angle), 0, o["radius"] * math.sin(angle)))
            tilted = Matrix.Rotation(math.radians(o["tilt"]), 3, "Z") @ flat
            at = S.at((tilted.x * scale, (o["height"] + tilted.y) * scale, tilted.z * scale))
            copy = ob.copy()
            copy.name = f"StageOrbit_{ob.name}_{i}"
            copy.hide_render = False
            copy.matrix_world = Matrix.Translation(at) @ Matrix.Scale(scale, 4)
            bpy.context.scene.collection.objects.link(copy)
            copies.append(copy)
    return copies


def remove_orbits(copies):
    for copy in copies:
        bpy.data.objects.remove(copy, do_unlink=True)
    for ob in orbits():
        ob.hide_render = False


def _lit_stage(rarity):
    kit.stage(figure_at=None)
    colour = TIERS[rarity]["colour"]
    world = (stage_body or {}).get("world")  # a look dressed like its picture also gets the picture's night: deep purple, a magenta rim
    dim = 0.45 if world else 1.0  # and a dimmer room, so the saturated colours of the picture are not washed out
    kit.light((6, -9, 9), rgb(255, 224, 196), 2600 * dim, size=6)
    kit.light((-8, -3, 7), rgb(*colour), 1700 * dim, size=6)
    kit.light((0, 8, 6), rgb(190, 170, 255), 1100 * dim, size=6)
    kit.light((0, -12, 3), rgb(255, 255, 255), 500 * dim, size=8)  # a soft fill from the camera's side
    if world:
        kit.light((8, 5, 4), rgb(255, 70, 200), 750, size=6)
        kit.light((-8, 5, 4), rgb(60, 120, 255), 900, size=6)
        bpy.context.scene.view_settings.view_transform = "Standard"  # saturated colours, as the picture's
        kit.material(bpy.data.objects["StageFloor"], rgb(28, 12, 70), roughness=0.35)
    bpy.context.scene.world.node_tree.nodes["Background"].inputs[0].default_value = (*world, 1) if world else (0.05, 0.05, 0.13, 1)


def _glow_mask(eye, target, lens, size, path):
    """A flat white picture of the glowing parts alone (every object with "Glow" in its name), from the same camera:
    where the sheet may bloom. A glowing part hidden behind the body must not glow through it."""
    scene = bpy.context.scene
    hidden = [ob for ob in bpy.data.objects if ob.type == "MESH" and "Glow" not in ob.name and not ob.hide_render]
    for ob in hidden:
        ob.hide_render = True
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (1, 1, 1)
    scene.world.color = (0, 0, 0)
    scene.render.resolution_x, scene.render.resolution_y = size
    camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    camera.data.lens = lens
    camera.location = eye
    camera.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera, do_unlink=True)
    for ob in hidden:
        ob.hide_render = False


def bloom(path, mask_path, strength=0.35, radius=5):
    """Roblox blooms what glows at night and a plain render does not: add the same glow to a finished render, only where
    the glowing parts are (`mask_path`), so the sheet shows what the guest looks like in the room. A review picture only."""
    image = bpy.data.images.load(path)
    mask = bpy.data.images.load(mask_path)
    w, h = image.size
    px = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)
    m = np.array(mask.pixels[:], dtype=np.float32).reshape(h, w, 4)[..., 0] > 0.5
    rgb = px[..., :3]
    small = np.where(m[..., None], rgb, 0.0)[::2, ::2]  # blur at half size: three passes of a box blur are close to a gaussian
    kernel = np.ones(2 * radius + 1, dtype=np.float32) / (2 * radius + 1)
    for _ in range(3):
        for axis in (0, 1):
            small = np.apply_along_axis(lambda v: np.convolve(v, kernel, mode="same"), axis, small)
    glow = np.repeat(np.repeat(small, 2, axis=0), 2, axis=1)[:h, :w]
    px[..., :3] = np.clip(rgb + glow * strength * 2.2, 0, 1)
    image.pixels = px.ravel()
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    bpy.data.images.remove(mask)


def _shoot(name, eye, target, lens=45, size=(640, 800), samples=32):
    path = os.path.join(REVIEW, name + ".png")
    kit.render(path, eye, target, lens=lens, size=size, samples=samples)
    if bloomed:
        mask_path = os.path.join(REVIEW, "_glow_mask.png")
        _glow_mask(eye, target, lens, size, mask_path)
        bloom(path, mask_path)
        os.remove(mask_path)


def sheet(role, rarity, bodies, quick=False):
    """Front, three-quarter, back and side views with the orbits in place, a close-up of the head, and the poses.
    `quick` makes only the front and three-quarter views, for design iterations."""
    copies = place_orbits()
    _lit_stage(rarity)
    aim = (0, 0, (stage_body or {}).get("aim_z", 3.2))
    r = (stage_body or {}).get("distance", 12)  # a look dressed like its picture stands closer, as the picture does
    views = (("front", (0, -r, 3.4)), ("q3", (r * 0.7, -r * 0.7, 4.2)), ("back", (0, r, 3.4)), ("side", (r, 0, 3.4)))
    for view, eye in views[:2] if quick else views:
        _shoot(f"{role}_{view}", eye, aim)
    if quick:
        remove_orbits(copies)
        return
    _shoot(f"{role}_head", (0, -5, 5.6), (0, 0, 5.2), lens=50, size=(640, 640))
    # Poses: the proxy and every piece move together. Sitting and bending are also shot from the side (the thighs
    # and the back come towards the camera in the front view and hide what the pieces do).
    for name in ("arms_out_up", "sit", "bend"):
        for sign in signs(name):
            of = pose_of(POSES[name], sign)
            for part, objects in bodies.items():
                for body in objects:
                    body.matrix_world = of(part)
            for piece in pieces():
                piece.matrix_world = of(ATTACHMENTS[piece["attachment"]])
            tag = f"{role}_pose_{name}" + ("" if len(signs(name)) == 1 else ("_p" if sign > 0 else "_m"))
            _shoot(tag, (0, -r, 3.4), aim, size=(480, 600), samples=24)
            if name != "arms_out_up":
                _shoot(tag + "_side", (-r, 0, 3.4), aim, size=(480, 600), samples=24)
            for ob in [b for objects in bodies.values() for b in objects] + pieces():
                ob.matrix_world = Matrix.Identity(4)
    remove_orbits(copies)


def silhouette(role):
    """The front view as a solid black shape on white, 64 px tall: it must still read as the guest (rubric V1)."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0, 0, 0)
    scene.world.color = (1, 1, 1)
    scene.render.resolution_x, scene.render.resolution_y = 640, 800
    camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    camera.data.lens = 45
    camera.location = (0, -12, 3.4)
    camera.rotation_euler = (Vector((0, 0, 3.2)) - Vector(camera.location)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(camera)
    scene.camera = camera
    copies = place_orbits()
    for ob in bpy.data.objects:
        if ob.name == "StageFloor":
            ob.hide_render = True
    path = os.path.join(REVIEW, f"{role}_silhouette.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    remove_orbits(copies)
    bpy.data.objects.remove(camera, do_unlink=True)
    image = bpy.data.images.load(path)
    image.scale(51, 64)
    image.filepath_raw = path.replace(".png", "_64px.png")
    image.file_format = "PNG"
    image.save()


def lineup(role, rarity, bodies):
    """The guest at its real size beside a plain common guest and the 5-stud figure the other models use. Run last:
    it scales the costume and the proxy it is given (the one `proxy()` made for the build). The orbit meshes are NOT
    scaled here: `place_orbits(scale)` scales their copies, and scaling both made them 4.8x at 2.2x."""
    scale = TIERS[rarity]["scale"]
    for ob in pieces() + [b for objects in bodies.values() for b in objects]:
        ob.data.transform(Matrix.Scale(scale, 4))
        ob.data.update()
    proxy("default", dx=-6.0, prefix="StageCommon")
    copies = place_orbits(scale)
    _lit_stage(rarity)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.9, depth=5, location=(S.at((6.0, 2.5, 0))[0], 0, 2.5))
    bpy.context.object.name = "StageFigure"
    kit.boxes("StageDoorBar", [((9.0, 0.08, 0.08), (0, 3.0, DOOR_HEIGHT))], rgb(255, 255, 255), bevel=0, glow=2.0)
    _shoot(f"{role}_lineup", (0, -26, 7), (0, 0, 5.5), lens=40, size=(1000, 700))
    remove_orbits(copies)


# ---- export --------------------------------------------------------------------------------------------------


def export(role, rarity, drawn):
    """Writes art/models/guests/<role>.glb and <role>.json (what the installer needs)."""
    os.makedirs(OUT, exist_ok=True)
    kit.export(role, "guests")
    manifest = {
        "role": role,
        "rarity": rarity,
        "scale": TIERS[rarity]["scale"],
        "budget": TIERS[rarity]["budget"],
        "drawnTris": drawn,
        "costume": [{"name": o.name, "attachment": o["attachment"], "look": list(o["look"])} for o in pieces()],
        "orbits": [{"name": o.name, "look": list(o["look"]), **json.loads(o["orbit"])} for o in orbits()],
    }
    with open(os.path.join(OUT, role + ".json"), "w", encoding="utf-8") as file:
        json.dump(manifest, file, indent=1, sort_keys=True)
    return manifest


# ---- helpers for the looks -----------------------------------------------------------------------------------


def pos(part):
    """A body part's centre in Roblox numbers, from the measured proxy."""
    return tuple(PROXY[WHICH]["parts"][part]["pos"])


def size(part):
    """A body part's size in Roblox numbers."""
    return tuple(PROXY[WHICH]["parts"][part]["size"])


def socket(name):
    """An attachment's position in Roblox numbers (rest pose, feet at y = 0)."""
    return tuple(PROXY[WHICH]["attachments"][name]["cf"][:3])


def note_mesh(colour, glow=GLOW, grow=1.6):
    """A music note about 1 stud tall (0.6 x `grow`), centred on the origin, facing -Y: the rare and epic orbit mesh.
    A note of 0.6 studs is 2 pixels in the 64 px silhouette; at 1 stud the ring reads."""
    head = kit.balls("tmp_note_head", [((0.15 * grow, 0.1 * grow, 0.11 * grow), (-0.08 * grow, 0, -0.2 * grow))], colour, subdivisions=1, glow=glow)
    stem = kit.boxes("tmp_note_stem", [((0.05 * grow, 0.05 * grow, 0.52 * grow), (0.03 * grow, 0, 0.06 * grow))], colour, bevel=0, glow=glow)
    flag = kit.boxes("tmp_note_flag", [((0.2 * grow, 0.05 * grow, 0.08 * grow), (0.13 * grow, 0, 0.3 * grow))], colour, bevel=0, glow=glow)
    return kit.join("tmp_note", [head, stem, flag])


# ---- the installer -------------------------------------------------------------------------------------------


def _lua(value):
    if isinstance(value, dict):
        return "{ " + ", ".join(f'["{k}"] = {_lua(v)}' for k, v in sorted(value.items())) + " }"
    if isinstance(value, list):
        return "{ " + ", ".join(_lua(v) for v in value) + " }"
    if isinstance(value, str):
        return json.dumps(value)
    if isinstance(value, bool):
        return "true" if value else "false"
    return repr(value)


def write_installer():
    """Writes art/models/guests/install_guests.luau from the template, with every manifest and the R15 sockets in it."""
    os.makedirs(OUT, exist_ok=True)
    manifests = {}
    if os.path.isdir(OUT):
        for name in sorted(os.listdir(OUT)):
            if name.endswith(".json"):
                with open(os.path.join(OUT, name), encoding="utf-8") as file:
                    manifest = json.load(file)
                manifests[manifest["role"]] = manifest
    sockets = {name: PROXY["default"]["attachments"][name] for name in ATTACHMENTS if name in PROXY["default"]["attachments"]}
    with open(os.path.join(HERE, "install_guests.template.luau"), encoding="utf-8") as file:
        source = file.read()
    source = source.replace("{} --[[MANIFEST]]", _lua(manifests)).replace("{} --[[ATTACH]]", _lua(sockets))
    with open(os.path.join(OUT, "install_guests.luau"), "w", encoding="utf-8") as file:
        file.write(source)
