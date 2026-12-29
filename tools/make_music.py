"""Composes the music loops from scratch. Run: python3 tools/make_music.py [name ...] (needs numpy, ffmpeg)
Walking: explore, lullaby, wastes, frost. Fighting: battle, hunt, siege, and titan for the giants.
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
def guitar(n, notes, seed, cents, S16=S16, E2=40):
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
# ------------------------------------------------------------------ shared by the later pieces
norm = lambda x: x / np.sqrt((x ** 2).mean() + 1e-12)
def drum(kind, f=100):
    if kind == "kick": t = T(.28); return np.sin(2 * np.pi * np.cumsum(48 + 130 * np.exp(-t * 45)) / R) * np.exp(-t * 13) + .5 * rng.normal(size=len(t)) * np.exp(-t * 400)
    if kind == "snare": t = T(.3); return filt(rng.normal(size=len(t)), 900, 9000) * np.exp(-t * 17) + .9 * np.sin(2 * np.pi * np.cumsum(185 + 90 * np.exp(-t * 60)) / R) * np.exp(-t * 20)
    if kind == "hat": t = T(.07); return filt(rng.normal(size=len(t)), 7000) * np.exp(-t * 70)
    if kind == "crash": t = T(1.8); return filt(rng.normal(size=len(t)), 3500, 14000) * np.exp(-t * 2.6)
    if kind == "tom": t = T(.35); return np.sin(2 * np.pi * np.cumsum(f + f * .8 * np.exp(-t * 30)) / R) * np.exp(-t * 10)
    if kind == "taiko": t = T(1.1); return fade(np.tanh(2 * np.sin(2 * np.pi * np.cumsum(f + f * .9 * np.exp(-t * 22)) / R) * np.exp(-t * 5)) + .3 * filt(rng.normal(size=len(t)), 200, 2500) * np.exp(-t * 40))
    if kind == "anvil": t = T(1.2); return fade(sum(np.sin(2 * np.pi * 410 * r * t + r) * np.exp(-t * d) * g for r, d, g in ((1, 5, .6), (2.76, 6, 1), (5.4, 8, .8), (8.93, 11, .6))))
def tone(m, d, a, r, harmonics=8, soft=1.0, vib=.004, voices=(-7, 0, 8)):
    """Bowed strings or voices: several players, a little apart, with a slow swell."""
    t = T(d); x = np.zeros(len(t))
    for c in voices:
        p = 2 * np.pi * hz(m) * 2 ** (c / 1200) * (t + vib / 33 * np.sin(2 * np.pi * (5.2 + c * .03) * t + c)) + rng.uniform(0, 6)
        x += sum(np.sin(p * h) / h ** soft for h in range(1, harmonics + 1) if hz(m) * h < 9000)
    return fade(x / len(voices), a, r)
CHOIR = [(650, .3, 9), (1080, .25, 7), (2650, .25, 3)]
def bell(m, d, hard=1.0):
    t = T(d); f = hz(m); return fade(sum(np.sin(2 * np.pi * f * r * t) * np.exp(-t * k) * g for r, k, g in ((1, 1.6, 1), (2.0, 2.2, .45 * hard), (3.01, 4, .3 * hard), (5.43, 8, .16 * hard))), .002, .2)
def piano(m, d):
    t = T(d); f = hz(m); return fade(sum(np.sin(2 * np.pi * f * h * (1 + .0004 * h * h) * t) / h ** 1.5 * np.exp(-t * (.7 + .45 * h) * (f / 260) ** .4) for h in range(1, 11) if f * h < 9000), .003, .3)
def stereo(n): return [np.zeros(n), np.zeros(n)]
def pan(bufs, x, at, gain, p): put(bufs[0], x, at, gain * np.cos(p * np.pi / 2)); put(bufs[1], x, at, gain * np.sin(p * np.pi / 2))

def band(name, bpm, root, song, beat, extra=None, q=3):
    """Two guitars, bass and drums. song: a riff for every bar; beat(b) -> (kicks, snares, hats, crash, fill) in sixteenths."""
    s16 = 60 / bpm / 4; n = int(round(len(song) * 16 * s16 * R))
    notes = [(b * 16 + s, d, root + p, m, c) for b, bar in enumerate(song) for s, d, p, m, c in bar]
    gl, gr = norm(guitar(n, notes, 11, -5, s16, root)), norm(guitar(n, notes, 77, 6, s16, root))
    bass = np.zeros(n)
    for at, d, m, mute, _ in notes: put(bass, string(hz(m - 12), d * s16, False, 5), at * s16, .75 if mute else 1)
    bass = norm(filt(np.tanh(bass * 3), 38, 1400, [(90, .5, 3), (800, .5, 4)]))
    k, s, c = np.zeros(n), np.zeros(n), np.zeros(n); kick, snare, hat, crash = map(drum, ("kick", "snare", "hat", "crash"))
    for b in range(len(song)):
        ks, ss, hs, cr, fill = beat(b); at = lambda x: (b * 16 + x) * s16; cut = 8 if fill else 16
        for x in ks:
            if x < cut: put(k, kick, at(x), 1 if x % 4 == 0 else .75)
        for x in ss:
            if x < cut: put(s, snare, at(x))
        for x in hs: put(c, hat, at(x), .8 if x % 4 == 0 else .5)
        if cr: put(c, crash, at(0), .55)
        if fill:
            for i in range(8): put(s, drum("tom", [200, 160, 160, 200, 130, 130, 95, 95][i]), at(8 + i), 1.1); put(s, snare, at(8 + i), .3)
    top = stereo(n)
    if extra: extra(top, s16)
    mid = .5 * bass + k * 2.4 + s * 2.6 + reverb(s + .3 * c, .9, 7000) * .7 + c * .9
    out = [mid + g * 1.45 + o * .35 + .45 * w + .6 * reverb(w, 2.5, 4500) for g, o, w in ((gl, gr, top[0]), (gr, gl, top[1]))]
    save(name, *out, q)

# ------------------------------------------------------------------ hunt: D minor at a gallop, 172 bpm
def hunt():
    def gallop(*chords):              # four beats: one long, two short; the chord changes on given beats
        bar = []
        for i, p in enumerate(chords): bar += [(i * 4, 2, p, 0, 1), (i * 4 + 2, 1, 0 if p == 0 else p, 1, 0), (i * 4 + 3, 1, 0 if p == 0 else p, 1, 0)]
        return bar
    a = [gallop(0, 0, 0, 3), gallop(0, 0, 5, 3), gallop(0, 0, 0, 3), gallop(8, 8, 7, 7)]
    b = [gallop(8, 8, 8, 8), gallop(10, 10, 10, 10), gallop(0, 0, 0, 0), gallop(0, 0, 3, 1)]
    c = [[(0, 3, 0, 0, 1), (3, 3, 1, 0, 1), (6, 2, 0, 1, 0), (8, 3, 6, 0, 1), (11, 3, 5, 0, 1), (14, 2, 1, 0, 1)]] * 3 + [[(i, 1, i // 4, 1, 0) for i in range(16)]]
    song = a * 2 + b * 2 + c * 2 + a[:2] + b[2:] + b
    def beat(i):
        if 16 <= i < 24: return [0, 3, 6, 8, 11, 14], [4, 12], range(0, 16, 4), i % 2 == 0, i % 8 == 7
        return [0, 2, 3, 6, 7, 8, 10, 11, 14, 15], [4, 12], range(0, 16, 2), i % 4 == 0, i % 8 == 7
    def lead(top, s):
        # A tune over the second part and the end, two players a third apart.
        for start in (8, 12, 28):
            for q, d, m in ((0, 6, 77), (6, 2, 76), (8, 8, 74), (16, 6, 76), (22, 2, 77), (24, 8, 79), (32, 12, 81), (44, 4, 79), (48, 6, 77), (54, 2, 76), (56, 8, 73)):
                for off, p in ((0, .25), (-3 if m in (77, 81, 74) else -4, .75)):
                    x = tone(m + off, d * s * 1.05, .02, .06, 7, .8, .008, (0,)); pan(top, filt(np.tanh(x * 2.5), 350, 4200), (start * 16 + q) * s, .55, p)
    band("hunt", 172, 38, song, beat, lead)

# ------------------------------------------------------------------ siege: a slow machine in C sharp, 116 bpm
def siege():
    a = [(0, 3, 0, 0, 1), (3, 1, 0, 1, 0), (4, 1, 0, 1, 0), (6, 2, 0, 0, 1), (9, 1, 0, 1, 0), (10, 2, 3, 0, 1), (12, 1, 0, 1, 0), (13, 1, 0, 1, 0), (14, 2, 1, 0, 1)]
    a2 = a[:5] + [(10, 2, 6, 0, 1), (12, 4, 5, 0, 1)]
    b = [(0, 8, 0, 0, 1), (8, 6, 1, 0, 1), (14, 2, 0, 1, 0)]; b2 = [(0, 8, 8, 0, 1), (8, 8, 7, 0, 1)]
    c = [(x, 1, 0, 1, 0) for x in (0, 1, 3, 4, 6, 7, 9, 10, 12, 13)] + [(14, 1, 12, 0, 0), (15, 1, 13, 0, 0)]
    song = [a, a2] * 3 + [b, b2] * 2 + [c, c, c, a2] + [a, a2]
    def beat(i):
        if 6 <= i < 10: return [0, 6, 8, 11], [8], range(0, 16, 4), True, i == 9
        if 10 <= i < 14: return [0, 1, 3, 4, 6, 7, 9, 10, 12, 13], [4, 12], range(0, 16, 2), i == 10, i == 13
        return [0, 3, 6, 9, 10, 14], [4, 12], range(0, 16, 2), i % 4 == 0, i == 15
    def works(top, s):
        an = drum("anvil"); hiss = T(.5); hiss = filt(rng.normal(size=len(hiss)), 3000, 9000) * np.sin(np.pi * hiss / .5) ** 2
        for b in range(16):
            for x, p in ((4, .15), (11, .85)): pan(top, an, (b * 16 + x) * s, .30, p)
            if b % 2: pan(top, hiss, (b * 16 + 14) * s, .5, .5 + .4 * (-1) ** (b // 2))
        for b, ms in ((6, (61, 68, 73)), (7, (57, 64, 69)), (8, (61, 68, 73)), (9, (56, 63, 68))):
            for i, m in enumerate(ms): pan(top, filt(tone(m, 16 * s * 1.05, .12, .3, 12), 250, 4000, CHOIR), b * 16 * s, .35, .2 + .3 * i)
        for b in (10, 12):                 # an alarm, far off
            for i in range(4): pan(top, tone(80 if i % 2 else 79, 8 * s, .05, .1, 4, 1, .0, (0, 6)), (b * 16 + i * 8) * s, .22, .5)
    band("siege", 116, 37, song, beat, works)

# ------------------------------------------------------------------ titan: drums and choir for the giants, C minor, 88 bpm
def titan():
    bpm = 88; beat = 60 / bpm; bars = 16; n = int(round(bars * 4 * beat * R)); low, high = stereo(n), stereo(n)
    chords = [(48, 0), (48, 0), (44, 0), (43, 1), (48, 0), (51, 1), (49, 1), (43, 1)] * 2      # root, 0 minor / 1 major; 44 is played major
    for b, (r, major) in enumerate(chords):
        third = 4 if major or r == 44 else 3; at = b * 4 * beat; loud = .75 if b < 8 else 1.0
        for i, m in enumerate((r + 12, r + 12 + third, r + 19, r + 24)):
            pan(high, filt(tone(m, 4 * beat * 1.06, .10, .35, 14), 220, 4500, CHOIR), at, .42 * loud, .15 + .23 * i)
        for x in (0, 1.5, 3):                 # brass and basses together
            for m in (r - 12, r, r + 7): pan(low, np.tanh(2.2 * tone(m, beat * (1.4 if x < 3 else .95), .03, .15, 14, .9, .001)), at + x * beat, .5 * loud, .5)
        if b >= 8:                             # violins running over it
            for i in range(16):
                m = r + 24 + (0, third, 7, 12, 7, third, 0, third)[i % 8]; pan(high, tone(m, beat / 4 * .95, .01, .03, 9, 1, .0), at + i * beat / 4, .26, .7 if i % 2 else .3)
        for x, f, g in ((0, 58, 1.2), (.75, 74, .6), (1.5, 58, 1), (2, 66, .8), (2.5, 74, .6), (3, 58, 1), (3.5, 74, .7), (3.75, 82, .6)):
            if b >= 4 or x in (0, 1.5, 3): pan(low, drum("taiko", f), at + x * beat, 1.7 * g, .5 + (f - 66) / 60)
        if b % 4 == 0: pan(low, drum("crash"), at, .8, .5)
        if b % 8 == 7:
            for i in range(8): pan(low, drum("taiko", 90 - i * 4), at + (2 + i / 4) * beat, 1.1 + i * .08, .2 + i * .08)
    for start, notes in ((4, ((0, 3, 72), (3, 1, 74), (4, 3, 75), (7, 1, 77), (8, 4, 77), (12, 4, 74))), (12, ((0, 3, 79), (3, 1, 77), (4, 3, 75), (7, 1, 79), (8, 4, 80), (12, 4, 79)))):
        for x, d, m in notes: pan(high, filt(np.tanh(1.8 * tone(m - 12, d * beat * 1.03, .06, .15, 12, .9)), 150, 3500), (start * 4 + x) * beat, .75, .45)
    save("titan", *[l * .9 + h + .8 * reverb(l * .4 + h, 2.8, 4500) for l, h in zip(low, high)], 3)

# ------------------------------------------------------------------ lullaby: a music box in an empty street, D minor
def lullaby():
    beat = .95; bars = 16; n = int(round(bars * 3 * beat * R)); dry, soft = stereo(n), stereo(n)
    chords = [(38, 3), (38, 3), (34, 4), (33, 4), (38, 3), (41, 4), (43, 3), (33, 4)] * 2
    tune = [(0, 2, 74), (2, 1, 77), (3, 2, 76), (5, 1, 74), (6, 2, 70), (8, 1, 74), (9, 3, 73), (12, 2, 74), (14, 1, 81), (15, 2, 79), (17, 1, 77), (18, 2, 74), (20, 1, 70), (21, 3, 69)]
    for b, (r, third) in enumerate(chords):
        at = b * 3 * beat
        for i, m in enumerate((r + 12, r + 12 + third, r + 19)):
            pan(soft, tone(m, 3 * beat * 1.15, .9, 1.1, 5, 1.3), at, .30, .2 + .3 * i)
        pan(dry, piano(r, 4), at, .8, .45)
        for i, m in enumerate((r + 19, r + 24)): pan(dry, piano(m, 2.5), at + (i + 1) * beat + rng.uniform(0, .02), .28, .55)
    for again in (0, 24):
        for x, d, m in tune:
            if again and x in (5, 17): continue        # the box misses a tooth
            late = rng.uniform(0, .035); bent = -1 if again and x == 9 else 0
            pan(dry, bell(m + 12, 3.2, .8), (again + x) * beat + late, .5, .62)
            if again: pan(dry, bell(m + 24, 2, .5), (again + x) * beat + late + .015, .12, .3)
            if bent: pan(dry, bell(m + 11, 3, .8), (again + x) * beat + .06, .15, .7)
    wind = filt(rng.normal(size=n), 200, 800, [(430, .25, 9)]) * (.5 + .5 * np.sin(2 * np.pi * 2 * np.arange(n) / n)) ** 2
    save("lullaby", *[d + s + .25 * wind + 1.0 * reverb(d + .5 * s, 3.8, 3800) for d, s in zip(dry, soft)], 2)

# ------------------------------------------------------------------ wastes: footsteps of machines under a wide sky, E phrygian
def wastes():
    beat = 60 / 72; bars = 16; n = int(round(bars * 4 * beat * R)); dry, soft = stereo(n), stereo(n)
    line = [28, 28, 29, 28, 28, 33, 31, 29] * 2
    for b, r in enumerate(line):
        at = b * 4 * beat
        pan(soft, filt(np.tanh(2 * tone(r, 4 * beat * 1.1, .4, .6, 10, 1.0, .001)), 30, 500), at, .6, .5)
        for i, m in enumerate((r + 24, r + 31)): pan(soft, tone(m, 4 * beat * 1.2, 1.2, 1.3, 4, 1.4), at, .16, .25 + .5 * i)
        for x, g in ((0, 1), (2.5, .55)): pan(dry, drum("taiko", 50), at + x * beat, .8 * g, .5)
        for x in range(8):                      # a dry tick, never quite the same
            t = T(.05); pan(dry, filt(rng.normal(size=len(t)), 2500, 8000) * np.exp(-t * 90), at + x * beat / 2, .30 if x % 2 else .16, .3 + .4 * (x % 4) / 3)
        if b % 4 == 2: pan(dry, drum("anvil"), at + 3 * beat, .10, .85)
    # A plucked string, bent in the desert way: E F G sharp A B C D.
    for start, notes in ((2, ((0, 64), (1, 65), (1.5, 68), (2, 69), (4, 68), (5, 65), (6, 64))), (6, ((0, 71), (1.5, 72), (2, 71), (3, 69), (4, 68), (5.5, 65), (6, 64))), (10, ((0, 76), (1, 77), (1.5, 76), (2, 74), (3, 72), (4, 71), (6, 68))), (13, ((0, 69), (1, 68), (2, 65), (4, 64)))):
        for x, m in notes:
            pan(dry, string(hz(m), 2.6, False, 31 + m), (start * 4 + x) * beat + rng.uniform(0, .02), .34, .4); pan(dry, string(hz(m) * 1.003, 2.6, False, 90 + m), (start * 4 + x) * beat + .012, .22, .7)
    t = np.arange(n) / n; wind = filt(rng.normal(size=n), 150, 1200, [(600, .25, 10)]) * (.45 + .45 * np.sin(2 * np.pi * (3 * t + .2))) ** 2
    save("wastes", *[d + s * .8 + .35 * w + .8 * reverb(d + .3 * s, 3.2, 3500) for d, s, w in zip(dry, soft, (wind, np.roll(wind, R // 3)))], 2)

# ------------------------------------------------------------------ frost: glass and far voices, A minor with a raised fourth
def frost():
    bar = 4.5; bars = 12; n = int(round(bars * bar * R)); dry, soft = stereo(n), stereo(n)
    chords = [(45, 52, 60, 64), (41, 48, 57, 64), (50, 57, 60, 65), (40, 52, 56, 63), (45, 52, 59, 64), (43, 50, 59, 62)] * 2
    for b, ms in enumerate(chords):
        for i, m in enumerate(ms):
            x = tone(m, bar * 1.35, 1.6, 1.8, 6 if i else 4, 1.2); pan(soft, filt(x, 60, 3500, CHOIR if i > 1 else ()), b * bar, .30, .15 + .23 * i)
        order = (3, 1, 2, 3, 2) if b % 2 else (1, 2, 3, 2, 3)
        for i, k in enumerate(order): pan(dry, bell(ms[k] + 24, 3.5, .5), b * bar + i * bar / 6 + rng.uniform(0, .05), .20 - .02 * i, .15 + .7 * (i % 3) / 2)
    for start, notes in ((1, ((0, 76), (2.2, 75), (4.5, 72), (7, 71))), (5, ((0, 71), (2.2, 74), (4.5, 76), (8, 81))), (9, ((0, 80), (2.2, 77), (4.5, 76), (6.7, 72), (9, 71)))):
        for x, m in notes: pan(soft, tone(m, 3.4, .5, 1.3, 3, 1.5, .007, (-4, 5)), start * bar + x, .30, .5)     # one voice, humming
    t = np.arange(n) / n; wind = filt(rng.normal(size=n), 500, 3000, [(1100, .2, 10)]) * (.4 + .4 * np.sin(2 * np.pi * (4 * t + .1))) ** 2
    save("frost", *[d + s + .16 * w + 1.1 * reverb(d + .5 * s, 4.2, 5000) for d, s, w in zip(dry, soft, (wind, np.roll(wind, R // 2)))], 2)
if __name__ == "__main__":
    import sys
    for name in sys.argv[1:] or ["battle", "explore", "hunt", "siege", "titan", "lullaby", "wastes", "frost"]: globals()[name]()
