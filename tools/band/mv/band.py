"""The five students play: every hand and foot goes where the song's notes say. Grown out of solo.py, whose arms, fingers and springs these are. Inside Blender.
Everybody is worked out standing at the origin and looking to -y; "stand" then puts them on the stage with their instrument."""
import bisect, json, os, shutil, struct
from looks import *; import clothes
from engine import fingering, GUITAR, BASS
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../..")); V = lambda *a: np.array(a, float); unit = lambda v: v / np.linalg.norm(v); FINGERS = ("Index", "Middle", "Ring", "Little", "Thumb"); I3 = np.eye(3)
def turn(axis, a):
    x, y, z = unit(axis); c, s = math.cos(a), math.sin(a); K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + s * K + (1 - c) * K @ K
def frame(x, y): x = unit(x); y = unit(y - x * (x @ y)); return np.array([x, y, np.cross(x, y)]).T
def turn_to(a, b): a, b = unit(a), unit(b); c = np.cross(a, b); n = np.linalg.norm(c); return np.eye(3) if n < 1e-9 else turn(c, math.atan2(n, a @ b))
gl = lambda v: V(v[0], -v[2], v[1])

def mixed(song, *keys):
    """What one person plays: the first part, and where that one rests, the next."""
    from engine import Part
    out = Part(keys[0], 0)
    for key in keys:
        busy = sorted((a - 1, a + d + 1) for a, d, *_ in out.notes); merged = []
        for a, b in busy:
            if merged and a <= merged[-1][1]: merged[-1][1] = max(merged[-1][1], b)
            else: merged.append([a, b])
        at = [a for a, _ in merged]
        for q in song.parts[key].notes if key in song.parts else []:
            i = bisect.bisect_right(at, q[0]) - 1
            if (i < 0 or merged[i][1] <= q[0]) and (i + 1 >= len(merged) or merged[i + 1][0] >= q[0] + min(q[1], 1)): out.notes.append(q)
    return out

def playing(song):
    """A function of the time: 1 while the band plays, 0 when it stops: in the silence before a chorus, and when the last chord only rings. Heads and demons obey it."""
    on = sorted((a, a + (2 if d > 12 else d)) for k, p in song.parts.items() if k != "voice" for a, d, *_ in p.notes); runs = []
    for a, b in on:
        if runs and a <= runs[-1][1] + 1.5: runs[-1][1] = max(runs[-1][1], b)
        else: runs.append([a, b])
    runs = [(song.seconds(a), song.seconds(b)) for a, b in runs]; return lambda t: max((smooth((t - a + .12) / .12) * (1 - smooth((t - b) / .25)) for a, b in runs), default=0)

PAIRS = []                                                                     # friends who can see each other: (one, where the other is as an angle, the other, the same)
def friends(players):
    """Finds who can look at whom without turning round."""
    def angle(a, b): (x, y, _), yaw = a.place; (u, v, _), _ = b.place; w = math.atan2(u - x, y - v) - yaw; return (w + math.pi) % math.tau - math.pi
    PAIRS.clear(); PAIRS.extend((a.name, angle(a, b), b.name, angle(b, a)) for i, a in enumerate(players) for b in players[i + 1:] if abs(angle(a, b)) < 1.5 and abs(angle(b, a)) < 1.5)

class Student:
    """One of the five: body, face, hair. play(t) comes from the musicians below."""
    look_at_hands = .5
    def __init__(self, name, song, where, yaw=0.0):
        self.name, self.song = name, song; self.on = playing(song); path = f"{ROOT}/tools/band/mv/students/{name}.vrm"; tmp = f"{bpy.app.tempdir}/{name}{os.getpid()}.glb"; before = set(bpy.data.objects); shutil.copy(path, tmp); bpy.ops.import_scene.gltf(filepath=tmp); os.remove(tmp); new = [o for o in bpy.data.objects if o not in before]
        for o in [o for o in new if o.name.startswith("Icosphere")]: new.remove(o); bpy.data.objects.remove(o)
        pick = lambda n: next(o for o in new if o.name.split(".")[0] == n); self.rig = rig = next(o for o in new if o.type == "ARMATURE"); self.body, self.face, self.hair = pick("Body"), pick("Face"), pick("Hair"); bpy.context.view_layer.update(); clothes.finish(name, rig, self.body, self.face); bpy.context.view_layer.update(); W = np.array(rig.matrix_world.to_3x3()); W0 = np.array(rig.matrix_world.translation)
        B = rig.data.bones; self.rest = {b.name: W @ np.array(b.head_local) + W0 for b in B}; self.tail = {b.name: W @ np.array(b.tail_local) + W0 for b in B}; self.rot = {b.name: W @ np.array(b.matrix_local.to_3x3()) for b in B}; self.parent = {b.name: b.parent.name if b.parent else None for b in B}; self.order = sorted((b.name for b in B), key=lambda b: len(B[b].parent_recursive))
        self.size = (np.linalg.norm(self.rest["J_Bip_L_LowerArm"] - self.rest["J_Bip_L_UpperArm"]) + np.linalg.norm(self.rest["J_Bip_L_Hand"] - self.rest["J_Bip_L_LowerArm"])) / .408; self.TIP = {(s, f): self.tip(f"J_Bip_{s}_{f}3") for s in "LR" for f in FINGERS}
        self.springs_of(path); self.dress(); self.stand = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(self.stand); [setattr(o, "parent", self.stand) for o in new if o.parent is None]; self.place = (where, yaw); self.stand.location = where; self.stand.rotation_euler = (0, 0, yaw); self.props = {}; self.flying = {}; self.k = __import__("random").Random(name); self.setup()
    def setup(self): pass
    def tip(self, bone):
        g = self.body.vertex_groups[bone].index; M = self.body.matrix_world; pts = [np.array(M @ v.co) for v in self.body.data.vertices if any(q.group == g and q.weight > .5 for q in v.groups)]; return max(pts, key=lambda p: np.linalg.norm(p - self.rest[bone])) - self.rest[bone]
    def dress(self):
        for o in (self.body, self.face, self.hair):
            for m in {m for m in o.data.materials if m}: drawn(m, (.92, .78, .76) if o is self.face else (.78, .50, .50) if "SKIN" in m.name else (.52, .48, .66), .45, unlit=True)
        for o in (self.body, self.hair): outlined(o, .0011 * self.size, (.10, .035, .05), clear=True)
        self.shade()
    def shade(self):
        """An unseen figure inside the body that only casts its shadow: Mazat's own surfaces cast none."""
        import bmesh
        k, rest = self.size, self.rest; m = bmesh.new(); inside = self.rig.matrix_world.inverted(); g = {}; where = []; B = lambda n: "J_Bip_" + n
        def shape(bone, a, b, ra, rb, flat_=1.0):
            a, b = Vector(a.tolist()), Vector(b.tolist()); q = (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4(); new = bmesh.ops.create_cone(m, cap_ends=True, segments=14, radius1=ra * k, radius2=rb * k, depth=(b - a).length, matrix=Matrix.Translation((a + b) / 2) @ q)["verts"]; y = ((a + b) / 2).y
            for v in new: v.co.y = y + (v.co.y - y) * flat_
            m.verts.ensure_lookup_table(); m.verts.index_update(); where.append((bone, len(new)))
        skirt = any("skirt" in s.name.lower() for s in self.body.data.materials if s); hips, chest, neck, head = (rest[B(n)] for n in ("C_Hips", "C_UpperChest", "C_Neck", "C_Head"))
        shape(B("C_Spine"), hips, chest, .085, .09, .5); shape(B("C_UpperChest"), chest, neck, .10, .05, .5); shape(B("C_Neck"), neck, head, .025, .025); shape(B("C_Head"), head + V(0, .01, .02), head + V(0, .01, .19) * V(1, 1, k), .06, .05)
        for s in "LR":
            for a, b, ra, rb in (("UpperArm", "LowerArm", .022, .020), ("LowerArm", "Hand", .019, .014), ("UpperLeg", "LowerLeg", .045, .032), ("LowerLeg", "Foot", .030, .020)): shape(B(f"{s}_{a}"), rest[B(f"{s}_{a}")], rest[B(f"{s}_{b}")], ra, rb)
        if skirt: shape(B("C_Hips"), hips + V(0, 0, -.33), hips, .12, .09, .75)
        me = bpy.data.meshes.new("shade"); m.to_mesh(me); m.free(); me.transform(inside); o = bpy.data.objects.new("shade", me); bpy.context.scene.collection.objects.link(o); o.parent = self.rig; o.visible_camera = False; me.materials.append(flat("shade", (0, 0, 0))); i = 0
        for bone, n in where: (o.vertex_groups.get(bone) or o.vertex_groups.new(name=bone)).add(range(i, i + n), 1, "REPLACE"); i += n
        o.modifiers.new("rig", "ARMATURE").object = self.rig
    # ---------------------------------------------------- springs
    def springs_of(self, path):
        with open(path, "rb") as f: f.read(12); vrm = json.loads(f.read(struct.unpack("<II", f.read(8))[0]))
        node = [n.get("name") for n in vrm["nodes"]]; sp = vrm["extensions"]["VRMC_springBone"]; rest = self.rest; self.balls = []
        for c in sp["colliders"]: k, s = next(iter(c["shape"].items())); self.balls.append((node[c["node"]], gl(s["offset"]), gl(s.get("tail", s["offset"])), s["radius"]))
        lines = [[node[j["node"]] for j in s["joints"] if node[j["node"]] in rest] for s in sp["springs"] if s["name"] == "Skirt"]; lines = [js for js in lines if js and js[0].endswith("_01")]; skirt = self.hang(lines); self.lifted = clothes.over_skirt(self.rig, self.body); worn = {self.hair.vertex_groups[q.group].name for v in self.hair.data.vertices for q in v.groups if q.weight > .05}; self.chains = []
        for s in sp["springs"]:
            hair = "Hair" in s["name"]; js = [node[j["node"]] for j in s["joints"]]
            if not (hair and any(j in worn for j in js) or skirt and s["name"] == "Skirt" and js[0].endswith("_01")): continue
            links = [(a, rest[b] - rest[a] if b in rest else self.tail[a] - rest[a]) for a, b in zip(js, js[1:] + [None]) if a in rest]; links = [(a, d) for a, d in links if np.linalg.norm(d) > 1e-4]; q = s["joints"][0]
            if links: self.chains.append((links, q["stiffness"] * (.22 if hair else 1), q["dragForce"] * (.6 if hair else 1) + (0 if hair else .25), q["hitRadius"], [i for g in s.get("colliderGroups") or [] for i in sp["colliderGroups"][g]["colliders"]], .10 if hair else .05))
    def hang(self, chains, most=.5):
        if self.name in clothes.GOWN: most = .22
        o, rest = self.body, self.rest; cloth = [i for i, m in enumerate(o.data.materials) if "Bottoms" in m.name and "skirt" in m.name.lower()]; pts = {v for f in o.data.polygons if f.material_index in cloth for v in f.vertices}; mid = rest["J_Bip_C_Hips"]; M = o.matrix_world; lines = []
        for js in chains: p = [rest[b] for b in js]; lines.append((math.atan2(p[0][0] - mid[0], p[0][1] - mid[1]), js, [q[2] for q in p]))
        if not lines or not pts: return False
        lines.sort(key=lambda x: x[0]); names = {g.index: g.name for g in o.vertex_groups}
        for i in pts:
            v = o.data.vertices[i]; p = np.array(M @ v.co); a = math.atan2(p[0] - mid[0], p[1] - mid[1]); k = next((k for k, x in enumerate(lines) if x[0] > a), 0); left, right = lines[k - 1], lines[k]; u = smooth(((a - left[0]) % math.tau) / ((right[0] - left[0]) % math.tau or 1)); new = {}
            for (_, js, z), share in ((left, 1 - u), (right, u)):
                down = smooth((z[0] - .02 - p[2]) / .30) * most; q = min(len(js) - 1, sum(p[2] < x for x in z[1:])); top, low = z[q], z[q + 1] if q + 1 < len(z) else z[q] - .13; f = min(1, max(0, (top - p[2]) / (top - low))); before = max(0, .5 - f) if q else 0
                for b, w in ((js[q], 1 - before), (js[q - 1], before)):
                    if w * down * share > 0: new[b] = new.get(b, 0) + w * down * share
            s = sum(new.values()); was = {names[g.group]: g.weight for g in v.groups if g.weight > 0}; total = sum(was.values()) or 1; mix = {b: w / total * (1 - s) for b, w in was.items()}; [mix.__setitem__(b, mix.get(b, 0) + w) for b, w in new.items()]
            for g in list(v.groups): o.vertex_groups[g.group].remove([i])
            for b, w in mix.items(): (o.vertex_groups.get(b) or o.vertex_groups.new(name=b)).add([i], w, "REPLACE")
        return True
    def springs(self, G, hips, t, dt):
        rest, W, at = self.rest, {}, {}
        for b in self.order: u = self.parent[b]; W[b] = G.get(b, W.get(u, I3)); at[b] = hips if b == "J_Bip_C_Hips" else at[u] + W[u] @ (rest[b] - rest[u]) if u else rest[b]
        solid = [(at[n] + W[n] @ a, at[n] + W[n] @ z, r, rest[n] + a, rest[n] + z) for n, a, z, r in self.balls]; out = {}; wind = unit(V(.5, .8, .25)) * (.55 + .45 * math.sin(t * 1.7) * math.sin(t * .9 + 1))
        def gap(p, a, z): l = z - a; u = min(1, max(0, (p - a) @ l / (l @ l + 1e-12))); return p - a - l * u
        for links, stiff, drag, fat, mine, airy in self.chains:
            up, p, flat_ = W[self.parent[links[0][0]]], at[links[0][0]], rest[links[0][0]]
            for b, d in links:
                want = up @ d; size = np.linalg.norm(d); old, now = self.flying.get(b, (p + want, p + want)); new = now + (now - old) * (1 - drag) + dt * (stiff * unit(want) + airy * wind); new = p + unit(new - p) * size
                for i in mine:
                    a, z, r, a0, z0 = solid[i]; away = gap(new, a, z); n = np.linalg.norm(away)
                    if n < r + fat:
                        limit = min(r + fat, np.linalg.norm(gap(flat_ + d, a0, z0)))
                        if n < limit: new = new + away / max(n, 1e-9) * (limit - n); new = p + unit(new - p) * size
                self.flying[b] = (now, new); up = out[b] = turn_to(want, new - p) @ up; p = new; flat_ = flat_ + d
        return out
    # ---------------------------------------------------- limbs
    def axes(self, side, f):
        """What a finger bends about, what it spreads about, and how far it can."""
        if f != "Thumb": return V(0, 1 if side == "L" else -1, 0), V(0, 0, 1), V(-.45, -.35, .05), V(.45, 1.5, 1.75)
        d = self.rest[f"J_Bip_{side}_Thumb2"] - self.rest[f"J_Bip_{side}_Thumb1"]; return unit(np.cross(d, V(0, 0, -1))), V(0, 0, 1), V(-.75, -.4, .0), V(.75, .9, .9)
    def finger(self, side, name, base, G, goal, curl=(.55, .85), tries=14):
        rest = self.rest; b = [f"J_Bip_{side}_{name}{i}" for i in (1, 2, 3)]; d1, d2, d3 = rest[b[1]] - rest[b[0]], rest[b[2]] - rest[b[1]], self.TIP[side, name] * .93; bend, spread, lo, hi = self.axes(side, name)
        def go(q): g1 = G @ turn(spread, q[0]) @ turn(bend, q[1]); g2 = g1 @ turn(bend, q[2]); g3 = g2 @ turn(bend, q[2] * .55); return base + g1 @ d1 + g2 @ d2 + g3 @ d3, (g1, g2, g3)
        q = V(0, *curl)
        for _ in range(tries if goal is not None else 0):
            p, _g = go(q)
            if np.linalg.norm(goal - p) < 2e-4: break
            J = np.array([(go(q + e)[0] - p) / 1e-4 for e in I3 * 1e-4]).T; A = np.vstack([J, I3 * .004]); q = np.clip(q + np.clip(np.linalg.lstsq(A, np.concatenate([goal - p, .004 * (V(0, *curl) - q)]), rcond=None)[0], -.4, .4), lo, hi)
        p, g = go(q); return dict(zip(b, g)), 0 if goal is None else np.linalg.norm(goal - p)
    def settle(self, side, H, wrist, goals, curl=(.55, .85), loose=(.012, .012, .02, .02, .02, .02)):
        """How the whole hand has to shift and turn so that all the fingers of a chord reach at once: three lengths and a turn."""
        rest = self.rest; F = []; A = [self.axes(side, f) for f in goals]; curls = [V(0, .25, .2) if f == "Thumb" else V(0, *curl) for f in goals]
        for f, goal in goals.items(): b = [f"J_Bip_{side}_{f}{i}" for i in (1, 2, 3)]; F.append((rest[b[0]] - rest[f"J_Bip_{side}_Hand"], rest[b[1]] - rest[b[0]], rest[b[2]] - rest[b[1]], self.TIP[side, f] * .93, goal))
        n = len(F); rv = lambda v: turn(v, np.linalg.norm(v)) if np.linalg.norm(v) > 1e-9 else I3; easy = np.concatenate([np.zeros(6), *curls]); lo = np.concatenate([[-.06, -.06, -.02, -.5, -.5, -.5], *[a[2] * .95 for a in A]]); hi = np.concatenate([[.06, .06, .05, .5, .5, .5], *[a[3] * .95 for a in A]]); w = np.concatenate([[q if i > 2 else q * 4 for i, q in enumerate(loose)], np.tile(V(.003, .003, .003), n)]); w[3:6] *= .25
        def miss(u):
            R = rv(u[3:6]) @ H; out = []
            for i, (k, d1, d2, d3, goal) in enumerate(F): bend, spread = A[i][:2]; q = u[6 + 3 * i:9 + 3 * i]; g1 = R @ turn(spread, q[0]) @ turn(bend, q[1]); g2 = g1 @ turn(bend, q[2]); out.append(wrist + u[:3] + R @ k + g1 @ d1 + g2 @ d2 + g2 @ turn(bend, q[2] * .55) @ d3 - goal)
            return np.concatenate(out)
        u = easy.copy()
        for _ in range(25):
            r = miss(u)
            J = np.array([(miss(u + e) - r) / 1e-4 for e in np.eye(len(u)) * 1e-4]).T; free = np.diag(w); step = np.linalg.lstsq(np.vstack([J, free * .3]), np.concatenate([-r, -free @ (u - easy) * .3]), rcond=None)[0]; new = np.clip(u + np.clip(step, -.3, .3), lo, hi)
            if np.abs(new - u).max() < 1e-4: break
            u = new
        return u[:6]
    def fist(self, side, H, curls):
        bend = V(0, 1 if side == "L" else -1, 0); G = {}
        for f, (a, b) in curls.items():
            g = H @ turn(bend, a)
            for i, c in ((1, b), (2, b * .55), (3, 0)): G[f"J_Bip_{side}_{f}{i}"] = g; g = g @ turn(bend, c)
        return G
    def arm(self, side, G, shoulder, wrist, H, pole, roll=(0, .65)):
        rest = self.rest; U, D, Q = (f"J_Bip_{side}_{n}" for n in ("UpperArm", "LowerArm", "Hand")); a, b = np.linalg.norm(rest[D] - rest[U]), np.linalg.norm(rest[Q] - rest[D]); v = wrist - shoulder; d = np.linalg.norm(v); short = max(0, d - (a + b) * .995); d = min(d, (a + b) * .995); v = unit(v)
        c = (a * a + d * d - b * b) / (2 * a * d); side_ = unit(pole - v * (v @ pole)); elbow = shoulder + a * (c * v + math.sqrt(max(0, 1 - c * c)) * side_); sg = 1 if side == "L" else -1; up, low = unit(elbow - shoulder), unit(shoulder + v * d - elbow); gu = frame(up * sg, np.cross(v, side_)); best = max((turn(up, q) @ gu for q in np.linspace(-math.pi, math.pi, 73)), key=lambda m: np.trace(m.T @ G)); y = V(0, 1, 0)
        y0 = best @ y; y0 = unit(y0 - low * (low @ y0)); y1 = H @ y; y1 = unit(y1 - low * (low @ y1)); r = math.atan2(np.cross(y0, y1) @ low, y0 @ y1); best = turn(up, r * roll[0]) @ best; return {U: best, D: frame(low * sg, turn(low, r * roll[1]) @ y0), Q: H}, short
    def leg(self, side, hip, foot, sole, knee=V(0, -1, .1)):
        """Hip to ankle; the knee goes forward."""
        rest = self.rest; U, D, Q = (f"J_Bip_{side}_{n}" for n in ("UpperLeg", "LowerLeg", "Foot")); u0, d0 = rest[D] - rest[U], rest[Q] - rest[D]; a, b = np.linalg.norm(u0), np.linalg.norm(d0); v = foot - hip; d = min(np.linalg.norm(v), (a + b) * .9995); v = unit(v); c = (a * a + d * d - b * b) / (2 * a * d); s = unit(knee - v * (v @ knee)); k = hip + a * (c * v + math.sqrt(max(0, 1 - c * c)) * s); f = V(0, -1, 0)
        return {U: frame(k - hip, s) @ frame(u0, f).T, D: frame(hip + v * d - k, s) @ frame(d0, f).T, Q: sole}
    # ---------------------------------------------------- the whole body
    def trunk(self, t, hips, lean=.04, bow=0.0, look=0.0, yaw=.10, head=.42, move=1.0):
        """Hips to head, moving with the beat, and where the shoulders are."""
        rest = self.rest; beat = t * self.song.bpm / 60 / self.half; move *= self.on(t); sway = math.sin(beat * math.pi / 2 + self.off) * move; nod = abs(math.cos(beat * math.pi)) ** 2 * move; G = {}; g, to = self.glance(t); head += (max(-.95, min(.95, to)) - yaw - head) * g; X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
        G["J_Bip_C_Hips"] = turn(Z, yaw + .03 * sway); G["J_Bip_C_Spine"] = turn(X, lean + bow * .5) @ G["J_Bip_C_Hips"]; G["J_Bip_C_Chest"] = turn(Y, .025 * sway) @ turn(X, bow * .5) @ G["J_Bip_C_Spine"]; G["J_Bip_C_UpperChest"] = turn(X, .03 + .02 * nod) @ G["J_Bip_C_Chest"]; G["J_Bip_C_Neck"] = turn(Z, head * .52 + .06 * look) @ turn(X, .10 - bow * .5 + .09 * nod + .03 * look) @ G["J_Bip_C_UpperChest"]; G["J_Bip_C_Head"] = turn(Z, head * .48 + .08 * look) @ turn(X, .14 - bow * .3 - .08 * (1 - look) + .12 * nod + .05 * look) @ turn(Y, -.06 + .03 * sway) @ G["J_Bip_C_Neck"]
        hips = hips + V(.012 * sway, 0, -.012 * nod); P = {"J_Bip_C_Hips": hips}
        for b in ("J_Bip_C_Spine", "J_Bip_C_Chest", "J_Bip_C_UpperChest", "J_Bip_C_Neck", "J_Bip_C_Head"): q = self.parent[b]; P[b] = P[q] + G[q] @ (rest[b] - rest[q])
        for side, sg in (("L", 1), ("R", -1)): b = f"J_Bip_{side}_Shoulder"; G[b] = turn(Y, sg * -.02) @ turn(Z, -sg * .18) @ G["J_Bip_C_UpperChest"]; P[b] = P["J_Bip_C_UpperChest"] + G["J_Bip_C_UpperChest"] @ (rest[b] - rest["J_Bip_C_UpperChest"]); u = f"J_Bip_{side}_UpperArm"; P[u] = P[b] + G[b] @ (rest[u] - rest[b]); u = f"J_Bip_{side}_UpperLeg"; P[u] = hips + G["J_Bip_C_Hips"] @ (rest[u] - rest["J_Bip_C_Hips"])
        return G, P, hips
    def standing(self, G, P):
        for s, sg in (("L", 1), ("R", -1)): f = self.rest[f"J_Bip_{s}_Foot"] + V(sg * .05, -.03 * sg, 0) * self.size; G.update(self.leg(s, P[f"J_Bip_{s}_UpperLeg"], f, turn(V(0, 0, 1), sg * .22)))
    half = 1; off = 0.0
    def glance(self, t):
        """Now and then two friends look at each other, both at the same time. How much, and which way."""
        i = math.floor(t / 3.2); u = t / 3.2 - i; r = __import__("random").Random(f"glance{i}")
        if not PAIRS or r.random() > .75: return 0, 0
        a, x, b, y = r.choice(PAIRS); return (smooth(u / .15) * (1 - smooth((u - .7) / .2)), x if a == self.name else y) if self.name in (a, b) else (0, 0)
    def attention(self, t):
        """0: the audience, 1: the hands. Slowly from one to the other, each in their own time."""
        u = t / 5.5 + self.off; i = math.floor(u); r = lambda i: 1.0 if __import__("random").Random(f"{self.name}{i}").random() < self.look_at_hands else 0.0; return (r(i) + (r(i + 1) - r(i)) * smooth((u - i - .88) / .12)) * (1 - self.glance(t)[0]) * self.on(t)
    def show(self, t, dt):
        G, hips = self.play(t)
        if not self.flying: [self.springs(G, hips, t, 1 / 48) for _ in range(40)]
        n = max(1, round(dt * 48))
        for _ in range(n): blown = self.springs(G, hips, t, 1 / 48)
        G.update(blown); whole = {}
        for b in self.order:
            up = whole.get(self.parent[b], I3); whole[b] = G.get(b, up)
            if b in G: pb = self.rig.pose.bones[b]; pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = Matrix((self.rot[b].T @ up.T @ G[b] @ self.rot[b]).tolist()).to_quaternion()
        r = self.rot["J_Bip_C_Hips"]; self.rig.pose.bones["J_Bip_C_Hips"].location = Vector((r.T @ (hips - self.rest["J_Bip_C_Hips"])).tolist())
        for o, (R, p) in self.props.items(): M = np.eye(4); M[:3, :3] = R; M[:3, 3] = p; o.matrix_basis = Matrix(M.tolist())
        a = self.attention(t); keys = self.face.data.shape_keys.key_blocks; u = (t + self.off) % (2.6 + .5 * math.sin(self.off * 7)); self.mood(keys, a, t); g, to = self.glance(t); keys["Fcl_ALL_Fun"].value = max(keys["Fcl_ALL_Fun"].value, .75 * g); aside = max(-.25, min(.25, to)) * g; keys["Fcl_EYE_Close"].value = max(0, 1 - abs(u - .1) / .1)
        for s in "LR": n = f"J_Adj_{s}_FaceEye"; pb = self.rig.pose.bones[n]; pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = Matrix((self.rot[n].T @ turn(V(0, 0, 1), .06 * a + aside) @ turn(V(1, 0, 0), .20 * a) @ self.rot[n]).tolist()).to_quaternion()
    def mood(self, keys, a, t):
        for n, v in dict(Fcl_BRW_Angry=.12 + .3 * a, Fcl_EYE_Angry=.15 * a, Fcl_MTH_Small=.3 * a, Fcl_ALL_Fun=.35 * (1 - a)).items(): keys[n].value = v

def prop(student, name): o = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(o); o.parent = student.stand; return o
def plate(points, z0, z1, m, bevel):
    c = bpy.data.curves.new("p", "CURVE"); c.dimensions = "2D"; c.fill_mode = "BOTH"; s = c.splines.new("BEZIER"); s.bezier_points.add(len(points) - 1); s.use_cyclic_u = True
    for p, (x, y) in zip(s.bezier_points, points): p.co = (x, y, 0); p.handle_left_type = p.handle_right_type = "AUTO"
    c.extrude = (z1 - z0) / 2 - bevel; c.bevel_depth = bevel; c.bevel_resolution = 4; c.offset = -bevel; c.resolution_u = 16; o = bpy.data.objects.new("plate", c); bpy.context.scene.collection.objects.link(o); o.location = (0, 0, (z0 + z1) / 2); return put(o, m)
def solid(at0, at1, m, bevel=.001): return box([(a + b) / 2 for a, b in zip(at0, at1)], [b - a for a, b in zip(at0, at1)], m, bevel=bevel)

class Guitarist(Student):
    """Lead, rhythm or bass: a guitar hung in front, the left hand from the tab, the right with a pick."""
    key, tuning, colour, L, GAP = "lead", GUITAR, (.42, .015, .03), .53, .0072
    HAND = dict(tilt=1.164, lean=.013, yaw=.565, x=-.011, y=-.0465, follow=.907, z=.0352); THUMB = (.425, .102, .10, .16, .22); GRIP = [0.799, -0.171, 0.213, 0.432, 1.155, 0.503, 0.388, -0.5, 0.7, 0.748]; CURL = dict(Middle=(.95, 1.45), Ring=(1.1, 1.5), Little=(1.2, 1.5))
    also = (); chords_only = air = False
    def setup(self):
        k = self.size; self.L, self.GAP = self.L * k, self.GAP * k; self.N = len(self.tuning); self.H_ = {a: v * k if a in "xyz" else v for a, v in self.HAND.items()}; self.PLACE = frame(V(.90, -.26, .36), V(-.35, -.05, .95)); self.home = V(-.115, -.155, .965 - .877) * k + V(0, 0, self.rest["J_Bip_C_Hips"][2])
        self.ends = {}; self.plan = []; self.by = {f: [] for f in range(4)}; hand = None; S = self.song; self.part = mixed(S, self.key, *self.also)
        if self.air: self.part.notes = [(a, d, p - 12 if p >= 52 else p, *more) for a, d, p, *more in self.part.notes]          # low on the neck, so that the arm reaches far out
        for a, d, w, mute in fingering(self.part, self.tuning) if self.part.notes else []:
            down = sorted((f, s) for s, f in w if f > 0); t0, t1 = S.seconds(a), S.seconds(a + d); low = min((f for f, _ in down), default=hand or 3); high = max((f for f, _ in down), default=low)
            if hand is None: hand = max(1, low - (len(w) == 1))
            hand = min(hand, low) if low < hand else max(hand, high - 3); used = []
            for f, s in down:
                n = min(3, max(0, f - hand)); n = next((q for q in (n, n + 1, n - 1, n + 2) if 0 <= q < 4 and q not in used), n); used.append(n); self.by[n].append((t0, t1, s, f))
            self.plan.append((t0, t1, [s for s, _ in w], hand, tuple(sorted((n, s, f) for n, (f, s) in zip(used, down)))))
        for p, n in zip(self.plan, self.plan[1:]):                             # the fingers let go before the hand moves on
            if n[3] != p[3] and n[0] > p[0] and (not self.chords_only or len(p[4]) > 1):
                end = max(p[0] + .02, n[0] - min(.09, .8 * (n[0] - p[0]))); self.ends[p[0]] = end
        self.by = {k: [(a, min(b, self.ends.get(a, b)), s, f) for a, b, s, f in e] for k, e in self.by.items()}
        self.starts = [p[0] for p in self.plan]; self.at0 = {f: [p[0] for p in e] for f, e in self.by.items()}; self.build(k)
        self.G0 = None; G, P, hips = self.trunk(0, self.rest["J_Bip_C_Hips"]); self.G0 = G["J_Bip_C_Chest"]; self.C0 = P["J_Bip_C_Chest"]
        self.fit, seen = [], {}                                                # one shift of the hand for every chord shape
        for p in self.plan:
            key = (p[3], tuple(p[2]), p[4])
            if key not in seen: H, wrist = self.hold(p[3], sum(p[2]) / len(p[2])); seen[key] = self.settle("L", H, wrist, {FINGERS[n]: self.spot(s, f, 1) for n, s, f in p[4]}) if len(p[4]) > self.chords_only else np.zeros(6)
            self.fit.append(seen[key])
    def spot(self, s, f, press): return V(self.fret_x(f) + .32 * (self.fret_x(f - 1) - self.fret_x(f)), self.string_y(s), (.0035 + .011 * (1 - press)) * self.size)
    def hold(self, pos, across):
        """The left hand in the guitar's own directions."""
        c = across - (self.N - 1) / 2; h = self.H_; tilt = h["tilt"] - h["lean"] * c; H = frame(unit(V(h["yaw"], math.sin(tilt), math.cos(tilt))), V(-1, 0, 0)); kn = lambda f: self.rest[f"J_Bip_L_{f}1"] - self.rest["J_Bip_L_Hand"]
        return H, V((self.fret_x(pos) + self.fret_x(pos + 3)) / 2 + h["x"], h["y"] - h["follow"] * self.GAP * c, h["z"]) - H @ ((kn("Index") + kn("Little")) / 2)
    def fret_x(self, f): return self.L * 2 ** (-f / 12)
    def string_y(self, s): return ((self.N - 1) / 2 - s) * self.GAP
    def build(self, k):
        g = self.guitar = prop(self, "guitar"); before = set(bpy.data.objects); body, wood, dark, steel, ivory = paint("body", self.colour, .12), paint("maple", (.20, .07, .025), .4), paint("dark", (.012, .01, .014), .35), paint("steel", (.75, .76, .8), .22, 1), paint("ivory", (.85, .8, .68), .4); L = self.L / k; w = .0235 * (1 if self.N == 6 else .95); fx = lambda f: L * 2 ** (-f / 12); sy = lambda s: self.string_y(s) / k
        plate([(-.115, .02), (-.095, .105), (-.02, .128), (.06, .098), (.12, .100), (.185, .128), (.205, .112), (.165, .068), (.148, .028), (.126, -.027), (.094, -.040), (.076, -.066), (.056, -.098), (.010, -.124), (-.045, -.134), (-.10, -.108)], -.045, -.010, body, .006); solid((.10, -w, -.022), (L + .004, w, -.007), wood, .005); solid((.125, -w, -.007), (L, w, -.003), dark, .0006); solid((L, -w, -.007), (L + .004, w, .0015), ivory, .0005)
        plate([(L, -.022), (L + .03, -.034), (L + .11, -.040), (L + .145, -.012), (L + .125, .018), (L + .05, .028), (L, .022)], -.020, -.006, body, .002); solid((-.012, -.032, -.010), (.008, .032, .001), steel, .002); [solid((x, -.030, -.010), (x + .020, .030, -.002), dark, .002) for x in (.028, .100)]; [rod((x, y, -.010), (x, y, .002), .008, dark) for x, y in ((-.045, -.075), (-.008, -.088), (.03, -.078))]
        for f in range(1, 23): rod((fx(f), -w * .97, -.0028), (fx(f), w * .97, -.0028), .0008, steel, 6)
        for f in (3, 5, 7, 9, 12, 15, 17, 19, 21):
            for y in ((0,) if f != 12 else (-.011, .011)): x = (fx(f) + fx(f - 1)) / 2; rod((x, y, -.0034), (x, y, -.00285), .0024 if f < 15 else .0018, ivory, 10)
        for s in range(self.N): r = (.00055 - .00006 * s) * (1 if self.N == 6 else 1.9); rod((0, sy(s), .0015), (L + .03 + .016 * s, sy(s) * .9, -.001), r, steel, 6); rod((L + .03 + .016 * s, .026, -.013), (L + .03 + .016 * s, .046, -.013), .004, steel, 8)
        for m in (body, wood, dark, steel, ivory): drawn(m, (.45, .40, .58))
        for o in [o for o in bpy.data.objects if o not in before]: o.parent = g
        self.pick = plate([(0, -.008), (.006, .004), (0, .007), (-.006, .004)], -.0006, .0006, ivory, .0002); self.pick.parent = self.stand; self.k_ = k
    def left(self, t):
        plan = self.plan; i = max(0, bisect.bisect_right(self.starts, t) - 1); now = plan[i]; nxt = plan[min(i + 1, len(plan) - 1)]; lead = min(.09, .8 * (nxt[0] - now[0])) if nxt is not now and nxt[0] > now[0] else .09; go = smooth((t - nxt[0] + lead) / lead) if nxt is not now else 0; mid = lambda p: sum(p[2]) / len(p[2]); pos = now[3] + (nxt[3] - now[3]) * go; across = mid(now) + (mid(nxt) - mid(now)) * go; n = min(i + 1, len(plan) - 1); self.fitted = self.fit[i] + (self.fit[n] - self.fit[i]) * go; want = {}
        for k in range(4):
            j = bisect.bisect_right(self.at0[k], t + .25); close = self.by[k][max(0, j - 4):j]; best = min(close, key=lambda p: 0 if p[0] <= t < p[1] else min(abs(p[0] - t), abs(p[1] - t)), default=None)
            press = max([smooth((t - p[0] + .05) / .05) * (1 - smooth((t - p[1]) / .05)) for p in close if p[0] - .06 < t < p[1] + .06], default=0); near = best is not None and (best[0] - .25 < t < best[1] + .1); want[k] = (best[2] if near else across, best[3] if near and press > 0 else pos + k, press)
        return pos, across, want
    def grip(self, q, PL):
        rest = self.rest; X, Y, Z = PL.T; F = unit(X * .85 - Y * .53 - Z * .10); H = frame(-F, np.cross(Z, -F)) @ turn(V(1, 0, 0), q[0]) @ turn(V(0, 1, 0), q[1]) @ turn(V(0, 0, 1), q[2]); G, line = {"J_Bip_R_Hand": H}, {}; W_ = rest["J_Bip_R_Hand"]
        for f, c in dict(self.CURL, Index=q[3:5]).items():
            b = [f"J_Bip_R_{f}{i}" for i in (1, 2, 3)]; p = [H @ (rest[b[0]] - W_)]; g = H @ turn(V(0, -1, 0), c[0])
            for i in range(3): G[b[i]] = g; p.append(p[-1] + g @ (rest[b[i + 1]] - rest[b[i]] if i < 2 else self.TIP["R", f])); g = g @ turn(V(0, -1, 0), c[1] * (1 if i == 0 else .55))
            line[f] = p
        b = [f"J_Bip_R_Thumb{i}" for i in (1, 2, 3)]; hinge = unit(np.cross(rest[b[1]] - rest[b[0]], V(0, 0, -1))); p = [H @ (rest[b[0]] - W_)]; g = H @ turn(V(0, 0, 1), -q[5]) @ turn(V(1, 0, 0), q[6]) @ turn(hinge, q[7])
        for i in range(3): G[b[i]] = g; p.append(p[-1] + g @ (rest[b[i + 1]] - rest[b[i]] if i < 2 else self.TIP["R", "Thumb"])); g = g @ turn(hinge, q[8 + i] if i < 2 else 0)
        I = line["Index"][2] * .4 + line["Index"][3] * .6; T = p[2] * .25 + p[3] * .75; n = unit(T - I); down = unit(-Z + n * (Z @ n)); middle = (T + I) / 2 + down * .0045 * self.k_; return G, n, down, middle, middle + down * .008 * self.k_
    def play(self, t):
        rest, k = self.rest, self.size; a_ = self.attention(t); G, P, hips = self.trunk(t, rest["J_Bip_C_Hips"] - V(0, 0, .006), look=a_, move=1.7 if self.air else 1); self.standing(G, P); lean = G["J_Bip_C_Chest"] @ self.G0.T; PL = lean @ self.PLACE; HM = P["J_Bip_C_Chest"] + lean @ (self.home - self.C0); X, Y, Z = PL.T; at = lambda x, y, z: HM + PL @ V(x, y, z); self.off_by = {}
        if not self.plan: pos, across, want = 5, 2, {i: (2, 5 + i, 0) for i in range(4)}
        else: pos, across, want = self.left(t)
        H, wrist = self.hold(pos, across); fit = self.fitted if self.plan else np.zeros(6); a = np.linalg.norm(fit[3:]); H = PL @ (turn(fit[3:], a) @ H if a > 1e-6 else H); wrist = HM + PL @ (wrist + fit[:3]); kn = lambda f: rest[f"J_Bip_L_{f}1"] - rest["J_Bip_L_Hand"]
        arm, self.off_by["left arm"] = self.arm("L", G["J_Bip_L_Shoulder"], P["J_Bip_L_UpperArm"], wrist, H, V(1, -.35, -.55)); G.update(arm)
        for i, f in enumerate(FINGERS[:4]): s, fr, press = want[i]; fr = max(fr, .6); q, e = self.finger("L", f, wrist + H @ kn(f), H, HM + PL @ self.spot(s, fr, press)); G.update(q); self.off_by[f] = e * (press > .9)
        b = [f"J_Bip_L_Thumb{i}" for i in (1, 2, 3)]; hinge = unit(np.cross(rest[b[1]] - rest[b[0]], V(0, 0, -1))); T = self.THUMB; a = H @ turn(V(0, 0, 1), T[0]) @ turn(V(1, 0, 0), T[1]) @ turn(hinge, T[2]); q = a @ turn(hinge, T[3]); G.update(zip(b, (a, q, q @ turn(hinge, T[4]))))
        if self.plan:
            i = max(0, bisect.bisect_right(self.starts, t + .02) - 1); p = self.plan[i]; n_ = self.plan[min(i + 1, len(self.plan) - 1)]; part = min(1, max(0, (t + .02 - p[0]) / max(.05, min(.12, n_[0] - p[0])))); m = lambda p: sum(p[2]) / len(p[2]); s = m(p) + (m(n_) - m(p)) * smooth(part); wide = .07 * k if self.air else .006 * k + self.GAP * (max(p[2]) - min(p[2])) * .75; stroke = wide * math.cos(math.pi * part) * (1 if i % 2 == 0 else -1)
        else: s, stroke = 2, 0
        hold, n, down, middle, end = self.grip(self.GRIP, PL); wrist = at(.072 * k, self.string_y(s) + stroke, .0005 + .0015 * min(1, abs(stroke) / .006)) - end; arm, self.off_by["right arm"] = self.arm("R", G["J_Bip_R_Shoulder"], P["J_Bip_R_UpperArm"], wrist, hold["J_Bip_R_Hand"], V(-.88, -.55, .30), (.25, .88)); G.update(arm); G.update(hold)
        self.props[self.guitar] = (PL * k, HM); self.props[self.pick] = (np.array([np.cross(-down, n), -down, n]).T * k, wrist + middle); return G, hips

class Lead(Guitarist): also, look_at_hands, chords_only = ("rhythm",), .6, True     # single notes exactly as in the approved solo
class Rhythm(Guitarist):
    """Akane. A song without a rhythm guitar doesn't stop her: she plays air guitar, along with Yuna, and with the tune where Yuna rests."""
    key, also, colour, off = "twin", ("rhythm",), (.03, .10, .36), 1.3
    def setup(self):
        self.air = "rhythm" not in self.song.parts
        if self.air: self.key, self.also, self.L, self.look_at_hands = "lead", ("voice",), .68, .1
        super().setup()
        if self.air: [setattr(o, "hide_render", True) for o in (self.pick, *self.guitar.children_recursive)]
class Bassist(Guitarist): key, tuning, colour, L, GAP, off, look_at_hands = "bass", BASS, (.05, .05, .06), .60, .0105, 2.1, .35

class Keys(Student):
    """Keyboard: the right hand has the tune (a synthesizer) or else the piano, the left the strings, an octave down so that the hands don't meet."""
    off, look_at_hands = 3.2, .6; LOW, HIGH, WIDE = 36, 96, .0185
    def setup(self):
        S = self.song; self.Z0, self.Y0 = self.rest["J_Bip_C_Hips"][2] + .045, -.27; self.white = {}; n = 0
        for p in range(self.LOW, self.HIGH + 1): dark = p % 12 in (1, 3, 6, 8, 10); self.white[p] = (n - .5 if dark else n, dark); n += not dark
        self.n = n; g = self.board = prop(self, "keyboard"); before = set(bpy.data.objects); black, shell, ivory, iron = paint("keys b", (.02, .02, .025), .3), paint("shell", (.10, .10, .14), .35), paint("keys w", (.86, .85, .80), .4), paint("stand", (.25, .25, .3), .3); W = n * self.WIDE / 2; y, z = self.Y0, self.Z0
        solid((-W - .05, y - .20, z - .075), (W + .05, y + .012, z - .018), shell, .008); solid((-W - .05, y - .20, z - .02), (W + .05, y - .135, z + .022), shell, .006); self.down = {}
        for p, (x, dark) in self.white.items(): c = self.x(p); r = self.WIDE * (.29 if dark else .47); self.down[p] = solid((c - r, y - .132, z - .016), (c + r, y - (.048 if dark else 0), z + (.010 if dark else 0)), black if dark else ivory, .0015)
        for s in (-1, 1): rod((s * .32, y - .10, z - .07), (-s * .32, y - .10, .02), .014, iron); rod((s * .32, y + .05, .015), (s * .32, y - .28, .015), .014, iron)
        for m in (black, shell, ivory, iron): drawn(m, (.45, .40, .58))
        for o in [o for o in bpy.data.objects if o not in before]: o.parent = g
        fit = lambda q, lo, hi: q if lo <= q <= hi else fit(q + (12 if q < lo else -12), lo, hi); self.plan = {}
        tune = ("voice",) if S.parts["voice"].program == 80 else ()
        for side, part, lo, hi, shift in (("R", mixed(S, *tune, "piano"), 60, 94, 0), ("L", mixed(S, "strings", "piano"), 38, 58, -12)):
            beats = {}
            for a, d, p, *_ in part.notes: beats.setdefault(a, []).append((fit(p + shift, lo, hi), d))
            steps = []
            for a in sorted(beats): v = sorted(set(beats[a])); low = v[0][0] if side == "L" else v[-1][0] - 9; v = [x for x in v if low <= x[0] <= low + 9][:4]; steps.append((S.seconds(a), S.seconds(a + min(d for _, d in v)), [p for p, _ in v]))
            self.plan[side] = ([s[0] for s in steps], steps)
        self.fit = {}
        for side, (_, steps) in self.plan.items():
            seen = {}; self.fit[side] = out = []
            for s in steps:
                k = tuple(s[2])
                if k not in seen: H, wrist = self.hold(side, (min(map(self.x, k)) + max(map(self.x, k))) / 2); seen[k] = self.settle(side, H, wrist, {FINGERS[i]: self.spot(p, 1, i == 4) for i, p in self.hand(side, k).items()})
                out.append(seen[k])
    def spot(self, p, force, thumb=False): dark = self.white[p][1]; return V(self.x(p), self.Y0 - (.060 if dark and thumb else .075 if dark else .018 if thumb else .035), self.Z0 + (.012 if dark else .003) + .004 - .006 * force)
    def hand(self, side, notes):
        v = sorted(notes, key=self.x, reverse=side == "R"); wide = abs(v[0] - v[-1]) > 4; return dict(zip({1: (1,), 2: (4, 3) if wide else (0, 2), 3: (4, 1, 3), 4: (4, 0, 1, 3)}[len(v)], v))
    def hold(self, side, cx):
        sg = 1 if side == "L" else -1; H = turn(V(0, 0, 1), -sg * math.pi / 2 + sg * .10) @ turn(V(0, 1, 0), sg * .12); kn = lambda f: self.rest[f"J_Bip_{side}_{f}1"] - self.rest[f"J_Bip_{side}_Hand"]; return H, V(cx, self.Y0 + .017, self.Z0 + .052) - H @ ((kn("Index") + kn("Little")) / 2)
    def x(self, p): return ((self.n - 1) / 2 - self.white[p][0]) * self.WIDE
    def play(self, t):
        rest = self.rest; a_ = self.attention(t); G, P, hips = self.trunk(t, rest["J_Bip_C_Hips"] - V(0, 0, .008), lean=.10, look=a_, yaw=0, head=.25); self.standing(G, P); self.off_by = {}; hit = {}
        for side, sg in (("L", 1), ("R", -1)):
            starts, steps = self.plan[side]; i = max(0, bisect.bisect_right(starts, t) - 1); now = steps[i] if steps else (0, 0, [48 if side == "L" else 72]); nxt = steps[min(i + 1, len(steps) - 1)] if steps else now; mid = lambda s: (min(map(self.x, s[2])) + max(map(self.x, s[2]))) / 2; gap = nxt[0] - now[0]; lead = min(.16, .7 * gap) if gap > 0 else .1; go = smooth((t - nxt[0] + lead) / lead) if nxt is not now else 0; cx = mid(now) + (mid(nxt) - mid(now)) * go; press = smooth((t - now[0] + .04) / .04) * (1 - smooth((t - min(now[1], nxt[0] - lead - .03 if gap > 0 else now[1])) / .04)); soon = smooth((t - nxt[0] + .05) / .05) if gap > 0 else 0
            lift = (1 - max(press, soon)) * .016 + math.sin(math.pi * go) * min(.03, abs(mid(nxt) - mid(now)) * .4); H, wrist = self.hold(side, cx); kn = lambda f: rest[f"J_Bip_{side}_{f}1"] - rest[f"J_Bip_{side}_Hand"]
            if steps: a, b = self.fit[side][i], self.fit[side][min(i + 1, len(steps) - 1)]; fit = a + (b - a) * go; n = np.linalg.norm(fit[3:]); H = turn(fit[3:], n) @ H if n > 1e-6 else H; wrist = wrist + fit[:3]
            wrist = wrist + V(0, 0, lift)
            arm, self.off_by[side] = self.arm(side, G[f"J_Bip_{side}_Shoulder"], P[f"J_Bip_{side}_UpperArm"], wrist, H, V(sg * .7, .5, -.9), (.2, .8)); G.update(arm); use = nxt if soon > press else now; keys = self.hand(side, use[2]); force = max(press, soon)
            for i_, f in enumerate(FINGERS[:4]):
                base = wrist + H @ kn(f); p = keys.get(i_)
                if p is None: q, e = self.finger(side, f, base, H, V(base[0], self.Y0 - .05, self.Z0 + .020 + lift))
                else: q, e = self.finger(side, f, base, H, self.spot(p, force) + V(0, 0, lift)); hit[p] = max(hit.get(p, 0), force if use is now or soon > .5 else 0); self.off_by[side + f] = e * (force > .9)
                G.update(q)
            b = [f"J_Bip_{side}_Thumb{i}" for i in (1, 2, 3)]; g = H @ turn(V(0, 0, 1), -sg * .25) @ turn(V(1, 0, 0), .25); G.update(zip(b, (g, g, g @ turn(V(0, 0, 1), sg * .2))))
            if 4 in keys: q, e = self.finger(side, "Thumb", wrist + H @ kn("Thumb"), H, self.spot(keys[4], force, True) + V(0, 0, lift), (.25, .2)); G.update(q); hit[keys[4]] = max(hit.get(keys[4], 0), force if use is now or soon > .5 else 0); self.off_by[side + "Thumb"] = e * (force > .9)
        for p, o in self.down.items(): o.location.z = o.get("z0", o.location.z) if "z0" in o else o.location.z; o["z0"] = o.get("z0", o.location.z); o.location.z = o["z0"] - .006 * hit.get(p, 0)
        self.props[self.board] = (I3, V(0, 0, 0)); return G, hips

class Drummer(Student):
    """Seated at the kit: two sticks and two pedals, every stroke from the song."""
    off, look_at_hands = .6, .3
    KIT = dict(snare=(.02, -.47, .66, .17), hat=(.40, -.46, .88, .17), open=(.40, -.46, .88, .17), hi=(.16, -.74, .86, .13), mid=(-.17, -.74, .86, .14), low=(-.45, -.44, .62, .20), crash=(.45, -.66, 1.14, .22), crash2=(-.34, -.82, 1.20, .22), ride=(-.56, -.72, 1.05, .25), stick=(.02, -.47, .66, .17))
    def setup(self):
        from engine import DRUM; name = {v: k for k, v in DRUM.items()}; S = self.song; self.hits = {"L": [], "R": []}; self.kick = []; self.pedal = []; beats = {}
        for a, d, p, v, _ in S.parts["drums"].notes: beats.setdefault(S.seconds(a), []).append((name.get(p, "snare"), v))
        last = {"L": -1, "R": -1}; flip = 0
        for t in sorted(beats):
            if any(n == "kick" for n, _ in beats[t]): self.kick.append(t)
            for n, v in sorted(((n, v) for n, v in beats[t] if n != "kick"), key=lambda q: q[0] in ("snare", "stick"))[:2]:
                x = self.KIT[n][0]; side = "L" if n in ("hat", "open", "crash") else "R" if n in ("ride", "low", "crash2") else None
                if side is None or last[side] == t: free = [s for s in "LR" if last[s] < t]; side = min(free, key=lambda s: last[s]) if free else None
                if side: self.hits[side].append((t, n, v)); last[side] = t
        self.at = {s: [h[0] for h in v] for s, v in self.hits.items()}; self.build()
    def build(self):
        g = self.kit = prop(self, "drums"); before = set(bpy.data.objects); red, skin_, brass, iron, wood = paint("shell", (.34, .02, .05), .15), paint("head", (.82, .81, .78), .5), paint("brass", (.80, .55, .16), .25, .2), paint("iron", (.5, .5, .56), .25), paint("hickory", (.62, .40, .20), .5); self.disc = {}
        def drum(a, b, r): rod(a, b, r, red, 40); d = unit(V(*b) - V(*a)) * .004; rod(V(*b) - d, V(*b) + d, r * .97, skin_, 40); [rod(V(*q) - d * 2, V(*q) + d * .8, r * 1.03, iron, 40) for q in (V(*a) + d * 2, V(*b) - d * 2)]
        drum((0, -.70, .29), (0, -1.10, .29), .28); [rod((s * .24, -1.0, .15), (s * .36, -1.06, .0), .012, iron) for s in (-1, 1)]
        for n in ("snare", "hi", "mid", "low"): x, y, z, r = self.KIT[n]; deep = dict(snare=.14, low=.36).get(n, .20); tilt = V(0, .18 if n in ("hi", "mid") else 0, 0); drum(V(x, y, z - deep) - tilt * deep, (x, y, z), r)
        for x, y in ((.02, -.47), (-.45, -.44)): [rod((x + .16 * math.cos(a), y + .16 * math.sin(a), 0), (x + .10 * math.cos(a), y + .10 * math.sin(a), .5 if x > 0 else .3), .009, iron, 8) for a in (.5, 2.6, 4.7)]
        for n in ("hat", "crash", "crash2", "ride"):
            x, y, z, r = self.KIT[n]; rod((x, y, 0), (x, y, z + .03), .010, iron); [rod((x, y, .22), (x + .22 * math.cos(a), y + .22 * math.sin(a), 0), .008, iron, 8) for a in (.4, 2.5, 4.6)]
            for low in (0, 1) if n == "hat" else (0,): bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=.03, depth=.022, vertices=48, location=(x, y, z - low * .022)); o = put(bpy.context.object, brass); bpy.ops.object.shade_smooth(); o.rotation_euler = (math.pi if low else 0, 0, 0); low or self.disc.__setitem__(n, o)
        rod((0, .06, .0), (0, .06, .50), .03, iron); rod((0, .06, .49), (0, .06, .55), .17, paint("seat", (.05, .05, .07)), 30)
        for m in (red, skin_, brass, iron): drawn(m, (.45, .40, .58))
        for o in [o for o in bpy.data.objects if o not in before]: o.parent = g
        self.sticks = {}; drawn(wood, (.6, .5, .5))
        for s in "LR": o = prop(self, "stick " + s); q = rod((0, 0, -.12), (0, 0, .27), .0075, wood, 10); q.parent = o; q = ball((0, 0, .275), .010, wood); q.parent = o; self.sticks[s] = o
    def where(self, side, t):
        """Where the tip of a stick is, and how steeply it is raised."""
        home = dict(L=("snare" if 0 else "hat"), R="snare")[side]; hits = self.hits[side]; i = bisect.bisect_right(self.at[side], t) - 1; spot = lambda n: V(self.KIT[n][0] + (.03 if side == "L" else -.03), self.KIT[n][1] + self.KIT[n][3] * (.55 if n in self.disc else .1), self.KIT[n][2] + .012); a = hits[i] if i >= 0 else (t - 2, home, 80); b = hits[i + 1] if i + 1 < len(hits) else (t + 2, home, 80); gap = b[0] - a[0]
        if gap > 1.2 and t > a[0] + .5: a = (max(a[0], b[0] - 1.0), home if t - a[0] < gap - .6 else home, 80); gap = b[0] - a[0]
        u = min(1, max(0, (t - a[0]) / max(gap, 1e-3))); high = min(.24, .05 + .55 * gap) * (b[2] / 110); up = math.sin(math.pi * min(1, u ** .8)) ; p, q = spot(a[1]), spot(b[1]); return p + (q - p) * smooth((u - .1) / .75) + V(0, .25 * up * high, up * high), .95 * up * min(1, high / .15)
    def play(self, t):
        rest, k = self.rest, self.size; S = self.song; sit = V(0, .04, .62); G, P, hips = self.trunk(t, sit, lean=.06, bow=.10, look=self.attention(t) * .6, yaw=0, head=0, move=1.5); self.off_by = {}
        for s, sg, hits in (("L", 1, self.pedal), ("R", -1, self.kick)): i = bisect.bisect_right(hits, t); a = t - hits[i - 1] if i else 9; b = hits[i] - t if i < len(hits) else 9; up = max(0, 1 - b / .11) * (b > 0) if a > .06 else 0; heel = .05 + .035 * smooth(up); f = V(sg * .20, -.43, rest["J_Bip_L_Foot"][2] + heel); G.update(self.leg(s, P[f"J_Bip_{s}_UpperLeg"], f, turn(V(0, 0, 1), sg * .12) @ turn(V(1, 0, 0), .25 + .25 * up), V(sg * .35, -1, .5)))
        for s, sg in (("L", 1), ("R", -1)):
            tip_, up = self.where(s, t); d = V(-sg * .25, -1, 0); sh = P[f"J_Bip_{s}_UpperArm"]; d = unit(V(tip_[0] - sh[0] * 1.5, tip_[1] - (sh[1] + .1), 0) * .6 + unit(d) * .4 * .5); d = unit(d + V(0, 0, -.22 + up)); hand = tip_ - d * .275; e = unit(V(sg * .80, -.60, 0)); H = frame(d, V(0, 0, 1)) @ frame(e, V(0, 0, 1)).T; mid = (rest[f"J_Bip_{s}_Middle1"] - rest[f"J_Bip_{s}_Hand"]) * .95 + V(0, 0, -.024) * k; wrist = hand - H @ mid
            arm, self.off_by[s] = self.arm(s, G[f"J_Bip_{s}_Shoulder"], sh, wrist, H, V(sg * .8, .45, -.7), (.2, .8)); G.update(arm); G.update(self.fist(s, H, dict(Index=(.9, 1.25), Middle=(1.05, 1.4), Ring=(1.15, 1.45), Little=(1.2, 1.45)))); b = [f"J_Bip_{s}_Thumb{i}" for i in (1, 2, 3)]; g = H @ turn(V(0, 0, 1), sg * .35) @ turn(V(1, 0, 0), .55); G.update(zip(b, (g, g @ turn(V(0, 0, 1), sg * .25), g @ turn(V(0, 0, 1), sg * .5))))
            if self.off_by[s] > .01: hand = hand + (sh - hand) * 0
            self.props[self.sticks[s]] = (frame(np.cross(d, V(0, 0, 1)), np.cross(d, np.cross(d, V(0, 0, 1)))) @ np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1]]) if 0 else np.array([unit(np.cross(V(0, 0, 1), d)), np.cross(d, unit(np.cross(V(0, 0, 1), d))), d]).T, hand)
        for n, o in self.disc.items():                                         # a cymbal swings after a stroke
            a = min((t - h[0] for s in "LR" for h in self.hits[s][max(0, bisect.bisect_right(self.at[s], t) - 12):bisect.bisect_right(self.at[s], t)] if h[1] == n or n == "hat" and h[1] == "open"), default=9); o.rotation_euler.x = .12 * math.exp(-a * 2.2) * math.sin(a * 17) * (.3 if n == "hat" else 1) + (-.16 if n in ("crash", "ride", "crash2") else 0)
        self.props[self.kit] = (I3, V(0, 0, 0)); return G, hips
