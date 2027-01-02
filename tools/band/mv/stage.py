"""Where a film plays, in what light, and how the camera moves: all drawn from the song's number. Inside Blender.
The light never flashes: every change takes at least a third of a second, because fast flashes can harm people."""
import random
from looks import *
COLOURS = (((1, .25, .5), (.2, .5, 1)), ((.55, .25, 1), (1, .55, .15)), ((.1, .9, .8), (1, .2, .6)), ((1, .35, .15), (.25, .3, 1)), ((.3, .9, .4), (.6, .3, 1)), ((1, .75, .3), (.1, .55, .9)))
SKY = dict(roof=(.035, .03, .10), hall=(.012, .010, .022), shrine=(.05, .025, .08), street=(.03, .015, .07), classroom=(.20, .09, .10))

def floor(m, size=40, z=-.05): return box((0, 0, z), (size, size, .1), m)
def windows(k, x, y, w, d, h, lit):
    box((x, y, h / 2 - 3), (w, d, h), DARK)
    for i in range(int(w / .9)):
        for j in range(int(h / 1.1)):
            if k.random() < .38: q = box((x - w / 2 + .6 + i * .9, y - d / 2 - .02, -2.4 + j * 1.1), (.42, .03, .55), k.choice(lit))
def roof(k, a, b):
    floor(paint("concrete", (.16, .16, .20))); wire = paint("fence", (.25, .3, .36), .4); lit = [flat("lit", c, s) for c, s in (((1, .75, .4), .8), ((.6, .8, 1), .5), ((1, .5, .3), .6))]
    for x in np.arange(-9, 9.1, 1.5): rod((x, 5.5, 0), (x, 5.5, 2.2), .035, wire)
    for z in (.15, 1.2, 2.2): rod((-9, 5.5, z), (9, 5.5, z), .025, wire)
    for x in np.arange(-9, 9, .3): rod((x, 5.5, .15), (x + .3, 5.5, 2.2), .006, wire, 4); rod((x + .3, 5.5, .15), (x, 5.5, 2.2), .006, wire, 4)
    for i in range(13): windows(k, -24 + i * 4 + k.uniform(-.8, .8), k.uniform(15, 26), k.uniform(2.6, 3.8), 3, k.uniform(6, 15), lit)
    ball((k.choice((-7, 7, -4)), 38, k.uniform(13, 16)), 2.6, flat("moon", (1, .93, .78), 1.1)); stars(k); tank = paint("tank", (.3, .34, .42)); rod((-7.5, 4.3, 1.1), (-7.5, 4.3, 3), .9, tank, 24); [rod((-7.5 + x, 4.3 + y, 0), (-7.5 + x, 4.3 + y, 1.1), .05, wire) for x in (-.6, .6) for y in (-.6, .6)]
def stars(k, n=160):
    m = flat("star", (.85, .9, 1), 1)
    for _ in range(n): a = k.uniform(-1.1, 1.1); r = 60; bpy.ops.mesh.primitive_plane_add(size=k.uniform(.08, .2), location=(r * math.sin(a), r * math.cos(a), k.uniform(8, 42)), rotation=(math.pi / 2, 0, -a)); put(bpy.context.object, m)
def hall(k, a, b):
    floor(paint("boards", (.10, .09, .13))); iron = paint("truss", (.22, .22, .27), .35); box((0, 1.1, .2), (9, 5.2, .4), paint("riser", (.14, .13, .2)), bevel=.02)
    for z in (5.0, 5.5):
        for y in (1.0, 4.4): rod((-7, y, z), (7, y, z), .05, iron)
    for x in np.arange(-7, 7, .5): rod((x, 1.0, 5.0), (x + .5, 1.0, 5.5), .02, iron, 6)
    for s in (-1, 1): [rod((s * 7, 1, 0), (s * 7, 1, 5.5), .09, iron), *[box((s * 5.9, 2.6, .55 + i * 1.05), (1.3, .8, 1.0), paint("speaker", (.05, .05, .07)), bevel=.04) for i in range(3)], *[rod((s * 5.9, 2.19, .55 + i * 1.05), (s * 5.9, 2.15, .55 + i * 1.05), .36, paint("cone", (.16, .16, .2)), 24) for i in range(3)]]
    PULSE.extend(box((x, 5.3, 2.6), (.34, .05, 4.2), flat("bar", a if i % 2 else b, .5)) for i, x in enumerate(np.arange(-6.3, 6.4, .9)))
def shrine(k, a, b):
    floor(paint("stone", (.20, .19, .24))); red = paint("vermilion", (.62, .07, .04)); black = paint("black", (.04, .03, .05))
    for y, s in ((4.6, 1.0), (8.5, 1.35), (13.5, 1.8)):
        for x in (-2.6, 2.6): rod((x * s * 1.05, y, 0), (x * s, y, 4.2 * s), .17 * s, red, 20); rod((x * s * 1.05, y, 0), (x * s * 1.05, y, .4), .22 * s, black, 20)
        box((0, y, 4.3 * s), (7.2 * s, .42 * s, .30 * s), red, bevel=.03); box((0, y, 4.55 * s), (7.7 * s, .55 * s, .16 * s), black, bevel=.03); box((0, y, 3.55 * s), (5.9 * s, .26 * s, .26 * s), red)
    for s in (-1, 1):
        for i in range(5): y = 1.5 + i * 2.1; rod((s * 4.6, y, 0), (s * 4.6, y, 1.9), .06, black); q = ball((s * 4.6, y, 2.15), .27, flat("lantern", (1, .45, .15), 1.5)); q.scale.z = 1.25; PULSE.append(q)
    green = paint("trees", (.03, .07, .07)); stars(k)
    for _ in range(26): x = k.choice((-1, 1)) * k.uniform(7, 17); h = k.uniform(5, 11); bpy.ops.mesh.primitive_cone_add(radius1=h * .22, depth=h, location=(x, k.uniform(3, 20), h / 2), vertices=10); put(bpy.context.object, green)
def street(k, a, b):
    floor(paint("asphalt", (.07, .07, .10), .2)); [box((x, 2, .003), (.16, 2.2, .008), flat("stripe", (.5, .5, .55), .5)) for x in np.arange(-4, 4.1, 1)]
    for s in (-1, 1):
        for i in range(5):
            x, y, h = s * k.uniform(6.6, 7.6), 1 + i * 4.2, k.uniform(6, 13); box((x + s * 1.5, y, h / 2), (3.4, 3.9, h), DARK, bevel=.03)
            for j in range(3): c = k.choice((a, b, (1, .8, .3), (.3, 1, .7))); tall = k.random() < .6; q = box((x - s * .5, y - 1.1 + j * 1.1, k.uniform(2.2, h - 1.2)), (.14, .62 if tall else 1.0, k.uniform(1.4, 2.4) if tall else .5), flat("neon", c, 1.0), bevel=.02); PULSE.append(q)
    for i in range(9): windows(k, -14 + i * 3.5, k.uniform(24, 30), 3, 3, k.uniform(9, 19), [flat("lit", (1, .75, .4), .7), flat("lit", (.6, .8, 1), .5)])
def classroom(k, a, b):
    floor(paint("planks", (.34, .20, .11))); wall = paint("wall", (.62, .56, .50)); wood = paint("desk", (.55, .36, .20)); box((0, 5.2, 2), (14, .1, 4), wall); box((0, 5.1, 1.75), (5.6, .06, 1.5), paint("board", (.06, .18, .13))); box((0, 5.06, .98), (5.8, .10, .06), wood)
    for s in (-1, 1): box((s * 7, 0, 2), (.1, 10.6, 4), wall)
    for i in range(4): y = -3.6 + i * 2.3; PULSE.append(box((6.93, y, 2.1), (.03, 1.9, 1.9), flat("dusk", (1, .55, .28), .9))); box((6.9, y, 2.1), (.06, .05, 1.9), wood); box((6.9, y, 2.1), (.06, 1.9, .05), wood)
    for s in (-1, 1):
        for i in range(4): x, y = s * (4.2 + (i % 2) * 1.3), 3.6 - (i // 2) * 1.5; box((x, y, .70), (.65, .45, .04), wood); [rod((x + u, y + v, 0), (x + u, y + v, .70), .015, DARK, 6) for u in (-.28, .28) for v in (-.18, .18)]
PLACES = dict(roof=roof, hall=hall, shrine=shrine, street=street, classroom=classroom); PULSE = []; DARK = None

class Stage:
    def __init__(self, seed, place=None, calm=False):
        global DARK
        k = self.k = random.Random(f"stage/{seed}"); self.place = place or k.choice([*PLACES]); self.a, self.b = k.choice(COLOURS); self.calm = calm; DARK = paint("night", (.05, .05, .09)); PULSE.clear(); sc = self.sc = bpy.context.scene
        PLACES[self.place](k, self.a, self.b); sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.compression = 5; w = sc.world = bpy.data.worlds.new("w"); w.use_nodes = True; g = w.node_tree.nodes["Background"]; g.inputs[0].default_value = (*SKY[self.place], 1); g.inputs[1].default_value = 1
        self.pulse = [(o.data.materials[0].node_tree.nodes["Emission"].inputs[1], o.data.materials[0].node_tree.nodes["Emission"].inputs[1].default_value, i) for i, o in enumerate(PULSE)]
        def spot(at, to, power, colour, wide=.9): l = bpy.data.lights.new("l", "SPOT"); l.energy = power; l.color = colour; l.spot_size = wide; l.spot_blend = .5; l.shadow_soft_size = .15; o = bpy.data.objects.new("l", l); sc.collection.objects.link(o); o.location = at; self.aim(o, to); return o
        white = (1, .80, .66) if self.place == "classroom" else (1, .95, .90); self.key = spot((k.choice((-3, 3)), -7, 5), (0, 1, 1), 2600, white, 1.5); self.front = spot((0, -7, 3.6), (0, .2, 1.1), 1500, white, .62); self.back = [spot((s * 5, 4.8, 4.6), (s * .5, 0, .8), 900, c, 1.2) for s, c in ((-1, self.a), (1, self.b))]
        self.movers = []
        if self.place != "classroom" or not calm:
            for i, x in enumerate((-4.5, -1.5, 1.5, 4.5)):
                c = self.a if i % 2 else self.b; o = spot((x, 4.4, 5.2), (x, 0, 0), 350, c, .32); m, knob = beam("beam", c); bpy.ops.mesh.primitive_cone_add(radius1=.95, radius2=.03, depth=6, end_fill_type="NOTHING", vertices=40, location=(0, 0, -3)); q = bpy.context.object; put(q, m); q.parent = o; q.visible_shadow = False; self.movers.append((o, knob, x))
        self.cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(self.cam); sc.camera = self.cam; self.level = .5; self.near = []; self.soft = spot((0, -3, 2.5), (0, 0, 1.4), 0, (1, .93, .88), .6); self.style = k.choice(("cross", "fan", "wave")); self.speed = k.choice((.125, .25))
    def aim(self, o, to): o.rotation_euler = (Vector(to) - o.location).to_track_quat("-Z", "Y").to_euler()
    def light(self, beat, loud, dt):
        """loud: 0 for a quiet verse, 1 for the chorus. It gets there slowly."""
        self.level += (loud - self.level) * (1 - math.exp(-dt * 3)); e = self.level; self.key.data.energy = 2600 * (.62 + .38 * e); self.front.data.energy = (700 if self.place == "classroom" else 1900) * (.7 + .3 * e); [setattr(o.data, "energy", 900 * (.35 + .9 * e)) for o in self.back]
        for i, (o, glow, x) in enumerate(self.movers):
            t = beat * self.speed * (.5 if self.calm else 1) * math.tau / 2 + i * (1.57 if self.style == "wave" else 0); s = (-1) ** i if self.style == "cross" else 1; self.aim(o, (x * .7 + s * 2.2 * math.sin(t), -.5 + 1.2 * math.cos(t * .5), 0)); o.data.energy = 420 * e; glow.default_value = .04 + .22 * e
        for g, was, i in self.pulse: g.default_value = was * (.45 + .35 * e + .30 * e * (.5 + .5 * math.sin(beat * math.tau / 4 - i * .7)))
    def shots(self, parts, seed, stars):
        """Cuts the song into shots on the bar. parts: [(bar, kind, bars)]; stars(kind, k): who is worth a close look just now: (where the lamp points, from where, to where, lens). Returns [(first bar, path)], path(u) -> where from, where to, lens."""
        k = random.Random(f"camera/{seed}"); out = []; last = None; self.near = []
        for b, c, n in parts:
            at = 0
            while at < n:
                d = min(n - at, 4 if self.calm or c in "IVE" else k.choice((2, 2, 4) if c == "P" else (2, 2, 2, 1, 4) if c in "CRS" else (4,))); kind = k.choice([x for x in ("push", "arc", "crane", "slide", "low", *["close"] * 5) if x != last or x == "close"]); s = k.choice((-1, 1)); solo = c == "S" and at == 0; kind = "close" if solo else kind; d = min(d, 2) if kind == "close" and not self.calm else d; last = kind; star = stars(c, k, solo) if kind == "close" else None; w = k.uniform(.84, 1.0)
                self.near.append((b + at, star[0] if kind == "close" else None)); out.append((b + at, dict(push=lambda u, s=s, w=w: ((s * .9, -6.9 * w + 2.2 * u, 1.65), (0, .8, 1.35), 32), arc=lambda u, s=s, w=w: ((s * 5.6 * math.sin(-.5 + .85 * u) * w, -5.6 * math.cos(-.5 + .85 * u) * w, 1.9), (0, .8, 1.35), 32),
                    crane=lambda u, s=s, w=w: ((s * 1.9, -6.0 * w, .7 + 3.0 * u), (0, .9, 1.4 - .3 * u), 30), slide=lambda u, s=s, w=w: ((s * (-2.6 + 5.2 * u), -5.1 * w, 1.5), (s * (-1.0 + 2.0 * u), .8, 1.3), 34), low=lambda u, s=s, w=w: ((s * (2.4 - 1.2 * u), -4.3 * w, .35), (0, .9, 1.7), 26),
                    close=lambda u, q=star: (q[1](u), q[2], q[3]))[kind])); at += d
        return out
    def face(self, bar):
        """A close look brings its own soft lamp, from beside the camera."""
        p = next((p for b, p in reversed(self.near) if b <= bar), None); self.soft.data.energy = 0 if p is None else 260
        if p is not None: self.soft.location = Vector(self.cam.location) + Vector((.9, -.4, .9)); self.aim(self.soft, p)
    def look(self, a, b, lens): self.cam.location = a; self.aim(self.cam, b); self.cam.data.lens = lens
