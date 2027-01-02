"""The music video of a song: the five students play it and the demons dance. The song's number decides the place, who stands where, the dancers, light and camera.
  blender -b --factory-startup -P tools/band/mv/film.py -- <folder> still <style> <seed> <place or any> <bar> ...
  blender -b --factory-startup -P tools/band/mv/film.py -- <folder> film <style> <seed> <place or any> <first bar> <seconds> <width> [share of]     pictures go to the folder; those already there are kept"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + "/.."]; args = sys.argv[sys.argv.index("--") + 1:]; sys.argv = ["film"]
import bpy; bpy.ops.wm.read_factory_settings(use_empty=True)
from stage import *; from demons import *; import compose
out, mode, style, seed, place = os.path.abspath(args[0]), args[1], args[2], int(args[3]), args[4]; os.makedirs(out, exist_ok=True); song = compose.compose(style, seed)[0]; name = f"{style}/{seed}"; k = random.Random(f"dancers/{name}"); calm = style in ("lofi", "jazz"); FPS = 24
stage = Stage(name, None if place == "any" else place, calm); ends = [b for b, _ in song.sections[1:]] + [song.bars]; kinds = {"Intro": "I", "Riff": "R", "A-melody": "V", "Verse": "V", "B-melody": "P", "Pre-chorus": "P", "Chorus": "C", "Solo": "S", "Ending": "E"}; parts = [(b, kinds[n], e - b) for (b, n), e in zip(song.sections, ends)]
lift = .4 if stage.place == "hall" else 0; up = lambda x, y: lift if -1.5 < y < 3.7 and abs(x) < 4.5 else 0
import band
second, third = ("Rhythm", "Bassist") if "rhythm" in song.parts else ("Bassist", "Rhythm"); s = k.choice((-1, 1)); where = {"Lead": (-.60 * s, -.75), second: (.60 * s, -.75), third: (1.5 * s, .15), "Keys": (-1.45 * s, .2), "Drummer": (0, 1.4)}; who = dict(Lead="Rogue", Rhythm="Player", Bassist="Knight", Keys="Mage", Drummer="Barbarian")
players = {n: getattr(band, n)(who[n], song, (x, y, up(x, y)), -math.atan2(x, 2.8)) for n, (x, y) in where.items() if not (n == "Rhythm" and "rhythm" not in song.parts)}; band.friends([*players.values()])
crew = k.sample([d for d in TALL if d != "boss"], k.choice((4, 5, 6))); spots = k.choice((((-2.6, .1), (2.6, .1), (-2.5, 1.8), (2.5, 1.8), (-1.15, 2.7), (1.15, 2.7)), ((-2.4, -.9), (2.4, -.9), (-1.2, 2.6), (1.2, 2.6), (-2.6, 1.4), (2.6, 1.4)), ((-2.7, .7), (2.7, .7), (-1.7, 2.5), (1.7, 2.5), (0, 3.0), (2.5, -1.0))))
crew.sort(key=lambda d: TALL[d]); order = sorted(range(len(crew)), key=lambda i: spots[i][1]); team = [Dancer(d, (*spots[i], up(*spots[i])), -math.atan2(spots[i][0], 9), 1 if spots[i][0] <= 0 else -1) for d, i in zip(crew, order)]
if stage.place in ("roof", "shrine", "street") and k.random() < .5: team.append(Dancer("boss", (k.choice((-3, 3, 0)), 12 if stage.place != "roof" else 11, -1.2), 0, 1)); crew.append("boss")
half = 2 if song.bpm > 150 else 1; moves = {}
for b, c, n in parts:                                                       # in the chorus they all do the same; elsewhere each does as it likes, and changes every four bars
    for q in range(0, n, 4): one = k.choice(CALM if calm else BURST if c == "C" else ROCK if c in "RSP" else CALM); [moves.__setitem__((b + q, i), one if c == "C" else k.choice(CALM if calm or c in "IV" else ROCK + BURST[:2])) for i in range(len(team))]
def part(bar): return next(p for p in reversed(parts) if p[0] <= bar)
def step(t, dt):
    bar = min(song.bars - .001, t / song.seconds(8)); b, c, n = part(bar); beat = bar * 4 / half; loud = dict(I=.15, V=.3, P=.55, R=.75, S=.85, C=1, E=.5)[c] * (.5 if calm else 1); q = b + int(bar - b) // 4 * 4
    for i, d in enumerate(team): d.dance(beat / (4 if d.kind == "boss" else 1), moves[q, i], dt, .55 if c in "IV" or calm else 1)
    [p.show(t, dt) for p in players.values()]
    stage.light(bar * 4, loud, dt); first, path = next(s for s in reversed(shots) if s[0] <= bar); after = next((s[0] for s in shots if s[0] > bar), song.bars); stage.look(*path((bar - first) / (after - first))); stage.face(bar)
def star(c, k, first=False):
    """Whom the camera visits: whoever has the tune most often, the dancers about one time in four."""
    def clear(d):
        """Nobody stands between the camera and this dancer."""
        p, back = d.home, d.home.y > 2 and abs(d.home.x) < 2.5; s = 1 if p.x < 0 else -1; a = Vector((p.x + s * (.15 if back else .65), p.y - (2.5 if back else 3.0))); b = Vector((p.x, p.y)); w = b - a
        return all((Vector((x, y)) - a - w * max(0, min(1, (Vector((x, y)) - a) @ w / (w @ w)))).length > .75 or back and not wide and y < 2 for x, y, wide in [(q.home.x, q.home.y, True) for q in team if q is not d] + [(q.place[0][0], q.place[0][1], False) for q in players.values()])
    free = [d for d in team if d.kind != "boss" and clear(d)]
    if k.random() < .26 and not first and free: d = k.choice(free); p = Vector((d.home.x, d.home.y, d.home.z + d.size * d.tall * .78)); s = 1 if p.x < 0 else -1; back = p.y > 2 and abs(p.x) < 2.5; return p, lambda u: (p.x + s * (.25 - .2 * u), p.y - 2.5, p.z + .5) if back else (p.x + s * (.9 - .5 * u), p.y - 3.0, p.z + .1), (p.x, p.y, p.z - .1), 36 if back else 42
    n = "Lead" if first else k.choice([n for n in dict(S=["Lead"] * 4 + ["Rhythm"] * 2 + ["Drummer"], C=["Keys"] * 3 + ["Lead", "Rhythm", "Drummer", "Bassist"], R=["Rhythm", "Lead", "Drummer", "Bassist"], V=["Keys"] * 3 + ["Bassist", "Rhythm", "Lead"], P=["Keys"] * 2 + ["Drummer", "Rhythm", "Bassist"]).get(c, ["Lead", "Keys", "Rhythm"]) if n in players]); p = players[n]; (x, y, z), yaw = p.place; h = p.size; hands = k.random() < .45; s = k.choice((-1, 1)) if abs(x) < 2 else math.copysign(1, x); at = lambda a, b, c: Vector((x + a * math.cos(yaw) - b * math.sin(yaw), y + a * math.sin(yaw) + b * math.cos(yaw), z + c))
    if n == "Drummer": to = at(0, -.3, .85 if hands else 1.05); return at(0, 0, 1.2), lambda u: at(s * (.35 - .3 * u), -2.3, 2.05 if hands else 1.9), to, 38 if hands else 42
    if n == "Keys": to = at(0, -.20, 1.10) if hands else at(0, -.05, 1.22); return to, lambda u: at(s * (.75 - .4 * u), -1.55 if hands else -2.1, 1.8 if hands else 1.45), to, 34 if hands else 42
    to = at(.10 * h, -.15, 1.05 * h) if hands else at(.05, -.05, 1.22 * h); return to, lambda u: at(.5 - .5 * u if s > 0 else -.2 + .5 * u, -1.35 * h if hands else -2.1 * h, 1.15 * h if hands else 1.3 * h), to, 42
shots = stage.shots(parts, name, star); sc = bpy.context.scene; sc.eevee.taa_render_samples = 16; print("FILM", name, stage.place, stage.style, crew, "shots", len(shots), [(b, round(0 if s is None else 1)) for b, s in stage.near] if "list" in args else "", flush=True)
if mode == "still":
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    for b in map(float, args[5:]):
        t = song.seconds(b * 8); [step(t - (12 - i) / FPS, 1 / FPS) for i in range(13)]; stage.level = 1 if part(b)[1] in "CRS" else .4; step(t, 1e-6); sc.render.filepath = f"{out}/{style}_{seed}_{stage.place}_{b:g}.png"; z = time.time(); bpy.ops.render.render(write_still=True); print("STILL", b, sc.render.filepath, round(time.time() - z, 1), "s", flush=True)
elif mode == "time":
    t0 = song.seconds(float(args[5]) * 8); sc.render.resolution_x, sc.render.resolution_y = 2560, 1440; e = sc.eevee; [step(t0 + i / FPS, 1 / FPS) for i in range(3)]; n = [3]
    def trial(label, count=5):
        a = b = c = 0
        for _ in range(count): z = time.time(); n[0] += 1; step(t0 + n[0] / FPS, 1 / FPS); a += time.time() - z; z = time.time(); bpy.context.view_layer.update(); b += time.time() - z; z = time.time(); sc.render.filepath = f"{out}/time_{label}.png"; bpy.ops.render.render(write_still=True); c += time.time() - z
        print("TIME", label, "poses", round(a / count, 2), "meshes", round(b / count, 2), "picture", round(c / count, 2), "s", flush=True)
    print("DEFAULTS", e.taa_render_samples, e.use_shadows, e.shadow_ray_count, e.shadow_step_count, e.use_raytracing, e.shadow_resolution_scale); trial("default"); e.taa_render_samples = 16; trial("s16"); e.taa_render_samples = 8; trial("s8"); e.taa_render_samples = 16; e.shadow_resolution_scale = .5; trial("s16_halfshadow"); [m.__setattr__("show_render", False) for o in bpy.data.objects for m in o.modifiers if m.type == "SOLIDIFY"]; trial("s16_noline")
else:
    first, long, width = int(args[5]), float(args[6]), int(args[7]); share, of = (int(args[8]), int(args[9])) if len(args) > 9 else (0, 1); sc.render.resolution_x, sc.render.resolution_y = width, width * 9 // 16; t0 = song.seconds(first * 8); n = round(long * FPS); z = time.time()
    for i in range(-24, n * (share + 1) // of):
        step(max(0, t0 + i / FPS), 1 / FPS)
        done = f"{out}/{i:05d}.png"
        if i >= n * share // of and not os.path.exists(done): sc.render.filepath = f"{out}/part{share}.png"; bpy.ops.render.render(write_still=True); os.replace(sc.render.filepath, done)
        if i % 240 == 0: print("AT", i, "of", n * (share + 1) // of, flush=True)
    print("FILMED", n * (share + 1) // of - n * share // of, "frames in", round(time.time() - z), "s")
