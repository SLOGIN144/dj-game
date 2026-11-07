"""Shared pieces for the game's Blender models (see .claude/skills/fwjelaa-blender-modeling).

1 Blender unit = 1 stud. Models are built around the world origin, which is their pivot, with the
front towards -Y (Roblox -Z). One object per colour or material, so Studio can set Color and
Material, and glowing parts apart, so the light show can drive them.
"""
import math
import os
import sys

import bmesh
import bpy  # noqa: E402
from mathutils import Matrix, Vector

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.append(os.path.join(REPO, ".claude", "skills", "fwjelaa-blender-modeling", "scripts"))
import fwjelaa_bpy as lf  # noqa: E402
import fwjelaa_curves as lc  # noqa: E402

OUT = os.path.join(REPO, "art", "models")
REVIEW = os.path.join(REPO, "art", "review")
STAGE_PREFIX = "Stage"  # parts of the render's set, never exported or checked


def rgb(r, g, b):
    return (r / 255, g / 255, b / 255)


def _linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(ob, colour, glow=0.0, roughness=0.6, metallic=0.0):
    """The object's one material. Colours are sRGB, as in the game's Config files."""
    # Roblox drops a GLB's material colours on import, so install.luau sets them from these.
    ob["look"] = [round(c * 255) for c in colour] + [metallic]
    mat = bpy.data.materials.new(ob.name + "_Mat")
    linear = tuple(_linear(c) for c in colour) + (1.0,)
    mat.diffuse_color = linear
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = linear
    node.inputs["Roughness"].default_value = roughness
    node.inputs["Metallic"].default_value = metallic
    if "__Glass" in ob.name:  # see-through in the review renders; install.luau makes it see-through in Roblox
        node.inputs["Transmission Weight"].default_value = 0.95
        node.inputs["Roughness"].default_value = 0.02
    if glow > 0:
        node.inputs["Emission Color"].default_value = linear
        node.inputs["Emission Strength"].default_value = glow
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return ob


def style(ob):
    """Smooth shading with weighted normals: bevels catch the light, flat faces stay flat."""
    lf._activate(ob)
    bpy.ops.object.shade_smooth()
    mod = ob.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    mod.keep_sharp = True
    mod.weight = 50
    return ob


def bake(ob):
    """Puts the object's transform into its mesh, so its origin stays the model's pivot."""
    ob.data.transform(ob.matrix_world)
    ob.matrix_world.identity()
    ob.location = (0, 0, 0)
    ob.rotation_euler = (0, 0, 0)
    ob.data.update()


def _finish(name, bm, colour, **look):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return style(material(ob, colour, **look))


def _add_box(bm, size, centre, bevel, segments, turn=None):
    bevel = min(bevel, min(size) * 0.3)
    made = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in made:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel > 0:
        edges = list({e for v in made for e in v.link_edges})
        bmesh.ops.bevel(
            bm,
            geom=edges + made,
            offset=bevel,
            offset_type="OFFSET",
            segments=segments,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    return made


def boxes(name, specs, colour, bevel=0.05, segments=1, **look):
    """One object from boxes: each spec is (size, centre) or (size, centre, turn matrix)."""
    bm = bmesh.new()
    for spec in specs:
        part = bmesh.new()
        _add_box(part, spec[0], spec[1], bevel, segments)
        place = Matrix.Translation(spec[1])
        if len(spec) > 2:
            place = place @ spec[2]
        part.transform(place)
        me = bpy.data.meshes.new("temp")
        part.to_mesh(me)
        part.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    return _finish(name, bm, colour, **look)


def balls(name, specs, colour, subdivisions=2, flat=False, **look):
    """One object from squashed spheres: each spec is (radii, centre)."""
    bm = bmesh.new()
    for radii, centre in specs:
        made = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)["verts"]
        for v in made:
            v.co = Vector((v.co.x * radii[0] + centre[0], v.co.y * radii[1] + centre[1], v.co.z * radii[2] + centre[2]))
    ob = _finish(name, bm, colour, **look)
    if flat:
        lf._activate(ob)
        bpy.ops.object.shade_flat()
    return ob


def join(name, obs):
    """Merges parts of one colour into one object: fewer meshes for the game to draw."""
    lf._activate(obs[0])
    for ob in obs[1:]:
        ob.select_set(True)
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    joined.data.name = name  # the imported part takes the mesh's name
    keep = joined.data.materials[0]
    joined.data.materials.clear()
    joined.data.materials.append(keep)
    for polygon in joined.data.polygons:
        polygon.material_index = 0
    return joined


def shift_all(offset):
    """Moves the whole model, for when its pivot isn't where it was built."""
    move = Matrix.Translation(offset)
    for ob in parts():
        ob.data.transform(move)
        ob.data.update()


def soft_box(name, size, centre, colour, round=0.2, puff=0.0, rumple=0.0, cuts=6, **look):
    """A rounded, slightly swollen box for fabric: mattress, blanket, pillow. All quads."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts - 1, use_grid_fill=True)
    half = Vector(size) / 2
    inner = Vector((max(half.x - round, 0.001), max(half.y - round, 0.001), max(half.z - round, 0.001)))
    for v in bm.verts:
        p = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        core = Vector((max(-inner.x, min(inner.x, p.x)), max(-inner.y, min(inner.y, p.y)), max(-inner.z, min(inner.z, p.z))))
        offset = p - core
        if offset.length > round:
            p = core + offset.normalized() * round
        if puff:
            swell = (1 - min(1, (p.x / half.x) ** 2)) * (1 - min(1, (p.y / half.y) ** 2))
            p.z += (1 if p.z > 0 else -1) * puff * swell
        if rumple and p.z > 0:
            p.z += rumple * math.sin(p.x * 1.7 + p.y * 0.6) * math.cos(p.y * 1.3 - p.x * 0.4)
        v.co = p + Vector(centre)
    return _finish(name, bm, colour, **look)


def lathe(name, profile, colour, at=(0, 0, 0), facing=None, steps=16, **look):
    """A turned shape, bottom to top around Z. `facing` "-Y" tips it over to look at the front."""
    ob = lc.lathe(name, profile, steps=steps, cls="hero")
    if facing == "-Y":
        ob.rotation_euler = (math.pi / 2, 0, 0)
    elif facing == "X":
        ob.rotation_euler = (0, math.pi / 2, 0)
    ob.location = at
    bpy.context.view_layer.update()
    bake(ob)
    material(ob, colour, **look)
    return style(ob)


def ring(name, radius, tube, at, colour, steps=32, **look):
    """A closed ring facing -Y."""
    path = [(radius * math.cos(2 * math.pi * i / steps), 0, radius * math.sin(2 * math.pi * i / steps)) for i in range(steps)]
    ob = lc.sweep(name, path, profile=lc.circle(6), radius=tube, closed=True, segments=steps, cls="hero", up=(0, 1, 0))
    ob.location = at
    bpy.context.view_layer.update()
    bake(ob)
    material(ob, colour, **look)
    return style(ob)


def tube(name, path, radius, colour, smooth=0, corner=0.0, profile=None, **look):
    """A round tube along a path. `corner` rounds its corners first; `smooth` > 0 resamples it as a
    Catmull-Rom curve, which keeps a thick tube on a few points from folding into itself (gate A17)."""
    if corner:
        path = lc.round_corners(path, corner)
    if smooth:
        path = lc.catmull_rom(path, samples=smooth)
    ob = lc.sweep(name, path, profile=profile or lc.circle(8), radius=radius, cls="hero")
    bake(ob)
    material(ob, colour, **look)
    return style(ob)


def parts():
    return [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith(STAGE_PREFIX)]


def check(classes, default="hero"):
    """Runs the skill's gate on every part. Returns the failures and the model's triangle count."""
    failures, total = [], 0
    bpy.context.view_layer.update()
    for ob in parts():
        passed, fails, report = lf.gate(ob, classes.get(ob.name, default))
        total += report["tris"]
        print(f"  {ob.name}: {report['tris']} tris, {report['dimensions']}, {'ok' if passed else fails}")
        failures += [f"{ob.name}: {f}" for f in fails]
    return failures, total


class Space:
    """Builds in Roblox numbers, so a model can be copied straight from its blockout: x, y up, z, with
    the front towards -z. Everything is relative to `anchor`, the model's pivot. Roblox (x, y, z) is
    Blender (-x, z, y), a true rotation, so nothing gets mirrored."""

    def __init__(self, anchor=(0, 0, 0)):
        self.anchor = anchor

    def at(self, p):
        a = self.anchor
        return (-(p[0] - a[0]), p[2] - a[2], p[1] - a[1])

    @staticmethod
    def dims(s):
        return (s[0], s[2], s[1])

    @staticmethod
    def turn(deg):
        rx = Matrix.Rotation(math.radians(deg[0]), 4, Vector((-1, 0, 0)))
        ry = Matrix.Rotation(math.radians(deg[1]), 4, Vector((0, 0, 1)))
        rz = Matrix.Rotation(math.radians(deg[2]), 4, Vector((0, 1, 0)))
        return rx @ ry @ rz

    def boxes(self, name, specs, colour, **options):
        made = []
        for spec in specs:
            item = (self.dims(spec[0]), self.at(spec[1]))
            made.append(item + (self.turn(spec[2]),) if len(spec) > 2 else item)
        return boxes(name, made, colour, **options)

    def soft(self, name, size, at, colour, **options):
        return soft_box(name, self.dims(size), self.at(at), colour, **options)

    def balls(self, name, specs, colour, **options):
        return balls(name, [(self.dims(r), self.at(c)) for r, c in specs], colour, **options)

    def lathe(self, name, profile, at, colour, **options):
        return lathe(name, profile, colour, at=self.at(at), **options)

    def tube(self, name, path, radius, colour, **options):
        return tube(name, [self.at(p) for p in path], radius, colour, **options)

    def loop(self, name, path, radius, colour, **options):
        return loop(name, [self.at(p) for p in path], radius, colour, **options)

    def text(self, name, body, height, at, colour, yaw=0.0, **options):
        """Letters on a face looking along Roblox -z (yaw 0); yaw -90 looks along Roblox +x."""
        return text(name, body, height, self.at(at), colour, yaw=yaw, **options)

    def prism(self, name, outline, low, high, colour, **options):
        """An upright solid from a floor outline of Roblox (x, z) points, from y = low to y = high."""
        a = self.anchor
        flat = [(-(x - a[0]), z - a[2]) for x, z in outline]
        return prism(name, flat, low - a[1], high - a[1], colour, **options)

    def slab(self, name, outline, depth, at, colour, yaw=0.0, **options):
        """An outline cut out flat, facing like text(); outline x runs to the viewer's right."""
        return slab(name, outline, depth, self.at(at), colour, yaw=yaw, **options)


def _marker(name, at):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.02)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = at
    bpy.context.scene.collection.objects.link(ob)
    return ob


def export(model_id, folder, name=None):
    """Writes the model's GLB. Two tiny markers travel with it: one at the pivot, carrying the model's
    folder and name, and one a stud in front of it. tools/models/install.luau reads them in Studio to
    set the pivot and the facing, measure the scale and file the model, then removes them."""
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, model_id + ".glb")
    markers = [_marker(f"PIVOT__{folder}__{name or model_id}", (0, 0, 0)), _marker("FRONT", (0, -1, 0))]
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts() + markers:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_normals=True,
        export_draco_mesh_compression_enable=False,
    )
    for ob in markers:
        bpy.data.objects.remove(ob, do_unlink=True)
    return path


def looks():
    return {ob.name: list(ob["look"]) for ob in parts()}


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    lf.setup_scene()


def extents():
    low, high = Vector((1e9, 1e9, 1e9)), Vector((-1e9, -1e9, -1e9))
    bpy.context.view_layer.update()
    for ob in parts():
        for corner in ob.bound_box:
            p = ob.matrix_world @ Vector(corner)
            low = Vector(map(min, low, p))
            high = Vector(map(max, high, p))
    return low, high


def stage(figure_at=None):
    """A dim set like the game's night look: a floor, and a 5-stud figure for scale."""
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Night")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.012, 0.04, 1)
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0))
    floor = bpy.context.object
    floor.name = "StageFloor"
    material(floor, rgb(70, 62, 84), roughness=0.8)
    if figure_at is not None:
        bpy.ops.mesh.primitive_cylinder_add(radius=0.9, depth=5, location=(figure_at[0], figure_at[1], 2.5))
        figure = bpy.context.object
        figure.name = "StageFigure"
        material(figure, rgb(150, 150, 160))


def light(at, colour, energy, size=4.0):
    data = bpy.data.lights.new("Light", "AREA")
    data.color = tuple(_linear(c) for c in colour)
    data.energy = energy
    data.size = size
    ob = bpy.data.objects.new("Light", data)
    ob.location = at
    ob.rotation_euler = (Vector((0, 0, 0)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(ob)


def point(at, colour, energy, radius=0.5):
    data = bpy.data.lights.new("Point", "POINT")
    data.color = tuple(_linear(c) for c in colour)
    data.energy = energy
    data.shadow_soft_size = radius
    ob = bpy.data.objects.new("Point", data)
    ob.location = at
    bpy.context.scene.collection.objects.link(ob)


def render(path, eye, target, lens=40, size=(960, 640), samples=64):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "OPTIX"
    prefs.get_devices()
    for device in prefs.devices:
        device.use = device.type == "OPTIX"
    scene.cycles.device = "GPU"
    scene.render.resolution_x, scene.render.resolution_y = size
    camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    camera.data.lens = lens
    camera.location = eye
    camera.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(camera)
    scene.camera = camera
    os.makedirs(os.path.dirname(path), exist_ok=True)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera, do_unlink=True)


FONT = "C:/Windows/Fonts/ariblk.ttf"  # Arial Black, turned into plain geometry: no font ships with the game


def text(name, body, height, at, colour, depth=0.08, yaw=0.0, **look):
    """Raised letters facing -Y (the model's front), centred on `at` (Blender numbers), `height` tall.
    `yaw` turns them about the up axis, in degrees."""
    bpy.ops.object.text_add(location=(0, 0, 0))
    ob = bpy.context.object
    ob.data.body = body
    if os.path.exists(FONT):
        ob.data.font = bpy.data.fonts.load(FONT, check_existing=True)
    ob.data.align_x = "CENTER"
    ob.data.align_y = "CENTER"
    ob.data.extrude = depth / 2
    ob.data.size = 1.0
    lf._activate(ob)
    bpy.ops.object.convert(target="MESH")
    ob = bpy.context.object
    low = Vector((min(v.co.x for v in ob.data.vertices), min(v.co.y for v in ob.data.vertices), 0))
    high = Vector((max(v.co.x for v in ob.data.vertices), max(v.co.y for v in ob.data.vertices), 0))
    scale = height / max(high.y - low.y, 1e-6)
    centre = (low + high) / 2
    ob.data.transform(Matrix.Translation(-centre))
    ob.data.transform(Matrix.Scale(scale, 4, Vector((1, 0, 0))) @ Matrix.Scale(scale, 4, Vector((0, 1, 0))))
    ob.data.transform(Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X"))
    ob.data.transform(Matrix.Translation(Vector(at)))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.name = name
    ob.data.name = name
    material(ob, colour, **look)
    return ob


def slab(name, outline, depth, at, colour, yaw=0.0, **look):
    """A flat shape cut from an outline (2D points, x right and y up, as the viewer sees it), `depth` thick,
    facing -Y, centred on `at` (Blender numbers)."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -depth / 2, y)) for x, y in outline]
    back = [bm.verts.new((x, depth / 2, y)) for x, y in outline]
    n = len(outline)
    for a, b, c in lc.ear_clip(outline):  # concave outlines (a crown) need real ears, not a fan
        bm.faces.new((front[a], front[b], front[c]))
        bm.faces.new((back[c], back[b], back[a]))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
    bm.transform(Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z"))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    material(ob, colour, **look)
    return ob


def loop(name, path, radius, colour, corner=0.0, **look):
    """A round tube along a closed path (a neon outline); `corner` rounds its corners, as bent glass is."""
    if corner:
        path = lc.round_corners(path, corner, closed=True)
    ob = lc.sweep(name, path, profile=lc.circle(6), radius=radius, closed=True, segments=len(path), cls="hero")
    bake(ob)
    material(ob, colour, **look)
    return style(ob)


def prism(name, outline, low, high, colour, **look):
    """An upright solid from a floor outline (Blender x, y points), from z = low to z = high."""
    bm = bmesh.new()
    bottom = [bm.verts.new((x, y, low)) for x, y in outline]
    top = [bm.verts.new((x, y, high)) for x, y in outline]
    n = len(outline)
    for a, b, c in lc.ear_clip(outline):
        bm.faces.new((top[a], top[b], top[c]))
        bm.faces.new((bottom[c], bottom[b], bottom[a]))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    material(ob, colour, **look)
    return ob
