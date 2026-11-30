"""The promoter, modelled from Filip's picture (docs/concept/guests/promoter.webp), piece by piece.

Everything is built in Roblox numbers (x right, y up, the front towards -z; the guest's LEFT is -x) on the measured R15
rest pose (r15_proxy.json), as rigid pieces: one object and one colour per piece, each named for the R15 socket it
sits on, nothing crossing an elbow, a knee, the waist or the neck. What the picture has, and where it goes:

    hair (brown, swept spikes)          HairAttachment       the guest's own hair is replaced by this one
    sunglasses (black frame, blue lens) FaceFrontAttachment
    blazer, lapel edging, pocket square BodyFrontAttachment
    shirt with collar, tie, lanyard, star medal               BodyFrontAttachment
    the blazer's back collar            BodyBackAttachment
    short sleeves with a glowing cuff   Left / RightShoulderAttachment
    shoes with a trouser cuff and a glowing sole              Left / RightFootAttachment
    orbit: two beamed notes, one single note, a glowing swoosh round the guest

The trousers are the guest's own (a look's data, black here), the smile is the head's own face.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

# Colours, from the picture's palette strip (blue, cyan, white, black, gold) and its hair and lenses.
BLUE = (12, 56, 226)
COLLAR = (52, 70, 150)
WHITE = (228, 226, 240)
TIE = (36, 186, 255)
BLACK = (30, 28, 38)
GOLD = (243, 179, 53)
HAIR = (68, 38, 32)
LENS = (6, 14, 48)

_L = None  # the lib module of the current build
SLEEVE_DROP = -0.09  # studs the sleeve's hem hangs below the upper arm's centre: the picture ends it at the elbow, the fit check says how far it may go


# ---- small mesh helpers, all in Roblox numbers ---------------------------------------------------------------------


def _orient(part):
    """Every shell faces outwards: the signed volume of the shell must be positive (bmesh's own recalculation got
    single shells away from the origin wrong, which the gate calls A3)."""
    bmesh.ops.recalc_face_normals(part, faces=part.faces)
    volume = 0.0
    for face in part.faces:
        v = [vert.co for vert in face.verts]
        for i in range(1, len(v) - 1):
            volume += v[0].dot(v[i].cross(v[i + 1])) / 6
    if volume < 0:
        bmesh.ops.reverse_faces(part, faces=part.faces)


def _merge(bm, part):
    _orient(part)
    me = bpy.data.meshes.new("tmp")
    part.to_mesh(me)
    part.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def _bevel(part, amount, segments=1):
    if amount > 0:
        bmesh.ops.bevel(part, geom=list(part.edges) + list(part.verts), offset=amount, offset_type="OFFSET", segments=segments, profile=0.5, affect="EDGES")


def _turn(deg):
    return Matrix.Rotation(math.radians(deg[0]), 4, "X") @ Matrix.Rotation(math.radians(deg[1]), 4, "Y") @ Matrix.Rotation(math.radians(deg[2]), 4, "Z")


def box(bm, size, at, bevel=0.0, turn=(0, 0, 0)):
    part = bmesh.new()
    bmesh.ops.create_cube(part, size=1.0)
    for v in part.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    _bevel(part, min(bevel, min(size) * 0.3))
    part.transform(Matrix.Translation(at) @ _turn(turn))
    _merge(bm, part)


def prism_z(bm, pts, z0, z1, bevel=0.0):
    """An outline of (x, y) points seen from the front, pushed back from z0 to z1 (one n-gon on each face)."""
    part = bmesh.new()
    front = [part.verts.new((x, y, z0)) for x, y in pts]
    back = [part.verts.new((x, y, z1)) for x, y in pts]
    part.faces.new(front)
    part.faces.new(back[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        part.faces.new((front[i], front[j], back[j], back[i]))
    _bevel(part, bevel)
    _merge(bm, part)


def prism_y(bm, pts, y0, y1, bevel=0.0):
    """An outline of (x, z) points seen from above, standing from y0 to y1."""
    part = bmesh.new()
    low = [part.verts.new((x, y0, z)) for x, z in pts]
    high = [part.verts.new((x, y1, z)) for x, z in pts]
    part.faces.new(low)
    part.faces.new(high[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        part.faces.new((low[i], low[j], high[j], high[i]))
    _bevel(part, bevel)
    _merge(bm, part)


def rect_ring(bm, centre, outer, inner, z0, z1):
    """A rectangular frame (outer and inner width, height) seen from the front, z0 to z1."""
    cx, cy = centre
    part = bmesh.new()

    def corners(w, h, z):
        return [part.verts.new((cx + sx * w / 2, cy + sy * h / 2, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]

    of, ob_, inn_f, inn_b = corners(*outer, z0), corners(*outer, z1), corners(*inner, z0), corners(*inner, z1)
    for i in range(4):
        j = (i + 1) % 4
        part.faces.new((of[i], of[j], inn_f[j], inn_f[i]))  # front
        part.faces.new((ob_[j], ob_[i], inn_b[i], inn_b[j]))  # back
        part.faces.new((of[j], of[i], ob_[i], ob_[j]))  # outside
        part.faces.new((inn_f[i], inn_f[j], inn_b[j], inn_b[i]))  # the hole's wall
    _merge(bm, part)


def spike(bm, base, tip, r0, sides=4, bend=(0, 0, 0), mid=0.62):
    """A bent thorn: a ring at the base, a thinner ring half way (moved by `bend`), a point."""
    base, tip = Vector(base), Vector(tip)
    axis = tip - base
    a = axis.normalized()
    ref = Vector((0, 0, 1)) if abs(a.z) < 0.9 else Vector((1, 0, 0))
    u = a.cross(ref).normalized()
    w = a.cross(u)
    part = bmesh.new()

    def ring(c, r):
        return [part.verts.new(c + r * (math.cos(2 * math.pi * i / sides) * u + math.sin(2 * math.pi * i / sides) * w)) for i in range(sides)]

    r0v = ring(base, r0)
    r1v = ring(base + axis * 0.5 + Vector(bend), r0 * mid)
    top = part.verts.new(tip)
    part.faces.new(r0v[::-1])
    for i in range(sides):
        j = (i + 1) % sides
        part.faces.new((r0v[i], r0v[j], r1v[j], r1v[i]))
        part.faces.new((r1v[i], r1v[j], top))
    _merge(bm, part)


def sweep(bm, pts, radii, sides=4, up=(0, 1, 0), pointed_ends=False, tip=False, flat=1.0):
    """A tube along a polyline with a radius per point. `pointed_ends`: the first and last point are a single vertex;
    `tip`: only the last one is (a lock of hair, a thorn); `flat` < 1 squeezes the cross-section into a leaf."""
    part = bmesh.new()
    pts = [Vector(p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        if (pointed_ends and i in (0, len(pts) - 1)) or (tip and i == len(pts) - 1):
            rings.append(part.verts.new(p))
            continue
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = Vector(up) if abs(t.dot(Vector(up))) < 0.95 else Vector((1, 0, 0))
        n = t.cross(ref).normalized()
        b = t.cross(n)
        rings.append([part.verts.new(p + radii[i] * (math.cos(2 * math.pi * k / sides) * n + flat * math.sin(2 * math.pi * k / sides) * b)) for k in range(sides)])
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(sides):
            j = (k + 1) % sides
            if isinstance(a, list) and isinstance(b, list):
                part.faces.new((a[k], a[j], b[j], b[k]))
            elif isinstance(a, list):
                part.faces.new((a[k], a[j], b))
            else:
                part.faces.new((a, b[j], b[k]))
    for end in (rings[0], rings[-1]):
        if isinstance(end, list):
            part.faces.new(end)
    _merge(bm, part)


def ball(bm, radii, at, turn=(0, 0, 0), u=8, v=4):
    part = bmesh.new()
    bmesh.ops.create_uvsphere(part, u_segments=u, v_segments=v, radius=1.0)
    for vert in part.verts:
        vert.co = Vector((vert.co.x * radii[0], vert.co.y * radii[1], vert.co.z * radii[2]))
    part.transform(Matrix.Translation(at) @ _turn(turn))
    _merge(bm, part)


def star(bm, centre, outer, inner, z_rim, z_back, z_apex):
    """A puffed five-point star facing -z: a flat back, a rim, and a ridge up to the apex."""
    cx, cy = centre
    part = bmesh.new()
    rim, back = [], []
    for i in range(10):
        angle = math.pi / 2 + i * math.pi / 5
        radius = outer if i % 2 == 0 else inner
        x, y = cx + radius * math.cos(angle), cy + radius * math.sin(angle)
        rim.append(part.verts.new((x, y, z_rim)))
        back.append(part.verts.new((x, y, z_back)))
    apex = part.verts.new((cx, cy, z_apex))
    part.faces.new(back[::-1])
    for i in range(10):
        j = (i + 1) % 10
        part.faces.new((rim[i], rim[j], apex))
        part.faces.new((rim[i], back[i], back[j], rim[j]))
    _merge(bm, part)


def finish(name, bm, colour, **look):
    """Roblox numbers -> Blender numbers (a true rotation, nothing mirrored), then the kit's object with its material."""
    for v in bm.verts:
        v.co = Vector(_L.S.at((v.co.x, v.co.y, v.co.z)))
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    return _L.kit.style(_L.kit.material(ob, _L.rgb(*colour), **look))


# ---- the guest ------------------------------------------------------------------------------------------------------


def lock(bm, points, radii, sides=5, flat=0.55):
    """A lock of hair: a leaf-shaped blade, wide across and thin front to back, that thins to a point."""
    sweep(bm, points, radii, sides=sides, up=(0, 0, 1), tip=True, flat=flat)


def _hair(lib):
    hx, hy, hz = lib.pos("Head")
    sx, sy, sz = lib.size("Head")
    top = hy + sy / 2  # 5.46
    bm = bmesh.new()
    # One voluminous mass on the box head: a thick rounded cap, a back plate to the nape, the two side pieces over the temples.
    box(bm, (sx + 0.08, 0.62, sz + 0.14), (hx, top + 0.0, hz + 0.01), bevel=0.2)
    box(bm, (sx + 0.12, 0.92, 0.2), (hx, top - 0.5, hz + sz / 2 + 0.1), bevel=0.09)
    for s in (-1, 1):
        box(bm, (0.1, 0.62, 1.0), (hx + s * (sx / 2 + 0.05), top - 0.4, hz + 0.18))
    cap = top + 0.28  # the top of the cap
    # The fringe: three broad blades along the hairline, pointing down, ending above the glasses.
    for x, drop in ((-0.4, 0.22), (0.0, 0.26), (0.4, 0.22)):
        lock(bm, [(hx + x, top + 0.02, hz - 0.45), (hx + x, top - 0.08, hz - sz / 2 - 0.14), (hx + x + 0.04, top - 0.08 - drop, hz - sz / 2 - 0.18)], [0.26, 0.24, 0.0], sides=4)
    # The quiff: leaf-shaped locks rising from the cap, swept up and back, the two in the middle the tallest.
    for root, mid, end, tip_xyz, radius in (
        ((-0.36, cap - 0.05, -0.3), (-0.44, cap + 0.15, -0.22), (-0.46, cap + 0.34, -0.02), (-0.4, cap + 0.34, 0.26), 0.3),
        ((-0.05, cap - 0.03, -0.34), (-0.08, cap + 0.28, -0.3), (-0.02, cap + 0.52, -0.1), (0.14, cap + 0.62, 0.22), 0.34),
        ((0.3, cap - 0.05, -0.3), (0.38, cap + 0.2, -0.22), (0.5, cap + 0.38, 0.0), (0.62, cap + 0.38, 0.28), 0.3),
        ((-0.22, cap - 0.05, 0.25), (-0.26, cap + 0.18, 0.4), (-0.2, cap + 0.36, 0.6), (-0.06, cap + 0.4, 0.84), 0.3),
        ((0.25, cap - 0.05, 0.28), (0.32, cap + 0.16, 0.42), (0.38, cap + 0.34, 0.62), (0.48, cap + 0.38, 0.86), 0.28),
    ):
        lock(bm, [root, mid, end, tip_xyz], [radius, radius * 0.9, radius * 0.6, 0.0], sides=5)
    return finish("tmp_hair", bm, HAIR, roughness=0.5)


def _sunglasses(lib):
    fx, fy, fz = lib.socket("FaceFrontAttachment")
    z0, z1 = fz - 0.12, fz - 0.02  # a frame 0.1 deep, standing off the face by 0.02
    cy = fy + 0.05
    frame = bmesh.new()
    for s in (-1, 1):
        rect_ring(frame, (fx + s * 0.31, cy), (0.64, 0.46), (0.5, 0.34), z0, z1)
    box(frame, (0.14, 0.12, 0.1), (fx, cy + 0.12, (z0 + z1) / 2))  # the bridge
    for s in (-1, 1):
        box(frame, (0.07, 0.09, 0.72), (fx + s * 0.62, cy + 0.1, fz + 0.2))  # the arms along the temples
    lib.costume(finish("tmp_frames", frame, BLACK, roughness=0.3), "FaceFrontAttachment", "frames", symmetric=True)
    lenses = bmesh.new()
    for s in (-1, 1):
        box(lenses, (0.54, 0.38, 0.03), (fx + s * 0.31, cy, (z0 + z1) / 2 + 0.01))
    lib.costume(finish("tmp_lenses", lenses, LENS, roughness=0.05), "FaceFrontAttachment", "lenses", symmetric=True)


def _torso(lib, rarity):
    ux, uy, uz = lib.pos("UpperTorso")
    sx, sy, sz = lib.size("UpperTorso")
    front = uz - sz / 2  # -0.502
    top, hem = uy + sy / 2 + 0.01, uy - sy / 2 + 0.05  # 4.30, 2.64
    glow = lib.TIERS[rarity]["glow"]
    out = 0.09  # how far the jacket stands off the torso
    # The blazer: a back-and-sides box, two front panels with the opening between them, flaps of pockets, and the folded lapels.
    bm = bmesh.new()
    wide, shoulder = sx / 2 + out, 3.72
    prism_z(bm, [(-wide, hem), (wide, hem), (wide, shoulder), (0.84, top), (-0.84, top), (-wide, shoulder)], uz - 0.12, uz + sz / 2 + out, bevel=0.1)
    for s in (-1, 1):
        panel = [(s * 0.3, hem), (s * wide, hem), (s * wide, shoulder), (s * 0.84, top), (s * 0.47, top)]
        prism_z(bm, panel if s > 0 else panel[::-1], front - out, uz + 0.0, bevel=0.07)
        lapel = [(s * 0.47, top), (s * 0.92, top), (s * 0.86, top - 0.3), (s * 0.4, top - 1.25)]
        prism_z(bm, lapel if s > 0 else lapel[::-1], front - out - 0.05, front - out + 0.04)
        box(bm, (0.36, 0.07, 0.07), (ux + s * 0.72, uy - 0.62, front - out - 0.02))  # a pocket flap
    lib.costume(finish("tmp_blazer", bm, BLUE, roughness=0.4), "BodyFrontAttachment", "blazer", symmetric=True)
    # The glowing edging along the lapels' inner edge, and the glowing pocket square (on the guest's left, -x).
    trim = bmesh.new()
    for s in (-1, 1):
        edge = [(s * 0.47, top), (s * 0.55, top), (s * 0.4, hem + 0.2), (s * 0.31, hem + 0.2)]
        prism_z(trim, edge if s > 0 else edge[::-1], front - out - 0.09, front - out - 0.03)
        # and along the lapel's outer edge, which meets the inner one at the bottom
        for (x0, y0), (x1, y1) in (((0.92, top), (0.86, top - 0.3)), ((0.86, top - 0.3), (0.4, top - 1.25))):
            outer = [(s * x0, y0), (s * (x0 - 0.045), y0), (s * (x1 - 0.045), y1), (s * x1, y1)]
            prism_z(trim, outer if s > 0 else outer[::-1], front - out - 0.09, front - out - 0.03)
    px, py = ux - 0.72, uy + 0.2  # the pocket square: a folded base and three points
    zs = (front - out - 0.09, front - out - 0.03)
    prism_z(trim, [(px - 0.2, py - 0.14), (px + 0.2, py - 0.14), (px + 0.18, py + 0.02), (px - 0.18, py + 0.02)], *zs)
    for dx, tilt, height in ((-0.12, -0.5, 0.2), (0.0, 0.0, 0.26), (0.12, 0.5, 0.2)):
        prism_z(trim, [(px + dx - 0.07, py + 0.0), (px + dx + 0.07, py + 0.0), (px + dx + tilt * height * 0.5, py + height)], *zs)
    lib.costume(finish("tmp_trim", trim, glow, glow=lib.GLOW), "BodyFrontAttachment", "trimGlow")
    # The white shirt in the opening, with its collar wings, and the tie.
    shirt = bmesh.new()
    box(shirt, (0.64, top - hem - 0.02, 0.08), (ux, (top + hem) / 2, front - 0.04))
    for s in (-1, 1):
        wing = [(s * 0.03, top + 0.04), (s * 0.4, top + 0.1), (s * 0.3, top - 0.16), (s * 0.03, top - 0.12)]
        prism_z(shirt, wing if s > 0 else wing[::-1], front - 0.12, front - 0.03)
    lib.costume(finish("tmp_shirt", shirt, WHITE, roughness=0.6), "BodyFrontAttachment", "shirt", symmetric=True)
    tie = bmesh.new()
    box(tie, (0.18, 0.15, 0.09), (ux, top - 0.1, front - 0.15))
    blade = [(-0.09, top - 0.16), (0.09, top - 0.16), (0.17, top - 1.05), (0.0, top - 1.34), (-0.17, top - 1.05)]
    prism_z(tie, blade, front - 0.15, front - 0.07)
    lib.costume(finish("tmp_tie", tie, TIE, roughness=0.4), "BodyFrontAttachment", "tie", symmetric=True)
    # The lanyard and the star medal hanging on it.
    cord = bmesh.new()
    zc = front - 0.2
    path = [(-0.3, top - 0.02), (-0.27, top - 0.32), (-0.2, top - 0.66), (-0.1, top - 0.92), (0.0, top - 1.0), (0.1, top - 0.92), (0.2, top - 0.66), (0.27, top - 0.32), (0.3, top - 0.02)]
    sweep(cord, [(x, y, zc) for x, y in path], [0.028] * len(path), sides=4, up=(0, 0, 1))
    lib.costume(finish("tmp_cord", cord, BLACK, roughness=0.5), "BodyFrontAttachment", "lanyard", symmetric=True)
    medal = bmesh.new()
    star(medal, (ux, top - 1.25), 0.26, 0.11, zc - 0.02, zc + 0.03, zc - 0.09)
    lib.costume(finish("tmp_star", medal, GOLD, roughness=0.25), "BodyFrontAttachment", "star", symmetric=True)
    # The back collar: a lighter band across the back of the neck.
    back = bmesh.new()
    box(back, (1.0, 0.17, 0.09), (ux, top - 0.09, uz + sz / 2 + out + 0.04), bevel=0.025)
    lib.costume(finish("tmp_backcollar", back, COLLAR, roughness=0.5), "BodyBackAttachment", "collar", symmetric=True)


def _arms(lib, rarity):
    glow = lib.TIERS[rarity]["glow"]
    for side, name, socket in ((-1, "LeftUpperArm", "LeftShoulderAttachment"), (1, "RightUpperArm", "RightShoulderAttachment")):
        ax, ay, az = lib.pos(name)
        sx, sy, sz = lib.size(name)
        top = ay + sy / 2 + 0.03
        bottom = ay - SLEEVE_DROP  # the hem
        # Standing off the arm by 0.1 on the outside but flush on the inside: a raised arm swings the inner side
        # towards the head, and the fit check measures it. The stripe has the sleeve's own width: a ring that is wider cuts
        # into the forearm when the elbow bends (the check says so), which the picture's cuff does and a rigid one cannot.
        cx = ax + side * 0.06
        width, depth = sx + 0.1, sz + 0.14
        stripe_top, stripe_bottom = bottom + 0.2, bottom + 0.1
        sleeve = bmesh.new()
        box(sleeve, (width, top - stripe_top, depth), (cx, (top + stripe_top) / 2, az), bevel=0.12)
        box(sleeve, (width, stripe_bottom - bottom, depth), (cx, (stripe_bottom + bottom) / 2, az), bevel=0.03)
        lib.costume(finish(f"tmp_sleeve{side}", sleeve, BLUE, roughness=0.4), socket, "sleeve")
        cuff = bmesh.new()
        box(cuff, (width + 0.012, stripe_top - stripe_bottom, depth + 0.012), (cx, (stripe_top + stripe_bottom) / 2, az))
        lib.costume(finish(f"tmp_cuff{side}", cuff, glow, glow=lib.GLOW), socket, "cuffGlow")


def _shoes(lib, rarity):
    glow = lib.TIERS[rarity]["glow"]
    for side, name, socket in ((-1, "LeftFoot", "LeftFootAttachment"), (1, "RightFoot", "RightFootAttachment")):
        fx, fy, fz = lib.pos(name)
        plan = [(-0.59, 0.56), (0.59, 0.56), (0.59, -0.5), (0.4, -0.76), (-0.4, -0.76), (-0.59, -0.5)]
        shoe = bmesh.new()
        prism_y(shoe, [(fx + x, fz + z) for x, z in plan], 0.0, 0.52, bevel=0.07)
        box(shoe, (1.1, 0.28, 1.1), (fx, 0.72, fz), bevel=0.08)  # the trouser cuff over the ankle
        lib.costume(finish(f"tmp_shoe{side}", shoe, BLACK, roughness=0.45), socket, "shoe")
        sole = bmesh.new()
        prism_y(sole, [(fx + x * 1.03, fz + z * 1.02) for x, z in plan], 0.1, 0.2)
        lib.costume(finish(f"tmp_sole{side}", sole, glow, glow=lib.GLOW), socket, "soleGlow")


def _orbit(lib, rarity):
    glow = lib.TIERS[rarity]["glow"]
    k = 0.95  # the picture's notes are about as tall as the head
    head = (0.27 * k, 0.19 * k, 0.08 * k)
    # Two kinds of note facing -z, and a swoosh round the guest.
    beamed = bmesh.new()
    for x, y in ((-0.34, -0.4), (0.3, -0.48)):
        ball(beamed, head, (x * k, y * k, 0), turn=(0, 0, 20), u=8, v=3)
    box(beamed, (0.12 * k, 0.95 * k, 0.09 * k), (-0.17 * k, 0.07 * k, 0))
    box(beamed, (0.12 * k, 0.95 * k, 0.09 * k), (0.47 * k, -0.01 * k, 0))
    box(beamed, (0.74 * k, 0.17 * k, 0.09 * k), (0.15 * k, 0.5 * k, 0), turn=(0, 0, -6))
    lib.orbit(finish("tmp_beam", beamed, glow, glow=lib.GLOW), "beamNoteGlow", 2, 2.2, 5.0, 1.2, spin=1.6, bob=0.15)
    single = bmesh.new()
    ball(single, head, (-0.17 * k, -0.42 * k, 0), turn=(0, 0, 20), u=8, v=3)
    box(single, (0.12 * k, 0.95 * k, 0.09 * k), (0.0, 0.05 * k, 0))
    sweep(single, [(0.0, 0.5 * k, 0), (0.2 * k, 0.36 * k, 0), (0.3 * k, 0.1 * k, 0)], [0.09 * k, 0.075 * k, 0.06 * k], sides=3, up=(0, 0, 1))
    lib.orbit(finish("tmp_single", single, glow, glow=lib.GLOW), "noteGlow", 1, 2.4, 2.9, 1.0, spin=-1.8, bob=0.15)
    ring = bmesh.new()
    n, radius = 26, 2.3
    lean = _turn((8, 0, 10))  # tipped like the picture's: one side and the near edge lower
    points, radii = [], []
    for i in range(n + 1):
        t = i / n
        angle = math.radians(10 + 300 * t)
        points.append(tuple(lean @ Vector((radius * math.cos(angle), 0.0, radius * math.sin(angle)))))
        radii.append(0.07 * math.sin(math.pi * t) ** 0.7 + 0.004)
    sweep(ring, points, radii, sides=3, pointed_ends=True)
    lib.orbit(finish("tmp_swoosh", ring, glow, glow=lib.GLOW), "swooshGlow", 1, 0.0, 3.9, 0.0, spin=0.8, bob=0.1)


def promoter(lib, rarity):
    global _L
    _L = lib
    lib.stage_body = {
        "colours": {
            "Head": (236, 158, 108), "LeftHand": (240, 172, 124), "RightHand": (240, 172, 124), "LeftLowerArm": (240, 172, 124), "RightLowerArm": (240, 172, 124),
            "LeftUpperArm": (240, 172, 124), "RightUpperArm": (240, 172, 124), "UpperTorso": (228, 226, 240), "LowerTorso": (30, 28, 38),
            "LeftUpperLeg": (30, 28, 40), "RightUpperLeg": (30, 28, 40), "LeftLowerLeg": (30, 28, 40), "RightLowerLeg": (30, 28, 40),
            "LeftFoot": (30, 28, 38), "RightFoot": (30, 28, 38),
        },  # fmt: skip
        "face": "smile",
        "world": (0.05, 0.015, 0.16),
        "distance": 10.0,
        "aim_z": 3.5,
    }
    lib.bloomed = True
    # The fit check measures a piece against the body's boxes in the extreme poses. Two things it cannot know: with the
    # arms straight up the bare R15 upper arm already sinks about 0.4 studs into its own head box (lib.py, FIT_AREA), and a
    # sleeve sits on that arm; and the blazer's shoulder is the same blue as the sleeve that covers the arm there, so
    # nothing of the arm shows through. Both are confirmed on promoter_pose_arms_out_up.png.
    arm_in_head = "sits on the arm, which itself sinks 0.4 into the head box with the arms up"
    for side in ("Left", "Right"):
        for piece in ("sleeve", "cuffGlow"):
            lib.fit_accept[(f"C_{side}ShoulderAttachment_{piece}", "Head", "arms_out_up")] = arm_in_head
        lib.fit_accept[("C_BodyFrontAttachment_blazer", f"{side}UpperArm", "arms_out_up")] = "the sleeve (same blue) covers the arm at the shoulder, nothing shows through"
    hair = _hair(lib)
    lib.costume(hair, "HairAttachment", "hair")
    _sunglasses(lib)
    _torso(lib, rarity)
    _arms(lib, rarity)
    _shoes(lib, rarity)
    _orbit(lib, rarity)
