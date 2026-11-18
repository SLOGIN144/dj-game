"""Puts the review renders of some looks side by side in one picture, for showing them to Filip.

py tools/models/guests/contact_sheet.py <sheet name> <role> [<role> ...]
Writes art/review/guests/_<sheet name>.png: one column per role with the three-quarter view on top, the front
view of the head's area below it and the line-up (size against a common guest and the door's height) at the bottom.
"""
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
REVIEW = os.path.abspath(os.path.join(HERE, "..", "..", "..", "art", "review", "guests"))
WIDTH = 440


def fit(image, width):
    return image.resize((width, round(image.height * width / image.width)))


def main(name, roles):
    columns = []
    for role in roles:
        q3 = fit(Image.open(os.path.join(REVIEW, f"{role}_q3.png")).convert("RGB"), WIDTH)
        front = fit(Image.open(os.path.join(REVIEW, f"{role}_front.png")).convert("RGB"), WIDTH)
        lineup = fit(Image.open(os.path.join(REVIEW, f"{role}_lineup.png")).convert("RGB"), WIDTH)
        columns.append((role, [q3, front, lineup]))
    label_h = 36
    height = label_h + max(sum(i.height for i in images) for _, images in columns)
    sheet = Image.new("RGB", (WIDTH * len(columns), height), (24, 24, 36))
    draw = ImageDraw.Draw(sheet)
    for index, (role, images) in enumerate(columns):
        draw.text((index * WIDTH + 12, 10), role, fill=(235, 235, 245))
        y = label_h
        for image in images:
            sheet.paste(image, (index * WIDTH, y))
            y += image.height
    path = os.path.join(REVIEW, f"_{name}.png")
    sheet.save(path)
    print(path, sheet.size)


main(sys.argv[1], sys.argv[2:])
