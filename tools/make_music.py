"""Composes the two music loops from scratch. Run: python3 tools/make_music.py (needs numpy, ffmpeg)
Everything is written into a circular buffer, filters and reverb included, so the loops have no seam."""
import numpy as np, os, subprocess, wave, tempfile
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "music"); os.makedirs(OUT, exist_ok=True)
R = 44100; rng = np.random.default_rng(666)
def T(d): return np.arange(int(R * d)) / R
def hz(m): return 440 * 2 ** ((m - 69) / 12)
def put(buf, x, at, gain=1.0):
    i = int(at * R) % len(buf); idx = (i + np.arange(len(x))) % len(buf); np.add.at(buf, idx, x * gain)
def filt(x, lo=None, hi=None, bumps=()):
    f = np.fft.rfftfreq(len(x), 1 / R); g = np.ones_like(f)
    if lo: g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 6)
    if hi: g *= 1 / np.sqrt(1 + (f / hi) ** 8)
    for c, w, db in bumps: g *= 10 ** (db / 20 * np.exp(-.5 * (np.log2(np.maximum(f, 1) / c) / w) ** 2))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def reverb(x, secs, bright=3000):
    n = min(int(R * secs), len(x)); ir = np.zeros(len(x)); ir[:n] = rng.normal(size=n) * np.exp(-6.9 * np.arange(n) / n)
    ir = filt(ir, 150, bright); ir /= np.sqrt((ir ** 2).sum())
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir), len(x))
def fade(x, a=.004, r=.01):
    x = x.copy(); n = int(a * R); m = int(r * R); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x
def save(name, l, r, q):
    x = np.stack([l, r], 1); x -= x.mean(0); x = np.tanh(x / np.percentile(np.abs(x), 99.7) * .8); x *= .89 / np.abs(x).max()
    w = tempfile.mktemp(suffix=".wav")
    with wave.open(w, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", str(q), f"{OUT}/{name}.ogg"], check=True); os.remove(w)
    print(name, round(len(l) / R, 1), "s", os.path.getsize(f"{OUT}/{name}.ogg") // 1024, "KB")

# ------------------------------------------------------------------ battle: E minor with flat 2nd and tritone, 152 bpm
BPM = 152; S16 = 60 / BPM / 4; BARS = 24
cache = {}
def string(f, d, mute, seed):
    key = (round(f, 2), round(d, 3), mute, seed)
    if key not in cache:
        g = np.random.default_rng(seed); t = T(d); x = np.zeros(len(t))
        for k in range(1, 26):
            if f * k > 9000: break
            x += np.sin(np.pi * k * .13) / k * np.sin(2 * np.pi * f * k * (1 + .00006 * k * k) * t + g.uniform(0, .6)) * np.exp(-t * ((9 + 2.2 * k) if mute else (1.1 + .25 * k)))
        cache[key] = fade(x)
    return cache[key]
def guitar(n, notes, seed, cents):
    dry = np.zeros(n); det = 2 ** (cents / 1200)
    for at, dur, m, mute, chord in notes:
        d = dur * S16 * (.98 if not mute else .95)
        for iv in ((0, 7, 12) if chord else (0,)):
            put(dry, string(hz(m + iv) * det, d, mute, seed + iv), at * S16 + abs(np.random.default_rng(int(at) + seed).normal(0, .003)), .8 if mute else 1)
    x = filt(dry, 110, 6000, [(750, .8, 7)])
    x = np.tanh(x * 9) + .35 * np.tanh(x * 30)
    return filt(x, 130, 5200, [(700, .6, 3), (2300, .7, 8)])
E2 = 40
# (start 16th, length, semitones over low E, muted, power chord)
A1 = [(0,1,0,1,0),(1,1,0,1,0),(2,2,0,0,1),(4,1,0,1,0),(5,1,0,1,0),(6,2,1,0,1),(8,1,0,1,0),(9,1,0,1,0),(10,2,6,0,1),(12,2,5,0,1),(14,2,1,0,1)]
A2 = [(0,1,0,1,0),(1,1,0,1,0),(2,2,0,0,1),(4,1,0,1,0),(5,1,0,1,0),(6,2,3,0,1),(8,1,0,1,0),(9,1,0,1,0),(10,2,1,0,1),(12,1,0,1,0),(13,1,0,1,0),(14,1,6,0,1),(15,1,5,0,1)]
B1 = [(0,6,0,0,1),(6,2,0,1,0),(8,4,1,0,1),(12,4,6,0,1)]
B2 = [(0,6,0,0,1),(6,2,0,1,0),(8,2,8,0,1),(10,2,7,0,1),(12,4,1,0,1)]
C1 = [(i,1,0,1,0) for i in range(0,12)] + [(12,2,3,0,1),(14,2,1,0,1)]
C2 = [(i,1,1,1,0) for i in range(0,8)] + [(8,4,6,0,1),(12,4,5,0,1)]
song = [A1, A2] * 4 + [B1, B2] * 4 + [C1, C1, C2, A2] * 2
def battle():
    n = int(round(BARS * 16 * S16 * R)); notes = [(b * 16 + s, d, E2 + p, m, c) for b, bar in enumerate(song) for s, d, p, m, c in bar]
    gl, gr = guitar(n, notes, 11, -5), guitar(n, notes, 77, 6)
    bass = np.zeros(n)
    for at, d, m, mute, _ in notes: put(bass, string(hz(m - 12), d * S16, False, 5), at * S16, .75 if mute else 1)
    bass = filt(np.tanh(bass * 3), 38, 1400, [(90, .5, 3), (800, .5, 4)])
    t = T(.28); kick = np.sin(2 * np.pi * np.cumsum(48 + 130 * np.exp(-t * 45)) / R) * np.exp(-t * 13) + .5 * rng.normal(size=len(t)) * np.exp(-t * 400)
    t = T(.3); snare = filt(rng.normal(size=len(t)), 900, 9000) * np.exp(-t * 17) + .9 * np.sin(2 * np.pi * np.cumsum(185 + 90 * np.exp(-t * 60)) / R) * np.exp(-t * 20)
    t = T(.07); hat = filt(rng.normal(size=len(t)), 7000) * np.exp(-t * 70)
    t = T(1.8); crash = filt(rng.normal(size=len(t)), 3500, 14000) * np.exp(-t * 2.6)
    t = T(.35); tom = lambda f: np.sin(2 * np.pi * np.cumsum(f + f * .8 * np.exp(-t * 30)) / R) * np.exp(-t * 10)
    k, s, c = np.zeros(n), np.zeros(n), np.zeros(n)
    for b in range(BARS):
        sec = b // 8; at = lambda q: (b * 16 + q) * S16
        kicks = [0,1,2,4,5,6,8,9,10,12,14,15] if sec == 0 else ([0,3,6,8,10] if sec == 1 else list(range(16)))
        fill = b % 8 == 7
        for q in kicks:
            if not (fill and q >= 8): put(k, kick, at(q), 1 if q % 4 == 0 else .75)
        for q in ([8] if sec == 1 else [4, 12]):
            if not (fill and q >= 8): put(s, snare, at(q))
        for q in range(0, 16, 4 if sec == 1 else 2): put(c, hat, at(q), .5 if q % 4 else .8)
        if b % 4 == 0 or sec == 1 and b % 2 == 0: put(c, crash, at(0), .55)
        if fill:
            for i, q in enumerate(range(8, 16)): put(s, tom([190, 190, 150, 150, 120, 120, 90, 90][i]), at(q), 1.1); put(s, snare, at(q), .35)
    # A siren-like wail slides over the slow middle part, and a choir-ish pad sits under the last one.
    lead = np.zeros(n)
    for b, (m1, m2) in {8: (76, 77), 10: (82, 81), 12: (76, 77), 14: (83, 76)}.items():
        t = T(16 * 2 * S16); f = hz(m1) * (hz(m2) / hz(m1)) ** np.clip(t / t[-1] * 2 - .6, 0, 1) * (1 + .007 * np.sin(2 * np.pi * 5.5 * t))
        p = 2 * np.pi * np.cumsum(f) / R; put(lead, fade(np.tanh(3 * (np.sin(p) + .5 * np.sin(2 * p))), .15, .4), b * 16 * S16, .5)
    pad = np.zeros(n)
    for b, ms in ((16, (52, 59, 64)), (18, (53, 58, 65)), (20, (52, 59, 64)), (22, (53, 58, 65))):
        t = T(32 * S16)
        for m in ms:
            for d in (-7, 0, 8): put(pad, fade(sum(np.sin(2 * np.pi * hz(m) * 2 ** (d / 1200) * h * t + rng.uniform(0, 6)) / h for h in range(1, 9)), .3, .5), b * 16 * S16, .12)
    pad = filt(pad, 200, 3500, [(700, .4, 6), (1100, .3, 5)]); lead = filt(lead, 400, 4000)
    room = reverb(s + .3 * c, .9, 7000); hall = reverb(lead + pad, 2.4, 4000); hall2 = reverb(lead + pad, 2.6, 4000)
    norm = lambda x: x / np.sqrt((x ** 2).mean())
    gl, gr = norm(gl), norm(gr); mid = .5 * norm(bass) + k * 2.4 + s * 2.6 + room * .7 + c * .9 + .35 * lead + .5 * pad
    save("battle", mid + gl * 1.45 + gr * .35 + hall * .5, mid + gr * 1.45 + gl * .35 + hall2 * .5, 3)

# ------------------------------------------------------------------ explore: beatless dread, 48 s
def explore():
    n = 48 * R; t = np.arange(n) / R; L = n / R
    cyc = lambda f: round(f * L) / L            # whole number of cycles, so the drone loops cleanly
    out = []
    for side in (0, 1):
        x = np.zeros(n)
        for f, g in ((41.2, 1), (41.2 * 1.006, .8), (82.4, .6), (82.4 * 1.004, .5), (87.3, .3), (116.5, .28), (164.8 * 1.003, .16), (233.1, .12)):
            for h in range(1, 7):
                swell = .6 + .4 * np.sin(2 * np.pi * cyc(1 / rng.uniform(9, 23)) * t + rng.uniform(0, 6))
                x += g / h ** 1.2 * np.sin(2 * np.pi * cyc(f * h * (1 + .0008 * side)) * t + rng.uniform(0, 6)) * swell
        wind = filt(rng.normal(size=n), 180, 900, [(420, .25, 10)]) * (.5 + .5 * np.sin(2 * np.pi * 3 / L * t + side)) ** 2
        out.append(np.tanh(x * .35) * 1.2 + wind * .55)
    dry = [np.zeros(n), np.zeros(n)]
    # Heartbeat.
    h = T(.35); beat = np.sin(2 * np.pi * np.cumsum(46 + 50 * np.exp(-h * 30)) / R) * np.exp(-h * 12); beat = np.tanh(beat * 2.5)
    for i in range(32):
        for c in out: put(c, beat, i * 1.5, .9); put(c, beat, i * 1.5 + .3, .6)
    # Struck metal: inharmonic partials, far away.
    for at, f, pan in ((3.5, 210, .2), (11.2, 157, .8), (19.7, 262, .35), (27.1, 140, .7), (35.8, 221, .15), (42.3, 166, .9)):
        k = T(4); x = sum(np.sin(2 * np.pi * f * r * k + rng.uniform(0, 6)) * np.exp(-k * d) * g for r, d, g in ((1, .9, 1), (2.76, 1.3, .7), (5.4, 2, .5), (8.93, 3.2, .35), (11.3, 4.5, .2)))
        put(dry[0], fade(x), at, 1 - pan); put(dry[1], fade(x), at, pan)
    # Violins sliding out of tune.
    for at, m, slide in ((6, 76, 1), (22, 82, -1), (38, 77, -1.5)):
        k = T(7); x = np.zeros(len(k))
        for v in range(6):
            f = hz(m + rng.normal(0, .18)) * 2 ** (slide * rng.uniform(.6, 1.4) * (k / 7) ** 2 / 12) * (1 + .006 * np.sin(2 * np.pi * rng.uniform(4.5, 7) * k))
            p = 2 * np.pi * np.cumsum(f) / R; x += sum(np.sin(p * h) / h for h in range(1, 7))
        x *= np.sin(np.pi * k / 7) ** 1.5; put(dry[0], x, at, .10); put(dry[1], x, at + .02, .10)
    # Whispers: breath noise shaped by moving vowels.
    for at, pan in ((9, .1), (16.4, .9), (30.5, .85), (33, .2), (45, .5)):
        for i in range(7):
            k = T(rng.uniform(.09, .22)); v = rng.uniform(600, 1700); x = filt(rng.normal(size=len(k)), 400, 6000, [(v, .2, 16), (v * 2.3, .2, 12)]) * np.sin(np.pi * k / k[-1]) ** 2
            x /= np.abs(x).max(); a = at + i * .21 + rng.uniform(0, .06); put(dry[0], x, a, .8 * (1 - pan)); put(dry[1], x, a, .8 * pan)
    # A low growl rising once per loop.
    k = T(5); x = np.tanh(5 * np.sin(2 * np.pi * np.cumsum(52 + 14 * (k / 5) ** 2) / R)) * (1 + .8 * np.sin(2 * np.pi * 19 * k)) * np.sin(np.pi * k / 5) ** 3
    x = filt(x, 60, 1200, [(500, .4, 8)])
    for d in dry: put(d, x, 24.5, .35)
    a, b = (out[i] + .45 * dry[i] + 1.1 * reverb(dry[i], 4.5, 3500) for i in (0, 1))
    save("explore", a, b, 2)
if __name__ == "__main__":
    import sys
    for name in sys.argv[1:] or ["battle", "explore"]: globals()[name]()
