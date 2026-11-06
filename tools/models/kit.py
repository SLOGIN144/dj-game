"""Shared pieces for the game's Blender models (see .claude/skills/fwjelaa-blender-modeling).

1 Blender unit = 1 stud. Models are built around the world origin, which is their pivot, with the
front towards -Y (Roblox -Z). One object per colour or material, so Studio can set Color and
Material, and glowing parts apart, so the light show can drive them.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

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
    mat = bpy.data.materials.new(ob.name + "_Mat")
    linear = tuple(_linear(c) for c in colour) + (1.0,)
    mat.diffuse_color = linear
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = linear
    node.inputs["Roughness"].default_value = roughness
    node.inputs["Metallic"].default_value = metallic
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


def _add_box(bm, size, centre, bevel, segments):
    made = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in made:
        v.co = Vector((v.co.x * size[0] + centre[0], v.co.y * size[1] + centre[1], v.co.z * size[2] + centre[2]))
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


def boxes(name, specs, colour, bevel=0.05, segments=1, **look):
    """One object from boxes: each spec is (size, centre)."""
    bm = bmesh.new()
    for size, centre in specs:
        _add_box(bm, size, centre, bevel, segments)
    return _finish(name, bm, colour, **look)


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


def tube(name, path, radius, colour, **look):
    """A round tube along a path."""
    ob = lc.sweep(name, path, profile=lc.circle(8), radius=radius, cls="hero")
    bake(ob)
    material(ob, colour, **look)
    return style(ob)


def parts():
    return [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith(STAGE_PREFIX)]


def check(classes):
    """Runs the skill's gate on every part. Returns the failures and the model's triangle count."""
    failures, total = [], 0
    bpy.context.view_layer.update()
    for ob in parts():
        passed, fails, report = lf.gate(ob, classes.get(ob.name, "medium"))
        total += report["tris"]
        print(f"  {ob.name}: {report['tris']} tris, {report['dimensions']}, {'ok' if passed else fails}")
        failures += [f"{ob.name}: {f}" for f in fails]
    return failures, total


def export(model_id):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, model_id + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts():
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
    return path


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
