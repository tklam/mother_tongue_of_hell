"""Composes original songs from a number. The same style and seed always give the same song.
  python3 tools/band/compose.py --style neoclassical --seed 7            one song: MIDI, tabs, mix
  python3 tools/band/compose.py --count 20 --seed 100 --silent           twenty in any style, MIDI and tabs only
Files go to .voice_build/band/songs/ or --out. Styles: neoclassical, shred, opening, anthem, sixties, jpop, jazz, lofi.

HOW A SONG IS MADE
No AI model, no recording of a song and no existing melody is used when a song is made. There are three ingredients: rules of harmony, rhythm and melody,
written down in this file and in jsong.py; short tables of common building blocks (chord progressions, rhythms of phrases, drum patterns); and a generator of
pseudo-random numbers, which makes the choices that the rules leave open. The generator is started from the style and the seed, so "jazz 12" makes the same
choices on every machine, and "jazz 13" makes others. The program was written by AI; what it does is ordinary arithmetic, and can be followed step by step.

Time is counted in eighth notes, eight to a bar. Pitches are MIDI numbers: 60 is the middle C, and 12 more is an octave higher.

There are two ways of composing. Both begin with the plan (1) and end with the sound (6).
  A. Rock styles and jpop: song() in jsong.py. It chooses whole progressions, and then searches for the best melody over them.
  B. Jazz and lo-fi: compose() below. It walks from chord to chord, and then walks a melody over them. (--plain uses this way for the rock styles too.)

1. THE PLAN
   Drawn by lot, within the habits of the style (the table STYLES): minor or major, one of the twelve keys, the order of the sections, and the speed.
   Sections are I intro, R riff, V verse (A-melody), P pre-chorus (B-melody), C chorus, S solo and E ending; I and E have 4 bars, the others 8.
   The speed is then moved to the nearest of 960/4, 960/5, 960/6 ... beats a minute. There, a whole number of the 16 swells a second (see 6) falls on every beat.

2A. CHORDS, ROCK AND JPOP
   Every kind of section gets one progression of eight bars from a table of common ones, and keeps it each time it comes back. The tables are written as if in C,
   and moved to the key of the song. The end of a section is changed so that it leads into the next: before a chorus it ends on a chord that wants to go on,
   G or E7. In about two songs out of three the last chorus is 1 to 3 semitones higher, and the bar before it holds the chord that opens the new key.
2B. CHORDS, JAZZ AND LO-FI
   A walk through a table of which chord may follow which (SOFT; NEXT for --plain). A chord that is listed twice is twice as likely. SOFT mostly goes round the
   circle of fifths, as jazz does. A walk that does not end on a chord that leads on is thrown away and begun again. Half of the time bars 5 and 6 repeat bars 1
   and 2, so that the second half answers the first. In four songs out of five the chorus takes a progression common in Japanese songs instead (ROADS).

3A. MELODY, ROCK AND JPOP: a search for the cheapest path
   a. Rhythm. A tune has four phrases of two bars: a line, its answer, the line again, and a way out. Their rhythms come from a table and are varied a little;
      the third always has the rhythm of the first, because what comes back is what one remembers. A phrase may begin before its bar.
   b. Wishes. Three things are drawn for a phrase: a shape (how high it starts, peaks and ends), a motif (its steps: mostly small, a leap now and then, and after a
      leap it turns back), and a taste (a small random liking for some notes, which makes two songs over the same chords differ).
   c. Price. Every note of the scale within reach of a voice gets a price at every moment. It is dear to be far from the shape, outside the chord on a strong beat or a
      long note, or a semitone above the root. Moving has a price too: steps are cheap, leaps dear, a tritone, a seventh or more very dear, and so is leaving the motif.
   d. Search. Moment by moment, the program keeps the cheapest way to reach each note (dynamic programming, as in the Viterbi algorithm). At the end the cheapest of
      all is the melody: the best line as a whole, and not the best next note each time. A last chorus that closes at home is made to end on the home note.
   The chorus lies higher than the verses. The intro plays the first half of the chorus tune alone and quietly, so that one knows it when it comes with the whole band.
3B. MELODY, JAZZ AND LO-FI: an idea and what becomes of it
   An idea is two bars of note lengths and, for each note, how many steps of the scale to go up or down. A tune puts ideas in an order such as a-a-b-c: the idea,
   the idea again, something else, and a close; the third time an idea comes, its steps may be turned upside down. The walk is pulled back when it strays from the middle
   of the voice, and a long note, or one on the first or third beat, moves to the nearest note of the chord. Some sections keep to five notes of the scale (FIVE).

4. SOLOS AND ANSWERS
   A singing solo is made like a melody, higher. A fast one is put together bar by bar, in sixteenths: chords broken up and down over two octaves (sweep), groups of
   four notes that climb or fall along the scale (fours, climb), trills (B only), and a long note at the end. Each bar begins near the note where the last one stopped.
   The second guitar follows the first two steps of the scale lower, in thirds. In A, a guitar fills the places where the voice breathes.

5. THE BAND
   The other instruments follow the chords by patterns that are drawn once for each song, so that a song keeps its own groove: where the guitar strikes, where the kick drum
   falls, the figure of the piano, the fills. The bass plays the root and steps towards the next chord; in jazz it walks, a note on every beat. A rhythm guitar plays power
   chords, or the muted low note. In A the drums climb through the B-melody, everybody stops, and the chorus bursts in. Every eighth bar or so has a fill.
   A note too high, too low or too wide for the hand is no use on a stage: fingering() in engine.py finds a string and a fret for every note, with the least travel of the
   hand, by the same kind of search as in 3A. That gives the tabs, and the fingers of the players in the videos.

6. THE SOUND (engine.py)
   Each part is written as MIDI and played by recorded samples, with tiny differences in time and strength as people have. The guitars go through computed amplifiers. Every
   section is mixed anew, and whoever has the tune stands in front. Then everything above the bass swells gently 16 times a second, highest on the beat, which may help some
   people focus. The whole song is set to -14 LUFS.

Different numbers give different choices at every step, so the songs are practically endless. The styles set habits (speed, harmony, drums, guitars), never anybody's melody;
a likeness to an existing tune could still happen by chance, as it can to anybody who writes songs. So listen before you publish."""
import argparse, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import *
import jsong
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = ROOT + "/.voice_build/band/soundfont/MuseScore_General.sf3"
MINOR, MAJOR = (0, 2, 3, 5, 7, 8, 10), (0, 2, 4, 5, 7, 9, 11)
# which chord may follow which (0 is home); the shaky diminished chord is left out
NEXT = {MINOR: {0: (5, 5, 3, 6, 2, 4), 2: (5, 3, 6), 3: (6, 4, 0, 5), 4: (0, 5), 5: (6, 6, 2, 3, 4), 6: (0, 2, 2, 5)},
        MAJOR: {0: (4, 5, 3, 2), 1: (4, 4, 3), 2: (5, 3), 3: (4, 4, 0, 1, 2), 4: (5, 0, 2, 3), 5: (3, 3, 1, 2, 4)}}
STYLES = {  # speeds; chance of minor; forms; how hard the amplifiers are pushed; note lengths the voice likes (1 is an eighth)
    "neoclassical": dict(bpm=(150, 184), minor=1, forms=("IRVPCSCE", "IRVVPCSE", "IRVCSSCE"), drive=(9, 14), cells=(1, 2, 2, 3, 4), solo="fast", raised=.9),
    "shred": dict(bpm=(168, 208), minor=1, forms=("RVCSSCE", "RVPCSSE", "RRVCSCE"), drive=(12, 16), cells=(1, 1, 2, 2, 3), solo="fast", raised=.5),
    "opening": dict(bpm=(148, 182), minor=.7, forms=("IRVPCSE", "CRVPCE", "RVVPCCE"), drive=(8, 13), cells=(1, 1, 2, 3, 3), solo="mixed", raised=.3),
    "anthem": dict(bpm=(76, 112), minor=.35, forms=("IVPCSCE", "IVVCSCE", "IVCVCE"), drive=(5, 11), cells=(1, 1, 2, 2, 3), solo="song", raised=.3),
    "sixties": dict(bpm=(108, 142), minor=.2, forms=("RVVPVSE", "CVVPCE", "IVCVSCE"), drive=(1.6, 3), cells=(1, 1, 2, 2, 4), solo="song", raised=.3)}
STYLES["jazz"] = dict(bpm=(112, 196), minor=.4, forms=("IVVCVSSCVE", "IVVCSSVE", "VVCSSCVE"), drive=(1, 1), cells=(1, 1, 2, 2, 3, 3), solo="song", raised=1)
STYLES["jpop"] = dict(bpm=(120, 150), minor=.3, forms=("RVPCSCE",), drive=(5, 10), cells=(1, 1, 2, 2, 3), solo="song", raised=.3)
STYLES["lofi"] = dict(bpm=(68, 90), minor=.5, forms=("IVVCVSCE", "IVCVCE", "IVVCSVE"), drive=(1, 1), cells=(1, 2, 2, 3, 4), solo="song", raised=.3)
SOFT = {MINOR: {0: (3, 5, 1, 1), 1: (4,), 2: (5, 3), 3: (6, 1, 4), 4: (0, 0, 5), 5: (1, 1, 3), 6: (2,)},          # jazz and lo-fi: round the circle of fifths
        MAJOR: {0: (5, 1, 3, 2), 1: (4,), 2: (5,), 3: (1, 4, 2), 4: (0, 0, 2), 5: (1, 1, 3)}}
# The five notes of the yonanuki scales. Chords: the "royal road", and 6-4-5-1
FIVE = {MINOR: (0, 2, 3, 7, 8), MAJOR: (0, 2, 4, 7, 9)}; ROADS = {MINOR: ((5, 6, 4, 0), (0, 5, 6, 2)), MAJOR: ((3, 4, 2, 5), (5, 3, 4, 0))}
BARS = dict(I=4, R=8, V=8, P=8, C=8, S=8, E=4)
LABEL = dict(I="Intro", R="Riff", V="Verse", P="Pre-chorus", C="Chorus", S="Solo", E="Ending")

def compose(style, seed, japan=True):
    """Returns (song, drive, lead drive)."""
    if japan and style not in ("jazz", "lofi"): return jsong.song(style, seed, STYLES[style], random.Random(f"song/{style}/{seed}"))[:3]
    k = random.Random(f"{style}/{seed}"); st = STYLES[style]
    mode = MINOR if k.random() < st["minor"] else MAJOR; home = k.randrange(12); form = k.choice(st["forms"]); lift = k.choice((0, 0, 2, 3, -2)) if style != "sixties" else 0
    soft = style in ("jazz", "lofi"); follow = (SOFT if soft else NEXT)[mode]; lift = 0 if soft else lift
    starts, at = [], 0
    for c in form: starts.append(at); at += BARS[c]
    s = Song(f"{style.capitalize()} {seed}", focus_speed(k.randint(*st["bpm"])), at, [(b, LABEL[c]) for b, c in zip(starts, form)])
    voice = s.part("voice", "Voice (guide melody)", 80, vibrato=True); lead = s.part("lead", "Lead guitar", 27, vibrato=True); twin = s.part("twin", "Second lead guitar", 27, vibrato=True)
    rhythm = s.part("rhythm", "Rhythm guitar", 27, muted=28); bass = s.part("bass", "Bass", 33 if style == "sixties" else 34)
    piano = s.part("piano", "Piano", 0); strings = s.part("strings", "Strings", 48); drums = s.part("drums", "Drums", 0 if style == "sixties" else 16, drums=True)
    if soft:
        voice.name, voice.program = ("Saxophone", 65) if style == "jazz" else k.choice((("Vibraphone", 11), ("Flute", 73), ("Electric piano melody", 4)))
        lead.program = 26; bass.program = 32 if style == "jazz" else 33; piano.program = 0 if style == "jazz" else k.choice((4, 4, 0)); strings.program = 89; drums.program = 40 if style == "jazz" else 0
        if style == "jazz": s.louder = dict(drums=-5, voice=4, lead=1.5)          # the one who plays the tune stands in front
        s.swing = k.choice((.25, .3, 1 / 3)) if style == "jazz" else k.choice((.12, .2, 1 / 3)); s.dusty = style == "lofi"
    raised = mode is MINOR and k.random() < st["raised"]

    # -------------------------------------------------------- harmony
    def scale(tonic, deg):                                     # the notes that fit a chord; the fifth chord in minor may take the leading note
        return [(tonic + n + (1 if raised and deg == 4 and i == 6 else 0)) % 12 for i, n in enumerate(mode)]
    def triad(tonic, deg): q = scale(tonic, deg); return [q[deg], q[(deg + 2) % 7], q[(deg + 4) % 7]]
    def walk(n, first, last):
        while True:
            c = [first]
            while len(c) < n: c.append(k.choice(follow[c[-1]]))
            if c[-1] in last: return c
    def eight(first, last):                                    # half of the time the second four answer the first four
        if k.random() < .5: return walk(8, first, last)
        a = walk(4, first, (0, 2, 3, 4, 5, 6)); b = a[:2]
        while True:
            c = b + [k.choice(follow[b[-1]])]; c.append(k.choice(follow[c[-1]]))
            if c[-1] in last: return a + c
            if k.random() < .05: return walk(8, first, last)           # those two chords may never get there
    open_end = (4, 6) if mode is MINOR and not soft else (4,); hook = k.choice((5, 3, 0, 5) if mode is MINOR else (3, 0, 5, 3))
    plan = {"R": eight(0, open_end), "V": eight(0, open_end), "P": eight(k.choice((3, 5)), open_end), "C": eight(hook, (0,) + open_end), "S": eight(0, open_end)}
    plan["I"] = plan[k.choice("RVC")][:4]; plan["E"] = [1 if soft else k.choice((3, 5)), 4, 0, 0]
    dice = random.Random(f"japan/{style}/{seed}"); five = set()      # numbers of its own: without the Japanese parts the song is as it was
    if japan:
        if dice.random() < .8: road = dice.choice(ROADS[mode]); plan["C"] = [*road, *road[:3], dice.choice(open_end)]
        five = {"C"} | {c for c in "VPRS" if dice.random() < .6}
    bars = [(c, i, (home + (lift if c in "CSE" else 0)) % 12, plan[c][i]) for c in form for i in range(BARS[c])]
    def near(p, pcs, low=0, high=127):
        ok = [q for q in range(max(low, p - 12), min(high, p + 12) + 1) if q % 12 in pcs]; return min(ok, key=lambda q: (abs(q - p), q))
    def ladder(b, low, high, pcs=None): _, _, t, d = bars[b]; pcs = pcs or triad(t, d); return [p for p in range(low, high + 1) if p % 12 in pcs]

    # -------------------------------------------------------- melodies: a two-bar idea, its answer, something new, and a close
    def beat(cells, room):
        out = []
        while room: d = k.choice([c for c in cells if c <= room]); out.append(d); room -= d
        return out
    def idea(cells):
        rest = k.choice((0, 0, 1, 2)); r = [-rest] * bool(rest) + beat(cells, 8 - rest) + beat(cells, 8)
        return r, [k.choice((-2, -1, -1, 0, 1, 1, 2, 3, -3)) for _ in r]
    def close(cells): r = beat(cells, 8) + beat(cells, 2) + [4, -2]; return r, [k.choice((-2, -1, 0, 1, 1)) for _ in r]
    def tune(cells):
        a, b, c = idea(cells), idea(cells), close(cells); form2 = k.choice(("aabc", "abac", "aaac", "abbc")); turn = [k.choice((-1, 1)) * m for m in a[1]]
        return [a if f == "a" and i != 2 else (a[0], turn) if f == "a" else b if f == "b" else c for i, f in enumerate(form2)]
    def sing(part, start, lines, centre, low, high, vel, pure=False):
        p = centre
        for n, (r, moves) in enumerate(lines):
            at = 0
            for d, m in zip(r, moves):
                if d > 0:
                    b = start + n * 2 + at // 8; _, _, t, deg = bars[b]; fit = scale(t, deg)
                    if pure: fit = [q for q in fit if (q - t) % 12 in FIVE[mode]]
                    pull = (centre - p) // 5; rung = [q for q in range(low, high + 1) if q % 12 in fit]; i = rung.index(near(p, fit, low, high))
                    p = rung[max(0, min(len(rung) - 1, i + m + pull))]
                    if at % 4 == 0 or d >= 3: p = near(p, triad(t, deg), low, high)
                    part.add((start + n * 2) * 8 + at, d, p, vel + 6 * (at % 4 == 0))
                at += abs(d)
    tunes = {c: tune(st["cells"]) for c in "VPCR"}; tunes["S"] = tune(st["cells"])

    # -------------------------------------------------------- habits of this song
    def grid(must, chance): return [i for i in range(8) if i in must or k.random() < chance]
    strokes = {c: grid((0,), .35) for c in "RVPCS"}; kicks = {c: grid((0,), .3) for c in "IRVPCS"}; figure = [0] + [k.randrange(5) for _ in range(7)]
    gallop = k.random() < {"neoclassical": .7, "shred": .8, "opening": .35}.get(style, 0); heavy = style not in ("anthem", "sixties", "jazz", "lofi")
    quiet_verse = k.random() < (.9 if style == "anthem" else .4); keys = style in ("neoclassical", "anthem") or k.random() < .5; double = k.random() < (.9 if style in ("neoclassical", "shred") else .25)
    cym = {c: k.choice(("hat", "ride")) for c in "IRVPCS"}; cym["C"] = k.choice(("open", "ride")) if heavy else k.choice(("ride", "hat")); bass_walks = style == "sixties" or k.random() < .3
    half = k.random() < .5                                     # the pre-chorus at half speed
    seen = {}
    for start, c in zip(starts, form):
        n = seen[c] = seen.get(c, 0) + 1
        if c == "V": sing(voice, start, tunes["V"], 64, 57, 72, 86, "V" in five)
        elif c == "P": sing(voice, start, tunes["P"], 67, 59, 74, 92, "P" in five)
        elif c == "C": sing(voice, start, tunes["C"], 72, 62, 79, 104, "C" in five)
        elif c == "R": sing(lead, start, tunes["R"], 76, 67, 86, 104, "R" in five)
        elif c == "S":
            fast = st["solo"] == "fast" or st["solo"] == "mixed" and k.random() < .5
            if not fast: sing(lead, start, tunes["S"] if n == 1 and not soft else tune((1, 1, 1, 2, 3) if soft else st["cells"]), 69 if soft else 77, 57 if soft else 66, 81 if soft else 86, 96 if soft else 108, "S" in five)
            else:
                spot = 76
                for b in range(start, start + 8):
                    _, _, t, d = bars[b]; kind = k.choice(("sweep", "fours", "fours", "trill", "climb")) if b < start + 7 else "hold"
                    sc, ch = ladder(b, 60, 86, scale(t, d)), ladder(b, 60, 86)
                    i = sc.index(near(spot, scale(t, d), 60, 86)); j = ch.index(near(spot, triad(t, d), 60, 86)); line = []
                    if kind == "sweep": j = max(0, min(len(ch) - 6, j - 2)); line = [ch[j + q] for q in (0, 1, 2, 3, 4, 5, 4, 3, 2, 1, 2, 3, 4, 5, 4, 3)]
                    elif kind == "trill": i = max(2, min(len(sc) - 3, i)); line = [sc[i + q] for q in (0, 1, 0, 1, 0, 1, 0, -1) + (1, 2, 1, 2, 1, 2, 1, 0)]
                    elif kind in ("fours", "climb"):
                        up = i < len(sc) // 2 if kind == "fours" else True; i = min(i, len(sc) - 7) if up else max(i, 6); sign = 1 if up else -1
                        line = [sc[i + sign * (g + q)] for g in range(4) for q in range(4)]
                    else: line = []
                    for q, p in enumerate(line): lead.add(b * 8 + q / 2, .5, p, 110 if q % 4 == 0 else 98)
                    if kind == "hold": p = near(spot + 2, triad(t, d), 64, 86); lead.add(b * 8, 8, p, 114)
                    spot = (line or [p])[-1]
            if style in ("neoclassical", "shred", "opening") and (n > 1 or k.random() < .6):      # a second guitar below, in the key
                for at, d, p, v, _ in [q for q in lead.notes if start * 8 <= q[0] < start * 8 + 64]:
                    _, _, t, deg = bars[int(at // 8)]; fit = scale(t, deg); rung = [q for q in range(50, 87) if q % 12 in fit]; twin.add(at, d, rung[rung.index(p) - 2], v - 4)
        elif c == "E":
            p = near(79, triad(*bars[start + 2][2:]), 70, 86); lead.add((start + 2) * 8, 16, p, 112)

    # -------------------------------------------------------- the band, bar by bar
    def hit(at, name, vel): drums.add(at, .5, DRUM[name], vel)
    fills = [[k.choice(("snare", "hi", "mid", "low", "snare")) for _ in range(8)] for _ in range(3)]
    def lounge(b, c, i, t, d):
        """A bar of jazz or lo-fi: chords with sevenths and ninths, a walking or a lazy bass, a ride cymbal or a soft beat."""
        at = b * 8; fit = scale(t, d); colour = [fit[(d + q) % 7] for q in (2, 6, 1 if mode is MAJOR and d in (0, 1, 3, 4, 5) or mode is MINOR and d in (0, 2, 3, 5, 6) else 0, 4)]
        if (colour[2] - fit[d]) % 12 == 1: colour[2] = fit[d]                                # never a ninth that grinds
        hand = sorted({near(x, [p]) for x, p in zip((55, 59, 63, 67), colour)}); root = near(33, [fit[d]], 28, 39); jazz = style == "jazz"
        if b == s.bars - 1: return
        if b == s.bars - 2:
            for p in hand: piano.add(at, 16, p, 74)
            bass.add(at, 16, root, 90); hit(at, "crash", 60); hit(at, "kick", 70); return
        for q, z in comps[(b + (c == "C")) % 2]:
            for p in hand: piano.add(at + q, z, p, (66 if jazz else 74) - 8 * (q % 2))
        if not jazz:
            for p in hand[:3]: strings.add(at, 8, p, 50)
        if c == "I": return
        if jazz:
            _, _, t2, d2 = bars[b + 1]; goal = near(root, [scale(t2, d2)[d2]], 28, 40); third, fifth = near(root + 4, [fit[(d + 2) % 7]]), near(root + 7, [fit[(d + 4) % 7]])
            for q, p in enumerate((root, *k.choice(((third, fifth), (fifth, third), (third, root + 12 if root < 32 else fifth))), goal + k.choice((-1, 1)) if goal > 28 else goal + 1)): bass.add(at + q * 2, 2, p, 92 + 5 * (q % 2))
            for q, v in ((0, 74), (2, 88), (3, 62), (4, 74), (6, 88), (7, 62)): hit(at + q, "ride", v)
            for q in (2, 6): hit(at + q, "hat", 60)
            for q in range(0, 8, 2): hit(at + q, "kick", 36)
            if k.random() < .45: hit(at + k.choice((1, 3, 5, 7)), "snare", k.randint(42, 66))
            if i == 7: [hit(at + q, "snare", 58 + 4 * q) for q in (4, 5, 6, 7)]
        else:
            for q, z in lazy: bass.add(at + q, z, root if q < 6 else near(root + 7, [fit[(d + 4) % 7]]), 90)
            if i == 7: hit(at, "kick", 86); hit(at + 2, "snare", 72); return                 # a breath before the next part
            for q in kicks["V"]: 
                if q not in (2, 6): hit(at + q, "kick", 90)
            for q in (2, 6): hit(at + q, "stick" if c == "V" and rim else "snare", 78)
            for q in range(8): hit(at + q, "hat", (58 if q % 2 == 0 else 42) + k.randint(-5, 5))
    comps = [k.choice((((0, 3), (3, 4)), ((1, 2), (5, 2)), ((0, 2), (5, 3)), ((3, 2), (7, 1)), ((0, 5), (5, 3)), ((0, 7),), ((1, 1), (4, 3)))) for _ in range(2)]
    lazy = k.choice((((0, 3), (3, 3), (6, 2)), ((0, 5), (5, 1), (6, 2)), ((0, 4), (5, 3)), ((0, 2), (3, 4)))); rim = k.random() < .5
    for b, (c, i, t, d) in enumerate(bars):
        if soft: lounge(b, c, i, t, d); continue
        at = b * 8; ch = triad(t, d); root = near(45, ch[:1], 40, 51); low = root - 12; loud = c in "RCS" or c == "P" and heavy; final = b == s.bars - 2; after = b == s.bars - 1
        chord = [near(x, ch) for x in (57, 61, 65)]; chord = sorted(set(chord)); up = ladder(b, 64, 90); change = i == BARS[c] - 1 and c != "E"
        if after: continue
        if final:
            for iv in (0, 7, 12): rhythm.add(at, 16, root + iv, 112)
            for p in (root, *up[:4]): piano.add(at, 16, p, 104)
            for p in chord: strings.add(at, 16, p, 84)
            bass.add(at, 16, low, 108); [hit(at, x, 118) for x in ("crash", "kick", "snare")]; continue
        if c == "I" or c == "V" and quiet_verse or keys and c in "PC":      # broken chords: the piano, or a second colour under the chorus
            for q in range(8): piano.add(at + q, 1, up[figure[q] % len(up)], (64 if c in "IV" else 80) + 8 * (q % 4 == 0))
        if c == "I": piano.add(at, 8, root, 58)
        if keys and c != "I" and not (c == "V" and quiet_verse):
            for p in chord: strings.add(at, 8, p, 80 if loud else 62)
        # rhythm guitar
        if c != "I" and not (c == "V" and quiet_verse):
            if gallop and c in "RS":
                for q in range(0, 8, 2):
                    if q in strokes[c] or q == 0: [rhythm.add(at + q, 1, root + iv, 108) for iv in (0, 7, 12)]
                    else: rhythm.add(at + q, 1, root, 94, True)
                    for e in (1, 1.5): rhythm.add(at + q + e, .5, root, 90, True)
            elif c == "V" and heavy or c == "R" and heavy:
                for q in range(8):
                    if c == "R" and q in strokes[c]: [rhythm.add(at + q, 1, root + iv, 106) for iv in (0, 7, 12)]
                    else: rhythm.add(at + q, 1, root, 94 if q % 4 == 0 else 84, True)
            else:
                g = strokes[c if c in strokes else "C"] + [8]
                for a, z in zip(g, g[1:]): [rhythm.add(at + a, z - a, root + iv, 106 if loud else 92) for iv in (0, 7, 12)]
        # bass
        if c != "I":
            fifth = low + 7
            if bass_walks: third = near(low + 4, ch[1:2]); [bass.add(at + q * 2, 2, p, 98) for q, p in enumerate((low, third, fifth, low + 12 if i % 2 else third))]
            elif c == "V" and quiet_verse: bass.add(at, 6, low, 88); bass.add(at + 6, 2, fifth, 84)
            else: [bass.add(at + q, 1, low + 12 if c == "C" and q == 7 else low, 102 if q % 4 == 0 else 90) for q in range(8)]
        # drums
        if c == "I":
            if i == 3: [hit(at + q, "stick", 82) for q in (0, 2, 4, 6)]
            continue
        sec = c if c in kicks else "C"; stop = 4 if change else 8; slow = c == "P" and half or style == "anthem" and c == "V"
        if i % 4 == 0: hit(at, "crash", 110 if loud else 92)
        for q in range(0, stop, 2 if cym[sec] == "open" or slow and style == "anthem" else 1):
            if q or i % 4: hit(at + q, cym[sec], 86 if q % 2 == 0 else 64)
        if double and c in "RS": [hit(at + q / 2, "kick", 100 if q % 4 == 0 else 88) for q in range(stop * 2)]
        else: [hit(at + q, "kick", 102) for q in kicks[sec] if q < stop]
        for q in (4,) if slow else (2, 6):
            if q < stop: hit(at + q, "snare", 108 if loud else 96)
        if change:
            for q, x in enumerate(fills[b % 3]): hit(at + 4 + q / 2, x, 90 + 3 * q)
    for key in [q for q, p in s.parts.items() if not p.notes]: del s.parts[key]
    return (s, *st["drive"])

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("--style", choices=[*STYLES, "any"], default="any"); a.add_argument("--seed", type=int, default=1); a.add_argument("--count", type=int, default=1)
    a.add_argument("--silent", action="store_true"); a.add_argument("--plain", action="store_true", help="without the Japanese elements"); a.add_argument("--out", default=ROOT + "/.voice_build/band/songs"); a = a.parse_args()
    for seed in range(a.seed, a.seed + a.count):
        style = a.style if a.style != "any" else random.Random(seed).choice([*STYLES]); s, drive, lead_drive = compose(style, seed, not a.plain); name = f"{style}_{seed}"; out = f"{os.path.abspath(a.out)}/{name}"
        os.makedirs(out, exist_ok=True); s.midi(f"{out}/{name}.mid")
        for key in ("lead", "twin", "rhythm", "bass"):
            if key in s.parts: open(f"{out}/{name}_{key}.txt", "w").write(tab(s, key, BASS if key == "bass" else GUITAR, list("EADG") if key == "bass" else list("EADGBe"))[0])
        if not a.silent:
            s.render(f"{out}/{name}", FONT, drive, lead_drive, recorded=style not in ("jazz", "lofi") and os.path.exists(SFIZZ))
        else: print(name, round(s.bpm, 1), "bpm", s.bars, "bars")
