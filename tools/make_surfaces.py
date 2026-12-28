"""One tall grey picture with a square for each surface (ambientCG photos, CC0). Only the pattern is
kept, evened out around middle grey, so it can be laid over the game's own colours.
Run: python3 -I tools/make_surfaces.py <folder of unpacked ambientCG packs>"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageFilter
# The order is used by scripts/surface.gd. Name, contrast, how much of the relief to mix in.
LAYERS = [("Asphalt012", .13, .3), ("Grass004", .17, .3), ("Ground054", .13, .4), ("Snow006", .07, .6), ("Rock035", .16, .5),
          ("Bricks059", .15, .25), ("Concrete034", .10, .4), ("RoofingTiles006", .17, .5), ("Planks021", .13, .3), ("Bark007", .17, .5)]
S = 512
out = np.zeros((S * len(LAYERS), S), dtype=np.uint8)
def even(path):
    im = Image.open(path).convert("L"); n = min(im.size); im = im.crop((0, 0, n, n)).resize((S, S), Image.LANCZOS)
    a = np.asarray(im, dtype=np.float32)
    big = np.asarray(Image.fromarray(np.tile(a, (3, 3)).astype(np.uint8)).filter(ImageFilter.GaussianBlur(70)), dtype=np.float32)[S:2 * S, S:2 * S]
    a = a - big; return a / (a.std() + 1e-6)
for i, (name, contrast, relief) in enumerate(LAYERS):
    f = lambda k: glob.glob(f"{sys.argv[1]}/{name}/*{k}.jpg")
    a = even(f("Color")[0])
    if f("Displacement"): a = a * (1 - relief) + even(f("Displacement")[0]) * relief
    a = a / a.std() * contrast
    out[i * S:(i + 1) * S] = np.clip((.5 + a / 2) * 255, 20, 235)
p = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "surfaces.png")
Image.fromarray(out).save(p, optimize=True); print(os.path.getsize(p) // 1024, "KB")
