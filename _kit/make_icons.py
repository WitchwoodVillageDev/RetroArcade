"""Make a Windows .ico for each executable from the launcher thumbnails.

Each game's icon is a square cut from its preview (Launcher/assets/thumbs/<Game>.png, 208x117),
framed on its most recognisable part (CROPS; centre square if missing);
the launcher's is a 2x2 of four games. Written to _kit/icons/<Key>.ico, which
export_all.py points each preset at. Usage: python make_icons.py"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
THUMBS = os.path.join(ROOT, 'Launcher', 'assets', 'thumbs')
OUT = os.path.join(ROOT, '_kit', 'icons')
# key: (x, y, size) in thumbnail pixels
CROPS = {
    'BastionPath': (20, 8, 100), 'BeatLanes': (85, 10, 107), 'CrateKeeper': (60, 25, 80),
    'Cryptdelver': (88, 44, 32), 'EmberQuest': (130, 10, 72), 'Gemfall': (55, 17, 100),
    'GlowMaze': (75, 20, 80), 'HopAcross': (110, 15, 98), 'Hopscale': (0, 40, 77),
    'IronFists': (35, 25, 92), 'NeonPit': (40, 20, 90), 'OrbitSmash': (60, 17, 100),
    'PixelPutt': (110, 20, 90), 'RockDrift': (98, 9, 108), 'RooftopDash': (0, 10, 100),
    'Rustwake': (15, 6, 108), 'SapperField': (40, 18, 100), 'SerpentGarden': (100, 30, 87),
    'StarfieldSiege': (0, 10, 107), 'TurboDust': (45, 6, 100),
}
SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


def square(key):
    im = Image.open(os.path.join(THUMBS, key + '.png')).convert('RGBA')
    w, h = im.size
    s = min(w, h)
    x, y, s = CROPS.get(key, ((w - s) // 2, (h - s) // 2, s))
    return im.crop((x, y, x + s, y + s))


def save(im, key):
    big = im.resize((256, 256), Image.NEAREST)
    big.save(os.path.join(OUT, key + '.ico'), sizes=SIZES)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    keys = sorted(f[:-4] for f in os.listdir(THUMBS) if f.endswith('.png') and not f.endswith('_small.png'))
    for k in keys:
        save(square(k), k)
    tiles = [square(k).resize((128, 128), Image.NEAREST) for k in ('Rustwake', 'Hopscale', 'GlowMaze', 'NeonPit')]
    sheet = Image.new('RGBA', (256, 256))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % 2) * 128, (i // 2) * 128))
    save(sheet, 'Launcher')
    print(len(keys) + 1, 'icons in', OUT)
