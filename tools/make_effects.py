"""Bakes the two pictures behind the visual effects. Run: python3 tools/make_effects.py
assets/effects/blast.png: sixteen moments of a small simulated explosion, 4 x 4. Red is heat, green how thick the smoke is, blue its light side.
assets/effects/wisps.png: repeats without a seam. Red is cloud, green thin threads of flame, blue the cracks in something dry."""
import os
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "effects"); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(11); N = 512
k = np.fft.fftfreq(N, 1 / N); kx, ky = np.meshgrid(k, k); k2 = kx ** 2 + ky ** 2; k2[0, 0] = 1
gy, gx = np.mgrid[0:N, 0:N].astype(float)
def noise(f):
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-k2 / f ** 2 / 2)).real; n -= n.mean(); return n / n.std()
def sample(a, x, y):
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - x0, y - y0; x0 %= N; y0 %= N; x1, y1 = (x0 + 1) % N, (y0 + 1) % N
    return (a[y0, x0] * (1 - u) + a[y0, x1] * u) * (1 - v) + (a[y1, x0] * (1 - u) + a[y1, x1] * u) * v
def push(u, v, source):
    """The nearest flow that spreads only where `source` says."""
    fu, fv = np.fft.fft2(u), np.fft.fft2(v); d = 1j * kx * fu + 1j * ky * fv - np.fft.fft2(source); p = -d / k2; p[0, 0] = 0
    return np.fft.ifft2(fu - 1j * kx * p).real, np.fft.ifft2(fv - 1j * ky * p).real

def blast():
    x, y = gx / N * 2 - 1, gy / N * 2 - 1; r = np.hypot(x, y); a = noise(9); b = noise(30)
    heat = np.clip(1.2 - r / (.13 + .035 * a + .015 * b), 0, 1) ** .6; smoke = heat.copy(); grain = .5 + .5 * np.tanh(.9 * noise(26) + .6 * noise(60)); u = noise(16) * 3.4 + noise(34) * 2; v = noise(16) * 3.4 + noise(34) * 2; frames = []; take = [2, 5, 8, 12, 16, 21, 27, 34, 42, 51, 61, 72, 84, 97, 111, 126]
    for step in range(1, 127):
        s = heat * (125 * np.exp(-step / 6.5) + 2.5) * (.55 + .9 * grain)
        v -= heat * .16; w = np.gradient(v, axis=1) - np.gradient(u, axis=0); g1, g0 = np.gradient(np.abs(w)); l = np.hypot(g0, g1) + 1e-6
        u += .55 * (g1 / l) * w; v -= .55 * (g0 / l) * w              # keeps the curls from blurring away
        u, v = push(u, v, s); u *= .985; v *= .985; dt = .55; px, py = gx - u * dt, gy - v * dt
        u, v, heat, smoke, grain = (sample(q, px, py) for q in (u, v, heat, smoke, grain)); heat *= .972; smoke *= .995
        if step in take:
            t = len(frames) / 15; edge = np.clip((1 - np.maximum(np.abs(x), np.abs(y))) * 7, 0, 1); body = smoke * (.35 + 1.1 * grain); d = np.clip(body * 1.7, 0, 1) ** .8 * edge * (1 - max(0, t - .45) / .55 * .9)
            lit = np.clip(.5 + 6 * (np.roll(body, -3, 0) - np.roll(body, 3, 0)) * .5 + 3 * (np.roll(body, -3, 1) - np.roll(body, 3, 1)) * .5, 0, 1)
            frames.append(np.stack([np.clip(heat * (.3 + 1.25 * grain), 0, 1) * edge, d, lit], -1))
    size = 256; small = [f.reshape(size, 2, size, 2, 3).mean((1, 3)) for f in frames]
    return np.concatenate([np.concatenate(small[i * 4:i * 4 + 4], 1) for i in range(4)])

def wisps():
    level = lambda h: np.clip((h - np.percentile(h, 1)) / (np.percentile(h, 99) - np.percentile(h, 1)), 0, 1)
    wx, wy = noise(3) * 9, noise(3) * 9; cloud = level(sample(noise(5) + .5 * noise(11) + .3 * noise(24) + .15 * noise(55), gx + wx, gy + wy))
    threads = sum(m * np.exp(-(np.abs(sample(noise(f), gx + wx * 1.5, gy + wy * 1.5)) / w) ** 1.2) for f, w, m in ((5, .1, 1), (11, .12, .55), (22, .14, .3)))
    n = 8; px, py = rng.random((n, n)), rng.random((n, n)); bx, by = gx / N * n + noise(14) * .06, gy / N * n + noise(14) * .06; cx, cy = np.floor(bx).astype(int), np.floor(by).astype(int)
    d = np.sort(np.stack([np.hypot(cx + i + px[(cy + j) % n, (cx + i) % n] - bx, cy + j + py[(cy + j) % n, (cx + i) % n] - by) for i in range(-2, 3) for j in range(-2, 3)]), 0)
    return np.stack([cloud, np.clip(threads, 0, 1), np.exp(-((d[1] - d[0]) / .07) ** 1.1)], -1)
for name, a in (("blast", blast()), ("wisps", wisps())):
    p = f"{OUT}/{name}.png"; Image.fromarray((np.clip(a, 0, 1) * 255).round().astype("uint8")).save(p, optimize=True); print(p, a.shape, os.path.getsize(p) // 1024, "KB")
