"""Songs written the way Japanese rock and pop songs are. What makes a listener say "Japanese" after a few seconds is not an old instrument but the writing:
  chords    a new one in every bar, often starting away from home; the bass walks down the scale; a major chord borrowed just before the tears (E7 in C), a minor one (Fm) after them
  tune      one long singable line, mostly by step, that leans on a note beside the chord and then gives way; it comes in before the bar; its highest note is kept for the chorus
  form      A-melody low and quiet, B-melody climbing, a stop, then the chorus (sabi) bursts in; the last chorus a key higher
  band      piano and strings with a fast rock band; guitars in thirds play a tune of their own before the verse, and answer the voice where it breathes
These are habits of a whole country's songs. No melody is taken from anybody: every tune is made here, from the number.
Chords are written as if in C major; a minor song lives on Am. Used by compose.py."""
import math
from engine import *

ROOTS = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11); KINDS = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "M7": (0, 4, 7, 11), "sus4": (0, 5, 7), "m7b5": (0, 3, 6, 10), "add9": (0, 4, 7, 14)}
SWAPS = {8: (7, 9), 1: (0,), 6: (5,), 10: (11,), 3: (4,)}                         # a borrowed note takes the place of its neighbour
def chord(name):
    """(root, notes, bass, the scale that fits), all from C."""
    name, _, under = name.partition("/"); n = 2 if name[1:2] in ("b", "#") else 1; root = (ROOTS[name[0]] + (name[1:2] == "#") - (name[1:2] == "b")) % 12; notes = [(root + i) % 12 for i in KINDS[name[n:]]]; low = ROOTS[under[0]] + (under[1:] == "#") if under else root; fit = {0, 2, 4, 5, 7, 9, 11}
    for p in notes:
        if p not in fit: fit -= {SWAPS[p][0] if p != 8 or root == 4 else 9}; fit.add(p)
    return root, notes, low, fit

# Eight bars each, two chords in a bar joined by _. The last bar or two are replaced by what comes next (see TURN)
CHORUS = {"minor": ("F G Em Am Dm G C E7", "Am F G C Am F G E7", "Am Em/G F C/E Dm Am/C Bm7b5 E7", "Am Dm G C F Bm7b5 E7 Am", "F G E7 Am F G C E7", "Am G F E7 Am G F E7", "F Em Dm Am F Em Dm E7", "Am Am/G F G C G/B F E7", "Dm G C Am Dm E7 Am A7"),
          "major": ("F G Em Am Dm G C C7", "C G/B Am Em/G F C/E Dm G", "F G E7 Am F G C C7", "C G Am Em F C F G", "Am F G C Am F G C", "F Fm Em A7 Dm G C C7", "C E7 Am C7 F C/E Dm G", "F G C/E Am Dm G Em_A7 Dm_G", "C G/B Am G F Em Dm G")}
VERSE = {"minor": ("Am Am/G F G Am Am/G F E7", "Am Em F C Dm Am Bm7b5 E7", "Am F Dm E7 Am F Dm E7", "Am G F G Am G F E7", "Am Dm G C F Dm E7 Am", "Am Am Dm G C F Bm7b5 E7"),
         "major": ("C G/B Am G F C/E Dm G", "C Em F G C Em F G", "C Am F G Em Am Dm G", "C C F G Am Em F G", "C G/B Am Em F G C Gsus4", "CM7 F Em Am Dm G C G")}
BRIDGE = {"minor": ("F G C Am F G Esus4 E7", "Dm G C F Dm Am Bm7b5 E7", "F G Em Am Dm F Esus4 E7", "Dm Em F G F G G E7"),          # the B-melody: away from home, climbing
          "major": ("F G Em Am Dm Em F G", "Am Em F C Dm D7 Gsus4 G", "Dm G Em A7 Dm Em F_G G", "F E7 Am D7 F Em Dm G", "Am G F C/E Dm C/E F G")}
RIFF = {"minor": ("Am F G Em Am F G E7", "Am G F E7 Am G F E7", "F G Am Am F G E7 E7", "Am Am/G F G Am Am/G F E7"), "major": ("F G Em Am F G C C", "C G/B Am G F C/E F G", "Am F G C Am F G G", "F G C C F G Am G")}
TURN = {"minor": ("F", "G", "Am", "Am"), "major": ("F", "G", "C", "C")}; LAST = {"minor": (("F", "G", "Am", "Am"), ("F", "E7", "Am", "Am"), ("F", "G", "A", "A")), "major": (("F", "G", "C", "C"), ("Ab", "Bb", "C", "C"), ("F", "Fm", "C", "C"))}

# How the words fall: where a phrase of two bars begins (before 0: it comes in early) and its lengths in eighths; minus is a rest
SUNG = dict(
    C=((0, (3, 3, 2, 3, 3)), (0, (3, 1, 1, 1, 2, 5)), (-1, (1, 3, 1, 2, 2, 4)), (-2, (1, 1, 3, 1, 2, 2, 5)), (-3, (1, 1, 1, 3, 1, 1, 1, 2, 5)), (0, (2, 2, 1, 1, 2, 3, 3)), (-1, (4, 1, 1, 1, 1, 2, 4)), (-2, (1, 1, 4, 2, 1, 1, 6)), (0, (4, 2, 1, 1, 4, 2)), (-1, (3, 2, 2, 1, 3, 4))),
    V=((1, (1, 1, 1, 2, 1, 1, 1, 3)), (0, (1, 1, 1, 1, 2, 2, 1, 3)), (2, (1, 1, 2, 2, 1, 1, 3)), (1, (1, 2, 1, 1, 2, 1, 4)), (-1, (1, 1, 1, 1, 1, 2, 2, 4)), (1, (1, 1, 1, 1, 1, 2, 1, 1, 2)), (0, (2, 1, 1, 2, 1, 1, 4)), (2, (2, 1, 1, 2, 2, 4))),
    P=((0, (3, 3, 2, 3, 3)), (0, (2, 2, 2, 2, 6)), (1, (1, 1, 1, 3, 1, 1, 4)), (0, (3, 1, 2, 2, 3, 3)), (-1, (1, 2, 2, 2, 2, 5)), (0, (1, 1, 2, 1, 1, 2, 4))),
    R=((0, (1, 1, 1, 2, 1, 1, 1, 3, 3, 2)), (0, (3, 3, 2, 3, 3, 2)), (0, (3, 1, 1, 1, 2, 2, 2, 4)), (0, (2, 1, 1, 2, 1, 1, 3, 3, 2)), (-1, (1, 2, 1, 1, 2, 2, 3, 4)), (0, (1, 1, 2, 1, 1, 2, 3, 1, 4))))
# How high each phrase goes: start, middle and end, in semitones from the middle of the part
SHAPE = dict(C=(((7, 4, 2), (4, 1, -1), (7, 8, 4), (5, 2, 0)), ((2, 5, 7), (5, 3, 0), (4, 8, 9), (7, 3, 0)), ((0, 7, 5), (4, 2, 1), (2, 9, 7), (5, 4, 0)), ((7, 6, 2), (5, 4, 0), (3, 5, 9), (8, 4, 0))),
             V=(((0, 2, -1), (-2, 1, -2), (0, 4, 2), (2, 1, -3)), ((-4, 0, 2), (1, 0, -3), (-2, 2, 4), (3, 0, -2)), ((3, 0, -2), (1, -1, -4), (3, 4, 1), (0, -1, -3))),
             P=(((-2, 1, 1), (1, 3, 3), (2, 4, 5), (5, 7, 8)), ((2, 0, 1), (3, 2, 4), (4, 5, 6), (6, 6, 9)), ((0, 3, 0), (2, 5, 2), (4, 7, 5), (5, 7, 7))),
             R=(((0, 5, 3), (2, 0, -2), (0, 6, 7), (5, 2, 4)), ((7, 4, 0), (4, 2, -2), (5, 7, 3), (2, 0, 4)), ((3, 7, 5), (5, 3, 0), (3, 8, 7), (7, 9, 7))))
MIDDLE = dict(V=64, P=65, C=70, R=76, S=76)

FORMS = dict(opening=("IRVPCSC", "CRVPCSC", "IRVVPCC", "RVPCSC"), neoclassical=("IRVPCSC", "IRVVPCSC", "IRVPCSSC"), shred=("RVPCSC", "RVPCSSC", "IRVPCSC"), anthem=("IVPCSC", "IVVPCC", "CVPCSC"), sixties=("RVVPCSC", "CVVPC", "RVPCSC"), jpop=("CRVPCSC", "IRVVPCC", "RVPCSC", "CRVVPCC"))
BARS = dict(I=4, R=8, V=8, P=8, C=8, S=8, E=4); LABEL = dict(I="Intro", R="Riff", V="A-melody", P="B-melody", C="Chorus", S="Solo", E="Ending")

def song(style, seed, st, k):
    mode = "minor" if k.random() < st["minor"] else "major"; form = k.choice(FORMS[style]) + "E"; key = k.randrange(12); rise = k.choice((1, 2, 2, 3)) if k.random() < .65 else 0
    starts, at = [], 0
    for c in form: starts.append(at); at += BARS[c]
    s = Song(f"{style.capitalize()} {seed}", focus_speed(k.randint(*st["bpm"])), at, [(b, LABEL[c]) for b, c in zip(starts, form)]); s.ride = list(zip(starts, form)); clean = style == "sixties"; ballad = s.bpm < 115; speed = style in ("neoclassical", "shred") or style == "opening" and k.random() < .4
    voice = s.part("voice", "Voice (guide melody)", 80, vibrato=True); lead = s.part("lead", "Lead guitar", 27, vibrato=True); twin = s.part("twin", "Second lead guitar", 27, vibrato=True); rhythm = s.part("rhythm", "Rhythm guitar", 27, muted=28)
    bass = s.part("bass", "Bass", 33 if clean else 34); piano = s.part("piano", "Piano", 0); strings = s.part("strings", "Strings", 48); drums = s.part("drums", "Drums", 0 if clean else 16, drums=True)
    last = max(i for i, c in enumerate(form) if c == "C"); final = starts[last]                     # the last chorus: it may be a key higher

    # ---------------------------------------------------- chords
    plan = {c: k.choice(p[mode]).split() for c, p in dict(C=CHORUS, V=VERSE, P=BRIDGE, R=RIFF, S=CHORUS).items()}; plan["I"] = plan["C"][:4]; away = plan["C"][0][0] in "FD"
    bars = []
    for n, c in enumerate(form):
        b = list(k.choice(LAST[mode]) if c == "E" else plan[c]); after = form[n + 1] if n + 1 < len(form) else None; up = rise if starts[n] >= final else 0
        if after == "C" and not (n + 1 == last and rise) and c != "I": b[-1] = ("E7" if plan["C"][0].startswith("Am") else k.choice(("G", "C7", "G")) if away else "G")       # leads into the first chord of the chorus
        if c == "C" and after == "E": b[-2:] = ["G", "Am" if mode == "minor" else "C"] if k.random() < .5 else ["E7", "Am"] if mode == "minor" else ["Gsus4", "G"]
        bars += [(c, i, up, x.split("_")) for i, x in enumerate(b)]
        if n + 1 == last and rise: bars[-1] = (c, len(b) - 1, rise, ["E7" if mode == "minor" else "G"])                 # the door to the new key
    def here(t):
        c, i, up, names = bars[int(t // 8)]; x = names[0] if len(names) == 1 or t % 8 < 4 else names[1]; root, notes, low, fit = chord(x); m = (key + up) % 12; return (root + m) % 12, [(p + m) % 12 for p in notes], (low + m) % 12, {(p + m) % 12 for p in fit}, m
    def near(p, pcs, low=0, high=127): return min((q for q in range(low, high + 1) if q % 12 in pcs), key=lambda q: (abs(q - p), q))

    # ---------------------------------------------------- tunes
    def words(c):
        """Four phrases: a line, its answer, the line again, and the way out. The third has the rhythm of the first: that is what one remembers."""
        a, b, d = k.choice(SUNG[c]), k.choice(SUNG[c]), k.choice(SUNG[c]); out = []
        for off, ds in (a, b, a, d if k.random() < .6 else b):
            ds = list(ds)
            if out and len(out) != 2 or not out:
                j = k.randrange(len(ds) - 1)
                if k.random() < .35 and ds[j] >= 2: ds[j:j + 1] = [ds[j] - 1, 1]
                elif k.random() < .3 and ds[j] == ds[j + 1] == 1: ds[j:j + 2] = [2]
            else: ds = list(out[0][1])
            out.append((off, ds))
        def motif():
            """The steps of the tune itself, in notes of the scale: mostly small, one or two brave leaps, and after a leap it turns back."""
            m = [0]; leaps = 0
            while len(m) < 16:
                if abs(m[-1]) >= 3: m.append(-1 if m[-1] > 0 else 1); continue
                g = k.choice((0, 0, 1, 1, 1, -1, -1, -1, -1, 2, 2, -2, -2, 3, 4, 5, -3, -4)); g = g if abs(g) < 3 or leaps < 2 else k.choice((1, -1)); leaps += abs(g) >= 3; m.append(g)
            if not leaps: m[k.randrange(1, 4)] = k.choice((3, 4, 5))
            return m
        a_, b_ = motif(), motif(); motifs = [a_, b_ if k.random() < .6 else a_, a_, motif()]
        taste = [[k.random() * 2.2 for _ in range(12)] for _ in range(16)]; return out, k.choice(SHAPE[c]), [taste, [[k.random() * 2.2 for _ in range(12)] for _ in range(16)], taste, [[k.random() * 2.2 for _ in range(12)] for _ in range(16)]], motifs
    def sing(part, start, c, idea, vel, mid, low, high, end=None, lead_in=True):
        """Finds the best line through the chords: near the shape, by step, at rest on long notes, leaning on the beat. end: the note it closes on."""
        lines, shape, tastes, motifs = idea; spots = []
        for n, (off, ds) in enumerate(lines):
            t = n * 16 + off; total = sum(map(abs, ds)); done = 0; stop = (n + 1) * 16 + (lines[n + 1][0] if n < 3 else 0)
            for j, d in enumerate(ds):
                at, t = t, t + abs(d); u = done / total; done += abs(d)
                if d < 0 or at >= stop or start * 8 + at < 0 or at < 0 and not lead_in: continue
                x, y, z = shape[n]; goal = mid + (x + (y - x) * u * 2 if u < .5 else y + (z - y) * (u * 2 - 1)); spots.append([at, min(d, stop - at), goal, tastes[n][j], j == 0, j == len(ds) - 1 or t >= stop, motifs[n][j]])
        best = None; ladder = range(low, high + 1)
        for n, (at, d, goal, taste, first, close, move) in enumerate(spots):
            t = start * 8 + at; early = at % 2 == 1 and d >= 3; root, notes, _, fit, m = here(min(s.bars * 8 - 1, t + 1 if early else t)); strong = at % 4 == 0 or d >= 3 or early; cost = {}            # a note that comes early belongs to the next chord
            for p in ladder:
                if p % 12 not in fit: continue
                e = .20 * abs(p - goal) + taste[(p - m) % 12] * .35; five = (p - m) % 12 in (0, 2, 4, 7, 9); e += 0 if five or p % 12 in notes else .8
                if p % 12 not in notes:
                    nine = (p - root) % 12 in (2, 9, 11, 10); e += (.9 if nine else 2.6) if d >= 3 else .1 if strong and nine else .5 if strong else 0
                    if close: e += 1.5
                if (p - root) % 12 == 5 and 4 in {(q - root) % 12 for q in notes} and d >= 2: e += 2                # a fourth against the third grinds
                if (p - root) % 12 == 1: e += 4
                if end is not None and n == len(spots) - 1: e += 0 if p % 12 == end % 12 else 50
                cost[p] = e
            if best is None: best = {p: (e, [p]) for p, e in cost.items()}; continue
            def step(p, q, e):
                g = abs(p - q); w = (.3, .1, .1, .2, .3, .6, 7, .8, 1.3, 1.5, 7, 9, 2)[g] if g <= 12 else 20
                return e + w + (0 if first else min(3, .45 * abs(q - p - move * 1.75)))
            new = {}
            for q, e in cost.items():
                v, path = min(((step(p, q, old) + (1.6 if len(path) > 1 and path[-1] == path[-2] == q else 0), path) for p, (old, path) in best.items()), key=lambda x: x[0]); new[q] = (v + e, path + [q])
            best = new
        for (at, d, *_), p in zip(spots, min(best.values(), key=lambda x: x[0])[1]):
            if start * 8 + at + d > s.bars * 8: continue
            for q in [q for q in part.notes if q[0] < start * 8 + at < q[0] + q[1]]: part.notes[part.notes.index(q)] = (q[0], start * 8 + at - q[0], *q[2:])
            part.add(start * 8 + at, d, p, vel + 6 * (at % 4 == 0 or d >= 3))
    def thirds(a, z):
        for at, d, p, v, _ in [q for q in lead.notes if a * 8 - 4 <= q[0] < z * 8]:
            _, _, _, fit, _ = here(max(0, at)); rung = [q for q in range(45, 90) if q % 12 in fit]
            if p in rung: twin.add(at, d, rung[rung.index(p) - 2], v - 4)
    ideas = {c: words(c) for c in "VPCR"}; ideas["S"] = words("R"); rest_of = []; harmony = k.random() < (.9 if speed else .5)
    for n, (start, c) in enumerate(zip(starts, form)):
        up = bars[start][2]; before = n > 0 and form[n - 1] != "I"
        if c == "V": sing(voice, start, "V", ideas["V"], 86, MIDDLE["V"] + st.get("low", 0), 55, 72)
        elif c == "P": sing(voice, start, "P", ideas["P"], 92, MIDDLE["P"], 57, 76)
        elif c == "C": sing(voice, start, "C", ideas["C"], 104, MIDDLE["C"] + up, 62, 81, ((9 if mode == "minor" else 0) + key + up) if form[n + 1] == "E" and bars[start + 7][3][0] in ("Am", "C") else None, n > 0)
        elif c == "R": sing(lead, start, "R", ideas["R"], 104, MIDDLE["R"], 66, 86, lead_in=before); harmony and thirds(start, start + 8)
        elif c == "I": sing(piano, start, "C", ([(max(0, o) if i == 0 else o, d) for i, (o, d) in enumerate(ideas["C"][0][:2])] + [(0, [-16])] * 2, *ideas["C"][1:]), 78, 76, 69, 88)     # the chorus, alone and quiet: it comes back with everybody
        elif c == "S":
            sing(lead, start, "S", ideas["S"] if n == 0 or form[n - 1] != "S" else words("R"), 110, MIDDLE["S"], 66, 86)
            if st["solo"] != "song":                                    # it sings for four bars and then runs
                lead.notes = [q for q in lead.notes if not (start + 4) * 8 <= q[0] < (start + 8) * 8]; lead.notes = [(a, min(d, (start + 4) * 8 - a), *r) if start * 8 <= a < (start + 4) * 8 else (a, d, *r) for a, d, *r in lead.notes]; spot = 74
                for b in range(start + 4, start + 8):
                    _, notes, _, fit, m = here(b * 8); sc = [p for p in range(62, 87) if p % 12 in fit]; ch = [p for p in range(62, 87) if p % 12 in notes[:3]]; kind = "hold" if b == start + 7 else k.choice(("fours", "fours", "sweep", "climb"))
                    if kind == "hold": p = near(81, notes, 70, 86); lead.add(b * 8, 8, p, 114); continue
                    if kind == "sweep": i = min(len(ch) - 6, max(0, ch.index(near(spot, notes[:3], 62, 86)) - 2)); line = [ch[i + q] for q in (0, 1, 2, 3, 4, 5, 4, 3, 2, 1, 2, 3, 4, 5, 4, 3)] if i >= 0 and len(ch) >= 6 else None
                    if kind != "sweep" or line is None:
                        i = sc.index(near(spot, fit, 62, 86)); rising = kind == "climb" or i < len(sc) // 2; i = min(i, len(sc) - 7) if rising else max(i, 6); g = 1 if rising else -1; line = [sc[i + g * (x + q)] for x in range(4) for q in range(4)]
                    for q, p in enumerate(line): lead.add(b * 8 + q / 2, .5, p, 110 if q % 4 == 0 else 98)
                    spot = line[-1]
            harmony and thirds(start, start + 8)
        elif c == "E": p = near(79 + up, here((start + 2) * 8)[1], 70, 86); lead.add((start + 2) * 8, 16, p, 112); q = near(p - 4, here((start + 2) * 8)[1], 60, p - 3); twin.add((start + 2) * 8, 16, q, 106); sing_last = near(voice.notes[-1][2] + 2, here(start * 8)[1], 64, 81); voice.add(start * 8, 8, sing_last, 104)
    for n, (start, c) in enumerate(zip(starts, form)):                       # the guitar answers where the voice breathes
        if c != "C" and not (c == "V" and n and form[n - 1] == "V"): continue
        for b in range(start + 1, start + BARS[c], 2):
            held = [(max(q[0], b * 8), q[0] + q[1]) for q in voice.notes if q[0] < b * 8 + 8 and q[0] + q[1] > b * 8]; free = max([e for _, e in held], default=b * 8); begin = math.ceil(max(free - 2, b * 8 + 4)); following = min([q[0] for q in voice.notes if q[0] >= b * 8 + 6], default=s.bars * 8); room = min(int(following), b * 8 + 8) - begin
            if room < 2 or k.random() < .25: continue
            _, notes, _, fit, _ = here(begin); sc = [p for p in range(66, 87) if p % 12 in fit]; i = sc.index(near(k.choice((74, 77, 81)), notes, 66, 86)); g = k.choice((1, -1)) if 4 <= i < len(sc) - 4 else 1 if i < 4 else -1
            for q in range(room): lead.add(begin + q, 1, sc[max(0, min(len(sc) - 1, i + g * q))], 88)

    # ---------------------------------------------------- the band
    def hit(at, name, vel): drums.add(at, .5, DRUM[name], vel)
    gallop = speed and k.random() < .6; figure = k.choice(((0, 1, 2, 3, 4, 3, 2, 1), (0, 2, 1, 2, 3, 2, 1, 2), (0, 2, 4, 2, 3, 2, 1, 2), (0, 1, 2, 4, 3, 2, 4, 2))); stroke = k.choice(((0, 3, 6), (0, 3, 4, 6), (0, 2, 3, 6), (0, 3, 6, 7), (0, 4))); kick = k.choice(((0, 3, 4), (0, 4, 5), (0, 3, 4, 7), (0, 1, 4)))
    bare = k.random() < (.95 if ballad else .55); fills = [[k.choice(("snare", "snare", "hi", "mid", "low")) for _ in range(8)] for _ in range(3)]; stab = k.choice(((0, 3, 6), (0, 3), (0, 2, 4))); silence = k.random() < .6; seen = 0
    for b, (c, i, up, names) in enumerate(bars):
        at = b * 8; root, notes, low, fit, m = here(at); fifth = 6 if "b5" in names[0] else 7; r = near(45, [root], 40, 51); lowest = near(33, [low], 28, 39); seen += c == "V" and i == 0; quiet = c == "V" and bare and seen == 1; after = bars[b + 1][0] if b + 1 < len(bars) else None; change = after is not None and bars[b + 1][1] == 0; burst = change and after == "C" and c == "P"
        if b == s.bars - 1: continue
        up4 = [p for p in range(62, 90) if p % 12 in notes[:3]]; hand = sorted({near(x, notes) for x in (57, 61, 65, 69)})
        if b == s.bars - 2:
            for iv in (0, 7, 12): rhythm.add(at, 16, r + iv, 112)
            for p in (r, *up4[:4]): piano.add(at, 16, p, 104)
            for p in hand: strings.add(at, 16, p, 84)
            bass.add(at, 16, lowest, 108); [hit(at, x, 118) for x in ("crash", "kick", "snare")]; continue
        halves = [(at, 8)] if len(names) == 1 else [(at, 4), (at + 4, 4)]
        if burst:                                                       # everybody together, and then nothing but the voice: the chorus is about to begin
            for n, q in enumerate(stab):
                d = (stab[n + 1] if n + 1 < len(stab) else 8 if not silence else q + 1) - q
                for iv in (0, fifth, 12): rhythm.add(at + q, d, r + iv, 112)
                bass.add(at + q, d, lowest, 108); [hit(at + q, x, 112) for x in ("crash", "kick", "snare")]; [piano.add(at + q, d, p, 96) for p in up4[:4]]
            if not silence: [hit(at + 6 + q / 2, x, 104 + 4 * q) for q, x in enumerate(("snare", "hi", "mid", "low")) if at + 6 + q / 2 > at + stab[-1]]
            continue
        # piano: waves of eighths, chords on the beat in the chorus. strings: long chords, and one high line over the chorus
        for a, d in halves:
            _, nn, _, _, _ = here(a); ladder = [p for p in range(60 if c == "I" else 62, 90) if p % 12 in nn[:3]]; h = sorted({near(x, nn) for x in (57, 61, 65, 69)})
            if c == "I": [piano.add(a + q, 1, p - 12, 56 + 6 * (q == 0)) for q, p in enumerate([ladder[j % 5] for j in figure][:d])]
            elif c in "VP" or ballad or c == "R" and not speed: [piano.add(a + q, 1, ladder[min(len(ladder) - 1, figure[q])], (64 if c == "V" else 76) + 8 * (q % 4 == 0)) for q in range(d)]
            elif c == "C": [piano.add(a + q, 2, p, 84 - 6 * (q % 4 > 0)) for q in range(0, d, 2) for p in h[1:]]
            if not quiet and c != "I" and not (clean and c == "V"): [strings.add(a, d, p, 84 if c in "CR" else 66) for p in h]
            if c == "C" or c == "P" and i >= 4: strings.add(a, d, near(82 + (i % 4 == 2) * 3, nn, 76, 90), 84)
        if c == "I": piano.add(at, 8, r, 58)
        # rhythm guitar
        if c != "I" and not quiet:
            for a, d in halves:
                rt, nn, _, _, _ = here(a); g = near(45, [rt], 40, 51); f = 6 if "b5" in names[(a - at) // 4 if len(names) > 1 else 0] else 7; power = lambda q, z, v: [rhythm.add(a + q, z, g + iv, v) for iv in (0, f, 12)]
                if gallop and c in "RS" or speed and c == "V":
                    for q in range(0, d, 2): power(q, 1, 108) if q % 4 == 0 or c != "V" and q in stroke else rhythm.add(a + q, 1, g, 92, True); [rhythm.add(a + q + e, .5, g, 90, True) for e in (1, 1.5)]
                elif c == "V" and not clean: [rhythm.add(a + q, 1, g, 94 if q % 4 == 0 else 84, True) for q in range(d)]
                elif c == "P" and i < 4 or ballad and c != "C": power(0, d, 100)
                else: cut = [q for q in stroke if q < d] + [d]; [power(x, y - x, 110 if c in "RCSE" else 98) for x, y in zip(cut, cut[1:])]
        # bass: eighths, and a step towards the next chord
        if c != "I":
            goal = near(lowest, [here(min(s.bars * 8 - 9, at + 8))[2]], 28, 40)
            for a, d in halves:
                lo = near(33, [here(a)[2]], 28, 39); step_ = [p for p in range(28, 42) if p % 12 in fit and 0 < abs(p - goal) <= 2]
                if quiet or ballad and c == "V" or c == "P" and i < 4 and not speed: bass.add(a, d - (d > 4) * 2, lo, 92); d > 4 and bass.add(a + 6, 2, near(lo + 7, here(a)[1], 28, 47), 86)
                else: [bass.add(a + q, 1, k.choice(step_) if q == d - 1 and a + d == at + 8 and goal != lo and step_ else lo + 12 if c == "C" and q in (3,) else lo, 102 if q % 4 == 0 else 90) for q in range(d)]
        # drums
        if c == "I":
            if i == 3: [hit(at + q, "stick", 82) for q in (0, 2, 4, 6)]
            continue
        stop = 4 if change else 8; fast = speed and c in "RCS"
        if i % 4 == 0 and not (quiet and i): hit(at, "crash", 110 if c in "RCS" else 90)
        if c == "P" and i >= 4 and not ballad:                            # the climb: the snare on every beat, louder and louder
            [hit(at + q, "kick", 98) for q in range(0, 8, 2)]; [hit(at + q, "snare", 70 + 7 * (i - 4) + 2 * q) for q in range(0, 8, 1 if i == 6 else 2)]; continue
        if fast: [hit(at + q, "kick", 104) for q in range(0, stop, 2)]; [hit(at + q, "snare", 106) for q in range(1, stop, 2)]; [hit(at + q, "ride" if c == "S" else "open", 84) for q in range(0, stop, 2) if q or i % 4]      # twice as fast as the tune
        else:
            slow = quiet or c == "P" or ballad and c == "V"; cym = "open" if c == "C" and not clean and not ballad else "ride" if c in "CS" else "hat"
            [hit(at + q, cym, 86 if q % 2 == 0 else 62) for q in range(0, stop, 2 if cym == "open" else 1) if q or i % 4]; [hit(at + q, "kick", 102) for q in ((0, 5) if slow else kick) if q < stop]; [hit(at + q, "stick" if quiet and ballad else "snare", 88 if quiet else 108) for q in ((4,) if slow else (2, 6)) if q < stop]
        if change: [hit(at + 4 + q / 2, x, 90 + 3 * q) for q, x in enumerate(fills[b % 3])]
    for p in (lead, twin):                                                 # one string at a time: a held note makes way for the next
        p.notes.sort(key=lambda q: (q[0], -q[3])); out = []
        for q in p.notes:
            if out and q[0] == out[-1][0]: continue
            if out and out[-1][0] + out[-1][1] > q[0]: out[-1] = (out[-1][0], q[0] - out[-1][0], *out[-1][2:])
            out.append(q)
        p.notes = [q for q in out if q[1] > 0]
    for name in [q for q, p in s.parts.items() if not p.notes]: del s.parts[name]
    return s, *st["drive"], dict(mode=mode, form=form, rise=rise, **{c: " ".join(plan[c]) for c in "VPC"})
