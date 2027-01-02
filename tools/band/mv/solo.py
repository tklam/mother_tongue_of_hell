"""Yuna plays the twin solo of The Empty Chair, every finger where the tab says. Test of the music videos.
blender -b --factory-startup -P tools/band/mv/solo.py -- <folder> still 52.5 54 58      pictures at these bars
blender -b --factory-startup -P tools/band/mv/solo.py -- <folder> film                  all frames, 2560x1440 (add a width for a smaller one)"""
import bpy, math, os, shutil, sys
import numpy as np
from mathutils import Matrix, Vector
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))); sys.path.insert(0, ROOT + "/tools/band")
args = sys.argv[sys.argv.index("--") + 1:]; OUT = os.path.abspath(args[0]); MODE = args[1]; sys.argv = ["solo"]; os.makedirs(OUT, exist_ok=True)
import empty_chair as tune
from engine import fingering, GUITAR
FPS = 24; song = tune.s; START = song.seconds(tune.SOLO * 8); V = lambda *a: np.array(a, float)
unit = lambda v: v / np.linalg.norm(v)

# ------------------------------------------------------------------ Yuna, whole, as Mazat made her
bpy.ops.wm.read_factory_settings(use_empty=True); shutil.copy(ROOT + "/tools/band/mv/students/Rogue.vrm", OUT + f"/Rogue{os.getpid()}.glb"); bpy.ops.import_scene.gltf(filepath=OUT + f"/Rogue{os.getpid()}.glb"); os.remove(OUT + f"/Rogue{os.getpid()}.glb")
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE"); body = bpy.data.objects["Body"]; face = bpy.data.objects["Face"]
for o in [o for o in bpy.data.objects if o.name.startswith("Icosphere")]: o.hide_render = True
W = np.array(rig.matrix_world.to_3x3()); W0 = np.array(rig.matrix_world.translation)
rest = {b.name: W @ np.array(b.head_local) + W0 for b in rig.data.bones}; rot = {b.name: W @ np.array(b.matrix_local.to_3x3()) for b in rig.data.bones}; parent = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}
def tip(bone):
    g = body.vertex_groups[bone].index; M = body.matrix_world; pts = [np.array(M @ v.co) for v in body.data.vertices if any(q.group == g and q.weight > .5 for q in v.groups)]
    return max(pts, key=lambda p: np.linalg.norm(p - rest[bone])) - rest[bone]
FINGERS = ("Index", "Middle", "Ring", "Little", "Thumb"); TIP = {(s, f): tip(f"J_Bip_{s}_{f}3") for s in "LR" for f in FINGERS}

def turn(axis, a):
    x, y, z = unit(axis); c, s = math.cos(a), math.sin(a); K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + s * K + (1 - c) * K @ K
def frame(x, y): x = unit(x); y = unit(y - x * (x @ y)); return np.array([x, y, np.cross(x, y)]).T

# ------------------------------------------------------------------ the guitar: along x from the bridge to the nut, y up to the low string, z to the audience
L = .53; GAP = .0072
place = frame(V(.90, -.26, .36), V(-.35, -.05, .95)); home = V(-.115, -.155, .965)
def at(x, y, z, P=None, H=None): return (home if H is None else H) + (place if P is None else P) @ V(x, y, z)
def fret_x(f): return L * 2 ** (-f / 12)
def string_y(s): return (2.5 - s) * GAP
def material(name, colour, rough=.3, metal=0.0, glow=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*colour, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if glow: b.inputs["Emission Color"].default_value = (*colour, 1); b.inputs["Emission Strength"].default_value = glow
    return m
RED, WOOD, DARK, STEEL, IVORY = material("red", (.42, .015, .03), .12), material("maple", (.20, .07, .025), .4), material("dark", (.012, .01, .014), .35), material("steel", (.75, .76, .8), .22, 1), material("ivory", (.85, .8, .68), .4)
guitar = bpy.data.objects.new("guitar", None); bpy.context.scene.collection.objects.link(guitar)
def add(o, m): o.data.materials.append(m); o.parent = guitar; return o
def box(x0, x1, y0, y1, z0, z1, m, bevel=.001):
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.scale = (x1 - x0, y1 - y0, z1 - z0); o.location = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2); bpy.ops.object.transform_apply(location=True, rotation=False, scale=True)
    if bevel: q = o.modifiers.new("b", "BEVEL"); q.width = bevel; q.segments = 3
    return add(o, m)
def plate(points, z0, z1, m, bevel):
    c = bpy.data.curves.new("p", "CURVE"); c.dimensions = "2D"; c.fill_mode = "BOTH"; s = c.splines.new("BEZIER"); s.bezier_points.add(len(points) - 1); s.use_cyclic_u = True
    for p, (x, y) in zip(s.bezier_points, points): p.co = (x, y, 0); p.handle_left_type = p.handle_right_type = "AUTO"
    c.extrude = (z1 - z0) / 2 - bevel; c.bevel_depth = bevel; c.bevel_resolution = 4; c.offset = -bevel; c.resolution_u = 16; o = bpy.data.objects.new("plate", c); bpy.context.scene.collection.objects.link(o); o.location = (0, 0, (z0 + z1) / 2); return add(o, m)
def rod(a, b, r, m):
    a, b = Vector(a), Vector(b); bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=(b - a).length, vertices=12, location=(a + b) / 2, rotation=(b - a).to_track_quat("Z", "Y").to_euler()); bpy.ops.object.shade_smooth(); return add(bpy.context.object, m)
plate([(-.115, .02), (-.095, .105), (-.02, .128), (.06, .098), (.12, .100), (.185, .128), (.205, .112), (.165, .068), (.148, .028), (.126, -.027), (.094, -.040), (.076, -.066), (.056, -.098), (.010, -.124), (-.045, -.134), (-.10, -.108)], -.045, -.010, RED, .006)
box(.10, L + .004, -.0235, .0235, -.022, -.007, WOOD, .005); box(.125, L, -.0235, .0235, -.007, -.003, DARK, .0006); box(L, L + .004, -.0235, .0235, -.007, .0015, IVORY, .0005)
plate([(L, -.022), (L + .03, -.034), (L + .11, -.040), (L + .145, -.012), (L + .125, .018), (L + .05, .028), (L, .022)], -.020, -.006, RED, .002)
for f in range(1, 23): rod((fret_x(f), -.0228, -.0028), (fret_x(f), .0228, -.0028), .0008, STEEL)
for f in (3, 5, 7, 9, 12, 15, 17, 19, 21):
    for y in ((0,) if f != 12 else (-.011, .011)): x = (fret_x(f) + fret_x(f - 1)) / 2; rod((x, y, -.0034), (x, y, -.00285), .0024 if f < 15 else .0018, IVORY)
for s in range(6): rod((0, string_y(s), .0015), (L + .03 + .016 * s, string_y(s) * .9, -.001), .00055 - .00006 * s, STEEL); rod((L + .03 + .016 * s, .026, -.013), (L + .03 + .016 * s, .046, -.013), .004, STEEL)
box(-.012, .008, -.032, .032, -.010, .001, STEEL, .002)
for x in (.028, .100): box(x, x + .020, -.030, .030, -.010, -.002, DARK, .002)
for x, y in ((-.045, -.075), (-.008, -.088), (.03, -.078)): rod((x, y, -.010), (x, y, .002), .008, DARK)

# ------------------------------------------------------------------ what the left hand does, from the tab
notes = [(song.seconds(a), song.seconds(a + d), w[0][0], w[0][1]) for a, d, w, _ in fingering(song.parts["lead"], GUITAR) if tune.SOLO * 8 <= a < tune.END * 8]
plan, hand = [], None
for t0, t1, s, f in notes:
    if hand is None: hand = max(1, f - 1)
    hand = min(hand, max(1, f)) if f < hand else max(hand, f - 3); plan.append((t0, t1, s, f, hand, min(3, f - hand)))
def smooth(x): x = min(1, max(0, x)); return x * x * (3 - 2 * x)
def left(t):
    """Where the hand is, and for each finger: string, fret and how firmly it presses."""
    i = max([k for k, p in enumerate(plan) if p[0] <= t], default=0); now = plan[i]; nxt = plan[min(i + 1, len(plan) - 1)]
    lead = min(.09, .8 * (nxt[0] - now[0]) if nxt is not now else .09); go = smooth((t - nxt[0] + lead) / lead) if nxt is not now else 0
    pos = now[4] + (nxt[4] - now[4]) * go; across = now[2] + (nxt[2] - now[2]) * go; want = {}
    for k in range(4):
        near = min(plan, key=lambda p: (p[5] != k, min(abs(p[0] - t), abs(p[1] - t)) if not p[0] <= t < p[1] else 0)); mine = near[5] == k
        press = max(smooth((t - p[0] + .05) / .05) * (1 - smooth((t - p[1]) / .05)) if p[5] == k and p[0] - .06 < t < p[1] + .06 else 0 for p in plan)
        want[k] = (near[2] if mine and abs(near[0] - t) < .25 else across, pos + k, press)
    return pos, across, want

# ------------------------------------------------------------------ limbs
def finger(side, name, base, G, goal, curl=(.55, .85), axis=None, tries=24):
    """Bends a finger of three joints so that its tip meets the goal. Returns the turn of each joint and how far off it is."""
    b = [f"J_Bip_{side}_{name}{i}" for i in (1, 2, 3)]; d1, d2, d3 = rest[b[1]] - rest[b[0]], rest[b[2]] - rest[b[1]], TIP[side, name] * .93; sg = 1 if side == "L" else -1
    bend = V(0, sg, 0) if axis is None else axis; spread = V(0, 0, 1)
    def go(q):
        g1 = G @ turn(spread, q[0]) @ turn(bend, q[1]); g2 = g1 @ turn(bend, q[2]); g3 = g2 @ turn(bend, q[2] * .55); return base + g1 @ d1 + g2 @ d2 + g3 @ d3, (g1, g2, g3)
    q = V(0, *curl); lo, hi = V(-.45, -.35, .05), V(.45, 1.5, 1.75)
    if goal is not None:
        for _ in range(tries):
            p, _g = go(q); J = np.array([(go(q + e)[0] - p) / 1e-4 for e in np.eye(3) * 1e-4]).T; A = np.vstack([J, np.eye(3) * .004]); r = np.concatenate([goal - p, .004 * (V(0, *curl) - q)])
            q = np.clip(q + np.clip(np.linalg.lstsq(A, r, rcond=None)[0], -.4, .4), lo, hi)
    p, g = go(q); return dict(zip(b, g)), 0 if goal is None else np.linalg.norm(goal - p)
ROLL, TWIST = dict(L=(0, .65), R=(.25, .88)), {}
def arm(side, G, shoulder, wrist, H, pole):
    """Shoulder to wrist by way of an elbow on the side of the pole."""
    U, D, Q = (f"J_Bip_{side}_{n}" for n in ("UpperArm", "LowerArm", "Hand")); a, b = np.linalg.norm(rest[D] - rest[U]), np.linalg.norm(rest[Q] - rest[D]); v = wrist - shoulder; d = np.linalg.norm(v); short = max(0, d - (a + b) * .995); d = min(d, (a + b) * .995); v = unit(v)
    c = (a * a + d * d - b * b) / (2 * a * d); side_dir = unit(pole - v * (v @ pole)); elbow = shoulder + a * (c * v + math.sqrt(max(0, 1 - c * c)) * side_dir); sg = 1 if side == "L" else -1; hinge = np.cross(v, side_dir)
    up, low = unit(elbow - shoulder), unit(shoulder + v * d - elbow); rest_y = V(0, 1, 0); gu = frame(up * sg, turn(up, 0) @ (hinge * 1.0)); best = max((turn(up, q) @ gu for q in np.linspace(-math.pi, math.pi, 73)), key=lambda m: np.trace(m.T @ G))
    y = H @ rest_y; y0 = best @ rest_y; y0 = unit(y0 - low * (low @ y0)); y1 = unit(y - low * (low @ y)); roll = math.atan2(np.cross(y0, y1) @ low, y0 @ y1); TWIST[side] = math.degrees(roll)          # what the hand is turned round the arm: the forearm takes most of it, as real ones do, and the upper arm a little
    best = turn(up, roll * ROLL[side][0]) @ best; gl = frame(low * sg, turn(low, roll * ROLL[side][1]) @ y0); return {U: best, D: gl, Q: H}, short

HAND = dict(tilt=1.164, lean=.013, yaw=.565, x=-.011, y=-.0465, follow=.907, z=.0352)          # how the left hand sits; found with the mode "fit"
def left_hand(pos, across, PL, HM):
    """Knuckles under the thin strings, fingers over the front, thumb behind the neck: the turn of the hand and where the wrist is."""
    X, Y, Z = PL.T; tilt = HAND["tilt"] - HAND["lean"] * (across - 2.5); F = unit(Z * math.cos(tilt) + Y * math.sin(tilt) + X * HAND["yaw"]); H = frame(F, -X); k = lambda f: rest[f"J_Bip_L_{f}1"] - rest["J_Bip_L_Hand"]
    return H, at((fret_x(pos) + fret_x(pos + 3)) / 2 + HAND["x"], HAND["y"] - HAND["follow"] * GAP * (across - 2.5), HAND["z"], PL, HM) - H @ ((k("Index") + k("Little")) / 2)
THUMB = (.425, .102, .10, .16, .22)                                                # aside, rolled, and the bend of its three joints, always towards the palm; found with "thumbs"
def left_thumb(H):
    """So high on the neck the thumb can't go round behind it: it rests along the lower edge, clear of the fingers."""
    b = [f"J_Bip_L_Thumb{i}" for i in (1, 2, 3)]; hinge = unit(np.cross(rest[b[1]] - rest[b[0]], V(0, 0, -1))); a = H @ turn(V(0, 0, 1), THUMB[0]) @ turn(V(1, 0, 0), THUMB[1]) @ turn(hinge, THUMB[2]); c = a @ turn(hinge, THUMB[3]); return dict(zip(b, (a, c, c @ turn(hinge, THUMB[4]))))
GRIP = [0.799, -0.171, 0.213, 0.432, 1.155, 0.503, 0.388, -0.5, 0.7, 0.748]                                     # the hand's three turns, the bends of the index finger, the thumb; found with "pick"
REST = dict(Middle=(.95, 1.45), Ring=(1.1, 1.5), Little=(1.2, 1.5))
def grip(q, PL):
    """The right hand round a pick: pinched between the thumb and the side of the index finger, on edge, only its point showing. Places are from the wrist."""
    X, Y, Z = PL.T; F = unit(X * .85 - Y * .53 - Z * .10); H = frame(-F, np.cross(Z, -F)) @ turn(V(1, 0, 0), q[0]) @ turn(V(0, 1, 0), q[1]) @ turn(V(0, 0, 1), q[2]); G, line = {"J_Bip_R_Hand": H}, {}; W_ = rest["J_Bip_R_Hand"]
    for f, c in dict(REST, Index=q[3:5]).items():
        b = [f"J_Bip_R_{f}{i}" for i in (1, 2, 3)]; p = [H @ (rest[b[0]] - W_)]; g = H @ turn(V(0, -1, 0), c[0])
        for i in range(3): G[b[i]] = g; p.append(p[-1] + g @ (rest[b[i + 1]] - rest[b[i]] if i < 2 else TIP["R", f])); g = g @ turn(V(0, -1, 0), c[1] * (1 if i == 0 else .55))
        line[f] = np.array(p)
    b = [f"J_Bip_R_Thumb{i}" for i in (1, 2, 3)]; hinge = unit(np.cross(rest[b[1]] - rest[b[0]], V(0, 0, -1))); p = [H @ (rest[b[0]] - W_)]; g = H @ turn(V(0, 0, 1), -q[5]) @ turn(V(1, 0, 0), q[6]) @ turn(hinge, q[7])
    for i in range(3): G[b[i]] = g; p.append(p[-1] + g @ (rest[b[i + 1]] - rest[b[i]] if i < 2 else TIP["R", "Thumb"])); g = g @ turn(hinge, q[8 + i] if i < 2 else 0)
    line["Thumb"] = np.array(p); I = line["Index"][2] * .4 + line["Index"][3] * .6; T = line["Thumb"][2] * .25 + line["Thumb"][3] * .75; n = unit(T - I); down = unit(-Z + n * (Z @ n)); middle = (T + I) / 2 + down * .0045
    return G, line, I, T, n, down, middle, middle + down * .008
ELBOW = (1, -.35, -.55)                                                            # out to her side and a little forward, clear of the blouse
ELBOW_R = (-.88, -.55, .30)                                                         # the picking arm's, found with "overlap"
def touch(s, fr, high, PL, HM): fr = max(fr, .6); return at(fret_x(fr) + .32 * (fret_x(fr - 1) - fret_x(fr)), string_y(s), high, PL, HM)
# What she attends to, by the bar of the solo: 0 the audience, 1 the strings. She turns to them for the fast runs
LOOKS = ((0, 0), (.7, .1), (1.3, 1), (4.1, 1), (4.45, 0), (5.1, .15), (5.6, 1), (6.9, 1), (7.25, 0), (9, 0))
def attention(t):
    b = (t - START) / song.seconds(8); i = max([k for k, q in enumerate(LOOKS) if q[0] <= b], default=0); i = min(i, len(LOOKS) - 2); (a, x), (z, y) = LOOKS[i], LOOKS[i + 1]; return x + (y - x) * smooth((b - a) / (z - a))
def pose(t):
    """Every turned bone at this moment, as a turn in the world from how she stands at rest."""
    beat = (t - START) * song.bpm / 60; sway = math.sin(beat * math.pi / 2); nod = abs(math.cos(beat * math.pi)) ** 2; G = {}
    G["J_Bip_C_Hips"] = turn(V(0, 0, 1), .10 + .03 * sway); G["J_Bip_C_Spine"] = turn(V(1, 0, 0), .04) @ G["J_Bip_C_Hips"]; G["J_Bip_C_Chest"] = turn(V(0, 1, 0), .025 * sway) @ G["J_Bip_C_Spine"]; G["J_Bip_C_UpperChest"] = turn(V(1, 0, 0), .03 + .02 * nod) @ G["J_Bip_C_Chest"]
    look_ = attention(t); G["J_Bip_C_Neck"] = turn(V(0, 0, 1), .22 + .06 * look_) @ turn(V(1, 0, 0), .10 + .09 * nod + .03 * look_) @ G["J_Bip_C_UpperChest"]; G["J_Bip_C_Head"] = turn(V(0, 0, 1), .20 + .08 * look_) @ turn(V(1, 0, 0), .14 - .08 * (1 - look_) + .12 * nod + .05 * look_) @ turn(V(0, 1, 0), -.06 + .03 * sway) @ G["J_Bip_C_Neck"]
    hips = rest["J_Bip_C_Hips"] + V(.012 * sway, 0, -.006 * nod); P = {"J_Bip_C_Hips": hips}
    for b in ("J_Bip_C_Spine", "J_Bip_C_Chest", "J_Bip_C_UpperChest", "J_Bip_C_Neck", "J_Bip_C_Head"): q = parent[b]; P[b] = P[q] + G[q] @ (rest[b] - rest[q])
    lean = G["J_Bip_C_Chest"] @ G0.T if G0 is not None else np.eye(3); PL = lean @ place; HM = P["J_Bip_C_Chest"] + lean @ (home - C0); g = lambda *a: at(*a, PL, HM); X, Y, Z = PL.T; off = {}
    for side, sg in (("L", 1), ("R", -1)):
        b = f"J_Bip_{side}_Shoulder"; G[b] = turn(V(0, 1, 0), sg * -.02) @ turn(V(0, 0, 1), -sg * .18) @ G["J_Bip_C_UpperChest"]; P[b] = P["J_Bip_C_UpperChest"] + G["J_Bip_C_UpperChest"] @ (rest[b] - rest["J_Bip_C_UpperChest"]); u = f"J_Bip_{side}_UpperArm"; P[u] = P[b] + G[b] @ (rest[u] - rest[b])
    pos, across, want = left(t); H, wrist = left_hand(pos, across, PL, HM); wrist_of = lambda f: rest[f"J_Bip_L_{f}1"] - rest["J_Bip_L_Hand"]
    a, off["left arm"] = arm("L", G["J_Bip_L_Shoulder"], P["J_Bip_L_UpperArm"], wrist, H, V(*ELBOW)); G.update(a)
    for k, f in enumerate(FINGERS[:4]):
        s, fr, press = want[k]; q, e = finger("L", f, wrist + H @ wrist_of(f), H, touch(s, fr, .0035 + .011 * (1 - press), PL, HM)); G.update(q); off[f] = e * (press > .9)
    middle = (fret_x(pos) + fret_x(pos + 3)) / 2
    G.update(left_thumb(H))
    # right hand: a loose fist with a pick, down and up by turns
    i = max([k for k, p in enumerate(plan) if p[0] <= t + .02], default=0); p = plan[i]; n = plan[min(i + 1, len(plan) - 1)]; part = min(1, max(0, (t + .02 - p[0]) / max(.05, min(.12, n[0] - p[0])))); s = p[2] + (n[2] - p[2]) * smooth(part); stroke = .006 * math.cos(math.pi * part) * (1 if i % 2 == 0 else -1)
    point = g(.072, string_y(s) + stroke, .0005 + .0015 * abs(stroke) / .006); hold, _, _, _, n, down, middle, end = grip(GRIP, PL); wrist = point - end; H = hold["J_Bip_R_Hand"]
    a, off["right arm"] = arm("R", G["J_Bip_R_Shoulder"], P["J_Bip_R_UpperArm"], wrist, H, V(*ELBOW_R)); G.update(a); G.update(hold); pick = (wrist + middle, np.array([np.cross(-down, n), -down, n]).T)
    return G, hips, PL, HM, off, pick, H
G0 = None; C0 = V(0, 0, 0); _g = pose(START)[0]; G0 = _g["J_Bip_C_Chest"]; C0 = rest["J_Bip_C_Hips"] + _g["J_Bip_C_Hips"] @ (rest["J_Bip_C_Spine"] - rest["J_Bip_C_Hips"]) + _g["J_Bip_C_Spine"] @ (rest["J_Bip_C_Chest"] - rest["J_Bip_C_Spine"])

pick_o = plate([(0, -.008), (.006, .004), (0, .007), (-.006, .004)], -.0006, .0006, IVORY, .0002); pick_o.parent = None
order = [b.name for b in rig.data.bones]; order.sort(key=lambda b: len(rig.data.bones[b].parent_recursive))
# ------------------------------------------------------------------ hair and skirt: the springs Mazat put into her, VRM's own way of moving them
import json, struct
with open(ROOT + "/tools/band/mv/students/Rogue.vrm", "rb") as f_: f_.read(12); vrm = json.loads(f_.read(struct.unpack("<II", f_.read(8))[0]))
NODE = [n.get("name") for n in vrm["nodes"]]; spring = vrm["extensions"]["VRMC_springBone"]; gl = lambda v: V(v[0], -v[2], v[1])          # its y is up, ours is z
balls = []
for c in spring["colliders"]: k_, s_ = next(iter(c["shape"].items())); balls.append((NODE[c["node"]], gl(s_["offset"]), gl(s_.get("tail", s_["offset"])), s_["radius"]))
worn = {o.vertex_groups[q.group].name for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups for v in o.data.vertices for q in v.groups if q.weight > .05}
tail = {b.name: W @ np.array(b.tail_local) + W0 for b in rig.data.bones}
def hang(o, most=.5):
    """Mazat's skirt is stiff: its points hang on the hips and the legs only. Here its lower part goes onto the skirt's springs, each point between the two nearest."""
    cloth = [i for i, m in enumerate(o.data.materials) if "Bottoms" in m.name]; pts = {v for f in o.data.polygons if f.material_index in cloth for v in f.vertices}; mid = rest["J_Bip_C_Hips"]; M = o.matrix_world; lines = []
    for s_ in spring["springs"]:
        js = [NODE[j["node"]] for j in s_["joints"]]; js = [b for b in js if b in rest]
        if s_["name"] == "Skirt" and js[0].endswith("_01"): p = [rest[b] for b in js]; lines.append((math.atan2(p[0][0] - mid[0], p[0][1] - mid[1]), js, [q[2] for q in p]))
    if not lines or not pts: return
    lines.sort(key=lambda x: x[0]); names = {g.index: g.name for g in o.vertex_groups}
    for i in pts:
        v = o.data.vertices[i]; p = np.array(M @ v.co); a = math.atan2(p[0] - mid[0], p[1] - mid[1]); k = next((k for k, x in enumerate(lines) if x[0] > a), 0); left, right = lines[k - 1], lines[k]; u = smooth(((a - left[0]) % math.tau) / ((right[0] - left[0]) % math.tau or 1)); new = {}
        for (_, js, z), share in ((left, 1 - u), (right, u)):
            down = smooth((z[0] - .02 - p[2]) / .30) * most; q = min(len(js) - 1, sum(p[2] < x for x in z[1:])); top, low = z[q], z[q + 1] if q + 1 < len(z) else z[q] - .13; f = min(1, max(0, (top - p[2]) / (top - low))); before = max(0, .5 - f) if q else 0
            for b, w in ((js[q], 1 - before), (js[q - 1], before)):
                if w * down * share > 0: new[b] = new.get(b, 0) + w * down * share
        s_ = sum(new.values()); was = {names[g.group]: g.weight for g in v.groups if g.weight > 0}; total = sum(was.values()) or 1; mix = {b: w / total * (1 - s_) for b, w in was.items()}; [mix.__setitem__(b, mix.get(b, 0) + w) for b, w in new.items()]
        for g in list(v.groups): o.vertex_groups[g.group].remove([i])
        for b, w in mix.items(): (o.vertex_groups.get(b) or o.vertex_groups.new(name=b)).add([i], w, "REPLACE")
hang(body); worn |= {b for b in rest if "Skirt" in b and b.endswith("_01") and "Coat" not in b}
chains = []
for s_ in spring["springs"]:
    hair = "Hair" in s_["name"]; js = [NODE[j["node"]] for j in s_["joints"]]
    if not (hair or s_["name"] == "Skirt" and js[0].endswith("_01")) or not any(j in worn for j in js): continue
    links = [(a, rest[b] - rest[a] if b in rest else tail[a] - rest[a]) for a, b in zip(js, js[1:] + [None]) if a in rest]; links = [(a, d) for a, d in links if np.linalg.norm(d) > 1e-4]; q = s_["joints"][0]
    if not links: print("NO BONES FOR", js); continue
    chains.append((links, q["stiffness"] * (.22 if hair else 1), q["dragForce"] * (.6 if hair else 1) + (0 if hair else .25), q["hitRadius"], [i for g in s_.get("colliderGroups") or [] for i in spring["colliderGroups"][g]["colliders"]], .10 if hair else .05))
print("SPRINGS", [(c[0][0][0], len(c[0])) for c in chains]); flying = {}
def turn_to(a, b): a, b = unit(a), unit(b); c = np.cross(a, b); n = np.linalg.norm(c); return np.eye(3) if n < 1e-9 else turn(c, math.atan2(n, a @ b))
def springs(G, hips, t, dt):
    """One step. A strand keeps its speed, is pulled back to where it was combed, feels the draught of the stage and doesn't go into her."""
    W, at_ = {}, {}
    for b in order: u = parent[b]; W[b] = G.get(b, W.get(u, np.eye(3))); at_[b] = hips if b == "J_Bip_C_Hips" else at_[u] + W[u] @ (rest[b] - rest[u]) if u else rest[b]
    solid = [(at_[n] + W[n] @ a, at_[n] + W[n] @ z, r, rest[n] + a, rest[n] + z) for n, a, z, r in balls]; out = {}; wind = unit(V(.5, .8, .25)) * (.55 + .45 * math.sin(t * 1.7) * math.sin(t * .9 + 1))
    def gap(p, a, z): l = z - a; u = np.clip((p - a) @ l / (l @ l + 1e-12), 0, 1); return p - a - l * u
    for links, stiff, drag, fat, mine, airy in chains:
        up, p, flat = W[parent[links[0][0]]], at_[links[0][0]], rest[links[0][0]]
        for b, d in links:
            want = up @ d; size = np.linalg.norm(d); old, now = flying.get(b, (p + want, p + want)); new = now + (now - old) * (1 - drag) + dt * (stiff * unit(want) + airy * wind); new = p + unit(new - p) * size
            for i in mine:
                a, z, r, a0, z0 = solid[i]; away = gap(new, a, z); n = np.linalg.norm(away); limit = min(r + fat, np.linalg.norm(gap(flat + d, a0, z0)))      # never further out than it lies at rest
                if n < limit: new = new + away / max(n, 1e-9) * (limit - n); new = p + unit(new - p) * size
            flying[b] = (now, new); up = out[b] = turn_to(want, new - p) @ up; p = new; flat = flat + d
    return out
def show(t, key=None):
    G, hips, PL, HM, off, pick, H = pose(t); whole = {}
    if key is None or key == 0:                                     # let everything come to rest first
        flying.clear(); [springs(G, hips, t, 1 / 48) for _ in range(40)]
    springs(G, hips, t, 1 / 48); blown = springs(G, hips, t, 1 / 48); G = {**G, **blown}
    for b in order:
        up = whole.get(parent[b], np.eye(3)); whole[b] = G.get(b, up); pb = rig.pose.bones[b]
        if b in G:
            pb.rotation_mode = "QUATERNION"; q = Matrix((rot[b].T @ up.T @ G[b] @ rot[b]).tolist()).to_quaternion()
            if key is not None and pb.rotation_quaternion.dot(q) < 0: q.negate()
            pb.rotation_quaternion = q
            if key is not None: pb.keyframe_insert("rotation_quaternion", frame=key)
    pb = rig.pose.bones["J_Bip_C_Hips"]; pb.location = Vector((rot["J_Bip_C_Hips"].T @ (hips - rest["J_Bip_C_Hips"])).tolist()); M = np.eye(4); M[:3, :3] = PL; M[:3, 3] = HM; guitar.matrix_world = Matrix(M.tolist())
    M = np.eye(4); M[:3, :3] = pick[1]; M[:3, 3] = pick[0]; pick_o.matrix_world = Matrix(M.tolist())
    if key is not None:
        pb.keyframe_insert("location", frame=key)
        for o in (guitar, pick_o): o.rotation_mode = "QUATERNION"; o.keyframe_insert("location", frame=key); o.keyframe_insert("rotation_quaternion", frame=key)
    return off

# ------------------------------------------------------------------ drawn light: her own pictures, in two tones, with an outline
def drawn(m):
    if not m or not m.use_nodes: return
    n, l = m.node_tree.nodes, m.node_tree.links; skin = "SKIN" in m.name; shade = (.80, .52, .50) if skin else (.60, .58, .74)
    for e in [q for q in n if q.type in ("EMISSION", "BACKGROUND", "BSDF_PRINCIPLED")]:
        into = e.inputs["Base Color"] if e.type == "BSDF_PRINCIPLED" else e.inputs["Color"]
        d, s, r, x = n.new("ShaderNodeBsdfDiffuse"), n.new("ShaderNodeShaderToRGB"), n.new("ShaderNodeValToRGB"), n.new("ShaderNodeMix"); d.inputs[0].default_value = (1, 1, 1, 1); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1
        a, b = r.color_ramp.elements; a.position, a.color = .30, (*shade, 1); b.position, b.color = .36, (1, 1, 1, 1); l.new(d.outputs[0], s.inputs[0]); l.new(s.outputs[0], r.inputs[0]); l.new(r.outputs[0], x.inputs[7])
        if into.links: l.new(into.links[0].from_socket, x.inputs[6])
        else: x.inputs[6].default_value = into.default_value
        if e.type == "BSDF_PRINCIPLED": into.default_value = (0, 0, 0, 1); [l.remove(k) for k in list(into.links)]; l.new(x.outputs[2], e.inputs["Emission Color"]); e.inputs["Emission Strength"].default_value = 1; e.inputs["Specular IOR Level"].default_value = 0
        else: l.new(x.outputs[2], into)
for m in {m for o in (body, bpy.data.objects["Hair"]) for m in o.data.materials}: drawn(m)
line = bpy.data.materials.new("line"); line.use_nodes = True; line.node_tree.nodes.clear(); _e = line.node_tree.nodes.new("ShaderNodeEmission"); _e.inputs[0].default_value = (.10, .035, .05, 1); line.node_tree.links.new(_e.outputs[0], line.node_tree.nodes.new("ShaderNodeOutputMaterial").inputs[0]); line.use_backface_culling = True
none = bpy.data.materials.new("none"); none.use_nodes = True; none.node_tree.nodes.clear(); none.node_tree.links.new(none.node_tree.nodes.new("ShaderNodeBsdfTransparent").outputs[0], none.node_tree.nodes.new("ShaderNodeOutputMaterial").inputs[0])      # Mazat leaves hidden layers in the model: they get no outline
def outline(m):
    """The line for one material. Clothes end where their picture turns clear, so the line has to end there too."""
    if not m or m.name.startswith("Unused"): return none
    pics = [q for q in m.node_tree.nodes if q.type == "TEX_IMAGE" and q.outputs["Alpha"].links] if m.use_nodes else []
    if not pics: return line
    c = line.copy(); n, l = c.node_tree.nodes, c.node_tree.links; out = next(q for q in n if q.type == "OUTPUT_MATERIAL"); e = next(q for q in n if q.type == "EMISSION"); i, x, g = n.new("ShaderNodeTexImage"), n.new("ShaderNodeMixShader"), n.new("ShaderNodeMath")
    i.image = pics[0].image; g.operation = "GREATER_THAN"; g.inputs[1].default_value = .5; l.new(i.outputs["Alpha"], g.inputs[0]); l.new(g.outputs[0], x.inputs[0]); l.new(n.new("ShaderNodeBsdfTransparent").outputs[0], x.inputs[1]); l.new(e.outputs[0], x.inputs[2]); l.new(x.outputs[0], out.inputs[0]); return c
for o in (body, bpy.data.objects["Hair"]): n = len(o.data.materials); [o.data.materials.append(outline(m)) for m in list(o.data.materials)]; q = o.modifiers.new("line", "SOLIDIFY"); q.thickness = -.0011; q.offset = -1; q.use_flip_normals = True; q.use_rim = False; q.material_offset = n

# ------------------------------------------------------------------ light and camera
sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.image_settings.compression = 5; sc.view_settings.view_transform = "Standard"; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.10, .07, .17, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.6
def lamp(where, to, power, colour, size): l = bpy.data.lights.new("l", "AREA"); l.energy = power; l.color = colour; l.size = size; o = bpy.data.objects.new("l", l); sc.collection.objects.link(o); o.location = where; o.rotation_euler = (Vector(to) - Vector(where)).to_track_quat("-Z", "Y").to_euler()
lamp((1.3, -1.8, 2.2), (0, 0, 1.1), 42, (1, .93, .86), .8); lamp((-1.6, .9, 1.9), (0, 0, 1.1), 60, (.35, .5, 1), .6); lamp((1.5, 1.2, 1.5), (0, 0, 1.1), 45, (1, .3, .55), .6)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .01
def look(a, b, lens): cam.location = a; cam.rotation_euler = (Vector(b) - Vector(a)).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
VIEWS = dict(face=((.34, -1.0, 1.26), (.03, -.08, 1.28), 70), neck=((.34, -.72, .98), (-.02, -.18, 1.0), 62), low=((.16, -.80, .84), (-.03, -.18, 1.0), 62), back=((-.28, -.82, 1.09), (-.03, -.16, 1.0), 62), pick=((-.02, -.62, 1.10), (-.045, -.19, 1.0), 75), top=((-.10, -.50, 1.36), (-.05, -.19, 1.0), 70), hand=((.30, -.62, 1.10), (.045, -.2, 1.02), 70), under=((.18, -.60, .82), (.045, -.2, 1.02), 70), wide=((.35, -2.0, 1.25), (.05, 0, 1.08), 50), left=((.42, -.75, 1.22), (.16, -.2, 1.08), 50), right=((-.25, -.85, 1.10), (-.05, -.15, .99), 50))

def chain(G, hips, side, name):
    """Where the joints and the tip of a finger are."""
    path = [f"J_Bip_{side}_{name}3"]; whole = {}
    while parent[path[-1]] and path[-1] != "J_Bip_C_Hips": path.append(parent[path[-1]])
    path = path[::-1]; p = hips; out = []
    for k, b in enumerate(path):
        if k: p = p + G[path[k - 1]] @ (rest[b] - rest[path[k - 1]])
        if b[:-1].endswith(name): out.append(p)
    return np.array(out + [p + G[path[-1]] @ TIP[side, name]])
def apart(a, b, n=7):
    """The shortest way between two bent lines of points."""
    u = np.linspace(0, 1, n)[:, None]; f = lambda c: np.concatenate([p + (q - p) * u for p, q in zip(c, c[1:])]); A, B = f(a), f(b); return np.sqrt(((A[:, None] - B[None]) ** 2).sum(-1)).min()

if MODE == "thumbs":                                                          # how near the thumbs come to the other fingers
    times = np.linspace(START + .02, START + song.seconds(64) - .05, 48); poses = [pose(t) for t in times]; near = {}
    for side in "LR":
        for G, hips, PL, HM, *_ in poses:
            th = chain(G, hips, side, "Thumb")
            for f in FINGERS[:4]: near.setdefault((side, f), []).append(apart(th[1:], chain(G, hips, side, f)))
    for k, v in near.items(): print("THUMB", *k, "nearest mm", round(min(v) * 1000, 1), "middle", round(float(np.median(v)) * 1000, 1), "| under 13 mm in", sum(x < .013 for x in v), "of", len(v))
    # one way of holding the left thumb for the whole solo: clear of the fingers, outside the neck and the body, its tip near the lower edge of the neck
    base = rest["J_Bip_L_Thumb1"] - rest["J_Bip_L_Hand"]; d = [rest["J_Bip_L_Thumb2"] - rest["J_Bip_L_Thumb1"], rest["J_Bip_L_Thumb3"] - rest["J_Bip_L_Thumb2"], TIP["L", "Thumb"]]; hinge = unit(np.cross(d[0], V(0, 0, -1))); rng = np.random.default_rng(2); best = None
    world = []
    for G, hips, PL, HM, *_ in poses[::2]:
        h = G["J_Bip_L_Hand"]; i1 = chain(G, hips, "L", "Index"); wrist = i1[0] - h @ (rest["J_Bip_L_Index1"] - rest["J_Bip_L_Hand"]); world.append((h, wrist, PL, HM, [chain(G, hips, "L", f) for f in FINGERS[:4]]))
    def hold(q): g1 = turn(V(0, 0, 1), q[0]) @ turn(V(1, 0, 0), q[1]) @ turn(hinge, q[2]); return g1, g1 @ turn(hinge, q[3]), g1 @ turn(hinge, q[3] + q[4])
    def cost(q):
        g = hold(q); c = 0
        for h, w, PL, HM, fs in world:
            p = [w + h @ base]; [p.append(p[-1] + h @ m @ v) for m, v in zip(g, d)]; p = np.array(p); gap = min(apart(p[1:], f, 5) for f in fs); c += 400 * max(0, .019 - gap)
            loc = (np.concatenate([p[1:], (p[1:-1] + p[2:]) / 2]) - HM) @ PL
            for x, y, z in loc: c += 300 * max(0, min(y + .034, z + .030, .008 - z)) + (300 * max(0, min(-.002 - z, z + .050)) if x < .16 and y < -.030 else 0)
            tip_ = (p[-1] - HM) @ PL; c += 12 * math.hypot(tip_[1] + .036, tip_[2] - .004)
        return c / len(world) + .12 * float(np.sum(np.square(q)))
    lo, hi = V(-1.0, -1.0, -.6, -.1, -.1), V(1.0, 1.0, .9, .9, 1.0)
    for k in range(700):
        q = lo + (hi - lo) * rng.random(5) if k < 260 else np.clip(best[1] + rng.normal(size=5) * .25 * .992 ** (k - 260), lo, hi); c = cost(q)
        if best is None or c < best[0]: best = (c, q)
    print("HOLD", [round(float(x), 3) for x in best[1]], "cost", round(best[0], 3), "before", round(cost(V(0, 0, 0, 0, 0)), 3))

if MODE == "overlap":                                                         # how deep the arms go into the guitar's body, measured on her real skin
    names = {g.index: g.name for g in body.vertex_groups}; skin = {}
    for v in body.data.vertices:
        q = max(v.groups, key=lambda q: q.weight, default=None)
        if q and any(k in names[q.group] for k in ("UpperArm", "LowerArm", "_Hand", "Thumb", "Index", "Middle", "Ring", "Little")): skin.setdefault((names[q.group][6], "upper arm" if "Upper" in names[q.group] else "forearm" if "Lower" in names[q.group] else "hand"), []).append(v.index)
    shell = next(o for o in guitar.children if o.name.startswith("plate")); dg = bpy.context.evaluated_depsgraph_get(); m = shell.evaluated_get(dg).to_mesh(); line_ = shell.data.splines[0]
    from mathutils.geometry import interpolate_bezier
    bp = line_.bezier_points; rim = np.array([q[:2] for i in range(len(bp)) for q in interpolate_bezier(bp[i].co, bp[i].handle_right, bp[(i + 1) % len(bp)].handle_left, bp[(i + 1) % len(bp)].co, 12)[:-1]])
    def inside(p):
        a, b = rim, np.roll(rim, -1, 0); x, y = p[:, 0:1], p[:, 1:2]; cross = ((a[:, 1] > y) != (b[:, 1] > y)) & (x < (b[:, 0] - a[:, 0]) * (y - a[:, 1]) / (b[:, 1] - a[:, 1] + 1e-12) + a[:, 0]); e = b - a; u = np.clip(((p[:, None, :2] - a) * e).sum(-1) / ((e * e).sum(-1) + 1e-12), 0, 1)
        edge = np.sqrt(((p[:, None, :2] - a - u[..., None] * e) ** 2).sum(-1)).min(1); return np.where(cross.sum(1) % 2 == 1, np.minimum(edge, np.minimum(-.010 - p[:, 2], p[:, 2] + .045)), -1)
    WHERE = {}
    def deep(t):
        show(t); bpy.context.view_layer.update(); o = body.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = o.to_mesh(); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); M = np.array(guitar.matrix_world.inverted() @ o.matrix_world); co = co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]; o.to_mesh_clear()
        out = {}
        for k, i in skin.items():
            d = inside(co[i]); out[k] = max(0, float(d.max())) * 1000
            if (d > .001).any(): q = co[i][d > .001]; a = WHERE.setdefault(k, [q.min(0), q.max(0)]); a[0] = np.minimum(a[0], q.min(0)); a[1] = np.maximum(a[1], q.max(0))
        return out
    times = np.linspace(START + .01, START + song.seconds(64) - .05, 12); now = [deep(t) for t in np.linspace(times[0], times[-1], 60)]; print("DEEP now", {" ".join(k): round(max(d[k] for d in now), 1) for k in skin}, "mm")
    for k, (a, b) in WHERE.items(): print("DEEP where", *k, "x y z from", a.round(3), "to", b.round(3))
    res = []
    for a in np.linspace(-1.6, 1.0, 14):
        for z in (-.6, -.15, .3):
            ELBOW_R = (-math.cos(a), math.sin(a), z); d = [deep(t) for t in times[::4]]; G, hips, PL, HM, off, _, H = pose(times[4]); bend = math.degrees(math.acos(np.clip((G["J_Bip_R_LowerArm"] @ V(-1, 0, 0)) @ (H @ V(-1, 0, 0)), -1, 1))); res.append((max(x["R", "forearm"] + x["R", "upper arm"] for x in d), bend, TWIST["R"], ELBOW_R))
    for r in sorted(res, key=lambda r: r[1])[:16]: print("ELBOW_R deep mm", round(r[0], 1), "wrist bent", round(r[1]), "twist", round(r[2]), tuple(round(float(x), 2) for x in r[3]))

if MODE == "pick":
    print("GRIP now", *[x for x in [grip(GRIP, place)] for x in [round(float(min((p - x[7]) @ place.T[2] + .001 for p in x[1][f])) * 1000, 1) for f in FINGERS]], "mm over the strings:", FINGERS)
    rng = np.random.default_rng(3); q0 = np.array(GRIP, float); q0[:] = (0, 0, 0, .75, 1.1, .2, 0, .1, .2, .3); lo = V(-.8, -.4, -.35, .3, .5, -.6, -1.3, -.5, -.05, -.05); hi = V(.8, .4, .35, 1.4, 1.6, 1.1, 1.3, 1.1, .7, .8); X, Y, Z = place.T
    def cost(q, tell=False):
        G, line, I, T, n, down, middle, end = grip(q, place); z = lambda p: (p - end) @ Z + .001; gap = np.linalg.norm(T - I)
        low = sum(max(0, .0105 - v) for f in ("Index", "Thumb") for v in z(line[f])) + sum(max(0, .0065 - v) for f in REST for v in z(line[f])); wrist = max(0, .018 - z(V(0, 0, 0))); cross_ = max(0, .0145 - apart(line["Thumb"][1:], line["Index"][:3]))
        side = (line["Index"][3] - line["Index"][2]) @ n / np.linalg.norm(line["Index"][3] - line["Index"][2])          # the pick lies along the finger, it doesn't stab it
        c = 220 * abs(gap - .0150) + .9 * (1 - n @ Y) + 1.2 * abs(n @ X) + 260 * low + 200 * wrist + 300 * cross_ + .5 * side ** 2 + 1.5 * (q[1] ** 2 + q[2] ** 2) + .06 * float(np.sum(np.square(q - q0))) + .9 * max(0, .25 - float(T @ Z - I @ Z) * 40)
        return (c, dict(gap=round(gap * 1000, 1), up=round(float(n @ Y), 2), low=round(low * 1000, 1), wrist=round(float(z(V(0, 0, 0))) * 1000), cross=round(cross_ * 1000, 1), side=round(float(side), 2))) if tell else c
    found = []
    for start in range(6):
        best = min(((cost(q), q) for q in lo + (hi - lo) * rng.random((250, 10))), key=lambda c: c[0])
        for k in range(1100):
            q = np.clip(best[1] + rng.normal(size=10) * (rng.random(10) < .5) * .35 * .9955 ** k, lo, hi); c = cost(q)
            if c < best[0]: best = (c, q)
        found.append(best)
    for c, q in sorted(found, key=lambda c: c[0])[:3]: print("GRIP", [round(float(x), 3) for x in q], round(float(c), 3), cost(q, True)[1])

if MODE == "fit":
    all_ = sorted({(p[4], p[5], p[2], p[3]) for p in plan}); rng = np.random.default_rng(1); some = all_[::max(1, len(all_) // 24)]
    def cost(h, full=False):
        HAND.update(h); e = []
        for hand, k, s, f in all_ if full else some: H, w = left_hand(hand, s, place, home); n = FINGERS[k]; e.append(finger("L", n, w + H @ (rest[f"J_Bip_L_{n}1"] - rest["J_Bip_L_Hand"]), H, touch(s, f, .0035, place, home), tries=10)[1])
        return np.mean(np.array(e) ** 2) ** .5 + .3 * max(e), max(e), sum(q > .003 for q in e)
    best = dict(HAND); score = cost(best); size = dict(tilt=.3, lean=.06, yaw=.3, x=.012, y=.014, follow=.4, z=.012)
    for i in range(int(args[2])):
        h = {k: v + size[k] * rng.normal() * (.97 ** (i / 4)) for k, v in best.items()}; h["y"] = min(h["y"], -.028)          # the knuckles stay off the neck
        c = cost(h)
        if c[0] < score[0]: best, score = h, c
    print("FIT", {k: round(float(v), 4) for k, v in best.items()}, "worst mm", [round(float(x) * 1000, 1) for x in cost(best, True)[:2]], "missed notes", cost(best, True)[2], "of", len(all_))

def expression(t, key=None):
    """Intent on the strings, brows together; for the audience the face opens, and after the last run she smiles."""
    b = (t - START) / song.seconds(8); a = attention(t); glad = smooth((b - 6.9) / .5); keys = face.data.shape_keys.key_blocks
    for name, v in dict(Fcl_BRW_Angry=.15 + .40 * a * (1 - glad), Fcl_EYE_Angry=.20 * a, Fcl_MTH_Small=.30 * a, Fcl_MTH_Up=.25 * (1 - glad), Fcl_BRW_Fun=.5 * glad, Fcl_ALL_Fun=.12 * (1 - a) + .55 * glad).items():
        keys[name].value = v
        if key is not None: keys[name].keyframe_insert("value", frame=key)
    for side in "LR":                                               # the eyes go a little further than the head
        pb = rig.pose.bones[f"J_Adj_{side}_FaceEye"]; n = pb.name; pb.rotation_mode = "QUATERNION"; q = turn(V(0, 0, 1), .06 * a) @ turn(V(1, 0, 0), .20 * a); pb.rotation_quaternion = Matrix((rot[n].T @ q @ rot[n]).tolist()).to_quaternion()
        if key is not None: pb.keyframe_insert("rotation_quaternion", frame=key)
if MODE == "sway":                                                            # how far the ends of the hair and the skirt swing, against the head and the hips
    far = {}
    for i in range(96):
        show(START + i / FPS, i); bpy.context.view_layer.update()
        for links, *_ in chains: b = links[-1][0]; top = rig.pose.bones["J_Bip_C_Head" if "Hair" in b else "J_Bip_C_Hips"]; far.setdefault(b, []).append(np.array(top.matrix.inverted() @ rig.pose.bones[b].tail))
    for b, v in far.items(): v = np.array(v); print("SWAY", b, "mm", (np.ptp(v, 0) * 1000).round(1), "fastest step", round(float(np.linalg.norm(np.diff(v, axis=0), axis=1).max()) * 1000, 1))
if MODE == "still":
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    for b in args[2:]:
        t = song.seconds(float(b) * 8); off = show(t); expression(t); print("BAR", b, {k: round(float(v) * 1000, 1) for k, v in off.items()}, "mm off; twist", {k: round(v) for k, v in TWIST.items()})
        for n, v in VIEWS.items(): look(*v); sc.render.filepath = f"{OUT}/{b}_{n}.png"; bpy.ops.render.render(write_still=True)

if MODE == "film":
    width = int(args[2]) if len(args) > 2 else 2560; sc.render.resolution_x, sc.render.resolution_y = width, width * 9 // 16; sc.render.fps = FPS; last = round(song.seconds((tune.END - tune.SOLO) * 8) * FPS)
    keys = face.data.shape_keys.key_blocks; shut = keys["Fcl_EYE_Close"]; bar = song.seconds(8); worst = 0
    for i in range(last):
        t = START + i / FPS; e = show(t, i); worst = max(worst, max(e.values())); u = (i / FPS) % 2.9; shut.value = max(0, 1 - abs(u - .1) / .1); shut.keyframe_insert("value", frame=i); expression(t, i)
    print("LONGEST REACH MISSED", round(worst * 1000, 1), "mm", flush=True)
    # bar of the solo, where the camera is at the beginning and at the end of the shot, what it looks at, lens
    SHOTS = [(0, (.55, -2.1, 1.20), (.42, -1.75, 1.22), (.04, -.05, 1.10), 48), (1.5, (.52, -.72, 1.16), (.40, -.66, 1.20), (.13, -.19, 1.07), 50), (3, (.13, -.84, .84), (.22, -.76, .90), (-.02, -.18, 1.0), 58),
             (4, (.50, -1.05, 1.16), (.34, -1.0, 1.26), (.03, -.08, 1.26), 55), (5.5, (.34, -.62, 1.22), (.46, -.60, 1.14), (.12, -.19, 1.06), 50), (7, (.10, -1.5, .92), (.16, -1.9, .98), (.03, -.05, 1.14), 42), (8,)]
    os.makedirs(OUT + "/frames", exist_ok=True)
    share, of = (int(args[3]), int(args[4])) if len(args) > 4 else (0, 1)          # several Blenders can divide the frames
    for i in range(last * share // of, last * (share + 1) // of):
        b = i / FPS / bar; k = max(q for q in range(len(SHOTS) - 1) if SHOTS[q][0] <= b + 1e-6); _, p0, p1, to, lens = SHOTS[k]; u = (b - SHOTS[k][0]) / (SHOTS[k + 1][0] - SHOTS[k][0]); sc.frame_set(i)
        look(tuple(x + (y - x) * u for x, y in zip(p0, p1)), to, lens); sc.render.filepath = f"{OUT}/frames/{i:05d}.png"; bpy.ops.render.render(write_still=True)
