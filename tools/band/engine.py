"""One score, three results: a MIDI file, a demo mix and guitar tabs. Used by the songs beside this file.
Time is counted in eighth notes from the start. Needs numpy, ffmpeg and fluidsynth."""
import os, struct, subprocess, tempfile, wave
import numpy as np
from concurrent.futures import ThreadPoolExecutor

R = 48000; PPQ = 480; WORKERS = min(6, os.cpu_count() or 1)      # instruments worked on at once; each takes up to 0.7 GB
BAND = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), ".voice_build", "band")
KITS = BAND + "/sfz"; SFIZZ = BAND + "/sfizz/build/library/bin/sfizz_render"
RUSTY = {50: 47, 47: 45, 57: 49, 46: 58}       # our drums to the keys of Big Rusty Drums: high and middle tom, its only crash, open hi-hat
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
DRUM = dict(kick=36, snare=38, hat=42, open=46, crash=49, crash2=57, ride=51, hi=50, mid=47, low=43, stick=37)
# Loudness by ear (dB) of every instrument while it plays, by section: I intro, R riff, V verse, P pre-chorus, C chorus, S solo, E ending
FRONT = dict(I=dict(piano=-20), V=dict(voice=-16.5, rhythm=-22.5, bass=-20.5, drums=-20.5, piano=-24.5, strings=-27, lead=-23), P=dict(voice=-16, rhythm=-21, bass=-20, drums=-20, piano=-23.5, strings=-24.5),
             C=dict(voice=-15, rhythm=-20, bass=-19.5, drums=-18.5, piano=-24, strings=-23, lead=-21, twin=-24), E=dict(voice=-17, lead=-17.5, twin=-20, rhythm=-20, bass=-20.5, drums=-20, piano=-23, strings=-23))
FRONT["R"] = FRONT["S"] = dict(lead=-15.5, twin=-19, rhythm=-20.5, bass=-19.5, drums=-18.5, piano=-25, strings=-24.5)
BALANCE = dict(rhythm=-3.3, drums=1, lead=1)      # dB for the recorded instruments, so that each is heard as well as in the mix the songs were approved with

def pitch(name):
    """C4 is 60."""
    n = NAMES[name[0]]; rest = name[1:]
    while rest[0] in "#b": n += 1 if rest[0] == "#" else -1; rest = rest[1:]
    return n + 12 * (int(rest) + 1)

class Part:
    def __init__(self, name, program, drums=False, muted=None, vibrato=False):
        self.name, self.program, self.drums, self.muted, self.vibrato = name, program, drums, muted, vibrato
        self.controls, self.shake, self.ease = {}, (1, 70), False         # controllers set at the start; which one is the vibrato, and how much
        self.notes = []                      # (start, length, pitch, velocity, palm-muted)
    def add(self, at, dur, p, vel=90, mute=False):
        self.notes.append((at, dur, p, max(1, min(127, int(vel))), mute))
    def line(self, bar, text, vel=92, shift=0):
        """Bars split by |, each of eight eighths: 'E5/3 r/1 G5/4'. Returns the bar after."""
        for b in text.split("|"):
            at = 0.0
            for w in b.split():
                n, d = w.split("/"); d = float(d)
                if n != "r": self.add(bar * 8 + at, d, pitch(n) + shift, vel + (5 if at % 4 == 0 else 0))
                at += d
            assert at == 8, f"{self.name}, bar {bar + 1}: {at} eighths in '{b}'"
            bar += 1
        return bar

class Song:
    def __init__(self, title, bpm, bars, sections):
        self.title, self.bpm, self.bars, self.sections, self.parts = title, bpm, bars, sections, {}
        self.swing = 0.0                     # how late the second eighth of a beat comes: 1/3 is a triplet. Only heard, never written in the tabs
        self.louder = {}                     # dB for single instruments in this song's mix
        self.dusty = False                   # an old tape and a worn record
    ride = None                                                # [(bar, kind of section)]: the faders move with the song
    def part(self, key, *a, **k): self.parts[key] = Part(*a, **k); return self.parts[key]
    def swung(self, t):
        beat, x = divmod(t, 2); return beat * 2 + (x * (1 + self.swing) if x < 1 else 1 + self.swing + (x - 1) * (1 - self.swing))
    def seconds(self, eighths): return eighths * 30 / self.bpm

    # ---------------------------------------------------------------- MIDI
    def midi(self, path, keys=None, loose=0.0):
        def var(n):
            out = [n & 127]
            while n > 127: n >>= 7; out.append(n & 127 | 128)
            return bytes(reversed(out))
        def meta(kind, data): return bytes([255, kind]) + var(len(data)) + data
        def track(events):
            out, last = b"", 0
            for t, _, data in sorted(events, key=lambda e: e[:2]): out += var(t - last) + data; last = t
            out += var(0) + meta(47, b"")
            return b"MTrk" + struct.pack(">I", len(out)) + out
        head = [(0, 0, meta(3, self.title.encode())), (0, 0, meta(81, struct.pack(">I", round(6e7 / self.bpm))[1:])), (0, 0, meta(88, bytes([4, 2, 24, 8])))]
        head += [(b * 8 * PPQ // 2, 0, meta(6, n.encode())) for b, n in self.sections]
        tracks = [track(head)]; free = [c for c in range(16) if c != 9]; rng = np.random.default_rng(7)
        for key in keys or self.parts:
            p = self.parts[key]; ch = 9 if p.drums else free.pop(0); ev = [(0, 0, meta(3, p.name.encode())), (0, 1, bytes([0xC0 | ch, p.program]))]; alt = ch
            ev += [(0, 1, bytes([0xB0 | ch, c, v])) for c, v in p.controls.items()]
            if p.muted is not None: alt = free.pop(0); ev.append((0, 1, bytes([0xC0 | alt, p.muted])))
            ends = {}
            for at, dur, n, vel, mute in sorted(p.notes):
                c = alt if mute else ch
                a = max(0, round(self.swung(at) * PPQ / 2 + rng.normal(0, loose) * PPQ * self.bpm / 60)); b = max(a + 10, round(self.swung(at + dur * (.9 if mute else .97)) * PPQ / 2))
                v = max(1, min(127, round(vel + (rng.normal(0, 4) if loose else 0))))
                if (c, n) in ends and ends[c, n][0] > a:          # the same key struck again: let go first
                    old = ends[c, n]; ev.remove(old); ev.append((a, 2, old[2]))
                off = (b, 2, bytes([0x80 | c, n, 0])); ev += [(a, 3, bytes([0x90 | c, n, v])), off]; ends[c, n] = off
                if p.vibrato and dur >= 3 and p.ease:         # grows over the first half of the note, and is gone before the next
                    ev += [(a + (b - a) * (3 + q) // 16, 1, bytes([0xB0 | c, p.shake[0], p.shake[1] * (q + 1) // 8])) for q in range(8)] + [(b, 1, bytes([0xB0 | c, p.shake[0], 0]))]
                elif p.vibrato and dur >= 3: ev += [(a + (b - a) // 3, 1, bytes([0xB0 | c, *p.shake])), (b, 1, bytes([0xB0 | c, p.shake[0], 0]))]
            tracks.append(track(ev))
        with open(path, "wb") as f: f.write(b"MThd" + struct.pack(">IHHH", 6, 1, len(tracks), PPQ) + b"".join(tracks))

    # ---------------------------------------------------------------- sound
    def stem(self, key, folder, font, loose=.003):
        mid, wav = f"{folder}/{key}.mid", f"{folder}/{key}.wav"
        self.midi(mid, [key], loose)
        subprocess.run(["fluidsynth", "-ni", "-q", "-r", str(R), "-g", "0.5", "-R", "0", "-C", "0", "-O", "float", "-T", "wav", "-F", wav, font, mid], check=True)
        return self.load(wav, key)

    def load(self, wav, key):
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", wav, "-f", "f32le", "-ac", "2", "-"], check=True, capture_output=True).stdout
        x = np.frombuffer(raw, "<f4").reshape(-1, 2).T.astype(float)
        n = int((self.seconds(self.bars * 8) + 4) * R); y = np.zeros((2, n)); m = min(n, x.shape[1]); y[:, :m] = x[:, :m]
        assert np.abs(y).max() > 1e-4, f"{key} is silent"
        return y

    def sampled(self, key, folder, guitar="black", loose=.003, take="a"):
        """The same stem from recorded instruments, by sfizz: a Hofner (black) or a Gretsch (green) guitar, or a big drum kit."""
        p = self.parts[key]; total = 0
        if p.drums: takes = [(f"{KITS}/karoryfer.big-rusty-drums/Programs/02-basic.sfz", p.notes, {})]
        else:
            g = f"{KITS}/karoryfer.black-and-green-guitars/Programs/"; names = [f"band_{guitar}_{k}_{take}" for k in ("ord", "stac")]             # from tune_guitars.py
            takes = [(g + names[0] + ".sfz", [n for n in p.notes if not n[4]], {27: 0, 114: 100}), (g + names[1] + ".sfz", [n for n in p.notes if n[4]], {70: 90})]
        for i, (sfz, notes, controls) in enumerate(takes):
            if not notes: continue
            one = Song(self.title, self.bpm, self.bars, self.sections); one.swing = self.swing; q = one.part(key, p.name, 0, drums=p.drums, vibrato=p.vibrato)
            q.notes = [(a, d, RUSTY.get(n, n) if p.drums else n, v, False) for a, d, n, v, _ in notes]; q.controls, q.shake, q.ease = controls, (111, 12), True
            mid, wav = f"{folder}/{key}{i}{guitar}{take}.mid", f"{folder}/{key}{i}{guitar}{take}.wav"; one.midi(mid, loose=loose)
            subprocess.run([SFIZZ, "--sfz", sfz, "--midi", mid, "--wav", wav, "-s", str(R), "-q", "3", "-p", "128"], check=True, capture_output=True)
            total = total + self.load(wav, key) * (.6 if i else 1)            # palm mutes sit back
        return total

    def faders(self, placed):
        """Sets every instrument anew in every section: whoever has the tune is in front, and the others make room."""
        edges = [int(self.seconds(b * 8) * R) for b, _ in self.ride] + [placed["drums"].shape[1]]; out = {}
        def one(k):
            y = placed[k]; p = (ear(y) ** 2).mean(0); db = []
            for (_, c), a, z in zip(self.ride, edges, edges[1:]):
                q = p[a:z]; w = R // 10; q = q[:len(q) // w * w].reshape(-1, w).mean(1); on = q[q > q.max() * 1e-2] if len(q) else q; now = 10 * np.log10(on.mean() + 1e-12) if len(on) else -99; goal = FRONT[c].get(k)
                db.append(None if goal is None or now < -42 else float(np.clip(goal - now, -12, 9)))
            known = [d for d in db if d is not None]; db = [d if d is not None else (next((e for e in db[i + 1:] if e is not None), None) if i + 1 < len(db) and db[i + 1] is not None else next((e for e in db[i::-1] if e is not None), known[0] if known else 0)) for i, d in enumerate(db)]
            t, g = [], []
            for d, a, z in zip(db, edges, edges[1:]): t += [a + R * .06, z - R * .06]; g += [d, d]                 # the faders move within an eighth of a second
            return y * 10 ** (np.interp(np.arange(y.shape[1]), t, g) / 20)
        with ThreadPoolExecutor(WORKERS) as pool: return dict(zip(placed, pool.map(one, placed)))

    def render(self, path, font, drive=9, lead_drive=14, recorded=False, keep=None):
        """Plays every part and mixes them into path.mp3, with 16 swells a second; voice and drums step back. drive: how hard the guitars push their amplifiers."""
        real = dict(rhythm="black", lead="green", twin="black", drums="") if recorded else {}; jobs = {k: (self.sampled, k, real[k]) if k in real else (self.stem, k) for k, p in self.parts.items() if p.notes}
        if "rhythm" in jobs:                                   # the rhythm is played twice, one take on each side; recorded guitars four times, both guitars on each side
            for i, (g, l, take) in enumerate((("green", .006, "a"), ("green", .007, "b"), ("black", .008, "b"))) if recorded else (): jobs["rhythm", i] = (self.sampled, "rhythm", g, l, take)
            if not recorded: jobs["rhythm", 0] = (self.stem, "rhythm")
        if recorded: jobs.update({(k, "double"): (self.sampled, k, real[k], .009, "b") for k in ("lead", "twin") if k in jobs})      # the leads are doubled, for width
        with tempfile.TemporaryDirectory(dir=os.path.dirname(path)) as tmp, ThreadPoolExecutor(WORKERS) as pool:
            def play(job):
                f, k, *more = job
                if f == self.sampled: return f(k, tmp, *more)
                again = job is jobs.get(("rhythm", 0)); own = f"{tmp}/{'again' if again else 'once'}"; os.makedirs(own, exist_ok=True); return f(k, own, font, .008 if again else .003)
            x = dict(zip(jobs, pool.map(play, jobs.values())))
        def rhythm():
            if not recorded: return pan(level(amp(x["rhythm"], drive), -21), -.85) + pan(level(amp(x["rhythm", 0], drive * .9, 4800), -21), .85)
            return pan(level(stack(x["rhythm"], drive), -20) + level(stack(x["rhythm", 0], drive * .8), -22), -.9) + pan(level(stack(x["rhythm", 1], drive), -20) + level(stack(x["rhythm", 2], drive * .8), -22), .9)
        def solo(k, db, where):
            if recorded: l = pan(level(sing(x[k], lead_drive, self.bpm), db), where) + pan(level(sing(x[k, "double"], lead_drive, self.bpm), db - 7), -where * 2)
            else: l = pan(level(amp(x[k], lead_drive, 6000), db), where)
            return l + .22 * room(l, 1.6)
        def voice(): v = filt(level(x["voice"], -22), 150, 4500); return v + .25 * room(v, 1.8, seed=2)
        def bass(): return np.tanh(level(filt(x["bass"], 40, 4000, [(900, .7, 4)]), -19) * 2) / 2
        def drums():
            d = level(filt(x["drums"], 35, None, [(65, .5, 3), (400, .7, -3), (4500, .8, 4), (10000, .9, 5)]) if recorded else x["drums"], -19); return d + .15 * room(d, .9, 7000, 3)
        def piano(): p = level(x["piano"], -21); return p + .25 * room(p, 2.2, seed=4)
        def strings(): y = level(filt(x["strings"], 200, 9000), -25); return y + .35 * room(y, 2.5, seed=5)
        def colour(k, db, where): c = pan(level(x[k].mean(0), db), where); return c + .35 * room(c, 2.2, seed=6)
        def taiko(): y = level(x["taiko"], -20); return y + .3 * room(y, 1.8, 3000, 7)
        desk = dict(rhythm=(rhythm,), lead=(solo, "lead", -18, -.15), twin=(solo, "twin", -19.5, .4), voice=(voice,), bass=(bass,), drums=(drums,), piano=(piano,), strings=(strings,), colour=(colour, "colour", -20, .35),
                    shamisen=(colour, "shamisen", -23, -.45), shakuhachi=(colour, "shakuhachi", -21, .2), taiko=(taiko,)); desk = {k: v for k, v in desk.items() if k in x}
        with ThreadPoolExecutor(WORKERS) as pool: placed = dict(zip(desk, pool.map(lambda v: v[0](*v[1:]), desk.values())))      # every instrument as it sits in the mix
        if self.ride: placed = self.faders(placed)
        else:
          for k in placed:
            db = self.louder.get(k, 0) + (BALANCE.get(k, 0) if recorded else 0)
            if db: placed[k] = placed[k] * 10 ** (db / 20)
        if keep is not None: keep.update(placed)
        assert all(y.shape == x["drums"].shape for y in placed.values()), {k: y.shape for k, y in placed.items()}
        mix = sum(placed.values())
        if self.dusty: mix = dust(mix)
        save(pulse(mix), path); print(os.path.basename(path), round(self.bpm, 1), "bpm", round(self.seconds(self.bars * 8), 1), "s", flush=True)

def ear(x):
    """Roughly what the ear makes of it: little of the deep bass, more of the highs."""
    f = np.fft.rfftfreq(x.shape[-1], 1 / R); q = np.maximum(f, 1); return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (60 / q) ** 4) * 10 ** (.2 / (1 + (1500 / q) ** 4)), x.shape[-1])

def focus_speed(bpm):
    """The nearest speed at which 16 swells a second fall evenly on the beat: 192, 160, 137.1, 120, 106.7, 96 ..."""
    return min((960 / k for k in range(4, 17)), key=lambda b: abs(b - bpm))

def filt(x, lo=None, hi=None, bumps=()):
    f = np.fft.rfftfreq(x.shape[-1], 1 / R); g = np.ones_like(f); q = np.maximum(f, 1)
    if lo: g /= np.sqrt(1 + (lo / q) ** 6)
    if hi: g /= np.sqrt(1 + (f / hi) ** 8)
    for c, w, db in bumps: g *= 10 ** (db / 20 * np.exp(-.5 * (np.log2(q / c) / w) ** 2))
    return np.fft.irfft(np.fft.rfft(x) * g, x.shape[-1])

def amp(x, gain, bright=5200):
    """A clean guitar through a small valve amplifier and its loudspeaker. Distorts at four times the rate, so that no false tones fold back."""
    x = x.mean(0) if x.ndim == 2 else x; n = len(x); x = filt(x, 110, 7000, [(800, .9, 6)]); x = x / np.percentile(np.abs(x), 99.5)
    s = np.fft.rfft(x); up = np.fft.irfft(np.concatenate([s, np.zeros(2 * n + 1 - len(s))]), 4 * n) * 4
    up = np.tanh(up * gain + .15) - np.tanh(.15); up = .75 * up + .25 * np.tanh(up * 4)
    y = np.fft.irfft(np.fft.rfft(up)[:n // 2 + 1], n) / 4
    return filt(y, 90, bright, [(450, .5, -3), (2600, .7, 5), (120, .5, 2)])

def sing(x, gain, bpm):
    """The lead guitar's own voice: a treble booster into a small valve amplifier turned all the way up. Smooth, with a strong middle like a sung vowel,
    notes that hold, no fizz on top, and a soft echo."""
    x = x.mean(0); n = len(x); x = filt(x, 180, 5000); x = held(x, .75)
    f = np.fft.rfftfreq(n, 1 / R); X = np.fft.rfft(x) * (f / np.sqrt(f ** 2 + 900 ** 2))                       # the booster: more and more from the lows up
    x = filt(np.fft.irfft(X, n), None, 5000, [(1150, .5, 6), (480, .5, -2)]); x /= np.percentile(np.abs(x), 99.5)
    s = np.fft.rfft(x); up = np.fft.irfft(np.concatenate([s, np.zeros(2 * n + 1 - len(s))]), 4 * n) * 4
    up = np.tanh(up * gain * .6 + .45) - np.tanh(.45); up = np.tanh((up - up.mean()) * 1.5 + .15)            # lopsided, as one valve alone is: warm even harmonics
    y = filt(np.fft.irfft(np.fft.rfft(up)[:n // 2 + 1], n) / 4, 170, 6000, [(1100, .45, 2), (2700, .5, 8), (350, .6, -2)])
    late = int(R * 45 / bpm); echo = np.zeros(n)                                                             # three quarters of a beat later
    for i, g in ((1, .2), (2, .07)): echo[i * late:] += filt(y, 300, 2800)[:n - i * late] * g
    return y + echo

def held(x, much):
    """A compressor: notes ring on instead of dying away."""
    x = x / np.percentile(np.abs(x), 99.5); k = int(.03 * R); c = np.cumsum(np.concatenate([np.zeros(k), x ** 2, np.zeros(k)]))
    return x / (np.sqrt(np.maximum(0, c[2 * k:] - c[:-2 * k])[:len(x)] / (2 * k)) + .012) ** much

def stack(x, gain, tight=130, edge=7):
    """A big amplifier for the recorded guitars: the boom is cut before it can muddy the distortion, a compressor holds the notes, two valves in a
    row, and a closed cabinet with a thump at the bottom. tight: where the lows are cut; edge: how much bite, in dB."""
    def shape(y, rate, lo, hi, bumps=()):
        f = np.fft.rfftfreq(len(y), 1 / rate); q = np.maximum(f, 1); g = 1 / np.sqrt(1 + (lo / q) ** 8) / np.sqrt(1 + (f / hi) ** 10)
        for c, w, db in bumps: g *= 10 ** (db / 20 * np.exp(-.5 * (np.log2(q / c) / w) ** 2))
        return np.fft.irfft(np.fft.rfft(y) * g, len(y))
    x = shape(x.mean(0), R, tight, 8000, [(900, .9, 8)]); n = len(x); x = held(x, .4)
    x /= np.percentile(np.abs(x), 99.5); s = np.fft.rfft(x); up = np.fft.irfft(np.concatenate([s, np.zeros(2 * n + 1 - len(s))]), 4 * n) * 4
    up = np.tanh(up * gain + .2) - np.tanh(.2); up = shape(up, 4 * R, 90, 9000); up = np.tanh(up * 2.2)
    y = np.fft.irfft(np.fft.rfft(up)[:n // 2 + 1], n) / 4
    return shape(y, R, 78, 6800, [(115, .45, 5), (420, .6, -4), (1600, .5, 1), (3200, .7, edge)])

def room(x, secs, bright=5000, seed=1):
    n = x.shape[1]; rng = np.random.default_rng(seed); m = int(secs * R); size = n + m; out = []
    for c in x:
        ir = np.zeros(n); ir[:m] = rng.normal(size=m) * np.exp(-6.9 * np.arange(m) / m); ir = filt(ir, 250, bright); ir /= np.sqrt((ir ** 2).sum())
        out.append(np.fft.irfft(np.fft.rfft(c, size) * np.fft.rfft(ir, size), size)[:n])
    return np.array(out)

def level(x, db):
    """Sets how loud a stem is where it plays."""
    p = (x ** 2).mean(0) if x.ndim == 2 else x ** 2; k = R // 10; p = p[:len(p) // k * k].reshape(-1, k).mean(1); on = p[p > p.max() * 1e-3]
    return x * 10 ** (db / 20) / np.sqrt(on.mean())

def pan(x, where):
    a = (where + 1) * np.pi / 4; return np.array([x * np.cos(a), x * np.sin(a)]) * 1.2

def dust(x, seed=3):
    """Dull highs, a slow wobble of the tape, and the crackle of a record."""
    n = x.shape[1]; t = np.arange(n) / R; rng = np.random.default_rng(seed); x = np.tanh(filt(x, 45, 4200) * 2) / 2
    at = np.arange(n) + R * (.0009 * np.sin(2 * np.pi * .55 * t) + .00005 * np.sin(2 * np.pi * 6.1 * t)); x = np.array([np.interp(at, np.arange(n), c) for c in x])
    loud = np.sqrt((x ** 2).mean()); pops = np.zeros(n); k = rng.integers(0, n, int(n / R * 9)); pops[k] = rng.normal(size=len(k)) * rng.exponential(1, len(k))
    pops = filt(pops, 700, 6500); hiss = filt(rng.normal(size=n), 400, 6000)
    return x + loud * (1.1 * pops / np.abs(pops).max() + .022 * hiss / hiss.std())

def pulse(x, rate=16, depth=.18, bass=220):
    """Swells everything above the bass, highest on the beat: half as deep as in the game's quiet practice (tools/make_study_music.py), which the user found too strong for songs."""
    f = np.fft.rfftfreq(x.shape[1], 1 / R); up = 1 / (1 + (bass / np.maximum(f, 1)) ** 4); X = np.fft.rfft(x); n = x.shape[1]
    return np.fft.irfft(X * (1 - up), n) + np.fft.irfft(X * up, n) * (1 - depth * (.5 - .5 * np.cos(2 * np.pi * rate * np.arange(n) / R)))

def save(x, path):
    """Writes path.wav, for the video, and path.mp3. One gain for the whole song, so that quiet parts stay quiet, and a limiter for the peaks."""
    x = np.tanh(x / np.percentile(np.abs(x), 99.9) * .9); x *= .9 / np.abs(x).max(); raw = path + ".raw.wav"; wav = path + ".wav"
    with wave.open(raw, "wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((x.T * 32767).astype("<i2").tobytes())
    said = subprocess.run(["ffmpeg", "-nostats", "-hide_banner", "-i", raw, "-af", "ebur128", "-f", "null", "-"], check=True, capture_output=True, text=True).stderr
    gain = -14 - float(said[said.rindex("I:") + 2:].split()[0])
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", raw, "-af", f"volume={gain}dB,aresample=192000,alimiter=limit=0.8:level=false:attack=3:release=60,aresample={R}", "-c:a", "pcm_s24le", wav], check=True)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", wav, "-c:a", "libmp3lame", "-b:a", "256k", path + ".mp3"], check=True); os.remove(raw)

# -------------------------------------------------------------------- tabs
GUITAR = [40, 45, 50, 55, 59, 64]; BASS = [28, 33, 38, 43]

def fingering(part, tuning, top=22):
    """Chooses a string and a fret for every note with the least travel of the hand. Returns [(start, length, [(string, fret)], muted)]."""
    beats = {}
    for at, dur, n, _, mute in part.notes: beats.setdefault(at, []).append((n, dur, mute))
    steps = []
    for at in sorted(beats):
        group = sorted(beats[at]); ways = [[]]
        for n, _, _ in group:
            ways = [w + [(s, n - o)] for w in ways for s, o in enumerate(tuning) if 0 <= n - o <= top and (not w or s > w[-1][0])]
        good = []
        for w in ways:
            fr = [f for _, f in w if f]; wide = max(fr) - min(fr) if fr else 0
            gaps = sum(b[0] - a[0] - 1 for a, b in zip(w, w[1:]))
            if wide <= 4 and not gaps: good.append((w, min(fr) if fr else None, wide + .03 * sum(fr)))
        assert good, f"{part.name}: nobody can play {[g[0] for g in group]} at bar {at / 8 + 1:.2f}"
        steps.append((at, group, good))
    cost, back = [], []                                   # where the hand is: the lowest fret under it
    for i, (_, _, good) in enumerate(steps):
        now, came = [], []
        for w, hand, own in good:
            if i == 0: now.append((own, hand or 1)); came.append(None); continue
            best = None
            for j, (c, h) in enumerate(cost[-1]):
                if hand is None: place, move = h, .5 if h < 6 else 4
                elif h <= hand <= h + 3: place, move = h, .1 * (hand - h)          # within reach of four fingers
                else: place = hand if hand < h else hand - 3; move = 1 + abs(place - h)
                total = c + own * .3 + move + .4 * abs(w[0][0] - steps[i - 1][2][j][0][0][0])
                if best is None or total < best[0]: best = (total, max(1, place), j)
            now.append(best[:2]); came.append(best[2])
        cost.append(now); back.append(came)
    k = min(range(len(cost[-1])), key=lambda q: cost[-1][q][0]); out = []
    for i in range(len(steps) - 1, -1, -1):
        at, group, good = steps[i]; out.append((at, max(g[1] for g in group), good[k][0], group[0][2])); k = back[i][k]
    return out[::-1]

def tab(song, key, tuning, labels, per_line=2):
    """A text tab: three characters for each sixteenth. PM marks palm-muted notes; = means the note rings on."""
    part = song.parts[key]; got = fingering(part, tuning); cells = {}; rings = {}; mutes = set()
    for at, dur, w, mute in got:
        k = at * 2; assert k == int(k); k = int(k)
        for s, f in w: cells[s, k] = str(f)
        if mute: mutes.add(k)
        for q in range(k + 1, k + int(dur * 2)):
            if dur >= 3: rings.update({(s, q): 1 for s, _ in w})
    used = {int(at // 8) for at, *_ in got}; names = dict(song.sections)
    out = [f"{song.title} - {part.name}", f"Tempo {song.bpm:.4g}, 4/4. Tuning, low to high: {' '.join(labels)}", "Each column is a sixteenth note. PM: palm mute. =: let it ring.", ""]
    for b in range(0, song.bars, per_line):
        bars = range(b, min(song.bars, b + per_line))
        for x in bars:
            if x in names: out += [f"[{names[x]}]", ""]
        if not used & set(bars): out += [f"Bars {b + 1}-{bars[-1] + 1}: rest", ""]; continue
        out.append(f"Bar {b + 1}")
        out.append("   " + " ".join("".join("PM " if x * 16 + i in mutes else "   " for i in range(16)) for x in bars).rstrip())
        for s in range(len(tuning) - 1, -1, -1):
            row = "|".join("".join(cells.get((s, x * 16 + i), "=" if (s, x * 16 + i) in rings else "-").ljust(3, "-") for i in range(16)) for x in bars)
            out.append(f"{labels[s]:<2}|{row}|")
        out.append("")
    return "\n".join(l.rstrip() for l in out) + "\n", got
