"""One tall picture with a square for each surface (ambientCG photos, CC0). Red is the pattern, evened out around middle grey so that
it can be laid over the game's own colours, with the shade of its hollows; green and blue are the slope of the surface, right and down.
Run: python3 -I tools/make_surfaces.py <folder of unpacked ambientCG packs>"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageFilter
# The order is used by scripts/surface.gd. Name, contrast, how much of the relief to mix in, how steep it is, how much of the photo's own light and dark counts as relief.
LAYERS = [("Asphalt012", .17, .3, 5, .5), ("Grass004", .22, .3, 7, .5), ("Ground054", .17, .4, 8, .3), ("Snow006", .08, .6, 6, .1), ("Rock035", .2, .5, 11, .25),
          ("Bricks059", .19, .25, 9, .15), ("Concrete034", .13, .4, 6, .3), ("RoofingTiles006", .2, .5, 9, .1), ("Planks021", .17, .3, 7, .3), ("Bark007", .2, .5, 11, .2)]
S = 1024
out = np.zeros((S * len(LAYERS), S, 3), dtype=np.uint8)
def grey(path): 
    im = Image.open(path); a = np.asarray(im, dtype=np.float32); a = a.mean(-1) if a.ndim == 3 else a; a = a / (65535 if a.max() > 255 else 255); n = min(a.shape)
    return np.asarray(Image.fromarray(a[:n, :n]).resize((S, S), Image.LANCZOS))
def soft(a, r):
    f = np.fft.fftfreq(S); k = np.exp(-2 * (np.pi * r) ** 2 * (f[None] ** 2 + f[:, None] ** 2)); return np.fft.ifft2(np.fft.fft2(a) * k).real
def even(a): a = a - soft(a, 140); return a / (a.std() + 1e-6)
for i, (name, contrast, relief, steep, photo) in enumerate(LAYERS):
    f = lambda k: glob.glob(f"{sys.argv[1]}/{name}/*{k}.jpg")
    tone, high = even(grey(f("Color")[0])), even(grey(f("Displacement")[0])); a = tone * (1 - relief) + high * relief; a = a / a.std() * contrast
    shade = grey(f("AmbientOcclusion")[0]) if f("AmbientOcclusion") else 1; shade = shade / np.mean(shade); a = (.5 + a / 2) * (.35 + .65 * shade)
    h = soft(high, .7) * (1 - photo) + soft(tone, .6) * photo; dx, dy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0)
    k = steep / 100 / np.sqrt(np.mean(dx * dx + dy * dy)) * 3; dx, dy = dx * k, dy * k; l = np.sqrt(1 + dx * dx + dy * dy)
    out[i * S:(i + 1) * S] = np.clip(np.stack([a, .5 + .5 * dx / l, .5 + .5 * dy / l], -1) * 255, 4, 251)
p = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "surfaces.jpg")
Image.fromarray(out).save(p, quality=93, subsampling=0); print(os.path.getsize(p) // 1024, "KB")
