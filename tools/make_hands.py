"""Cuts the player's left hand out of the student body, with finger joints, for scripts/hands.gd.
Run: BLENDER_USER_RESOURCES=<people>/blender blender -b -P tools/make_hands.py -- <people folder>
In the hand's own space the wrist is the origin, fingers point up +Y, the palm faces +X, the thumb +Z."""
import bpy, json, os, sys, glob
from mathutils import Matrix, Vector
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService as H
SRC = sys.argv[sys.argv.index("--") + 1]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "hands"); os.makedirs(OUT, exist_ok=True)
body = H.create_human(macro_detail_dict=dict(gender=0, age=.32, muscle=.45, weight=.42, height=.42, proportions=.5, cupsize=0, firmness=.5, race=dict(asian=1.0, caucasian=0.0, african=0.0)))
rig = H.add_builtin_rig(body, "game_engine")
bpy.context.view_layer.objects.active = body
if body.data.shape_keys: bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
bone = lambda n: rig.data.bones[n]
wrist = bone("hand_l").head_local.copy()
Y = (bone("middle_01_l").head_local - wrist).normalized()
Z = bone("index_01_l").head_local - bone("pinky_01_l").head_local; Z = (Z - Y * Z.dot(Y)).normalized()
X = Y.cross(Z)
size = .198 / ((bone("middle_01_l").head_local - wrist).length + sum((bone(f"middle_0{i}_l").tail_local - bone(f"middle_0{i}_l").head_local).length for i in (1, 2, 3)))
turn = Matrix((X, Y, Z)) * size
place = lambda p: turn @ (p - wrist)
names = [f"{f}_0{i}_l" for f in ("thumb", "index", "middle", "ring", "pinky") for i in (1, 2, 3)]
joints = []
for n in names:
    a, b = place(bone(n).head_local), place(bone(n).tail_local)
    i = int(n[-3]); 
    if i < 3: b = place(bone(n[:-3] + f"{i + 1}_l").head_local)
    y = (b - a).normalized(); z = Vector((0, 0, 1)); z = (z - y * z.dot(y)).normalized(); x = y.cross(z)
    joints.append(dict(at=list(a), x=list(x), y=list(y), z=list(z), length=(b - a).length))
groups = {g.index: g.name for g in body.vertex_groups}
index = {n: k + 1 for k, n in enumerate(names)}; me = body.data
inside = {g.index for g in body.vertex_groups if g.name == "body"}
weights = {}
for v in me.vertices:
    w = {}
    if not any(g.group in inside and g.weight > 0 for g in v.groups): continue
    total = 0
    for g in v.groups:
        n = groups[g.group]
        if n in rig.data.bones: total += g.weight
        if n in index: w[index[n]] = w.get(index[n], 0) + g.weight
        elif n in ("hand_l", "lowerarm_l"): w[0] = w.get(0, 0) + g.weight
    p = place(v.co)
    if total and sum(w.values()) / total > .9 and p.y > -.27:
        top = sorted(w.items(), key=lambda t: -t[1])[:4]; s = sum(t[1] for t in top)
        weights[v.index] = [(b, x / s) for b, x in top] + [(0, 0)] * (4 - len(top))
me.calc_loop_triangles(); uv = me.uv_layers.active.data
verts, seen, tris = [], {}, []
for t in me.loop_triangles:
    if not all(v in weights for v in t.vertices): continue
    row = []
    for v, l in zip(t.vertices, t.loops):
        u = tuple(round(c, 5) for c in uv[l].uv); key = (v, u)
        if key not in seen:
            seen[key] = len(verts); n = (Matrix((X, Y, Z)) @ me.vertices[v].normal)
            verts.append([*[round(c, 5) for c in place(me.vertices[v].co)], *[round(c, 3) for c in n], u[0], 1 - u[1], *[b for b, _ in weights[v]], *[round(x, 3) for _, x in weights[v]]])
        row.append(seen[key])
    tris += [row[0], row[2], row[1]]       # Godot winds the other way
json.dump(dict(joints=joints, verts=verts, tris=tris), open(f"{OUT}/hand.json", "w"))
us, vs = [v[6] for v in verts], [v[7] for v in verts]
print("UV", min(us), max(us), min(vs), max(vs))
# Only the part of the skin picture that the hand uses.
import numpy as np
f = [x for x in glob.glob(f"{SRC}/data/skins/young_asian_female/*") if x.lower().endswith((".png", ".jpg")) and "norm" not in x.lower() and "spec" not in x.lower()][0]
i = bpy.data.images.load(f); w, h = i.size
p = np.empty(w * h * 4, dtype=np.float32); i.pixels.foreach_get(p); p = p.reshape(h, w, 4)
x0, x1 = int(max(0, min(us) * w - 6)), int(min(w, max(us) * w + 6)); y0, y1 = int(max(0, min(vs) * h - 6)), int(min(h, max(vs) * h + 6))
part = p[h - y1:h - y0, x0:x1]
o = bpy.data.images.new("hand", x1 - x0, y1 - y0); o.pixels.foreach_set(part.ravel()); o.scale(512, 512)
o.filepath_raw = f"{OUT}/skin.png"; o.file_format = "PNG"; o.save()
for v in verts: v[6] = round((v[6] * w - x0) / (x1 - x0), 5); v[7] = round((v[7] * h - y0) / (y1 - y0), 5)
json.dump(dict(joints=joints, verts=verts, tris=tris), open(f"{OUT}/hand.json", "w"))
print("HAND", len(verts), "points", len(tris) // 3, "triangles", os.path.basename(f), [round(j["length"], 4) for j in joints])
