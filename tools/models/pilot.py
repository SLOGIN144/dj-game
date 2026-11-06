"""Builds the three pilot models, checks them, exports them and renders them.

blender -b --factory-startup --python tools/models/pilot.py
"""
import os
import sys

sys.path.append(os.path.dirname(__file__))
import kit  # noqa: E402
from kit import Vector, boxes, lathe, lc, rgb, ring, soft_box, tube  # noqa: E402

WOOD = rgb(150, 106, 86)
DARK_WOOD = rgb(112, 78, 62)
LINEN = rgb(226, 222, 214)
BLUE = rgb(70, 110, 220)
BLUE_LIGHT = rgb(150, 176, 236)
PILLOW = rgb(236, 234, 242)
CABINET = rgb(26, 26, 32)
BAFFLE = rgb(38, 38, 46)
CONE = rgb(58, 58, 68)
PURPLE = rgb(150, 90, 255)
IRON = rgb(40, 40, 48)
SODIUM = rgb(255, 186, 110)


def dorm_bed():
    """Max's bed. 6 x 9 x 2.6, as its blockout; the headboard at the back (+Y)."""
    rails = [((0.35, 8.2, 0.6), (x, 0, 0.85)) for x in (-2.82, 2.82)]
    posts = [((0.5, 0.5, 2.6), (x, 4.25, 1.3)) for x in (-2.75, 2.75)]
    posts += [((0.5, 0.5, 1.75), (x, -4.25, 0.875)) for x in (-2.75, 2.75)]
    boards = [((5.2, 0.28, 1.5), (0, 4.3, 1.65)), ((5.2, 0.28, 0.95), (0, -4.3, 1.1))]
    boxes("Frame", rails + posts + boards, WOOD, bevel=0.05, roughness=0.55)
    boxes("Slats", [((5.3, 8.1, 0.14), (0, 0, 1.02))], DARK_WOOD, bevel=0.02)
    soft_box("Mattress", (5.3, 7.7, 0.62), (0, 0.22, 1.36), LINEN, round=0.16, roughness=0.9)
    soft_box("Blanket", (5.6, 5.5, 0.82), (0, -1.28, 1.36), BLUE, round=0.2, puff=0.05, rumple=0.05, cuts=10, roughness=0.95)
    soft_box("BlanketFold", (5.66, 1.05, 0.9), (0, 1.75, 1.38), BLUE_LIGHT, round=0.2, roughness=0.95)
    soft_box("Pillow", (3.3, 1.6, 0.42), (0, 3.15, 1.92), PILLOW, round=0.2, puff=0.1, cuts=8, roughness=0.95)
    return {"Slats": "tiny", "Mattress": "small", "Blanket": "small", "BlanketFold": "small", "Pillow": "small"}


def dorm_speaker():
    """The tall floor speaker. 1.9 x 1.8 x 3.6, as its blockout; the drivers look at -Y."""
    feet = [((0.3, 0.3, 0.16), (x, y, 0.08)) for x in (-0.7, 0.7) for y in (-0.65, 0.65)]
    boxes("Feet", feet, IRON, bevel=0.02)
    boxes("Cabinet", [((1.9, 1.7, 3.44), (0, 0.05, 1.88))], CABINET, bevel=0.07, segments=2, roughness=0.5)
    boxes("Baffle", [((1.66, 0.06, 3.2), (0, -0.82, 1.88))], BAFFLE, bevel=0.02, roughness=0.7)
    woofer, tweeter = 1.18, 2.78
    big = [(0.001, 0.0), (0.62, 0.0), (0.62, 0.05), (0.52, 0.05), (0.2, 0.015), (0.001, 0.015)]
    small = [(0.001, 0.0), (0.36, 0.0), (0.36, 0.05), (0.28, 0.05), (0.1, 0.015), (0.001, 0.015)]
    lathe("WooferCone", big, CONE, at=(0, -0.85, woofer), facing="-Y", roughness=0.8)
    lathe("TweeterCone", small, CONE, at=(0, -0.85, tweeter), facing="-Y", roughness=0.8)
    lathe("WooferCap", [(0.2, 0.0), (0.17, 0.04), (0.08, 0.07), (0.001, 0.08)], CONE, at=(0, -0.86, woofer), facing="-Y", steps=12, roughness=0.5)
    lathe("TweeterCap", [(0.1, 0.0), (0.08, 0.03), (0.001, 0.05)], CONE, at=(0, -0.86, tweeter), facing="-Y", steps=12, roughness=0.5)
    ring("WooferGlow", 0.7, 0.045, (0, -0.87, woofer), PURPLE, glow=8)
    ring("TweeterGlow", 0.44, 0.04, (0, -0.87, tweeter), PURPLE, glow=8)
    return {"Feet": "tiny", "Cabinet": "tiny", "Baffle": "tiny", "WooferCone": "small", "TweeterCone": "small", "WooferCap": "tiny", "TweeterCap": "tiny"}


def street_lamp():
    """A street lamp, 15 high, its pivot under the post; the arm reaches over the road at -Y."""
    metal = {"roughness": 0.45, "metallic": 0.5}
    post = [(0.62, 0.0), (0.62, 0.22), (0.42, 0.34), (0.3, 1.1), (0.22, 1.4), (0.17, 13.4), (0.001, 13.6)]
    lathe("Post", post, IRON, steps=12, **metal)
    arm = lc.bezier_path([((0, 0, 13.2), (0, 0, 14.5), (0, -1.6, 14.9), (0, -3.4, 14.7))], samples=20)
    tube("Arm", arm, (0.13, 0.09), IRON, **metal)
    boxes("Hood", [((1.2, 2.5, 0.28), (0, -4.1, 14.68))], IRON, bevel=0.1, segments=2, **metal)
    boxes("LampGlow", [((0.95, 2.2, 0.08), (0, -4.1, 14.5))], SODIUM, bevel=0.02, glow=30)
    return {"Post": "small", "Arm": "small", "Hood": "tiny", "LampGlow": "tiny"}


MODELS = {"dorm_bed": dorm_bed, "dorm_speaker": dorm_speaker, "street_lamp": street_lamp}


def beauty(model_id):
    low, high = kit.extents()
    centre = (low + high) / 2
    reach = max(high - low)
    kit.stage(figure_at=(low.x - 2.4, centre.y))
    kit.light((reach, -reach * 1.2, reach * 1.6), rgb(255, 196, 150), 40 * reach**2, size=reach)
    kit.light((-reach * 1.4, -reach * 0.3, reach), rgb(150, 90, 255), 16 * reach**2, size=reach)
    front = centre + Vector((reach * 1.2, -reach * 1.9, reach * 0.85))
    back = centre + Vector((-reach * 1.2, reach * 1.9, reach * 0.7))
    kit.render(os.path.join(kit.REVIEW, model_id + "_front.png"), front, centre)
    kit.render(os.path.join(kit.REVIEW, model_id + "_back.png"), back, centre)


def main():
    failed = {}
    for model_id, build in MODELS.items():
        print("==", model_id)
        kit.clear()
        classes = build()
        fails, total = kit.check(classes)
        low, high = kit.extents()
        print(f"  total {total} tris, size {tuple(round(v, 2) for v in high - low)}")
        print("  " + kit.export(model_id))
        if fails:
            failed[model_id] = fails
        beauty(model_id)
    print(f"FAILED: {failed}" if failed else "ALL PASSED")


main()
