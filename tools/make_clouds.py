"""Paints the clouds of every sky: python3 tools/make_clouds.py. White on clear; the game tints them."""
import os
import numpy as np
from PIL import Image
W, H = 1024, 512
rng = np.random.default_rng(6); N = 32
lattice = rng.random((N, N, N))

def noise(p):
    i = np.floor(p).astype(int); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1]) * (f[..., 2] if c else 1 - f[..., 2])
                out = out + w * lattice[(i[..., 0] + a) % N, (i[..., 1] + b) % N, (i[..., 2] + c) % N]
    return out

def layers(p, n=6):
    return sum(noise(p * 2 ** k + k * 7.3) * .5 ** (k + 1) for k in range(n))

y, x = np.mgrid[0:H, 0:W]; lon = (x + .5) / W * 2 * np.pi; lat = (.5 - (y + .5) / H) * np.pi
# On a sphere, so there is no seam; flattened, so they lie in banks.
p = np.stack([np.cos(lat) * np.cos(lon), np.sin(lat) * 2.6, np.cos(lat) * np.sin(lon)], -1) * 2.6 + 9
bend = layers(p + 3, 3)[..., None]
n = layers(p + bend * 1.6)
thick = np.clip((n - .4) / .24, 0, 1); thick = thick * thick * (3 - 2 * thick)
lit = np.clip(.45 + (n - layers(p + bend * 1.6 + np.array([0, .22, 0]))) * 5, .12, 1)     # lit from below, by the fires
rise = np.clip(np.sin(lat) / .1, 0, 1)
alpha = thick * rise * np.clip(1.15 - np.sin(np.clip(lat, 0, 2)) * .75, 0, 1)
v = (lit * 255).astype(np.uint8); a = (alpha * 255).astype(np.uint8)
Image.fromarray(np.stack([v, a], -1), "LA").save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/sky/clouds.png"), optimize=True)
