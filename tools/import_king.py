"""Import the CraftPix King as Lord Oswald.

The King pack is side-view only: 128 px frames facing right, drawn about twice the size
of the manor characters. Each frame is halved (box filter, then snapped back to the
source palette with hard alpha so it stays pixel art) into the game's 64 px frames with
the feet on the same line as the other characters.

The pack has no up/down views and no hurt or death animation, so:
- D_ and U_ strips reuse the side view (the game flips S_ for facing left),
- hurt is the idle pose flashing red,
- death is the idle pose toppling backwards onto the floor.
Run from the repository root:  python tools/import_king.py
"""
from pathlib import Path
import hashlib
import json

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PACK = Path(r'D:/Game Assets/2D Assets/CraftPixLibrary/packs/king-and-queen-pixel-art-character-sprite-pack'
            r'/craftpix-net-830108-king-and-queen-pixel-art-character-sprite-pack/King')
OUT = ROOT / 'game/assets/characters/king'
SOURCE_FRAME = 128
FRAME = 64
FEET_Y = 45      # feet line used by the assassin and guards
CENTRE_X = 32
# Body centre in the source idle frame (x 39..89 includes the sword, the body is ~60).
SOURCE_CENTRE_X = 62


def palette_of(image):
    return list({p[:3] for p in image.getdata() if p[3] > 40})


def snap(image, palette):
    out = Image.new('RGBA', image.size)
    pixels = []
    for r, g, b, a in image.getdata():
        if a < 110:
            pixels.append((0, 0, 0, 0))
            continue
        best = min(palette, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
        pixels.append(best + (255,))
    out.putdata(pixels)
    return out


def frames_of(name):
    sheet = Image.open(PACK / f'{name}.png').convert('RGBA')
    return [sheet.crop((i * SOURCE_FRAME, 0, (i + 1) * SOURCE_FRAME, SOURCE_FRAME))
            for i in range(sheet.width // SOURCE_FRAME)]


def shrink(frame, palette):
    # Feet sit on the bottom row of the source frame; centre the body, then halve.
    half = frame.resize((SOURCE_FRAME // 2, SOURCE_FRAME // 2), Image.BOX)
    half = snap(half, palette)
    out = Image.new('RGBA', (FRAME, FRAME))
    out.paste(half, (CENTRE_X - SOURCE_CENTRE_X // 2, FEET_Y - SOURCE_FRAME // 2), half)
    return out


def strip(frames):
    out = Image.new('RGBA', (FRAME * len(frames), FRAME))
    for index, frame in enumerate(frames):
        out.paste(frame, (index * FRAME, 0))
    return out


def hurt(idle):
    frames = []
    for flash in (True, False, True, False):
        frame = idle.copy()
        if flash:
            pixels = [(min(255, r + 120), g // 2, b // 2, a) if a else (r, g, b, a) for r, g, b, a in frame.getdata()]
            frame.putdata(pixels)
        frames.append(frame)
    return frames


def death(idle):
    frames = []
    for angle in (0, 12, 28, 48, 70, 86, 90, 90):
        # Topple backwards (to the left of a right-facing king) about the feet, sliding
        # right as he falls so his head stays inside the 64 px frame.
        frame = idle.rotate(angle, resample=Image.NEAREST, center=(CENTRE_X, FEET_Y),
                            translate=(round(16 * angle / 90), 0))
        frames.append(frame)
    return frames


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    palette = palette_of(Image.open(PACK / 'Idle.png').convert('RGBA'))
    for name in ('Walk', 'Attack'):
        palette += [c for c in palette_of(Image.open(PACK / f'{name}.png').convert('RGBA')) if c not in palette]
    idle = [shrink(f, palette) for f in frames_of('Idle')]
    strips = {
        'idle': idle,
        'walk': [shrink(f, palette) for f in frames_of('Walk')],
        'attack': [shrink(f, palette) for f in frames_of('Attack')],
        'hurt': hurt(idle[0]),
        'death': death(idle[0]),
    }
    manifest_path = ROOT / 'game/assets/manifest.json'
    manifest = json.loads(manifest_path.read_text(encoding='utf-8'))
    for animation, frames in strips.items():
        image = strip(frames)
        for direction in 'DSU':
            path = OUT / f'{direction}_{animation}.png'
            image.save(path)
            relative = str(path.relative_to(ROOT))
            manifest[:] = [e for e in manifest if e['file'] != relative]
            manifest.append(dict(file=relative, source_archive=str(PACK.parent),
                                 member=f'King/{"Idle" if animation in ("hurt", "death") else animation.title()}.png (halved)',
                                 sha256=hashlib.sha256(path.read_bytes()).hexdigest()))
        print(animation, len(frames), 'frames')
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding='utf-8')


if __name__ == '__main__':
    main()
