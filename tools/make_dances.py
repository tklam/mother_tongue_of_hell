"""Composes the 100 pieces of the quiet practice room: ten styles, ten pieces each, every one with its own key,
speed, chords, tune and players. They are made for studying to: bright keys, a steady beat, nothing that startles, a tune that stays in the
background over a bed that never stops, and everything above the bass swells and ebbs 16 times a second (the beta range). In
experiments (Woods et al. 2024, doi 10.1038/s42003-024-07026-3) music modulated like that helped people keep their attention on
a dull task; it is no wonder cure, and a medium depth is easier to listen to. Every bar holds a whole number of those
swells, so they fall in with the beat and the loops have no seam. Run: python3 tools/make_dances.py [first last] (needs numpy, ffmpeg)
Writes assets/music/dance/NN.ogg and data/dances.json (title and speed: the demons dance to the beat).
As in make_music.py the buffers are circles, so the loops have no seam."""
import numpy as np, os, subprocess, sys, tempfile, wave, json
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "music", "dance"); os.makedirs(OUT, exist_ok=True)
R = 32000
T = lambda d: np.arange(max(8, int(R * d))) / R
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
PULSE, DEPTH = 16, .55                # swells in a second, and how far down they go: 0 not at all, 1 to silence
noise = np.random.default_rng(7).normal(size=R * 4)
TITLES = {
    "waltz": ["Waltz of the Wet Umbrella", "Three Left Feet", "The Clockmaker's Daughter", "Candle Stubs", "Moths at the Window", "Attic Carousel", "The Polite Skeleton", "Sugar on the Gravestone", "Once Around the Well", "Goodnight, Gargoyle"],
    "lofi": ["Homework at Midnight", "Rain on the Tram", "Second Cup", "Library Card", "The Last Bus Home", "Pencil Shavings", "Cat on the Keyboard", "Soft Reboot", "Convenience Store Light", "Dog-Eared Page"],
    "bossa": ["Holiday in the Underworld", "Sandals for a Hound", "Lemon Ice", "The Lift Goes Down", "Beach Towel Seance", "Coconut Prophecy", "Slow Boat, No Ferryman", "Parasol", "Postcard from the Gate", "Warm Lava"],
    "synthwave": ["Neon Exorcism", "Highway 666, Exit 7", "Chrome Horns", "Midnight Checkpoint", "Laser Graveyard", "Afterglow District", "Turbo Requiem", "Cassette Ghost", "Violet Engine", "The Night Has Pixels"],
    "chip": ["Imp Side-Scroller", "Extra Life", "Boss Door, Locked", "Eight-Bit Bat", "Coins in the Crypt", "Press Start to Repent", "Warp Zone Blues", "Save Point", "Tiny Pitchfork", "High Score in Hades"],
    "jig": ["The Imp's Wedding", "Bones on the Table", "Hoofbeats", "The Crooked Mile", "Barrel and Broomstick", "Up the Chimney", "The Witch's New Boots", "Fair Day Below", "Lanterns on the Moor", "The Hound Stole My Hat"],
    "tango": ["A Rose for Legion", "Two Knives, One Rose", "The Widow's Fan", "Black Gloves", "Do Not Look Back", "The Jealous Brute", "Velvet Staircase", "Last Table by the Door", "The Duke of Ashes", "Cigar Box Heart"],
    "reggae": ["Easy, Brimstone", "Hammock over the Pit", "Slow Burn", "Sunday in Limbo", "No Hurry, Reaper", "Echo in the Catacomb", "Mango Moon", "Barefoot Titan", "Roots of the Dead Tree", "One Good Word"],
    "disco": ["Mirrorball Skull", "Platform Hooves", "Saturday Night Fright", "Get Down (All the Way Down)", "Glitter Pentagram", "Legion on the Floor", "Boogie of the Bones", "Hot Coals", "The Hustle of Souls", "Funky Familiar"],
    "swing": ["The Skeleton Key Club", "Gazer's Got Rhythm", "Top Hat, No Head", "Jitterbug Jaw", "Basement Big Band", "Spats and Spells", "Nine Lives and a Trumpet", "Cemetery Stomp", "Dance Hall of Dis", "One More for the Reaper"]}
STYLES = list(TITLES)
Q = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "M7": (0, 4, 7, 11), "m7": (0, 3, 7, 10), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "9": (0, 4, 10, 14), "M9": (0, 4, 11, 14), "m9": (0, 3, 10, 14), "h": (0, 3, 6, 10), "o": (0, 3, 6, 9)}
MAJOR, MINOR, DORIAN, MIXO, HARMONIC = (0, 2, 4, 5, 7, 9, 11), (0, 2, 3, 5, 7, 8, 10), (0, 2, 3, 5, 7, 9, 10), (0, 2, 4, 5, 7, 9, 10), (0, 2, 3, 5, 7, 8, 11)
def C(text):                             # "0 9m 5M7 7": semitones over the key, and the kind of chord
    out = []
    for w in text.split():
        i = 0
        while i < len(w) and w[i].isdigit() and int(w[:i + 1]) < 12: i += 1
        out.append((int(w[:i]), w[i:].lstrip(":")))
    return out

# ---------------------------------------------------------------- players
def fade(x, a=.004, r=.02):
    n, m = min(len(x) // 2, int(a * R) + 1), min(len(x) // 2, int(r * R) + 1); x = x.copy(); x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x
def filt(x, lo=None, hi=None, bumps=()):
    n = len(x); f = np.fft.rfftfreq(n, 1 / R); g = np.ones_like(f)
    if lo: g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4)
    if hi: g *= 1 / np.sqrt(1 + (f / hi) ** 6)
    for c, w, db in bumps: g *= 10 ** (db / 20 * np.exp(-.5 * (np.log2(np.maximum(f, 1) / c) / w) ** 2))
    return np.fft.irfft(np.fft.rfft(x) * g, n)
def harm(f, t, amps, cents=0, vib=0.0, rate=5.3):
    p = 2 * np.pi * f * 2 ** (cents / 1200) * t + (vib * f / rate * np.sin(2 * np.pi * rate * t) * np.minimum(1, t * 4) if vib else 0)
    return sum(a * np.sin(h * p + h * .7) for h, a in enumerate(amps, 1) if a and f * h < 13000)
def ep(m, d):
    t = T(d + .25); f = hz(m); return fade(np.sin(2 * np.pi * f * t + 1.4 * np.exp(-t * 5) * np.sin(2 * np.pi * f * t) + .25 * np.exp(-t * 22) * np.sin(2 * np.pi * f * 14 * t if f * 14 < 14000 else 0 * t)) * np.exp(-t * 1.7) * (1 + .12 * np.sin(2 * np.pi * 4.6 * t)), .003, .22)
def piano(m, d):
    t = T(d + .3); f = hz(m); return fade(sum(np.sin(2 * np.pi * f * h * (1 + .0003 * h * h) * t) / h ** 1.35 * np.exp(-t * (.9 + .5 * h) * (f / 260) ** .4) for h in range(1, 12) if f * h < 12000), .002, .28)
def box(m, d):
    t = T(2.4); f = hz(m); return fade(sum(np.sin(2 * np.pi * f * r * t) * np.exp(-t * k) * g for r, k, g in ((1, 2, 1), (2, 3, .4), (3.01, 5, .28), (5.43, 9, .16)) if f * r < 14000), .002, .3)
def nylon(m, d):
    t = T(d + .3); f = hz(m); return fade(sum(np.sin(np.pi * k * .22) / k * np.sin(2 * np.pi * f * k * t + k) * np.exp(-t * (1.8 + 1.1 * k)) for k in range(1, 14) if f * k < 9000) * 1.6, .002, .2)
def square(m, d): t = T(d); return fade(harm(hz(m), t, [1 / h if h % 2 else 0 for h in range(1, 16)], 0, .004) * (.55 + .45 * np.exp(-t * 9)), .002, .03)
def pulse(m, d): t = T(d); return fade(harm(hz(m), t, [np.sin(np.pi * h * .25) / h * 1.5 for h in range(1, 18)], 0, .005) * (.5 + .5 * np.exp(-t * 7)), .002, .03)
def tri(m, d): t = T(d); return fade(harm(hz(m), t, [(-1) ** (h // 2) / h ** 2 if h % 2 else 0 for h in range(1, 10)]), .002, .02) * 1.3
def saw(m, d): t = T(d + .08); return fade(sum(harm(hz(m), t, [1 / h ** 1.15 for h in range(1, 16)], c, .005) for c in (-8, 7)) * .5 * (.6 + .4 * np.exp(-t * 5)), .01, .12)
def pad(m, d): t = T(d + .5); return fade(sum(harm(hz(m), t, [1 / h ** 1.7 for h in range(1, 8)], c) for c in (-9, 0, 8)) / 3, .35, .55)
def strings(m, d): t = T(d + .12); return fade(sum(harm(hz(m), t, [1 / h ** 1.05 for h in range(1, 13)], c, .005, 5 + c / 30) for c in (-8, 0, 7)) / 3, .05, .14)
def reed(m, d): t = T(d + .05); return fade(sum(harm(hz(m), t, [1, .7, .55, .5, .35, .3, .2, .16, .1, .08], c, .003) for c in (-6, 7)) * .42 * (1 + .08 * np.sin(2 * np.pi * 6 * t)), .025, .06)
def whistle(m, d): t = T(d + .02); return fade(harm(hz(m), t, [1, .18, .07], 0, .006, 5.6) + .03 * filt(noise[:len(t)], hz(m) * .8, hz(m) * 1.6), .018, .04)
def fiddle(m, d): t = T(d + .03); return fade(filt(harm(hz(m), t, [1 / h ** .9 for h in range(1, 14)], 0, .007, 5.8), 200, 6000, [(1100, .4, 4), (2800, .4, 4)]), .03, .05) * .7
def horn(m, d): t = T(d + .03); x = harm(hz(m), t, [1 / h ** .7 for h in range(1, 14)], 0, .006, 5.2); return fade(filt(x, 350, 4200, [(1500, .5, 7)]), .02, .05) * .5
def clarinet(m, d): t = T(d + .03); return fade(harm(hz(m), t, [1, .05, .5, .06, .28, .05, .16, .03, .08], 0, .005), .025, .05) * .8
def organ(m, d): t = T(d); return fade(harm(hz(m), t, [1, .7, .5, .3, 0, .2, 0, .12]) * .5, .004, .03)
def upright(m, d): t = T(d + .1); f = hz(m); return fade(np.tanh(1.4 * sum(np.sin(2 * np.pi * f * h * t) / h ** 1.25 * np.exp(-t * (2.2 + .8 * h)) for h in range(1, 9))), .003, .09)
def fat(m, d): t = T(d); return fade(filt(np.tanh(2 * harm(hz(m), t, [1 / h for h in range(1, 14)])), None, 700) * (.55 + .45 * np.exp(-t * 8)), .003, .03)
def sub(m, d): t = T(d); return fade(np.tanh(1.5 * np.sin(2 * np.pi * hz(m) * t) + .15 * np.sin(4 * np.pi * hz(m) * t)), .006, .05)
def drum(k):
    if k == "kick": t = T(.26); return fade(np.sin(2 * np.pi * np.cumsum(50 + 95 * np.exp(-t * 42)) / R) * np.exp(-t * 13))
    if k == "thud": t = T(.3); return fade(np.sin(2 * np.pi * np.cumsum(46 + 40 * np.exp(-t * 30)) / R) * np.exp(-t * 11), .004)
    if k == "snare": t = T(.2); return fade(.6 * filt(noise[:len(t)], 1200, 8000) * np.exp(-t * 22) + .5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 26))
    if k == "brush": t = T(.22); return fade(filt(noise[9000:9000 + len(t)], 1800, 7000) * np.exp(-t * 17), .012) * .6
    if k == "clap": t = T(.22); return fade(filt(noise[4000:4000 + len(t)], 900, 5000, [(1500, .5, 6)]) * (np.exp(-t * 22) * .5 + sum(np.exp(-np.abs(t - s) * 350) for s in (.004, .014, .025)) * .6)) * .55
    if k == "rim": t = T(.06); return fade((np.sin(2 * np.pi * 1700 * t) + .6 * np.sin(2 * np.pi * 820 * t)) * np.exp(-t * 80), .001) * .7
    if k == "hat": t = T(.05); return fade(filt(noise[:len(t)], 7000) * np.exp(-t * 85), .001)
    if k == "open": t = T(.22); return fade(filt(noise[:len(t)], 6500) * np.exp(-t * 15), .001)
    if k == "shaker": t = T(.09); return fade(filt(noise[2000:2000 + len(t)], 5000, 11000) * np.sin(np.pi * t / .09) ** 2)
    if k == "ride": t = T(.5); return fade((.5 * filt(noise[:len(t)], 6000) + .3 * sum(np.sin(2 * np.pi * f * t) for f in (3120, 4370, 5810))) * np.exp(-t * 8), .001, .1) * .6
    if k in ("conga", "bongo"): f = 190 if k == "conga" else 330; t = T(.2); return fade(np.sin(2 * np.pi * np.cumsum(f + f * .25 * np.exp(-t * 60)) / R) * np.exp(-t * 17), .001)
    if k == "tick": t = T(.03); return fade(np.sin(2 * np.pi * 2600 * t) * np.exp(-t * 160), .001)
    if k == "zap": t = T(.09); return fade(np.sign(np.sin(2 * np.pi * np.cumsum(140 + 700 * np.exp(-t * 50)) / R)) * np.exp(-t * 30)) * .5
    if k == "frame": t = T(.3); return fade(np.sin(2 * np.pi * np.cumsum(88 + 40 * np.exp(-t * 40)) / R) * np.exp(-t * 13) + .15 * filt(noise[:len(t)], 800, 3000) * np.exp(-t * 60))

class Song:
    def __init__(s, bpm, per_bar, bars, swing=0.0):
        swells = round(per_bar * 60 / bpm * PULSE); s.bpm, s.per, s.bars, s.swing = per_bar * 60 * PULSE / swells, per_bar, bars, swing; s.n = bars * swells * R // PULSE; s.dry = np.zeros((2, s.n)); s.wet = np.zeros((2, s.n)); s.cache = {}
    def at(s, beat):                     # late off-beats for the swinging styles
        whole, part = divmod(beat, 1); part = part * (1 + s.swing) if part <= .5 else .5 * (1 + s.swing) + (part - .5) * (1 - s.swing)
        return (whole + part) * 60 / s.bpm
    def put(s, x, beat, gain, pan=.5, send=.2):
        i = int(s.at(beat) * R) % s.n; x = x[:s.n]; k = min(len(x), s.n - i)
        for c, g in enumerate((np.cos(pan * np.pi / 2), np.sin(pan * np.pi / 2))):
            for buf, w in ((s.dry[c], gain * g), (s.wet[c], gain * g * send)):
                buf[i:i + k] += x[:k] * w
                if k < len(x): buf[:len(x) - k] += x[k:] * w
    def play(s, who, m, beat, long, gain, pan=.5, send=.2):
        key = (who.__name__, m, round(long, 3))
        if key not in s.cache: s.cache[key] = who(m, long * 60 / s.bpm)
        s.put(s.cache[key], beat, gain, pan, send)
    def hit(s, k, beat, gain, pan=.5, send=.08):
        k, gain = {"kick": "thud", "snare": "brush", "zap": "thud"}.get(k, k), gain * {"kick": .8, "snare": .7, "clap": .45, "open": .5, "hat": .6, "zap": .9, "ride": .6, "rim": .6}.get(k, .85)
        if k not in s.cache: s.cache[k] = drum(k)
        s.put(s.cache[k], beat, gain, pan, send)
    def save(s, path, room, bright):
        g = np.random.default_rng(3); n = min(int(R * room), s.n); out = []
        for c in (0, 1):
            ir = np.zeros(s.n); ir[:n] = g.normal(size=n) * np.exp(-6.9 * np.arange(n) / n); ir = filt(ir, 200, bright); ir /= np.sqrt((ir ** 2).sum())
            out.append(s.dry[c] + np.fft.irfft(np.fft.rfft(s.wet[c]) * np.fft.rfft(ir), s.n))
        swell = 1 - DEPTH * (.5 - .5 * np.cos(2 * np.pi * PULSE * np.arange(s.n) / R))
        for c in (0, 1): high = filt(out[c], 180); out[c] = out[c] - high + high * swell
        x = np.stack(out, 1); x -= x.mean(0); x = x / np.sqrt((x ** 2).mean()) * .12; x = np.tanh(x * 1.1); x *= min(1, .93 / np.abs(x).max())
        w = tempfile.mktemp(suffix=".wav")
        with wave.open(w, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((x * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-b:a", "64k", path], check=True); os.remove(w)

# ---------------------------------------------------------------- tunes
def near(p, options): return min(options, key=lambda q: (abs(q - p), q))
def tones(root, kind, lo, hi): return [p for p in range(lo, hi + 1) if (p - root) % 12 in [q % 12 for q in Q[kind]]]
def tune(g, key, scale, chords, per, cells, lo, hi, start=None):
    """Eight bars like a song: a motif, its answer, the motif again on other chords, and an ending that rests."""
    steps = [p for p in range(lo - 5, hi + 6) if (p - key) % 12 in scale]
    r1, r2, r3 = (cells[i] for i in g.choice(len(cells), 3, replace=len(cells) < 3)); last = [(0, per * .75)]
    plan = [r1, r2, r1, r3, r1, r2, r3, last] if g.random() < .6 else [r1, r1, r2, r3, r1, r1, r2, last]
    shapes = {}; out = []; p = start or (lo + hi) // 2 + int(g.integers(-2, 3)); keep = []
    for b, cell in enumerate(plan):
        root, kind = chords[b % len(chords)]; good = tones(key + root, kind, lo, hi)
        name = (id(cell), b % 2) if b < 6 else (id(cell), "end")
        if name not in shapes: shapes[name] = [int(g.choice([-3, -2, -1, -1, 1, 1, 2, 3, 0], p=[.05, .12, .2, .1, .1, .2, .12, .05, .06])) for _ in cell]
        for i, (at, long) in enumerate(cell):
            want = near(p, steps); want = steps[int(np.clip(steps.index(want) + shapes[name][i], 0, len(steps) - 1))]
            if want > hi: want -= 5
            if want < lo: want += 5
            strong = at % 1 == 0 and (at == 0 or long >= 1) or cell is last
            p = near(want, good) if strong else near(want, steps)
            if len(keep) > 1 and keep[-1] == keep[-2] == p: p = near(p + int(g.choice([-3, 3])), good if strong else steps)
            keep.append(p); out.append((b * per + at, long, p))
    return out

# ---------------------------------------------------------------- the ten styles. Each fills a song, bar by bar
CELLS4 = [[(0, 1), (1, .5), (1.5, .5), (2, 2)], [(0, 1.5), (1.5, .5), (2, 1), (3, 1)], [(0, .5), (.5, .5), (1, 1), (2, .5), (2.5, 1.5)], [(.5, .5), (1, 1), (2, 1), (3, .5), (3.5, .5)], [(0, 2), (2, .5), (2.5, .5), (3, 1)], [(0, .75), (.75, .75), (1.5, .5), (2, 1.5)], [(1, .5), (1.5, .5), (2, .5), (2.5, .5), (3, 1)]]
def compose(style, k):
    g = np.random.default_rng(1000 * STYLES.index(style) + k + 40017); pick = lambda a: a[int(g.integers(len(a)))]
    key = 48 + [0, 7, 2, 9, 5, 10, 3, 8, 1, 6][(k * 3 + STYLES.index(style)) % 10] ; key -= 12 if key > 54 else 0      # C3 and around it
    def base(root, low=33):
        p = key + root
        while p >= low + 12: p -= 12
        while p < low: p += 12
        return p
    def voicing(root, kind, lo=52):      # close together, around the middle of the keyboard
        return sorted(near(lo + 6, [p for p in range(lo, lo + 13) if (p - key - root - q) % 12 == 0]) for q in Q[kind])
    def melody(s, tunes, who, gain, pan, send, first=0):
        for part, notes, player, up in tunes:
            for i, (at, long, p) in enumerate(notes):
                if at % 1 and (i * 7 + k) % 5 < 2 or at // s.per % 8 == 3 and at % s.per >= s.per / 2: continue        # room to think
                s.play(player or who, p + up - (12 if p + up > 79 else 0), first + part * 8 * s.per + at, long * .95, gain * .62, pan, min(.6, send + .12))
    def song(bpm, per, swing, prog_a, prog_b, scale, cells, lo, hi, bars=None):
        bars = bars or (16 if bpm / per < 22 else 24); a, b = C(prog_a), C(prog_b); s = Song(bpm, per, bars, swing)
        ta = tune(g, key, scale, a, per, cells, lo, hi); tb = tune(g, key, scale, b, per, cells, lo + 2, hi + 2)
        return s, ([a, b] if bars == 16 else [a, b, a]), ta, tb
    def bars(s, parts): return [(i, i * s.per, *parts[i // 8][i % 8]) for i in range(s.bars)]
    minor = k % 5 == 3; lead_two = lambda x, y: (x, y) if k % 4 < 2 else (y, x)

    def bed(s, parts):
        """Under everything: a warm chord, a figure that rolls on and on, and a breath of air to carry the swells."""
        who = [ep, nylon, box, piano][(k + STYLES.index(style)) % 4]; order = [[0, 2, 1, 2, 3, 2, 1, 2], [0, 1, 2, 3, 2, 1, 2, 1], [2, 1, 0, 1, 2, 3, 2, 1]][k % 3]; quick = 2 if s.per == 6 else .5
        for i, at, r, q in bars(s, parts):
            v = voicing(r, q, 55); v = v + [v[0] + 12]
            for j, m in enumerate(v[:4]): s.play(pad, m, at, s.per, .15, .3 + .13 * j, .4)
            for x in range(int(s.per / quick)): s.play(who, v[order[x % 8] % len(v)] + 12, at + x * quick, quick * 1.8, (.10 if who is box else .15) * (1.15 if x % 2 == 0 else .9), .5 + .3 * np.sin(2 * np.pi * (i * s.per + x * quick) / (s.per * 8)), .35)
        g2 = np.random.default_rng(k); f = np.fft.rfftfreq(s.n, 1 / R); air = np.fft.irfft(np.fft.rfft(g2.normal(size=s.n)) / np.sqrt(np.maximum(f, 40)), s.n); air = filt(air, 400, 5000); s.dry += .035 * air / air.std()

    if style == "waltz":
        prog = pick(["0m 8 3 10 0m 5m 7 0m", "0m 5m 10 3 8 5m 7 0m", "0m 7 0m 3 5m 0m 7 0m"]) if minor else pick(["0 9m 2m 7 0 4m 5 7", "0 5 0 7 9m 5 7 0", "0 4m 5 0 2m 7 5 0"])
        two = pick(["8 10 3 0m 5m 0m 7 0m", "3 10 8 7 3 10 7 0m"]) if minor else pick(["5 7 4m 9m 2m 7 0 0", "9m 4m 5 0 5 0 2m 7"])
        cells = [[(0, 1), (1, 1), (2, 1)], [(0, 2), (2, 1)], [(0, 1.5), (1.5, .5), (2, 1)], [(0, 1), (1, .5), (1.5, .5), (2, 1)], [(0, 2.5), (2.5, .5)]]
        s, parts, ta, tb = song(92 + k * 5, 3, 0, prog, two, HARMONIC if minor else MAJOR, cells, 65, 82); who, other = lead_two(box, pick([strings, clarinet, piano]))
        for i, at, r, q in bars(s, parts):
            s.play(upright, base(r), at, 1.6, .55, .5, .15)
            for x in (1, 2):
                for m in voicing(r, q): s.play(piano if k % 3 else nylon, m, at + x, .6, .15, .4, .3)
            if i >= 8:
                for m in voicing(r, q)[:2]: s.play(pad, m + 12, at, 3, .10, .65, .4)
            s.hit("thud", at, .35); s.hit("brush", at + 1, .18, .6); s.hit("brush", at + 2, .14, .4)
        melody(s, [(0, ta, None, 0), (1, tb, other, 0), (2, ta, None, 12 if who is box else 0)][:s.bars // 8], who, .42, .55, .45); room = (2.2, 5000)
    elif style == "lofi":
        prog = pick(["2m9 7:9 0M9 9m7", "0M9 9m9 2m9 7:9", "5M9 4m7 2m9 0M9", "9m9 2m9 5M9 4m7", "5M9 7:9 4m7 9m9"]); prog = prog + " " + prog; two = pick(["5M9 4m7 9m9 9m7 2m9 7:9 0M9 0M9", "9m9 7:9 5M9 5M9 2m9 4m7 5M9 7:9"])
        s, parts, ta, tb = song(72 + k * 2, 4, .18 + .02 * (k % 4), prog, two, MAJOR, CELLS4, 64, 79, 16); who = pick([ep, nylon, clarinet]); 
        for i, at, r, q in bars(s, parts):
            v = voicing(r, q, 53)
            for x, d, a in ((0, 1.6, 1), (pick([1.5, 2.5]), 1.2, .75)):
                for j, m in enumerate(v): s.play(ep, m, at + x + j * .02, d, .17 * a, .42 + .05 * j, .25)
            for x, d in ((0, 1.4), (1.5, .4), (2.5, 1.2)): s.play(sub, base(r, 31), at + x, d, .42, .5, 0)
            for x in (0, 2.5) if i % 2 else (0, 1.75, 2.5): s.hit("thud", at + x, .75)
            for x in (1, 3): s.hit("brush" if k % 2 else "snare", at + x, .34, .52, .2)
            for x in range(8): s.hit("hat", at + x / 2, .10 if x % 2 else .16, .6)
        for i in range(260): s.put(np.array([1, -.6, .3, 0, 0, 0, 0, 0]) * g.uniform(.01, .05), g.uniform(0, s.bars * 4), 1, g.random(), 0)      # dust on the record
        melody(s, [(0, ta, None, 0), (1, tb, pick([ep, whistle, clarinet]), 0)], who, .33, .56, .4); room = (1.6, 3500)
    elif style == "bossa":
        prog = pick(["0M7 0M7 2:7 2:7 2m7 7:7 0M7 7:7", "0M7 9m7 2m7 7:7 4m7 9:7 2m7 7:7", "0m7 0m7 5m7 5m7 2h 7:7 0m7 0m7"]) ; prog = prog if minor or not prog.startswith("0m") else "0M7 5M7 4m7 9:7 2m7 7:7 0M7 0M7"; dark = prog.startswith("0m"); two = "3M7 8:7 2h 7:7 0m7 5m7 2h 7:7" if dark else pick(["5M7 5m6 4m7 9:7 2m7 7:7 0M7 0M7", "9m7 2:7 2m7 7:7 5M7 5m6 0M7 7:7"])
        s, parts, ta, tb = song(100 + k * 3, 4, 0, prog, two, MINOR if dark else MAJOR, CELLS4 + [[(0, 1.5), (1.5, 1.5), (3, 1)], [(.5, 1), (1.5, 1), (2.5, 1.5)]], 64, 80); who = pick([whistle, clarinet, nylon, ep]); 
        for i, at, r, q in bars(s, parts):
            b = base(r)
            for x, d, m in ((0, 1.4, b), (1.5, .5, b), (2, 1.4, b + 7 if q[:1] != "h" else b + 6), (3.5, .5, b + 7 if q[:1] != "h" else b + 6)): s.play(upright, m, at + x, d, .5, .5, .08)
            for x in ((0, 1.5, 3) if i % 2 == 0 else (1, 2.5)):
                for j, m in enumerate(voicing(r, q, 54)): s.play(nylon, m, at + x + j * .012, .8, .24, .36, .2)
            for x in ((0, 1.5, 3) if i % 2 == 0 else (1, 2)): s.hit("rim", at + x, .22, .65, .2)
            for x in range(8): s.hit("shaker", at + x / 2, .20 if x % 2 == 0 else .12, .3)
            for x in (0, 1.5, 2, 3.5): s.hit("thud", at + x, .3)
        melody(s, [(0, ta, None, 0), (1, tb, pick([strings, ep, whistle]), 0), (2, ta, None, 0)][:s.bars // 8], who, .36, .58, .35); room = (1.4, 5000)
    elif style == "synthwave":
        prog = pick(["0m 0m 8 8 3 3 10 10", "0m 10 8 10 0m 10 3 3", "0m 8 3 10 0m 8 10 10", "5m 5m 0m 0m 8 8 10 10"]) if minor else pick(["0 0 7 7 9m 9m 5 5", "5 7 0 9m 5 7 0 0", "0 7 5 5 9m 7 5 5"]); two = pick(["8 8 10 10 0m 0m 3 3", "3 10 0m 8 3 10 8 10"]) if minor else pick(["5 5 7 7 9m 9m 0 0", "9m 5 0 7 9m 5 7 7"])
        s, parts, ta, tb = song(96 + k * 3, 4, 0, prog, two, MINOR if minor else MAJOR, CELLS4, 65, 82); who = pick([saw, pulse])
        for i, at, r, q in bars(s, parts):
            b = base(r, 31); v = voicing(r, q, 55)
            for x in range(8): s.play(fat, b + (12 if k % 3 == 0 and x % 4 == 3 else 0), at + x / 2, .42, .36, .5, 0)
            for m in v: s.play(pad, m, at, 4, .17, .3 + .06 * (m % 7), .4)
            order = [0, 1, 2, 3, 2, 1, 2, 3] if k % 2 else [3, 2, 1, 0, 1, 2, 3, 2]
            for x in range(16 if i >= 8 else 8): s.play(pulse, (v + [v[0] + 12])[order[x % 8]] + 12, at + x * (.25 if i >= 8 else .5), .22, .085, .8 if x % 2 else .2, .4)
            for x in range(4): s.hit("kick", at + x, .7)
            for x in (1, 3): s.hit("snare", at + x, .5, .5, .5)
            for x in range(4): s.hit("hat", at + x + .5, .2, .6)
        melody(s, [(0, ta, None, 0), (1, tb, None, 0), (2, ta, saw, 0)], who, .27, .5, .5); room = (2.4, 6000)
    elif style == "chip":
        prog = pick(["0m 8 10 0m 0m 8 10 7", "0m 0m 10 10 8 8 7 7", "0m 3 10 5 0m 3 8 10"]) if minor else pick(["0 7 9m 5 0 7 5 7", "0 0 5 5 7 7 0 7", "0 9m 5 7 0 9m 2m 7"]); two = pick(["8 10 0m 0m 8 10 3 7", "5m 0m 5m 0m 8 3 10 7"]) if minor else pick(["5 7 4m 9m 5 7 0 0", "9m 5 0 7 9m 5 7 7"])
        cells = CELLS4 + [[(i / 2, .5) for i in range(8)], [(0, .5), (.5, .25), (.75, .25), (1, .5), (1.5, .5), (2, 1), (3, 1)]]
        s, parts, ta, tb = song(104 + k * 3, 4, 0, prog, two, HARMONIC if minor else MAJOR, cells, 69, 88); who, other = lead_two(square, pulse)
        for i, at, r, q in bars(s, parts):
            b = base(r, 36); v = voicing(r, q, 60)
            for x in range(8): s.play(tri, b + (12 if x % 2 else 0) if k % 2 else b + (0, 0, 7, 0, 12, 0, 7, 12)[x], at + x / 2, .42, .5, .5, 0)
            for x in range(16): s.play(pulse, v[x % len(v)] + (12 if x % 8 > 5 else 0), at + x / 4, .2, .10, .3, .05)
            for x in (0, 2) if i % 2 else (0, 1.5, 2): s.hit("zap", at + x, .45)
            for x in (1, 3): s.hit("snare", at + x, .35)
            for x in range(8): s.hit("hat", at + x / 2, .16, .65)
        melody(s, [(0, ta, None, 0), (1, tb, other, 0), (2, ta, None, 0)], who, .25, .55, .12)
        melody(s, [(2, ta, None, 0)], other, .08, .8, .1, .5); room = (.6, 5000)
    elif style == "jig":
        # Six quick notes to the bar: two beats of three. Counted here in thirds of a beat.
        prog = pick(["0m 0m 10 10 0m 0m 10 0m", "0m 10 0m 7m 0m 10 7m 0m"]) if minor else pick(["0 0 5 7 0 0 7 0", "0 5 0 7 0 5 7 0", "0 0 10 10 0 0 10 0"]); mix = "10" in prog.split() and not minor
        two = pick(["3 10 0m 0m 3 10 7m 0m", "0m 0m 3 3 10 10 7m 0m"]) if minor else (pick(["0 10 0 10 5 0 10 0"]) if mix else pick(["5 0 5 7 0 5 7 0", "9m 9m 5 7 0 5 7 0"]))
        cells = [[(i, 1) for i in range(6)], [(0, 2), (2, 1), (3, 2), (5, 1)], [(0, 1), (1, 1), (2, 1), (3, 2), (5, 1)], [(0, 2), (2, 1), (3, 1), (4, 1), (5, 1)], [(0, 1), (1, 1), (2, 1), (3, 3)]]
        s, parts, ta, tb = song(264 + k * 9, 6, 0, prog, two, DORIAN if minor else (MIXO if mix else MAJOR), cells, 67, 86, 32); parts = [C(prog), C(prog), C(two), C(two)]; who, other = lead_two(whistle, fiddle)
        for i, at, r, q in bars(s, parts):
            v = voicing(r, q, 55); b = base(r, 36)
            for x, m in ((0, b), (3, b + 7)): s.play(nylon, m, at + x, 2.4, .42, .4, .15)
            for x, a in ((0, .8), (2, .45), (3, .7), (5, .5)):
                for j, m in enumerate(v): s.play(nylon, m, at + x + j * .04, .9, .16 * a, .62, .15)
            if i >= 8:
                for x, a in ((0, .55), (2, .25), (3, .42), (4, .18), (5, .28)): s.hit("frame", at + x, a, .5, .15)
            if i >= 16:
                for m in (b + 12, b + 19): s.play(reed, m, at, 6, .06, .5, .2)
        melody(s, [(0, ta, None, 0), (1, ta, other, 0), (2, tb, None, 0), (3, tb, other, 0)], who, .33, .5, .3); melody(s, [(3, tb, None, 0)], who, .16, .7, .3); room = (1.5, 6000)
    elif style == "tango":
        prog = pick(["0m 0m 5m 5m 7:7 7:7 0m 7:7", "0m 5m 0m 7:7 0m 8 7:7 0m", "0m 7:7 7:7 0m 5m 0m 7:7 0m"]) if minor else pick(["0 0 7:7 7:7 2m 7:7 0 0", "0 9:7 2m 7:7 0 5 7:7 0", "0:6 0:6 2m7 7:7 2m7 7:7 0:6 0:6"]); two = pick(["3 3 10:7 10:7 8 5m 7:7 7:7", "5m 5m 0m 0m 2h 7:7 0m 7:7"]) if minor else pick(["5 5 0 0 9:7 2m 7:7 7:7", "9m 9m 2m 2m 5 0 7:7 0"])
        cells = CELLS4 + [[(0, .75), (.75, .25), (1, 1), (2, .75), (2.75, .25), (3, 1)], [(0, .5), (.5, .5), (1, .5), (1.5, .5), (2, 2)]]
        s, parts, ta, tb = song(96 + k * 3, 4, 0, prog, two, HARMONIC if minor else MAJOR, cells, 62, 81); who, other = lead_two(reed, fiddle)
        for i, at, r, q in bars(s, parts):
            b = base(r); v = voicing(r, q, 55)
            beats = ((0, 1), (1.5, .7), (2, .8), (3, .8)) if k % 2 == 0 or i % 4 == 3 else ((0, 1), (1, .7), (2, .85), (3, .7))
            for x, a in beats:
                s.play(upright, b if x in (0, 1.5) else b + 7 if q != "h" else b + 6, at + x, .5, .5 * a, .5, .1)
                for m in v: s.play(piano, m, at + x, .28, .16 * a, .38, .2)
                s.hit("thud", at + x, .32 * a)
            if i % 2: s.hit("rim", at + 3.5, .14, .6, .2)
            if i % 4 == 3:
                for j in range(4): s.play(strings, v[j % len(v)] + 12, at + 3 + j / 4, .2, .14, .7, .3)
            if i >= 8: s.play(strings, v[-1], at, 4, .16, .72, .35)
        melody(s, [(0, ta, None, 0), (1, tb, other, 0), (2, ta, None, 0)], who, .33, .5, .3); melody(s, [(2, ta, None, 0)], other, .14, .75, .35); room = (1.6, 5000)
    elif style == "reggae":
        prog = pick(["0 0 5 5 0 0 7 5", "0 9m 5 7 0 9m 5 7", "0 5 0 5 9m 7 5 5"]) if not minor else pick(["0m 0m 10 10 0m 0m 5m 7m", "0m 5m 0m 5m 8 10 0m 0m"]); two = pick(["5 5 0 0 5 5 7 7", "9m 9m 5 5 9m 9m 7 7"]) if not minor else "8 8 0m 0m 8 10 0m 0m"
        s, parts, ta, tb = song(118 + k * 3, 4, .12, prog, two, MINOR if minor else MAJOR, CELLS4, 62, 78); who = pick([reed, horn, ep, whistle])
        line = pick([((0, 1.4, 0), (1.5, .5, 7), (2, 1, 12), (3, .9, 7)), ((0, .9, 0), (1, .5, 0), (2, .5, 7), (2.5, .5, 9 if not minor else 10), (3, .9, 7)), ((1, .5, 0), (1.5, .5, 0), (2, .9, 4 if not minor else 3), (3, .9, 7))])
        for i, at, r, q in bars(s, parts):
            b = base(r, 31); v = voicing(r, q, 57); third = 3 if q.startswith("m") else 4
            for x, d, m in line: s.play(sub, b + (third if m in (3, 4) else m), at + x, d, .55, .5, 0)
            for x in (1, 3):
                for m in v: s.play(organ, m, at + x, .28, .15, .34, .25)
            for x in (1, 1.5, 3, 3.5):
                for m in v[:2]: s.play(organ, m + 12, at + x, .16, .06, .7, .3)
            s.hit("thud", at + 2, .8); s.hit("rim", at + 2, .4, .5, .5)
            for x in range(8): s.hit("hat", at + x / 2, .14 if x % 2 else .2, .62)
            if i % 4 == 3: s.hit("conga", at + 3, .3, .3, .5); s.hit("bongo", at + 3.5, .3, .35, .6)
        melody(s, [(0, ta, None, 0), (1, tb, pick([ep, whistle, horn]), 0), (2, ta, None, 0)], who, .32, .55, .5); room = (2.2, 3500)
    elif style == "disco":
        prog = pick(["0m7 0m7 5m7 5m7 10:7 10:7 3M7 7:7", "0m7 5m7 10:7 3M7 8M7 2h 7:7 0m7", "0m7 0m7 3M7 3M7 5m7 5m7 7m7 7:7", "0m7 10 8M7 7:7 0m7 10 8M7 7:7"]) if minor else pick(["0M7 9m7 2m7 7:7 0M7 9m7 5M7 7:7", "5M7 7:7 4m7 9m7 5M7 7:7 0M7 0M7", "0M7 0M7 5M7 5M7 2m7 7:7 0M7 0M7"]); two = pick(["8M7 10 0m7 0m7 8M7 10 3 7:7", "5m7 5m7 0m7 0m7 8M7 8M7 7:7 7:7"]) if minor else pick(["5M7 5M7 4m7 9m7 2m7 7:7 0M7 0M7", "9m7 9m7 5M7 5M7 2m7 2m7 7:7 7:7"])
        s, parts, ta, tb = song(108 + k * 2, 4, 0, prog, two, MINOR if minor else MAJOR, CELLS4 + [[(0, .5), (.75, .75), (1.5, .5), (2, .5), (2.75, .25), (3, 1)]], 64, 81); who = pick([strings, horn, whistle])
        for i, at, r, q in bars(s, parts):
            b = base(r, 31); v = voicing(r, q, 58)
            for x in range(8): s.play(fat, b + (12 if x % 2 else 0), at + x / 2, .36, .40, .5, 0)
            for x in ((.5, 1.25, 1.75, 2.5, 3.25) if k % 2 else (.5, .75, 1.5, 2.25, 2.5, 3.5)):
                for m in v[1:]: s.play(nylon, m + 12, at + x, .14, .12, .28, .1)
            if i % 2 == 0:
                for m in v: s.play(strings, m, at, 7.6 if i % 2 == 0 and parts[i // 8][i % 8] == parts[i // 8][(i + 1) % 8] else 3.8, .10, .68, .35)
            for x in range(4): s.hit("kick", at + x, .75); s.hit("open", at + x + .5, .16, .6); s.hit("hat", at + x, .14, .6); s.hit("hat", at + x + .25, .08, .6)
            for x in (1, 3): s.hit("clap", at + x, .42, .5, .3)
            if i >= 8:
                for x, d in ((.75, "conga"), (1.5, "bongo"), (2.75, "conga"), (3.5, "bongo")): s.hit(d, at + x, .16, .35, .15)
        melody(s, [(0, ta, None, 0), (1, tb, pick([ep, saw, horn]), 0), (2, ta, None, 0)], who, .29, .54, .35); room = (1.3, 6000)
    else:                                # swing
        prog = pick(["0:6 9:7 2m7 7:7 0:6 9:7 2m7 7:7", "0:6 0:7 5:6 5m6 0:6 9:7 2:7 7:7", "0:6 4:7 9:7 9:7 2:7 2:7 7:7 7:7"]) if not minor else pick(["0m6 0m6 5m6 0m6 8:7 7:7 0m6 7:7", "0m6 10:7 8:7 7:7 0m6 10:7 8:7 7:7"]); two = pick(["5:6 5m6 0:6 9:7 2:7 2:7 7:7 7:7", "4:7 4:7 9:7 9:7 2:7 2:7 7:7 7:7"]) if not minor else "5m6 5m6 0m6 0m6 2h 7:7 0m6 7:7"
        s, parts, ta, tb = song(106 + k * 4, 4, .28, prog, two, HARMONIC if minor else MAJOR, CELLS4 + [[(0, .5), (.5, .5), (1, .5), (1.5, 1), (2.5, 1.5)]], 62, 80); who, other = lead_two(horn, clarinet)
        for i, at, r, q in bars(s, parts):
            b = base(r); v = voicing(r, q, 55); nxt = base(parts[(i + 1) // 8 % len(parts)][(i + 1) % 8][0]); third = Q[q][1]
            for x, m in enumerate((b, b + third, b + Q[q][2], nxt + (1 if nxt < b + 7 else -1))): s.play(upright, m, at + x, .9, .52, .5, .08)
            for x in ((1, 2.5) if i % 2 else (0, 1.5, 3)):
                for m in v: s.play(piano, m, at + x, .3, .13, .36, .2)
            for x in (0, 1, 1.5, 2, 3, 3.5): s.hit("ride", at + x, .22 if x % 1 == 0 else .13, .66)
            for x in (1, 3): s.hit("hat", at + x, .26, .4); s.hit("brush", at + x, .20, .5)
            for x in range(4): s.hit("thud", at + x, .22)
            if i % 8 == 7:
                for j, x in enumerate((2, 2.5, 3, 3.5)): s.hit("snare", at + x, .2 + .05 * j)
            if i >= 16 and i % 2 == 0:
                for m in v[-2:]: s.play(horn, m + 12, at + 1.5, .35, .16, .7, .3); s.play(horn, m + 12, at + 3, .3, .13, .7, .3)
        melody(s, [(0, ta, None, 0), (1, tb, other, 0), (2, ta, None, 0)], who, .33, .52, .28); room = (1.2, 5500)
    bed(s, parts); return s, room

def number(style, k): return STYLES.index(style) * 10 + k
def make(i):
    style = STYLES[i // 10]; s, room = compose(style, i % 10); path = f"{OUT}/{i:02d}.ogg"; s.save(path, *room)
    beat = 3 if style == "jig" else 1    # what a dancer feels as one beat
    return {"file": f"{i:02d}", "title": TITLES[style][i % 10], "style": style, "bpm": round(s.bpm / beat, 3), "bar": s.per // beat, "seconds": round(s.n / R, 3)}
if __name__ == "__main__":
    a, b = (int(x) for x in sys.argv[1:3]) if len(sys.argv) > 2 else (0, 99); only = [int(x) for x in sys.argv[3:]] or range(a, b + 1)
    made = []
    for i in only: made.append(make(i)); print(made[-1]["file"], made[-1]["title"], made[-1]["bpm"], made[-1]["seconds"], "s", os.path.getsize(f"{OUT}/{i:02d}.ogg") // 1024, "KB", flush=True)
    json.dump(made, open(f"{OUT}/part{a:02d}.json", "w"))
    parts = sorted(f for f in os.listdir(OUT) if f.startswith("part")); every = {m["file"]: m for f in parts for m in json.load(open(f"{OUT}/{f}"))}
    if len(every) == 100:
        json.dump([every[k] for k in sorted(every)], open(os.path.join(OUT, "..", "..", "..", "data", "dances.json"), "w"), indent=0)
        for f in parts: os.remove(f"{OUT}/{f}")
