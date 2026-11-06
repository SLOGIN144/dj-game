"""Puts the model cards from art/review on one sheet: py tools/models/sheet.py"""
import glob
import os

from PIL import Image, ImageDraw

REVIEW = os.path.join(os.path.dirname(__file__), "..", "..", "art", "review")
cards = sorted(p for p in glob.glob(os.path.join(REVIEW, "*.png")) if not os.path.basename(p).startswith("_"))
columns, width, height = 6, 320, 240
rows = (len(cards) + columns - 1) // columns
sheet = Image.new("RGB", (columns * width, rows * height), (10, 10, 20))
for index, path in enumerate(cards):
    card = Image.open(path).convert("RGB").resize((width, height))
    ImageDraw.Draw(card).text((6, 6), os.path.basename(path)[:-4], fill=(255, 255, 255))
    sheet.paste(card, ((index % columns) * width, (index // columns) * height))
sheet.save(os.path.join(REVIEW, "_sheet.png"))
print(len(cards), "cards")
