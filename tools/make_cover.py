"""Compose an itch.io cover: pixel art + hand-set title in Book Antiqua Bold capitals.

Text is drawn at the art's native pixel size so its pixels match the art's, then the
whole image is scaled by a whole number (nearest neighbour) so every pixel stays crisp.
The art is cropped from the bottom to itch.io's 630:500 cover shape first.

Usage, from the repository root:
    python tools/make_cover.py                       # press/cover_art.png, x2 -> press/cover.png
    python tools/make_cover.py press/cover_art_codex.png 3 press/cover_codex.png
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
# A plain serif reads better at cover sizes than the game's gothic pixel font,
# whose H and F are hard to recognise. Drawn without anti-aliasing to stay pixel-crisp.
FONT = r"C:/Windows/Fonts/BOOKOSB.TTF"
INK = (233, 228, 246)
VIOLET = (172, 124, 242)
OUTLINE = (14, 10, 26)
ASPECT = 630 / 500


def text_mask(text, size):
    font = ImageFont.truetype(FONT, size)
    left, top, right, bottom = font.getbbox(text)
    mask = Image.new("L", (right + 2, bottom + 2))
    draw = ImageDraw.Draw(mask)
    draw.fontmode = "1"  # no anti-aliasing: hard pixel edges
    draw.text((0, 0), text, font=font, fill=255)
    return mask.point(lambda v: 255 if v > 127 else 0), top


def stamp(canvas, text, size, at, colour):
    mask, top = text_mask(text, size)
    height = mask.height - 2 - top
    x, y = at[0], at[1] - top
    solid = Image.new("RGBA", mask.size, OUTLINE + (255,))
    # 1 px outline on all sides, plus a 2 px drop shadow below for depth.
    offsets = [(dx, dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy]
    offsets += [(0, 2), (1, 2), (-1, 2)]
    for dx, dy in offsets:
        canvas.paste(solid, (x + dx, y + dy), mask)
    canvas.paste(Image.new("RGBA", mask.size, colour + (255,)), (x, y), mask)
    return height


def main(art_path, scale, out_path):
    art = Image.open(art_path).convert("RGBA")
    height = min(art.height, round(art.width / ASPECT))
    art = art.crop((0, 0, art.width, height))
    # Title size follows the canvas so it keeps the same share of the cover.
    unit = art.width / 252
    size = round(20 * unit)
    first = stamp(art, "SHADOW", size, (round(8 * unit), round(8 * unit)), INK)
    stamp(art, "SHIFT", size, (round(24 * unit), round(8 * unit) + first + round(6 * unit)), VIOLET)
    cover = art.resize((art.width * scale, art.height * scale), Image.NEAREST).convert("RGB")
    cover.save(out_path)
    print(out_path, cover.size)


if __name__ == "__main__":
    args = sys.argv[1:]
    main(ROOT / (args[0] if args else "press/cover_art.png"),
         int(args[1]) if len(args) > 1 else 2,
         ROOT / (args[2] if len(args) > 2 else "press/cover.png"))
