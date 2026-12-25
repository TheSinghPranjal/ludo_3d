"""Regenerates the Android and iOS launcher icons from tool/icon/source.png.

Needs Pillow and numpy: python3 tool/generate_icons.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'android/app/src/main/res'
IOS = ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'

src = Image.open(ROOT / 'tool/icon/source.png').convert('RGB')
W = src.width
FRAME = round(W * 0.024)  # width of the gold frame

# The source has black corners outside its rounded frame: find them.
KEY = (255, 0, 255)
work = src.copy()
for xy in [(0, 0), (W - 1, 0), (0, W - 1), (W - 1, W - 1)]:
    ImageDraw.floodfill(work, xy, KEY, thresh=110)
corner = Image.fromarray((np.array(work) == KEY).all(axis=2).astype('uint8') * 255)
corner = corner.filter(ImageFilter.MaxFilter(7))  # include the dark fringe

# Square art: extend the frame's colour outwards over the corners.
a = np.array(src)
out = np.array(corner) > 0
ys, xs = np.nonzero(out)
c = (W - 1) / 2
fy, fx = ys.astype(float), xs.astype(float)
dist = np.hypot(fy - c, fx - c)
sy, sx = (c - fy) / dist, (c - fx) / dist
while True:
    hit = out[fy.round().astype(int), fx.round().astype(int)]
    if not hit.any():
        break
    fy[hit] += sy[hit]
    fx[hit] += sx[hit]
a[ys, xs] = a[(fy + 3 * sy).round().astype(int), (fx + 3 * sx).round().astype(int)]
square = Image.fromarray(a)
square.paste(square.filter(ImageFilter.GaussianBlur(8)), mask=corner)

# Same art with transparent corners.
rounded = square.convert('RGBA')
rounded.putalpha(Image.eval(corner.filter(ImageFilter.GaussianBlur(1)), lambda v: 255 - v))


def save(img, size, path):
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


# Adaptive icon: 108 dp layers of which the launcher shows the middle 72 dp.
# The frame sits just outside that, so launcher masks don't cut through it.
canvas = round((W - 2 * FRAME) * 108 / 72)
gold = square.getpixel((W // 2, W - FRAME // 2))
background = Image.new('RGB', (canvas, canvas), gold)
foreground = Image.new('RGBA', (canvas, canvas), gold + (0,))
foreground.paste(rounded, ((canvas - W) // 2,) * 2)

for density, scale in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
    d = RES / f'mipmap-{density}'
    save(rounded, round(48 * scale), d / 'ic_launcher.png')
    save(background, round(108 * scale), d / 'ic_launcher_background.png')
    save(foreground, round(108 * scale), d / 'ic_launcher_foreground.png')

# iOS and Google Play round the corners themselves and want an opaque square.
for i in json.loads((IOS / 'Contents.json').read_text())['images']:
    save(square, round(float(i['size'].split('x')[0]) * int(i['scale'][0])), IOS / i['filename'])
save(square, 512, ROOT / 'tool/icon/play_store_512.png')
