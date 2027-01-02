"""Checks the composer: python3 tools/band/check.py [songs per style]. No two songs alike, all playable, the same again from the same seed."""
import sys, collections
from compose import *
n = int(sys.argv[1]) if len(sys.argv) > 1 else 2000
def melody(s): v = sorted((q[0], q[1], q[2]) for q in s.parts["voice"].notes); return tuple((a - v[0][0], d, p - v[0][2]) for a, d, p in v)      # whatever the key
for style in STYLES:
    whole, openings, secs = set(), collections.Counter(), []
    for seed in range(n):
        s, *_ = compose(style, seed); m = melody(s); whole.add(m); openings[m[:8]] += 1; secs.append(s.seconds(s.bars * 8))
        for key, p in s.parts.items():
            assert all(0 <= q[0] < s.bars * 8 and q[1] > 0 and 0 <= q[2] < 128 for q in p.notes), (style, seed, key)
            if seed < n // 20 and key in ("lead", "twin", "rhythm", "bass"): tab(s, key, BASS if key == "bass" else GUITAR, list("EADG") if key == "bass" else list("EADGBe"))
    assert compose(style, 5)[0].parts["voice"].notes == compose(style, 5)[0].parts["voice"].notes
    print(f"{style:13} {n} songs, {len(whole)} different melodies; commonest first eight notes: {openings.most_common(1)[0][1]} times; {min(secs):.0f}-{max(secs):.0f} s", flush=True)
