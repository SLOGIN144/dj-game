"""Builds the dorm's and the street's models: checks each one, writes its GLB, and renders it.

blender -b --factory-startup --python tools/models/build.py [-- <model id> ...]
"""
import json
import math
import os
import sys

sys.path.append(os.path.dirname(__file__))
import dorm  # noqa: E402
import elevator  # noqa: E402
import frat  # noqa: E402
import garage  # noqa: E402
import kit  # noqa: E402
import plaza  # noqa: E402
import plaza_life  # noqa: E402
import street  # noqa: E402
from kit import Space, Vector, rgb  # noqa: E402

# Triangles a whole model may use; the skill's classes, with the room as a hero piece.
BUDGET = {"Shell": 12000, "garage_Shell": 30000, "garage_lights": 12000, "garage_lounge": 10000, "garage_counter": 12000, "garage_propA": 12000, "garage_propB": 10000, "garage_booth": 10000, "garage_speakers": 8000, "garage_dancefloor": 6000, "frat_Shell": 16000, "frat_lights": 8000, "frat_counter": 8000, "frat_lounge": 6000, "frat_propA": 6000, "plaza_fountain": 10000, "plaza_palm": 6000, "plaza_billboard": 7000, "elevator_cabin": 6000, "elevator_base": 5000, "elevator_segment": 5000, "shell_frat": 16000, "street_jet": 6000, "block_4": 10000, "block_5": 10000, "block_6": 10000, "building_free": 10000, "building_dorm": 10000, "plaza_taco_truck": 6000, "plaza_icecream_truck": 6000, "plaza_popcorn": 6000, "plaza_bikes": 6000, "plaza_festoon": 9000, "plaza_road": 8000, "plaza_globe": 9000, "plaza_led_dj": 5000, "plaza_led_crowd": 5000, "plaza_taxi": 5000}
DEFAULT_BUDGET = 4000


def catalogue():
    models = [("Shell", "dorm", dorm.shell, (0, 0, 0))]
    models += [(i, "dorm", build, dorm.ANCHORS[i]) for i, build in dorm.ITEMS.items()]
    models += [(i, "street", build, (0, 0, 0)) for i, build in street.MODELS.items()]
    # The frat room's shell is filed as "Shell" in the frat folder; its GLB is frat_Shell.glb.
    models += [("frat_Shell", "frat", frat.shell, (0, 0, 0))]
    models += [(i, "frat", build, frat.ANCHORS[i]) for i, build in frat.ITEMS.items()]
    models += [("garage_Shell", "garage", garage.shell, (0, 0, 0))]
    models += [(i, "garage", build, garage.ANCHORS[i]) for i, build in garage.ITEMS.items()]
    models += [(i, folder, build, (0, 0, 0)) for i, (folder, build) in plaza.MODELS.items()]
    models += [(i, folder, build, (0, 0, 0)) for i, (folder, build) in elevator.MODELS.items()]
    models += [(i, folder, build, (0, 0, 0)) for i, (folder, build) in plaza_life.MODELS.items()]
    return models


def card(model_id):
    """One small render of a model, with a 5-stud figure for scale."""
    low, high = kit.extents()
    centre = (low + high) / 2
    reach = max(max(high - low), 3)
    kit.stage(figure_at=(low.x - 2.0, centre.y))
    kit.light((reach, -reach * 1.2, reach * 1.6), rgb(255, 196, 150), 40 * reach**2, size=reach)
    kit.light((-reach * 1.4, -reach * 0.3, reach), rgb(150, 90, 255), 16 * reach**2, size=reach)
    eye = centre + Vector((reach * 1.1, -reach * 1.8, reach * 0.8))
    kit.render(os.path.join(kit.REVIEW, model_id + ".png"), eye, centre, size=(480, 360), samples=32)


def whole_room():
    """The room with everything bought, from over the front wall."""
    kit.clear()
    s = Space()
    dorm.shell(s)
    for build in dorm.ITEMS.values():
        build(s)
    kit.stage()
    for at, colour, energy in (
        ((0, 12, 12), rgb(255, 210, 170), 900),
        ((0, 12, 23), rgb(255, 210, 170), 500),
        ((-5.2, 5.2, 26.7), rgb(255, 200, 140), 120),
        ((16.8, 4, 17.3), rgb(255, 200, 140), 120),
        ((0, 13, 27), rgb(150, 90, 255), 500),
        ((17, 13, 12), rgb(150, 90, 255), 400),
        ((-17, 13, 12), rgb(150, 90, 255), 400),
    ):
        kit.point(s.at(at), colour, energy)
    kit.render(os.path.join(kit.REVIEW, "_whole_room.png"), s.at((-6, 26, -16)), s.at((0, 2, 15)), lens=26, size=(1280, 800), samples=96)


def frat_room():
    """The frat room with everything bought, from over the front-left corner, like the reference."""
    kit.clear()
    s = Space()
    frat.shell(s)
    for build in frat.ITEMS.values():
        build(s)
    kit.stage()
    for at, colour, energy in (
        ((0, 16, 0), rgb(255, 200, 150), 4000),
        ((-15, 16, 12), rgb(255, 200, 150), 1500),
        ((15, 16, -12), rgb(255, 200, 150), 1500),
        ((-26, 3, 17), rgb(255, 140, 60), 300),
        ((0, 12, 20), rgb(170, 80, 255), 1500),
        ((21, 8.5, 16.6), rgb(255, 210, 160), 400),
    ):
        kit.point(s.at(at), colour, energy, radius=1.5)
    kit.render(os.path.join(kit.REVIEW, "_frat_room.png"), s.at((14, 17.4, -23)), s.at((-2, 1, 8)), lens=18, size=(1440, 900), samples=96)
    kit.render(os.path.join(kit.REVIEW, "_frat_booth.png"), s.at((-8, 7, -6)), s.at((2, 6, 22)), lens=24, size=(1280, 800), samples=96)


def garage_room():
    """The garage with everything bought, from over the front wall like the reference, and the booth."""
    kit.clear()
    s = Space()
    garage.shell(s)
    for build in garage.ITEMS.values():
        build(s)
    kit.stage()
    for at, colour, energy in (
        ((0, 16, 0), rgb(255, 200, 150), 4500),
        ((-16, 15, 12), rgb(255, 200, 150), 1800),
        ((16, 15, -12), rgb(255, 200, 150), 1800),
        ((16, 15, 14), rgb(255, 200, 150), 1500),
        ((-16, 15, -12), rgb(255, 200, 150), 1500),
        ((0, 1.2, -27.5), rgb(255, 170, 90), 900),
        ((0, 12, 20), rgb(80, 220, 210), 1200),
    ):
        kit.point(s.at(at), colour, energy, radius=1.5)
    kit.render(os.path.join(kit.REVIEW, "_garage_room.png"), s.at((9, 16.4, -25.0)), s.at((-2, 0, 6)), lens=15, size=(1440, 900), samples=96)
    kit.render(os.path.join(kit.REVIEW, "_garage_booth.png"), s.at((-6, 7, -4)), s.at((2, 5, 22)), lens=24, size=(1280, 800), samples=96)
    kit.render(os.path.join(kit.REVIEW, "_garage_door.png"), s.at((-8, 8, 14)), s.at((4, 6, -24)), lens=24, size=(1280, 800), samples=96)


def plaza_scene():
    """The plaza round the fountain with one frat tower behind it, as on the concept."""
    kit.clear()
    s = Space()
    s.boxes("StagePaving", [((300, 0.1, 300), (0, 0.05, 0))], rgb(62, 60, 72), bevel=0)
    kit.stage()
    _place(plaza.plaza_fountain, 0, 0.1, 0)
    for i in range(6):
        a = (i + 0.5) * math.pi / 3
        x, z = math.sin(a) * 22, math.cos(a) * 22
        _place(plaza.plaza_bench, x, 0.1, z, math.degrees(math.atan2(x, z)) + 180)
        b = i * math.pi / 3
        _place(plaza.plaza_planter, math.sin(b) * 19, 0.1, math.cos(b) * 19, math.degrees(b) + 90)
        _place(plaza.plaza_bollard, math.sin(b + 0.3) * 16, 0.1, math.cos(b + 0.3) * 16)
    for x in (-40, 40):
        _place(plaza.plaza_lamp, x, 0.1, 30)
        _place(plaza.plaza_palm, x * 1.4, 0.1, 62)
    _place(plaza.plaza_billboard, -62, 0.1, 30, -40)
    _place(plaza.shell_frat, 0, 0.6, 80)
    s.boxes("StageTowerBody", [((48, 15, 40), (0, 8, 80))], rgb(60, 40, 36), bevel=0)
    kit.light(Space().at((0, 140, -40)), rgb(90, 80, 180), 90000, size=200)
    for at, colour, energy in (((0, 14, 0), rgb(160, 90, 255), 6000), ((0, 8, 54), rgb(255, 180, 110), 6000), ((-40, 15, 30), rgb(255, 180, 110), 1500), ((40, 15, 30), rgb(255, 180, 110), 1500)):
        kit.point(Space().at(at), colour, energy, radius=2)
    kit.render(os.path.join(kit.REVIEW, "_plaza.png"), Space().at((0, 14, -42)), Space().at((0, 8, 40)), lens=24, size=(1440, 860), samples=96)


def plaza_life_scene():
    """The whole plaza as World/Plaza and World/PlazaLife lay it out, from high over the far side, to judge
    whether it reads full but not crowded (Filip, 2026-11-07)."""
    kit.clear()
    s = Space()
    for name, radius, top, colour in (
        ("StageWalk", 194, 0.04, rgb(96, 92, 104)),
        ("StageRoad", 184, 0.08, rgb(40, 40, 48)),
        ("StageSidewalk", 160, 0.12, rgb(96, 92, 104)),
        ("StagePaving", 130, 0.16, rgb(150, 100, 90)),
        ("StageInner", 30, 0.2, rgb(170, 130, 120)),
    ):
        s.lathe(name, [(0.001, 0), (radius, 0), (radius, top), (0.001, top)], (0, 0, 0), colour, steps=96)
    kit.stage()
    for index in range(1, 7):
        a = math.radians((index - 1) * 60)
        s.boxes("StagePlot", [((72, 0.5, 72), (math.sin(a) * 110, 0.25, math.cos(a) * 110), (0, math.degrees(a), 0))], rgb(84, 82, 94), bevel=0)
    _place(plaza.shell_frat, 0, 0.5, 120, 0)
    s.boxes("StageTowerBody", [((48, 15, 40), (0, 8, 120))], rgb(60, 40, 36), bevel=0)
    _place(plaza.plaza_fountain, 0, 0.2, 0)
    for i in range(6):
        a = (i + 0.5) * math.pi / 3
        _place(plaza.plaza_bench, math.sin(a) * 22, 0.2, math.cos(a) * 22, math.degrees(a))
        b = i * math.pi / 3
        _place(plaza.plaza_planter, math.sin(b) * 19, 0.2, math.cos(b) * 19, math.degrees(b))
    for gap in range(1, 7):
        a = (gap - 0.5) * math.pi / 3
        _place(plaza.plaza_lamp, math.sin(a) * 78, 0.2, math.cos(a) * 78)
        _place(plaza.plaza_palm, math.sin(a) * 140, 0.12, math.cos(a) * 140)
        if gap == 1:
            _place(plaza.plaza_billboard, math.sin(a) * 66, 0.2, math.cos(a) * 66, math.degrees(a))
        else:
            _place(plaza.plaza_bench, math.sin(a) * 68, 0.2, math.cos(a) * 68, math.degrees(a))
        kit.point(Space().at((math.sin(a) * 78, 14, math.cos(a) * 78)), rgb(255, 180, 110), 2500, radius=1)
    for build, (x, y, z), yaw in plaza_life.layout():
        _place(build, x, y, z, yaw)
    kit.light(Space().at((0, 300, 0)), rgb(110, 100, 200), 2400000, size=400)
    kit.point(Space().at((0, 14, 0)), rgb(160, 90, 255), 8000, radius=2)
    kit.render(os.path.join(kit.REVIEW, "_plaza_life.png"), Space().at((0, 170, -250)), Space().at((0, 0, 30)), lens=30, size=(1600, 960), samples=64)
    kit.render(os.path.join(kit.REVIEW, "_plaza_life_ground.png"), Space().at((40, 9, -10)), Space().at((10, 4, 60)), lens=22, size=(1600, 960), samples=64)


def elevator_scene():
    """The elevator on a three-floor tower, the cabin at the second floor, like the concept's close-up."""
    kit.clear()
    s = Space()
    s.boxes("StageTower", [((48, 48, 40), (-28.5, 24, 14))], rgb(120, 70, 56), bevel=0)
    kit.stage(figure_at=None)
    _place(elevator.elevator_base, 0, 0, 0)
    for floor in (1, 2):
        _place(elevator.elevator_segment, 0, floor * 16, 0)
    _place(elevator.elevator_cap, 0, 48, 0)
    _place(elevator.elevator_cabin, 0, 16.2, 0)
    kit.light(Space().at((20, 60, -40)), rgb(150, 120, 220), 30000, size=60)
    for at, colour, energy in (((0, 24, -8), rgb(80, 150, 255), 3000), ((0, 24.5, 0), rgb(255, 200, 140), 600)):
        kit.point(Space().at(at), colour, energy, radius=1)
    kit.render(os.path.join(kit.REVIEW, "_elevator.png"), Space().at((22, 30, -44)), Space().at((-4, 22, 0)), lens=30, size=(900, 1200), samples=96)


def _place(build, x, y, z, yaw=0.0):
    """Builds a model and moves it to a street position, turned about the up axis."""
    before = set(kit.parts())
    build(Space())
    bpy = kit.bpy
    move = kit.Matrix.Translation(Space().at((x, y, z))) @ kit.Matrix.Rotation(math.radians(yaw), 4, "Z")
    for ob in kit.parts():
        if ob not in before:
            ob.data.transform(move)
            ob.data.update()
    bpy.context.view_layer.update()


def whole_street():
    """The street as Street.luau lays it out, looking at the jet like docs/concept/street.webp."""
    kit.clear()
    half = 94
    s = Space()
    s.boxes("StageRoad", [((188, 0.2, 30), (0, 0.1, 0))], rgb(34, 34, 38), bevel=0)
    s.boxes("StageMarks", [((5, 0.05, 0.4), (x, 0.23, 0)) for x in range(-88, 89, 12)], rgb(200, 200, 190), bevel=0)
    s.boxes("StageWalk", [((188, 0.6, 6), (0, 0.3, z)) for z in (18, -18)], rgb(70, 70, 76), bevel=0)
    s.boxes("StagePlots", [((80, 0.5, 80), (0, 0.25, z)) for z in (61, -61)], rgb(46, 48, 56), bevel=0)
    s.boxes("StageRun", [((190, 0.2, 28), (half + 95, 0.1, 0))], rgb(34, 34, 40), bevel=0)
    kit.stage()
    for side, yaw in ((1, 0), (-1, 180)):
        for x in range(-79, 94, 30):
            _place(street.street_lamp, x, 0.6, side * 16, yaw)
            kit.point(Space().at((x, 14, side * 11.9)), rgb(255, 172, 96), 1500, radius=1)
        for x in (-86, 72):
            _place(street.street_tree, x, 0.6, side * 19.5)
        _place(street.street_bench, -74, 0.6, side * 19.9, yaw)
        _place(street.street_bin, -69, 0.6, side * 20.1)
    _place(street.building_dorm, 0, 0.5, 45)
    _place(street.building_free, 0, 0.5, -45, 180)
    for x, z, build, yaw in (
        (-66, 23, street.block_5, 0),
        (-66, -23, street.block_6, 180),
        (66, 23, street.block_4, 0),
        (66, -23, street.block_5, 180),
    ):
        _place(build, x, 0, z, yaw)
    _place(street.street_billboard, -91, 0, 0, -90)
    _place(street.street_gate, 91, 0, 0, 90)
    _place(street.street_jet, 142, 0.2, -2, 12)
    _place(street.street_truck, 10, 0.2, 10.5, 90)
    kit.light(Space().at((0, 120, 0)), rgb(70, 80, 160), 60000, size=200)
    kit.render(os.path.join(kit.REVIEW, "_whole_street.png"), Space().at((-82, 26, 0)), Space().at((60, 4, 0)), lens=30, size=(1280, 800), samples=96)


def write_installer(looks):
    """Puts every model's colours into the installer: art/install.luau, ready for the Command Bar."""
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
    template = os.path.join(os.path.dirname(__file__), "install.luau")
    with open(template, encoding="utf-8") as file:
        source = file.read()
    with open(os.path.join(kit.REPO, "art", "install.luau"), "w", encoding="utf-8") as file:
        file.write(source.replace("{} --[[LOOKS]]", table))


def main():
    only = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    failed = {}
    total_tris = 0
    looks = {}
    for model_id, folder, build, anchor in catalogue():
        if only and model_id not in only and not model_id.startswith("_"):
            continue
        kit.clear()
        build(Space(anchor))
        fails, total = kit.check({})
        total_tris += total
        budget = BUDGET.get(model_id, DEFAULT_BUDGET)
        if total > budget:
            fails.append(f"{total} tris > budget {budget}")
        print(f"== {model_id}: {total} tris {'ok' if not fails else fails}")
        if fails:
            failed[model_id] = fails
        looks[f"{folder}/Shell" if model_id.endswith("_Shell") else model_id] = kit.looks()
        # The frat room's shell goes in as "Shell" in the frat folder, like every room's.
        kit.export(model_id, folder, name="Shell" if model_id.endswith("_Shell") else None)
        card(model_id)
    if "_frat_room" in only:
        frat_room()
    if "_garage_room" in only:
        garage_room()
    if "_plaza" in only:
        plaza_scene()
    if "_plaza_life" in only:
        plaza_life_scene()
    if "_elevator" in only:
        elevator_scene()
    if not only:
        whole_room()
        whole_street()
    write_installer(looks)
    print(f"TOTAL {total_tris} tris")
    print(f"FAILED: {failed}" if failed else "ALL PASSED")


main()
