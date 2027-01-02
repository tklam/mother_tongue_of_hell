"""Prepares Black And Green Guitars for distortion: measures every sample and writes programs that play it in tune, in two sets (a, b) that take
the recordings in a different order, so that two takes of one riff are never the same. Run once: python3 tools/band/tune_guitars.py"""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import *
G = KITS + "/karoryfer.black-and-green-guitars/Programs/"
def read(path):
    b = open(path, "rb").read(); i = 12; rate = ch = bits = 0
    while i < len(b) - 8:
        k, n = b[i:i + 4], struct.unpack("<I", b[i + 4:i + 8])[0]
        if k == b"fmt ": _, ch, rate, _, _, bits = struct.unpack("<HHIIHH", b[i + 8:i + 24])
        if k == b"data": break
        i += 8 + n + n % 2
    assert bits == 24, path
    d = np.frombuffer(b[i + 8:i + 8 + n // 3 * 3], "u1").reshape(-1, 3).astype(np.int32); x = ((d[:, 0] | d[:, 1] << 8 | d[:, 2] << 16) ^ 0x800000) - 0x800000
    return x[:len(x) // ch * ch].reshape(-1, ch).mean(1) / 2 ** 23, rate
def cents(x, rate, h, span):
    y = x[int(span[0] * rate):int(span[1] * rate)]; y = (y - y.mean()) * np.hanning(len(y)); N = 1 << 19; Y = abs(np.fft.rfft(y, N)); f = np.arange(len(Y)) * rate / N; best = (0, 0)
    for n in (1, 2, 3, 4):
        q = np.flatnonzero((f > h * n * 2 ** (-60 / 1200)) & (f < h * n * 2 ** (60 / 1200))); i = q[np.argmax(Y[q])]; best = max(best, (Y[i], 1200 * np.log2(f[i] / h / n)))
    return best[1]
for g, files in (("black", ("07-black_twang", "08-black_staccato")), ("green", ("04-green_twang", "05-green_staccato"))):
    for kind, program in zip(("ord", "stac"), files):
        regions = open(f"{G}modules/maps_{g}/{kind}.sfz").read().split("<region>"); known = {}; out = {"a": [regions[0]], "b": [regions[0]]}
        for r in regions[1:]:
            path = re.search(r"sample=(\S+)", r)[1]; key = re.search(r"pitch_keycenter=(\d+)", r); key = int(key[1]) if key else 60      # 60 goes without saying
            if path not in known: x, rate = read(os.path.normpath(G + path)); known[path] = cents(x, rate, 440 * 2 ** ((key - 69) / 12), (.1, .6) if kind == "ord" else (.04, .24))
            r = r.rstrip() + f"\ntune={-round(known[path])}\n\n"; out["a"].append(r)
            n = int(re.search(r"seq_length=(\d+)", r)[1]) if "seq_length" in r else 1; at = re.search(r"seq_position=(\d+)", r); at = int(at[1]) if at else 1
            out["b"].append(re.sub(r"seq_position=\d+\n", "", r).rstrip() + f"\nseq_position={(at - 1 + max(1, n // 2)) % n + 1}\n\n")
        text = open(f"{G}{program}.sfz").read(); line = f'#include "modules/maps_{g}/{kind}.sfz"'; assert line in text
        for s in "ab":
            open(f"{G}modules/maps_{g}/{kind}_{s}.sfz", "w").write("<region>".join(out[s])); open(f"{G}band_{g}_{kind}_{s}.sfz", "w").write(text.replace(line, line.replace(".sfz", f"_{s}.sfz")))
        v = np.array(list(known.values())); print(g, kind, len(v), "samples; off by", round(float(np.median(abs(v))), 1), "cents, at most", round(float(abs(v).max()), 1), flush=True)
