"""The Empty Chair: the pilot song, a 96-second opening. Run: python3 tools/band/empty_chair.py [folder]
Writes the MIDI file, the mix and the tabs. At 160 beats a minute the 16 swells a second, for concentration, are six to a beat. The soundfont is MuseScore_General.sf3, in .voice_build/band/soundfont/.

The idea: four friends and an empty chair. The piano keeps playing four notes and leaves the fifth beat silent.
In the last bar the fifth note comes, and with it the whole band.
Those four notes, B E F# G, are from the koto's hirajoshi tuning, so a koto shares them; it, too, keeps silent on the fifth."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import *
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else ROOT + "/.voice_build/band/empty_chair"
FONT = ROOT + "/.voice_build/band/soundfont/MuseScore_General.sf3"

INTRO, RIFF, VERSE, PRE, CHORUS, SOLO, END = 0, 4, 12, 28, 36, 52, 60
s = Song("The Empty Chair", 160, 64, [(INTRO, "Four notes"), (RIFF, "Riff"), (VERSE, "Verse"), (PRE, "Pre-chorus"), (CHORUS, "Chorus"), (SOLO, "Twin solo"), (END, "The fifth note")])
voice = s.part("voice", "Voice (guide melody)", 80, vibrato=True)
lead = s.part("lead", "Lead guitar (Yuna)", 27, vibrato=True)
twin = s.part("twin", "Second lead guitar (Akane)", 27, vibrato=True)
rhythm = s.part("rhythm", "Rhythm guitar (Akane)", 27, muted=28)
bass = s.part("bass", "Bass (Tomas)", 34)
piano = s.part("piano", "Piano (Odile)", 0)
strings = s.part("strings", "Strings (Odile)", 48)
drums = s.part("drums", "Drums (Bram)", 16, drums=True)

# ------------------------------------------------------------------ chords, one to a bar
CHORDS = ("Em C G D " "Em C G D Em C Am B " "Em D C G Am Em C D Em D C G Am Em C D " "C D Bm Em Am Bm D E "
          "D E C#m F#m D E A C#7 D E C#m F#m Bm C#m D E " "F#m D A E F#m D Bm C#7 " "D E A A").split()
assert len(CHORDS) == s.bars
def chord(name):
    root = name.rstrip("m7"); r = pitch(root + "2"); r += 12 if r < 40 else 0
    return r, (0, 3, 7) if name.endswith("m") else (0, 4, 7, 10) if name.endswith("7") else (0, 4, 7)
def tones(name, low, high):
    r, iv = chord(name); return [p for p in range(low, high + 1) if (p - r) % 12 in iv]

# ------------------------------------------------------------------ the voice
voice.line(VERSE, "r/2 E4/1 F#4/1 G4/2 G4/1 A4/1 | A4/1 F#4/3 D4/2 r/2 | r/2 E4/1 F#4/1 G4/1 G4/1 B4/2 | A4/1 B4/1 G4/4 r/2 |"
                  "r/2 C5/2 B4/1 A4/1 G4/1 A4/1 | B4/3 G4/1 E4/2 r/2 | r/1 E4/1 G4/1 G4/1 A4/1 G4/1 E4/2 | F#4/6 r/2 |"
                  "r/2 E4/1 F#4/1 G4/2 B4/1 B4/1 | A4/1 F#4/3 A4/2 r/2 | r/2 G4/1 A4/1 B4/1 B4/1 D5/2 | B4/1 A4/1 B4/4 r/2 |"
                  "r/2 C5/2 C5/1 B4/1 A4/1 C5/1 | B4/3 E4/1 G4/4 | A4/1 G4/1 A4/1 G4/1 E4/2 G4/2 | A4/6 r/2", 86)
voice.line(PRE, "G4/3 A4/3 B4/2 | A4/3 B4/3 D5/2 | D5/3 B4/3 F#4/2 | G4/6 r/2 | C5/3 B4/3 A4/2 | B4/3 D5/3 B4/2 | D5/2 D5/2 E5/2 F#5/2 | E5/5 r/1 C#5/1 E5/1", 92)
voice.line(CHORUS, "F#5/3 E5/3 D5/2 | E5/2 B4/2 r/1 B4/1 C#5/1 D5/1 | E5/3 C#5/3 B4/2 | C#5/2 A4/3 r/1 A4/1 B4/1 |"
                   "C#5/2 D5/2 C#5/1 D5/1 E5/2 | B4/3 E5/3 D5/2 | C#5/6 r/2 | r/4 C#5/2 F5/2 |"
                   "F#5/3 E5/3 D5/2 | E5/2 B4/2 r/1 B4/1 C#5/1 D5/1 | E5/3 G#5/3 E5/2 | F#5/2 C#5/3 r/1 A4/1 B4/1 |"
                   "D5/2 D5/1 C#5/1 B4/2 D5/2 | E5/2 E5/1 D5/1 C#5/2 E5/2 | F#5/3 E5/1 F#5/2 A5/2 | G#5/6 r/2", 104)

# ------------------------------------------------------------------ piano and strings
piano.line(INTRO, "B4/1 E5/1 F#5/1 G5/3 r/2 | B4/1 E5/1 F#5/1 G5/3 r/2 | B4/1 D5/1 G5/1 A5/3 r/2 | A4/1 D5/1 F#5/1 A5/3 r/2", 74)
for b in range(INTRO, RIFF):
    r, iv = chord(CHORDS[b]); piano.add(b * 8, 7, r, 60); piano.add(b * 8, 7, r + 7 if r < 48 else r - 5, 52)
for b in range(VERSE, SOLO):
    up = tones(CHORDS[b], 64, 84)
    if b < VERSE + 8:
        for i, k in enumerate((0, 1, 2, 3, 2, 1, 2, 1)): piano.add(b * 8 + i, 1, up[k], 62 + 8 * (i == 0))
    elif b >= PRE:
        for i, k in enumerate((0, 2, 1, 3, 2, 4, 3, 1)): piano.add(b * 8 + i, 1, up[min(k, len(up) - 1)], 78 + 10 * (i % 4 == 0))
piano.line(END + 2, "C#5/1 F#5/1 G#5/1 A5/3 r/2", 84)                    # alone again; then the fifth note
for p in (45, 52, 57, 61, 64, 69, 73, 85): piano.add((END + 3) * 8, 8, p, 108)
for b in [*range(RIFF, VERSE), *range(VERSE + 8, SOLO + 8), END, END + 1, END + 3]:
    for p in tones(CHORDS[b], 55, 70)[:4]: strings.add(b * 8, 8, p, 60 if b < PRE else 82)
    if CHORUS <= b < SOLO: strings.add(b * 8, 8, tones(CHORDS[b], 76, 90)[0], 84)

# ------------------------------------------------------------------ rhythm guitar and bass
def power(at, dur, root, vel=100, mute=False):
    for iv in (0, 7, 12): rhythm.add(at, dur, root + iv, vel, mute)
for b in range(RIFF, END + 2):
    r, _ = chord(CHORDS[b]); at = b * 8; low = r - 12 if r - 12 >= 28 else r
    if b < VERSE or b >= SOLO and b < END:                                 # gallop: hit, chug chug, hit ...
        for i, m in ((0, 0), (2, 1), (2.5, 1), (3, 0), (5, 1), (5.5, 1), (6, 0), (7, 1)):
            if m: rhythm.add(at + i, .5 if i != 7 else 1, r, 92, True)
            else: power(at + i, {0: 2, 3: 2, 6: 1}[i], r, 108)
    elif b < VERSE + 8: pass                                                # the verse begins without it
    elif b < PRE:
        for i in range(8): rhythm.add(at + i, 1, r, 96 if i % 4 == 0 else 84, True)
    elif b < PRE + 4: power(at, 8, r, 98)
    elif b < CHORUS: power(at, 3, r, 102); power(at + 3, 3, r, 102); power(at + 6, 2, r, 104)
    elif b < SOLO: power(at, 3, r, 110); power(at + 3, 3, r, 110); power(at + 6, 1, r, 106); power(at + 7, 1, r, 106)
    else: power(at, 3, r, 112); power(at + 3, 5, r, 112)
    if PRE <= b < PRE + 4: bass.add(at, 6, low, 96); bass.add(at + 6, 2, low + 7, 90)
    elif b >= END: bass.add(at, 3, low, 108); bass.add(at + 3, 5, low, 108)
    else:
        for i in range(8):
            n = low + 12 if CHORUS <= b < SOLO and i in (3, 7) else low + 7 if i == 7 else low
            bass.add(at + i, 1, n, 104 if i % 4 == 0 else 92)
power((END + 3) * 8, 8, 45, 115); bass.add((END + 3) * 8, 8, 33, 112)

# ------------------------------------------------------------------ lead guitars
RIFFS = ("E5/1 F#5/1 G5/1 B5/2 A5/1 G5/1 F#5/1 | G5/3 E5/3 G5/2 | D5/1 G5/1 A5/1 B5/2 A5/1 G5/2 | F#5/3 A5/3 D5/2 |"
         "E5/1 F#5/1 G5/1 B5/2 A5/1 G5/1 B5/1 | C6/3 B5/3 G5/2 | A5/1 B5/1 C6/1 B5/1 A5/1 G5/1 F#5/1 E5/1 | D#5/3 F#5/3 B5/2")
lead.line(RIFF, RIFFS, 104)
lead.line(CHORUS + 6, "r/6 C#5/1 E5/1 | F5/3 G#5/1 r/4", 92)                # an answer where the voice rests
A_MAJOR = [p for p in range(50, 90) if (p - 9) % 12 in (0, 2, 4, 5, 7, 9, 11)]
def below(p, k=2): return A_MAJOR[A_MAJOR.index(p) - k]
def both(at, dur, p, q, vel=104): lead.add(at, dur, p, vel); twin.add(at, dur, q, vel - 4)
for b, low in ((0, 66), (1, 66), (2, 64), (3, 64)):                         # broken chords, up and down
    t = tones(CHORDS[SOLO + b], low - 6, 86); first = next(i for i, p in enumerate(t) if p >= low)
    for i, k in enumerate((0, 1, 2, 3, 4, 5, 4, 3, 2, 1, 2, 3, 4, 5, 4, 3)):
        both((SOLO + b) * 8 + i / 2, .5, t[first + k], t[first + k - 1], 110 if i % 4 == 0 else 98)
top = A_MAJOR.index(pitch("C#6"))
for g in range(8):                                                           # falling in fours, two bars
    for i in range(4): p = A_MAJOR[top - g - i]; both((SOLO + 4) * 8 + g * 2 + i / 2, .5, p, below(p), 108 if i == 0 else 98)
start = A_MAJOR.index(pitch("B4"))
for g in range(4):                                                           # and climbing back
    for i in range(4): p = A_MAJOR[start + g + i]; both((SOLO + 6) * 8 + g * 2 + i / 2, .5, p, below(p), 108 if i == 0 else 98)
for i, (d, p, q) in enumerate(((1, "C#5", "G#4"), (1, "F5", "C#5"), (1, "G#5", "F5"), (1, "B5", "G#5"), (4, "C#6", "F5"))):
    both((SOLO + 7) * 8 + i, d, pitch(p), pitch(q), 112)
lead.line(END, "F#5/3 A5/5 | G#5/3 B5/5", 110); twin.line(END, "D5/3 F#5/5 | E5/3 G#5/5", 104)
both((END + 3) * 8, 8, pitch("C#6"), pitch("A5"), 118)                       # the fifth note

# ------------------------------------------------------------------ drums
def hit(at, name, vel=100): drums.add(at, .5, DRUM[name], vel)
def fill(b):
    for i, d in enumerate(("snare", "snare", "hi", "hi", "mid", "mid", "low", "low")): hit(b * 8 + 4 + i / 2, d, 92 + 3 * i)
for i in range(4): hit((RIFF - 1) * 8 + i * 2, "stick", 80)
for b in range(RIFF, END):
    at = b * 8; last = b + 1 in (VERSE, VERSE + 8, PRE, CHORUS, CHORUS + 8, SOLO, END)
    if b in (RIFF, RIFF + 4, VERSE, VERSE + 8, PRE, CHORUS, CHORUS + 4, CHORUS + 8, CHORUS + 12, SOLO, SOLO + 4): hit(at, "crash", 112)
    if b < VERSE or b >= SOLO:                                               # double kick under the gallop
        for i in (0, 2, 2.5, 3, 5, 5.5, 6, 7): hit(at + i, "kick", 104)
        snare, cym = (2, 6), "ride"
    elif b < VERSE + 8: [hit(at + i, "kick", 96) for i in (0, 3)]; snare, cym = (4,), "hat"
    elif b < PRE: [hit(at + i, "kick", 100) for i in (0, 3, 4)]; snare, cym = (2, 6), "hat"
    elif b < PRE + 4: [hit(at + i, "kick", 102) for i in (0, 5)]; snare, cym = (4,), "ride"
    elif b < CHORUS: [hit(at + i, "kick", 100) for i in range(0, 8, 2)]; snare, cym = tuple(range(0, 8, 1 if b >= CHORUS - 2 else 2)), None
    else: [hit(at + i, "kick", 106) for i in (0, 3, 4, 5)]; snare, cym = (2, 6), "open"
    for i in snare:
        if not (last and i >= 4): hit(at + i, "snare", 108 if b < PRE + 4 or b >= CHORUS else 70 + 5 * (b - PRE - 4) + 3 * i)
    for i in range(0, 4 if last else 8, 2 if cym == "open" else 1):
        if cym: hit(at + i, cym, 88 if i % 2 == 0 else 66)
    if last: fill(b)
for b in (END, END + 1):
    for i in (0, 3): hit(b * 8 + i, "crash", 114); hit(b * 8 + i, "kick", 110); hit(b * 8 + i, "snare", 104)
for d in ("crash", "crash2", "kick", "snare"): hit((END + 3) * 8, d, 120)

# ------------------------------------------------------------------ Japanese colours: three moments, no more
koto = s.part("colour", "Koto", 107); flute = s.part("shakuhachi", "Shakuhachi", 77, vibrato=True)
koto.line(INTRO + 2, "B4/1 D5/1 G5/1 A5/3 r/2 | A4/1 D5/1 F#5/1 A5/3 r/2", 70)
flute.line(PRE, "G5/8 | F#5/5 A5/3 | F#5/8 | G5/3 B5/5 | E5/8 | F#5/8 | A5/8 | r/8", 80)
for i, n in enumerate("A4 B4 C#5 E5 F#5 A5 B5 C#6".split()): koto.add((END + 3) * 8 + i / 4, 7 if i == 7 else 2, pitch(n), 84 + 4 * i)     # a sweep up to the fifth note

# ------------------------------------------------------------------ out
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); s.midi(OUT + "/empty_chair.mid")
    E = ["E", "A", "D", "G", "B", "e"]
    for key, tuning, labels in (("lead", GUITAR, E), ("twin", GUITAR, E), ("rhythm", GUITAR, E), ("bass", BASS, E[:4])):
        text, got = tab(s, key, tuning, labels); open(f"{OUT}/empty_chair_{key}.txt", "w").write(text)
        assert all(tuning[st] + f in [n[2] for n in s.parts[key].notes if n[0] == at] for at, _, w, _ in got for st, f in w)
        print("tab", key, len(got), "strokes, highest fret", max(f for _, _, w, _ in got for _, f in w))
    s.render(OUT + "/empty_chair", FONT, recorded=os.path.exists(SFIZZ))        # recorded guitars and drums
