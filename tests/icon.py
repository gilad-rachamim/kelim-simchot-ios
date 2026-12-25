# אייקון: גלגל שנה של פלחים בגוני אפרסק על אזמרגד, ובמרכזו קאפקייק עם נר. 1024x1024 בלי אלפא.
import math
from pathlib import Path
from PIL import Image, ImageDraw

S = 4
N = 1024 * S
img = Image.new("RGB", (N, N), (11, 107, 80))
d = ImageDraw.Draw(img)
c = N / 2


def box(r):
    return [c - r, c - r, c + r, c + r]


shades = [(255, 224, 204), (255, 154, 98), (255, 244, 236)]
for i in range(12):
    a = -105 + i * 30
    d.pieslice(box(440 * S), a + 2, a + 28, fill=shades[i % 3])
d.ellipse(box(300 * S), fill=(11, 107, 80))


def r(x0, y0, x1, y1, radius, fill):
    d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius * S, fill=fill)


# גביע
d.polygon([(372 * S, 560 * S), (652 * S, 560 * S), (618 * S, 720 * S), (406 * S, 720 * S)], fill=(255, 154, 98))
for x in (430, 493, 556):
    r(x, 575, x + 24, 708, 12, (232, 122, 66))
# קצפת
for x, y, rad in ((410, 535, 62), (512, 500, 84), (614, 535, 62)):
    d.ellipse([(x - rad) * S, (y - rad) * S, (x + rad) * S, (y + rad) * S], fill=(255, 244, 236))
r(348, 530, 676, 590, 30, (255, 244, 236))
# נר ולהבה
r(493, 345, 531, 440, 10, (255, 224, 204))
d.ellipse([482 * S, 262 * S, 542 * S, 345 * S], fill=(255, 201, 66))
d.polygon([(486 * S, 290 * S), (512 * S, 232 * S), (538 * S, 290 * S)], fill=(255, 201, 66))
out = Path(__file__).resolve().parent.parent / "Assets.xcassets/AppIcon.appiconset/icon.png"
img.resize((1024, 1024), Image.LANCZOS).save(out)
