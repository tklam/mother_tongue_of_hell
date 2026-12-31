"""Prepares the 100 pieces of the quiet practice room from recordings whose players gave them to everybody (public domain, CC0): Bach's Well-Tempered Clavier,
book 1, and Goldberg Variations, played by Kimiko Ishizaka, and calm movements by Haydn, Mozart and Beethoven, recorded for Musopen. tools/study_music.tsv
says where each file comes from; get them into one folder first.
Every piece is evened out (nothing whispers, nothing startles), and everything above the bass swells and ebbs 16 times a second (the beta range). In
experiments (Woods et al. 2024, doi 10.1038/s42003-024-07026-3) music modulated like that helped people keep their attention on a dull task; how deep
the swell was made no clear difference, so it is a gentle one here.
Run: python3 tools/make_study_music.py <folder> [numbers...] (needs numpy, ffmpeg). Writes assets/music/dance/NN.ogg and data/dances.json: title, length, and the
second of every beat, for the dancers."""
import json, os, re, subprocess, sys, tempfile, wave, numpy as np
from concurrent.futures import ProcessPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, "..", "assets", "music", "dance"); R = 32000
PULSE, DEPTH, BASS = 16, .36, 220     # swells in a second, how far down they go (1: to silence), and below which pitch there are none
KEYS = ["C", "C minor", "C-sharp", "C-sharp minor", "D", "D minor", "E-flat", "E-flat minor", "E", "E minor", "F", "F minor", "F-sharp", "F-sharp minor", "G", "G minor", "A-flat", "G-sharp minor", "A", "A minor", "B-flat", "B-flat minor", "B", "B minor"]
# Movements that are too long for one piece are parted in their rests: file, title, style, how many parts, how many of them are used.
LONG = [("JosephHaydn-StringQuartetInDOp.645H363Lark-01", "Haydn: \"Lark\" Quartet, Allegro", "quartet", 3, 2), ("JosephHaydn-StringQuartetInDOp.645H363Lark-02", "Haydn: \"Lark\" Quartet, Adagio", "quartet", 2, 2),
    ("JosephHaydn-StringQuartetInDOp.645H363Lark-03", "Haydn: \"Lark\" Quartet, Menuetto", "quartet", 1, 1), ("LudwigVanBeethoven-StringQuartetNo.6InBFlatMajorOp.18No.6-02", "Beethoven: Quartet Op. 18 No. 6, Adagio", "quartet", 3, 3),
    ("WolfgangAmadeusMozart-StringQuartetNo.15InDMinorK421-01", "Mozart: Quartet K. 421, Allegro", "quartet", 3, 3), ("WolfgangAmadeusMozart-StringQuartetNo.15InDMinorK421-02", "Mozart: Quartet K. 421, Andante", "quartet", 2, 2),
    ("WolfgangAmadeusMozart-StringQuartetNo.15InDMinorK421-03", "Mozart: Quartet K. 421, Menuetto", "quartet", 1, 1), ("WolfgangAmadeusMozart-StringQuartetNo.15InDMinorK421-04", "Mozart: Quartet K. 421, Finale", "quartet", 3, 2),
    ("WolfgangAmadeusMozart-StringQuartetNo.19InCK465Dissonance-01", "Mozart: Quartet K. 465, Allegro", "quartet", 4, 3), ("WolfgangAmadeusMozart-StringQuartetNo.19InCK465Dissonance-02", "Mozart: Quartet K. 465, Andante", "quartet", 3, 3),
    ("WolfgangAmadeusMozart-SymphonyNo.40InGMinorK.550-02", "Mozart: Symphony No. 40, Andante", "symphony", 3, 3)]
ROMAN = ["", " (I)", " (II)", " (III)"]

def plan():
    out = [(f"wtc_{i + 1:02d}", f"Bach: {'Fugue' if i % 2 else 'Prelude'} in {KEYS[i // 2]}", "fugue" if i % 2 else "prelude", 1, 0) for i in range(47)]      # the last fugue takes eight minutes
    out += [(f"gold_{i:02d}", "Bach: Goldberg Aria" if i == 1 else f"Bach: Goldberg Variation {i - 1}", "variation", 1, 0) for i in range(1, 31) if i not in (26, 28)]      # nor the longest variation, nor two in one file
    for name, title, style, parts, used in LONG: out += [("mus_" + name, title + (ROMAN[k + 1] if used > 1 else ""), style, parts, k) for k in range(used)]
    return out

def smooth(x, n): k = np.hanning(n + 2)[1:-1]; k /= k.sum(); m = 1 << int(np.ceil(np.log2(len(x) + n))); return np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(k, m), m)[n // 2:n // 2 + len(x)]

def beats(x):
    """Where a listener would tap: the strongest regular onsets, by dynamic programming (after Ellis 2007)."""
    hop = 320; n = len(x) // hop - 6; w = np.hanning(2048); S = np.array([np.abs(np.fft.rfft(x[i * hop:i * hop + 2048] * w))[4:400] for i in range(n)]); S = np.log1p(200 * S / (S.max() + 1e-9)); on = np.maximum(0, np.diff(S, axis=0)).mean(1); on = np.maximum(0, on - smooth(on, 101)); on /= on.std() + 1e-9
    f = R / hop; lags = np.arange(int(f * .5), int(f * 1.35)); full = np.fft.irfft(np.abs(np.fft.rfft(on, 2 * len(on))) ** 2); score = full[lags] * np.exp(-.5 * (np.log2(lags / f / .78) / .45) ** 2); p = lags[score.argmax()]      # nearer to 77 a minute, if there is a choice
    best = on.copy(); back = np.full(len(on), -1); reach = np.arange(-int(1.7 * p), -int(.6 * p)); cost = -90 * np.log(-reach / p) ** 2
    for i in range(int(1.7 * p), len(on)): c = best[i + reach] + cost; k = c.argmax(); best[i] += c[k]; back[i] = i + reach[k]
    t = len(on) - p + best[-p:].argmax(); taps = []
    while t >= 0: taps.append(t); t = back[t]
    return [round((t + 1) * hop / R + .032, 2) for t in taps[::-1]]

def make(job):
    number, (file, title, style, parts, part), folder = job; path = next(os.path.join(folder, f) for f in sorted(os.listdir(folder)) if f.startswith(file) and f.endswith(".flac"))
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "2", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout, "<f4").reshape(-1, 2).astype(float)
    loud = smooth((x ** 2).mean(1), R // 5); on = np.flatnonzero(loud > loud.max() * 1e-5); x = x[max(0, on[0] - R // 20):on[-1] + R // 2]; loud = smooth((x ** 2).mean(1), R // 3)
    if not part and parts == 1 and len(x) > 200 * R: parts = 2                 # the first half, to the rest in the middle
    cuts = [0]
    for k in range(1, parts): mid = len(x) * k // parts; a = mid - 16 * R; cuts.append(a + int(loud[a:mid + 16 * R].argmin()))
    cuts.append(len(x)); x = x[cuts[part]:cuts[part + 1]].copy(); n = real = len(x)
    # Even: the quiet parts come up and the loud ones down, slowly enough not to be heard.
    level = np.sqrt(smooth((x ** 2).mean(1), int(2.5 * R)) + 1e-9); usual = np.exp(np.log(level[level > level.max() * .03]).mean()); x *= (np.clip(usual / level, .3, 3.2) ** .62)[:, None]
    n = -(-n // 65536) * 65536; x = np.concatenate([x, np.zeros((n - len(x), 2))]); f = np.fft.rfftfreq(n, 1 / R); X = np.fft.rfft(x, axis=0) * (1 / np.sqrt(1 + (30 / np.maximum(f, 1)) ** 8) / np.sqrt(1 + (f / 9000) ** 6))[:, None]; up = np.clip((np.log2(np.maximum(f, 1) / BASS) + .5), 0, 1)[:, None]
    high = np.fft.irfft(X * up, n, axis=0); swell = 1 - DEPTH * (.5 - .5 * np.cos(2 * np.pi * PULSE * np.arange(n) / R)); y = np.fft.irfft(X * (1 - up), n, axis=0) + high * swell[:, None]; y = y[:real]
    y *= .085 / np.sqrt((y ** 2).mean()); peak = np.abs(y).max(1); y /= np.maximum(1, smooth(np.maximum(1, peak / .8), 400))[:, None]; y = np.tanh(y * 1.05) / 1.05
    a, b = (R // 100 if part == 0 else R // 3), (R // 2 if part == parts - 1 else int(1.8 * R)); y[:a] *= np.linspace(0, 1, a)[:, None] ** 2; y[-b:] *= np.linspace(1, 0, b)[:, None] ** 1.5; y = np.concatenate([y, np.zeros((R * 9 // 10, 2))])
    wav = tempfile.mktemp(".wav"); w = wave.open(wav, "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes()); w.close()
    ogg = f"{OUT}/{number:02d}.ogg"; subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-map_metadata", "-1", "-c:a", "libvorbis", "-b:a", "40k", ogg], check=True); os.remove(wav); taps = beats(y.mean(1)); gap = float(np.median(np.diff(taps)))
    return {"file": f"{number:02d}", "title": title, "style": style, "bpm": round(60 / gap, 1), "seconds": round(len(y) / R, 3), "beats": taps}

if __name__ == "__main__":
    jobs = [(i, p, sys.argv[1]) for i, p in enumerate(plan())]; assert len(jobs) == 100, len(jobs); some = [int(x) for x in sys.argv[2:]]; data = os.path.join(HERE, "..", "data", "dances.json")
    with ProcessPoolExecutor(6) as pool: made = list(pool.map(make, [j for j in jobs if not some or j[0] in some]))
    for m in made: print(m["file"], m["title"], m["style"], m["bpm"], "bpm", m["seconds"], "s", os.path.getsize(f"{OUT}/{m['file']}.ogg") // 1024, "KB")
    if not some: json.dump(made, open(data, "w"), separators=(",", ":"), ensure_ascii=False)
