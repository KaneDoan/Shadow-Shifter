"""Convert a PixelLab character download (unzipped) into the game's sprite strips.

The game expects horizontal strips of 64 px square frames named D_ (down), S_ (side,
facing right; flipped for left) and U_ (up) per animation.

Generated animations redraw the character on every frame, so small details such as eye
colour drift between frames. To keep her consistent:
- idle is built here from the still rotation with a 1 px breathing bob, so the face
  never changes;
- every frame is snapped to the colours of that direction's rotation;
- each animation is placed so its feet line up with the rotation's feet.

Usage, from the repository root:
    python tools/import_pixellab_character.py <unzipped download folder> assassin
"""
from pathlib import Path
import json
import sys

from PIL import Image

FRAME = 64
FEET_Y = 46  # feet row inside the 64 px frame, matching the other actors
DIRECTIONS = {'D': 'south', 'S': 'east', 'U': 'north'}
# game animation -> PixelLab animation name, optionally per direction
SOURCES = {
    'walk': 'walk-skeleton',
    'attack': {'south': 'attack-skeleton', 'east': 'attack-skeleton', 'north': 'attack'},
    'hurt': 'hurt',
    'death': 'death',
}


def palette_of(image):
    return sorted({p[:3] for p in image.getdata() if p[3] > 0})


def snap(image, palette):
    """Map every visible pixel to the nearest rotation colour."""
    out = image.copy()
    pixels = out.load()
    cache = {}
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = pixels[x, y]
            if a == 0:
                continue
            key = (r, g, b)
            if key not in cache:
                cache[key] = min(palette, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
            pixels[x, y] = cache[key] + (255,)
    return out


def feet(image):
    return image.getbbox()[3]


def centre_x(image):
    box = image.getbbox()
    return (box[0] + box[2]) / 2


def breathing(rotation):
    """Idle: still pose, then the upper body sinks 1 px and rises again."""
    box = rotation.getbbox()
    waist = box[1] + int((box[3] - box[1]) * 0.55)
    low = rotation.copy()
    upper = rotation.crop((0, 0, rotation.width, waist))
    low.paste((0, 0, 0, 0), (0, 0, rotation.width, waist))
    low.alpha_composite(upper, (0, 1))
    return [rotation, rotation, low, low]


def strip(frames, anchor_x, anchor_feet):
    out = Image.new('RGBA', (FRAME * len(frames), FRAME))
    # One offset for the whole animation (from its first frame) so motion is kept.
    dx = round(FRAME / 2 - anchor_x)
    dy = FEET_Y - anchor_feet
    for index, frame in enumerate(frames):
        cell = Image.new('RGBA', (FRAME, FRAME))
        cell.alpha_composite(frame, (max(0, dx), max(0, dy)), (max(0, -dx), max(0, -dy)))
        out.alpha_composite(cell, (index * FRAME, 0))
    return out


def main(source: Path, role: str) -> None:
    out = Path(__file__).resolve().parent.parent / 'game/assets/characters' / role
    state = json.loads((source / 'metadata.json').read_text(encoding='utf-8'))['states'][0]['frames']
    for prefix, direction in DIRECTIONS.items():
        rotation = Image.open(source / state['rotations'][direction]).convert('RGBA')
        palette = palette_of(rotation)
        frames = breathing(rotation)
        strip(frames, centre_x(rotation), feet(rotation)).save(out / f'{prefix}_idle.png')
        for animation, name in SOURCES.items():
            name = name[direction] if isinstance(name, dict) else name
            frames = [snap(Image.open(source / p).convert('RGBA'), palette) for p in state['animations'][name][direction]]
            # Line the first frame (a standing pose) up with the rotation's centre and feet.
            strip(frames, centre_x(frames[0]), feet(frames[0])).save(out / f'{prefix}_{animation}.png')
            print(prefix, animation, name, len(frames), 'frames')


if __name__ == '__main__':
    main(Path(sys.argv[1]), sys.argv[2])
