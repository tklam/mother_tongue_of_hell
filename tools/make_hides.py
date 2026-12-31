"""What the demons' skins feel like: assets/hides.png, eight squares one below the other that repeat without a seam. Red and green are the
slope of the surface, blue its height. shaders/hide.gdshader lays them over the models. Run: python3 tools/make_hides.py"""
import os
import numpy as np
from PIL import Image
N = 512; rng = np.random.default_rng(5); OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "hides.png")
y, x = np.mgrid[0:N, 0:N] / N

def noise(fx, fy, soft=1.0):
    """Smooth random hills, about fx across and fy down, that repeat."""
    kx, ky = np.fft.fftfreq(N, 1 / N), np.fft.fftfreq(N, 1 / N)
    f = np.exp(-((np.abs(kx)[None] / fx) ** 2 + (np.abs(ky)[:, None] / fy) ** 2) / 2 / soft)
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * f).real; n -= n.mean(); return n / n.std()
def look(h, u, v): return h[(np.floor(v * N) % N).astype(int), (np.floor(u * N) % N).astype(int)]
def level(h): lo, hi = np.percentile(h, [.5, 99.5]); return np.clip((h - lo) / (hi - lo), 0, 1)
def cells(n, jitter=.8):
    """Distance to the nearest and second nearest of n x n scattered points."""
    px, py = rng.random((n, n)) * jitter, rng.random((n, n)) * jitter; cx, cy = np.floor(x * n).astype(int), np.floor(y * n).astype(int); ds = []
    for i in range(-2, 3):
        for j in range(-2, 3):
            a, b = cx + i, cy + j; ds.append(np.hypot(a + px[b % n, a % n] - x * n, b + py[b % n, a % n] - y * n))
    ds = np.sort(np.stack(ds), 0); return ds[0], ds[1]

def scales():
    n, best = 9, np.zeros((N, N)); w = .012 * noise(3, 3); u, v = x * n + w, y * n * 1.0 + w
    for row in range(-1, n + 2):                       # each row lies over the one below it
        for off in range(-1, n + 1):
            cx, cy = off + .5 * (row % 2) + .5, row
            dx = (u - cx + n / 2) % n - n / 2; dy = v - cy
            r = np.hypot(dx / .56, (dy - .1) / .95); inside = (r < 1) & (dy > -.6)
            best = np.where(inside, np.maximum(best, (.35 + .5 * np.clip(dy + .4, 0, 1.3) / 1.3) * (1 - r ** 5) + .06 * np.abs(np.cos(dx * 9)) * (r < .8)), best)
    return best + .03 * noise(40, 40)
def fur():
    bend = .012 * noise(4, 3); strands = look(noise(70, 3), x + bend, y); clumps = look(noise(16, 3), x + bend * 1.6, y); return .6 * strands + .8 * clumps + .3 * look(noise(140, 5), x + bend, y)
def flesh():
    bend = .03 * noise(3, 2); fibres = look(noise(26, 2.4), x + bend, y); v = np.abs(noise(5, 5)); w = np.abs(noise(9, 9))
    return .45 * fibres + 1.6 * np.exp(-(v / .09) ** 2) + .8 * np.exp(-(w / .1) ** 2) + .25 * noise(5, 5)
def leather():
    a, b = cells(13); c, d = cells(34); return 1.5 * np.clip((b - a) * 2.4, 0, .7) + .6 * np.clip((d - c) * 2.2, 0, .6) + .12 * noise(6, 6) + .05 * noise(90, 90)
def cloth():
    n = 64; warp, weft = np.abs(np.sin(np.pi * x * n)), np.abs(np.sin(np.pi * y * n)); over = (np.floor(x * n) + np.floor(y * n)) % 2
    return .5 * np.where(over > 0, warp, weft) + .55 * look(noise(9, 2), x + .03 * noise(2, 2), y) + .25 * noise(20, 20)
def bone():
    bend = .02 * noise(3, 2); a, _ = cells(22, 1); return .7 * look(noise(30, 1.6), x + bend, y) + .35 * look(noise(4, 12), x, y) - 1.4 * np.exp(-(a / .16) ** 2) * (noise(5, 5) > .3)
def metal():
    h = .25 * noise(7, 7) + .05 * noise(120, 120); a, _ = cells(9, 1); h += .5 * np.minimum(a, .6)
    for _ in range(70):
        t = rng.random() * np.pi; px, py, l = rng.random(), rng.random(), .05 + .25 * rng.random(); dx = (x - px + .5) % 1 - .5; dy = (y - py + .5) % 1 - .5
        h -= .8 * np.exp(-((dx * np.sin(t) - dy * np.cos(t)) * N / 1.1) ** 2) * (np.abs(dx * np.cos(t) + dy * np.sin(t)) < l / 2)
    return h
def warts():
    a, b = cells(7, .95); c, _ = cells(19, .95); return 1.3 * np.sqrt(np.clip(1 - (a / .42) ** 2, 0, 1)) + .5 * np.sqrt(np.clip(1 - (c / .36) ** 2, 0, 1)) + .2 * noise(6, 6)

rows = []
for f, deep in ((scales, 9), (fur, 7), (flesh, 6), (leather, 8), (cloth, 6), (bone, 6), (metal, 5), (warts, 9)):
    h = level(f()); dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * deep / 2; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * deep / 2; l = np.sqrt(1 + dx * dx + dy * dy)
    rows.append(np.stack([.5 - .5 * dx / l, .5 - .5 * dy / l, h], -1))
Image.fromarray((np.concatenate(rows) * 255).round().astype("uint8")).save(OUT, optimize=True); print(OUT, os.path.getsize(OUT) // 1024, "KB")
