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

# Poses for the fit check: joint -> (axis in Roblox numbers, degrees). Each is tried with both signs, because
# which way is "up" depends on the joint's axes (the check measures, it does not guess).
POSES = {
    "arms_out_up": {"LeftShoulder": ((0, 0, 1), 150), "RightShoulder": ((0, 0, 1), -150)},
    "arms_forward": {"LeftShoulder": ((1, 0, 0), 90), "RightShoulder": ((1, 0, 0), 90)},
    "elbows": {"LeftElbow": ((1, 0, 0), 100), "RightElbow": ((1, 0, 0), 100)},
    "sit": {"LeftHip": ((1, 0, 0), 90), "RightHip": ((1, 0, 0), 90), "LeftKnee": ((1, 0, 0), -90), "RightKnee": ((1, 0, 0), -90)},
    "bend": {"Waist": ((1, 0, 0), 30)},
    "turn_head": {"Neck": ((0, 1, 0), 60)},
}
FIT_SLACK = 0.25  # studs a piece may sink further into another body part than it does at rest. GUESS: calibrate on the first look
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


def proxy(which="default", dx=0.0, prefix="StageProxy"):
    """The R15 body as grey boxes (Stage objects: never checked or exported), at x offset dx. Returns part -> object."""
    out = {}
    for name in body_parts(which):
        p = PROXY[which]["parts"][name]
        at = (p["pos"][0] + dx, p["pos"][1], p["pos"][2])
        ob = kit.boxes(f"{prefix}_{name}", [(Space.dims(p["size"]), S.at(at))], rgb(140, 140, 156), bevel=0)
        ob["part"] = name
        out[name] = ob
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


def _depth(piece, piece_matrix, part, part_matrix):
    """How far two things sit inside each other, in studs (0 when they don't): the deepest vertex of the piece inside
    the body part's box, or the deepest of 27 points of the box (corners, edge and face middles, centre) inside the
    piece. The R15 parts are boxes in the proxy."""
    box = PROXY[WHICH]["parts"][part]
    centre = Vector(S.at(box["pos"]))
    half = Vector(Space.dims(box["size"])) / 2
    back = part_matrix.inverted()
    deepest = 0.0
    for vertex in piece.data.vertices:
        local = back @ (piece_matrix @ vertex.co) - centre
        deepest = max(deepest, min(half.x - abs(local.x), half.y - abs(local.y), half.z - abs(local.z)))
    tree = BVHTree.FromPolygons([piece_matrix @ v.co for v in piece.data.vertices], [tuple(p.vertices) for p in piece.data.polygons])
    for ix in (-1, 0, 1):
        for iy in (-1, 0, 1):
            for iz in (-1, 0, 1):
                point = part_matrix @ (centre + Vector((half.x * ix, half.y * iy, half.z * iz)))
                found, normal, _, distance = tree.find_nearest(point)
                if found is not None and (point - found).dot(normal) < 0:
                    deepest = max(deepest, distance)
    return deepest


def _socket_shift(attachment, which):
    """Where a piece moves when it is worn by body `which` instead of the default: the Accessory weld keeps the piece
    at the same offset from its socket, and the sockets of a taller or wider guest are elsewhere."""
    here = Vector(S.at(PROXY[which]["attachments"][attachment]["cf"][:3]))
    modelled = Vector(S.at(PROXY["default"]["attachments"][attachment]["cf"][:3]))
    return Matrix.Translation(here - modelled)


def fit_check():
    """Poses every piece (it moves with the body part of its socket) on EVERY measured body (the default R15 and
    the 20 guest looks) and measures how deep it sinks into the OTHER body parts, which are the R15 boxes of the
    proxy. Sinking more than at rest, by FIT_SLACK, is a fail: the piece would cut into an arm or a leg when the
    guest dances or sits (the sit pose is what catches coat panels and skirts on the thighs)."""
    global WHICH
    fails = []
    kept = WHICH
    for which in variants():
        WHICH = which
        rest = pose_of({}, 1)
        for piece in pieces():
            own = ATTACHMENTS[piece["attachment"]]
            shift = _socket_shift(piece["attachment"], which)
            base = {part: _depth(piece, rest(own) @ shift, part, rest(part)) for part in body_parts() if part != own}
            for name, pose in POSES.items():
                for sign in (1, -1):
                    of = pose_of(pose, sign)
                    for part, was in base.items():
                        now = _depth(piece, of(own) @ shift, part, of(part))
                        if now > was + FIT_SLACK:
                            fails.append(f"{piece.name} on {which} sinks {now:.2f} studs into {part} in pose {name} ({'+' if sign > 0 else '-'}), {was:.2f} at rest")
    WHICH = kept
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
    kit.light((6, -9, 9), rgb(255, 214, 180), 700, size=6)
    kit.light((-8, -3, 7), rgb(*colour), 500, size=6)
    kit.light((0, 8, 6), rgb(170, 150, 255), 300, size=6)


def _shoot(name, eye, target, lens=45, size=(640, 800), samples=32):
    kit.render(os.path.join(REVIEW, name + ".png"), eye, target, lens=lens, size=size, samples=samples)


def sheet(role, rarity, bodies):
    """Front, three-quarter, back and side views with the orbits in place, a close-up of the head, and the poses."""
    copies = place_orbits()
    _lit_stage(rarity)
    aim = (0, 0, 3.2)
    r = 15
    for view, eye in (("front", (0, -r, 3.4)), ("q3", (r * 0.7, -r * 0.7, 4.2)), ("back", (0, r, 3.4)), ("side", (r, 0, 3.4))):
        _shoot(f"{role}_{view}", eye, aim)
    _shoot(f"{role}_head", (0, -5, 5.6), (0, 0, 5.2), lens=50, size=(640, 640))
    # Poses: the proxy and every piece move together.
    for name in ("arms_out_up", "sit", "bend"):
        for sign in (1, -1):
            of = pose_of(POSES[name], sign)
            for part, body in bodies.items():
                body.matrix_world = of(part)
            for piece in pieces():
                piece.matrix_world = of(ATTACHMENTS[piece["attachment"]])
            _shoot(f"{role}_pose_{name}_{'p' if sign > 0 else 'm'}", (0, -r, 3.4), aim, size=(480, 600), samples=24)
            for ob in list(bodies.values()) + pieces():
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
    camera.location = (0, -15, 3.4)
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
    for ob in pieces() + list(bodies.values()):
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


def note_mesh(colour, glow=1.0):
    """A music note about 0.6 studs tall, centred on the origin, facing -Y: the rare and epic orbit mesh."""
    head = kit.balls("tmp_note_head", [((0.15, 0.1, 0.11), (-0.08, 0, -0.2))], colour, subdivisions=1, glow=glow)
    stem = kit.boxes("tmp_note_stem", [((0.05, 0.05, 0.52), (0.03, 0, 0.06))], colour, bevel=0, glow=glow)
    flag = kit.boxes("tmp_note_flag", [((0.2, 0.05, 0.08), (0.13, 0, 0.3))], colour, bevel=0, glow=glow)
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
