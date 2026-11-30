"""A guest's picture next to its model: Filip's reference views on the top row, the Blender renders below, so the two can
be judged one to one (the idea of the make-model skill's compare image).

    py -I tools/models/guests/compare_reference.py promoter

Reads docs/concept/guests/<role>.webp (or .png), the three views of which sit side by side in the upper part of the
picture (front, three-quarter, back), and art/review/guests/<role>_front.png, _q3.png, _back.png (a view that is
missing is left out). Writes art/review/guests/<role>_vs_reference.png.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
REVIEW = os.path.join(REPO, "art", "review", "guests")
VIEWS = ("front", "q3", "back")
LABELS = {"front": "front", "q3": "three-quarter", "back": "back"}
HEIGHT = 620


def reference(role):
    for ext in (".webp", ".png", ".jpg"):
        path = os.path.join(REPO, "docs", "concept", "guests", role + ext)
        if os.path.exists(path):
            return Image.open(path).convert("RGB")
    raise SystemExit(f"no reference picture for {role} in docs/concept/guests/")


def main(role):
    picture = reference(role)
    w, h = picture.size
    top, bottom = int(h * 0.03), int(h * 0.68)  # the three figures stand in the upper two thirds
    refs = {view: picture.crop((int(w * i / 3), top, int(w * (i + 1) / 3), bottom)) for i, view in enumerate(VIEWS)}
    mine = {}
    for view in VIEWS:
        path = os.path.join(REVIEW, f"{role}_{view}.png")
        if os.path.exists(path):
            mine[view] = Image.open(path).convert("RGB")

    def fit(image):
        return image.resize((int(image.width * HEIGHT / image.height), HEIGHT), Image.LANCZOS)

    shown = [v for v in VIEWS if v in mine]
    rows = [[fit(refs[v]) for v in shown], [fit(mine[v]) for v in shown]]
    width = max(sum(i.width for i in row) for row in rows) + 10 * (len(shown) + 1)
    sheet = Image.new("RGB", (width, 2 * HEIGHT + 90), (22, 20, 36))
    draw = ImageDraw.Draw(sheet)
    bold = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 20)
    plain = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 16)
    for r, (row, title) in enumerate(zip(rows, ("Filip's picture", "the Blender model (costume on a stand-in body)"))):
        y = 10 + r * (HEIGHT + 40)
        draw.text((10, y), title, font=bold, fill=(240, 240, 255))
        x = 10
        for view, image in zip(shown, row):
            sheet.paste(image, (x, y + 28))
            draw.text((x + 6, y + 32), LABELS[view], font=plain, fill=(200, 210, 240))
            x += image.width + 10
    out = os.path.join(REVIEW, f"{role}_vs_reference.png")
    sheet.save(out)
    print(out, sheet.size)


main(sys.argv[1] if len(sys.argv) > 1 else "promoter")
