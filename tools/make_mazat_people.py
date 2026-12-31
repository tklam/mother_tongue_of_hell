"""Turns the anime people that Mazat makes (tools/students/*.json, tools/townspeople/*.json) into models for the game.
Mazat (MIT): https://github.com/maravillalabs/mazat   Its models have no motions and are too heavy for a phone, so here they get
the motions, the journal and the school badge of the older models (mods/blend of 0.46.0, by make_people.py), the bone names the
game looks for, one shape for blinking, fewer triangles and smaller pictures.
Run:  blender -b -P tools/make_mazat_people.py -- <folder of .vrm> <folder of the older .glb> <folder for the new .glb> [name ...]"""
import bpy, math, os, shutil, sys, tempfile
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from keep_blend import keep
import json, gait, grip, uniforms
NEW, OLD, OUT, *ONLY = sys.argv[sys.argv.index("--") + 1:]

# tall: metres to the crown, as before. badge: how far below the neck. fore: degrees the arms with the journal are held further out,
# in front of clothes that are thicker than the old ones. out: degrees the left and the right arm are held off the skirt. sewn: a uniform Mazat has not got (uniforms.py), and its badge.
CAST = {"Player": dict(tall=1.66, badge=.14, out=(4, 8)), "Mage": dict(tall=1.68, badge=.14, fore=18, sewn=("cheungsam", "samtaegeuk")), "Rogue": dict(tall=1.64, badge=.115, fore=25, out=(0, 8)),
        "Barbarian": dict(tall=1.84, badge=.145), "Knight": dict(tall=1.78, badge=.15, fore=10)}
# The townspeople: lighter, as there may be several about, and their names are written small.
CAST.update({n: dict(tall=t, town=True) for n, t in dict(granny=1.54, grandpa=1.64, mother=1.66, engineer=1.73, teacher=1.64, doctor=1.74, singer=1.82, farmer=1.78, driver=1.8, boss=1.76, artist=1.7, scientist=1.65).items()})
MOST = {False: dict(hair=6500, back=900, skin=5000, cloth=3000, mouth=1700, other=1500), True: dict(hair=3500, back=400, skin=2400, cloth=1700, mouth=500, other=700)}      # triangles at most
NAMES = {"C_Hips": "pelvis", "C_Spine": "spine_01", "C_Chest": "spine_02", "C_UpperChest": "spine_03", "C_Neck": "neck_01", "C_Head": "head"}
for S in "LR":
    s = S.lower()
    for a, b in dict(Shoulder="clavicle", UpperArm="upperarm", LowerArm="lowerarm", Hand="hand", UpperLeg="thigh", LowerLeg="calf", Foot="foot", ToeBase="ball").items(): NAMES[f"{S}_{a}"] = f"{b}_{s}"
    for a, b in dict(Thumb="thumb", Index="index", Middle="middle", Ring="ring", Little="pinky").items():
        for i in "123": NAMES[f"{S}_{a}{i}"] = f"{b}_0{i}_{s}"
NAMES = {"J_Bip_" + k: v for k, v in NAMES.items()}
NAMES.update(J_Adj_L_FaceEye="eye_l", J_Adj_R_FaceEye="eye_r")
SPRINGS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "springs.json")
WALK = os.path.join(os.path.dirname(SPRINGS), "walks.json")                # how fast everybody walks, in metres a second

def only(*os_):
    bpy.ops.object.select_all(action="DESELECT")
    for o in os_: o.hide_set(False); o.select_set(True)
    bpy.context.view_layer.objects.active = os_[0]

def bring(path):
    """Imports a file: its objects, and its motions."""
    had, acts = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in had], [a for a in bpy.data.actions if a not in acts]

def fewer_bones(rig, meshes, stay=()):
    """What hangs on a spring or helper bone goes to the nearest bone that stays. `stay`: the joints of springs that are kept."""
    NAMES = {**globals()["NAMES"], **{n: n for n in stay}}
    bones = rig.data.bones; to = {}
    for b in bones:
        up = b
        while up and up.name not in NAMES: up = up.parent
        to[b.name] = NAMES[up.name] if up else "pelvis"
    for o in meshes:
        names = [to.get(g.name) for g in o.vertex_groups]; all_ = []
        for v in o.data.vertices:
            w = {}
            for g in v.groups:
                if g.weight > 0 and names[g.group]: w[names[g.group]] = w.get(names[g.group], 0) + g.weight
            best = sorted(w.items(), key=lambda x: -x[1])[:4]; total = sum(x for _, x in best) or 1; all_.append([(n, x / total) for n, x in best])
        o.vertex_groups.clear(); made = {}
        for i, w in enumerate(all_):
            for n, x in w:
                if n not in made: made[n] = o.vertex_groups.new(name=n)
                made[n].add([i], x, "REPLACE")
    only(rig); bpy.ops.object.mode_set(mode="EDIT"); e = rig.data.edit_bones
    for b in list(e):
        if b.name not in NAMES:
            for k in b.children:
                up = b.parent
                while up and up.name not in NAMES: up = up.parent
                if k.name in NAMES: k.use_connect = False; k.parent = up
    for b in list(e):
        if b.name not in NAMES: e.remove(b)
    for b in list(e): b.name = NAMES[b.name]
    bpy.ops.object.mode_set(mode="OBJECT")

def springs(path, rig, meshes, bare):
    """Mazat's springs for hair and skirts, as its file has them: chains of joints, how stiff they are, and the balls they must not go through.
    Only those that move something: hair by its weights, and the skirt's, on which hang() puts the cloth. `bare`: no ready-made clothes are worn."""
    b = open(path, "rb").read(); j = json.loads(b[20:20 + int.from_bytes(b[12:16], "little")]); sp = j["extensions"]["VRMC_springBone"]; node = lambda i: j["nodes"][i]["name"]
    used = {}
    for o in meshes:
        g = {x.index: x.name for x in o.vertex_groups}
        for v in o.data.vertices:
            for x in v.groups:
                if x.weight > .01: used[g[x.group]] = used.get(g[x.group], 0) + x.weight
    up = {k: i for i, n in enumerate(j["nodes"]) for k in n.get("children", [])}
    def place(i):
        t = Vector()
        while i is not None: t += Vector(j["nodes"][i].get("translation", (0, 0, 0))); i = up.get(i)
        return Vector((t.x, -t.z, t.y))
    skirt = bare or any(any(w in m.name.lower() for w in ("skirt", "trench")) for o in meshes for m in o.data.materials); chains, hits = [], []
    for c in sp["colliders"]:
        ball = c["shape"].get("sphere")
        hits.append(dict(bone=NAMES[node(c["node"])], at=[round(x, 4) for x in ball["offset"]], radius=round(ball["radius"], 4)))
    for q in sp["springs"]:
        names = [node(x["node"]) for x in q["joints"]]; is_skirt = q["name"] == "Skirt"
        if not (skirt if is_skirt else sum(used.get(n, 0) for n in names) > 3): continue
        tip = not names[-1].endswith("_end")
        if not tip: names.pop()
        if is_skirt and not names[0].endswith("_01"): continue           # it has the same six three times, for three layers of cloth
        first = q["joints"][0]
        for a, b in zip(names, names[1:]):         # the last joint of a chain carries nothing, and Blender leaves it out; without it there is no spring
            if a in rig.data.bones and b not in rig.data.bones:
                ids = {node(x["node"]): x["node"] for x in q["joints"]}; at = rig.data.bones[a].head_local + place(ids[b]) - place(ids[a]); only(rig); bpy.ops.object.mode_set(mode="EDIT")
                e = rig.data.edit_bones.new(b); e.head = at; e.tail = at + (at - rig.data.edit_bones[a].head).normalized() * .03; e.parent = rig.data.edit_bones[a]; bpy.ops.object.mode_set(mode="OBJECT")
        assert all(n in rig.data.bones for n in names), names
        chains.append(dict(tip=tip, bones=names, skirt=is_skirt, stiffness=first["stiffness"], drag=first["dragForce"], radius=round(first["hitRadius"], 4), hits=[h for g in q.get("colliderGroups", []) for h in sp["colliderGroups"][g]["colliders"]]))
    return chains, hits

def hang(o, rig, chains, most=.34, below=.02):
    """Hangs a skirt, or the tails of a coat, on Mazat's skirt springs. The higher up, the more it stays with the body; and part of it always
    goes with the legs, or they would come through."""
    B = rig.data.bones; middle = B["pelvis"].head_local; around = []
    for c in chains:
        if c["skirt"]: p = [B[n].head_local for n in c["bones"]]; around.append((math.atan2(p[0].x - middle.x, p[0].y - middle.y), c["bones"], [q.z for q in p]))
    if not around: return
    around.sort(key=lambda x: x[0]); groups = {g.index: g.name for g in o.vertex_groups}; n = 0
    legs = lambda name: name.split("_")[0] in ("pelvis", "thigh", "calf", "spine")
    for v in o.data.vertices:
        was = {groups[g.group]: g.weight for g in v.groups if g.weight > 0}
        if not was or sum(w for k, w in was.items() if legs(k)) < .7: continue                      # a sleeve
        a = math.atan2(v.co.x - middle.x, v.co.y - middle.y); i = next((i for i, x in enumerate(around) if x[0] > a), 0); left, right = around[i - 1], around[i]
        gap = (right[0] - left[0]) % math.tau or 1; t = ((a - left[0]) % math.tau) / gap; t = t * t * (3 - 2 * t); new = {}
        for (_, names, z), share in ((left, 1 - t), (right, t)):
            down = min(1, max(0, (z[0] - below - v.co.z) / .22)); down = down * down * (3 - 2 * down) * most
            if down <= 0 or share <= 0: continue
            q = next((k for k in range(1, len(z)) if v.co.z > z[k]), len(z)); top = z[q - 1]; low = z[q] if q < len(z) else z[-1] - .07; along = min(1, max(0, (top - v.co.z) / (top - low)))
            w = {names[q - 1]: 1.0}
            if q > 1 and along < .5: w = {names[q - 1]: .5 + along, names[q - 2]: .5 - along}
            elif q < len(z) and along > .5: w = {names[q - 1]: 1.5 - along, names[q]: along - .5}
            for k, x in w.items(): new[k] = new.get(k, 0) + x * down * share
        if not new: continue
        s = sum(new.values()); total = sum(was.values()); mix = {k: w / total * (1 - s) for k, w in was.items()}
        for k, x in new.items(): mix[k] = mix.get(k, 0) + x
        best = sorted(mix.items(), key=lambda x: -x[1])[:4]; total = sum(x for _, x in best); n += 1
        for g in o.vertex_groups: g.remove([v.index])
        for k, x in best: (o.vertex_groups.get(k) or o.vertex_groups.new(name=k)).add([v.index], x / total, "REPLACE")
    print("HANG", o.name, n, "of", len(o.data.vertices), "points on the springs")

def follow(rig, chains):
    """The springs of a skirt hang on the thigh behind them, not on the hips: a lifted leg takes its side of the skirt along."""
    only(rig); bpy.ops.object.mode_set(mode="EDIT"); e = rig.data.edit_bones
    for c in chains:
        if c["skirt"]: b = e[c["bones"][0]]; b.use_connect = False; b.parent = e["thigh_l" if b.head.x > 0 else "thigh_r"]
    bpy.ops.object.mode_set(mode="OBJECT")

def over_legs(o, rig, skin, room=.014, hem=.05, above=.15):
    """A skirt that ends about the knee: it keeps off the skin, and the skin that it always hides is taken away, so that nothing can come
    through."""
    B = rig.data.bones; hip = {s: B["thigh_" + s].head_local.copy() for s in "lr"}; knee = {s: B["calf_" + s].head_local.copy() for s in "lr"}
    smooth = lambda x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, x)))
    tree = BVHTree.FromPolygons([v.co for v in skin.data.vertices], [tuple(p.vertices) for p in skin.data.polygons]); moved = 0
    for v in o.data.vertices:
        low = smooth((hip["l"].z - .08 - v.co.z) / .14)
        if low <= 0: continue
        for s in "lr":                             # off the skin
            k = min(1, max(0, (hip[s].z - v.co.z) / (hip[s].z - knee[s].z))); axis = hip[s].lerp(knee[s], k); way = Vector((v.co.x - axis.x, v.co.y - axis.y, 0))
            if way.length < .001 or (v.co.x > 0) != (s == "l"): continue
            hit = tree.ray_cast(Vector((axis.x, axis.y, v.co.z)), way.normalized(), .3)
            if hit[0] is None: continue
            need = Vector((hit[0].x - axis.x, hit[0].y - axis.y, 0)).length + room * low
            if way.length < need: v.co += way.normalized() * (need - way.length); moved += 1
    cloth = BVHTree.FromPolygons([v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]); names = {g.index: g.name for g in skin.vertex_groups}; hidden = set()
    for v in skin.data.vertices:
        g = max(v.groups, key=lambda g: g.weight, default=None)
        if not g or names[g.group] not in ("thigh_l", "thigh_r"): continue
        s = names[g.group][-1]
        if v.co.z < knee[s].z + above: continue                           # seen when the knee lifts the hem
        k = min(1, max(0, (hip[s].z - v.co.z) / (hip[s].z - knee[s].z))); axis = hip[s].lerp(knee[s], k); way = Vector((v.co.x - axis.x, v.co.y - axis.y, 0)).normalized()
        if all(cloth.ray_cast(Vector((axis.x, axis.y, v.co.z - d)), way, .5)[0] is not None for d in (0, hem)): hidden.add(v.index)
    import bmesh; b = bmesh.new(); b.from_mesh(skin.data); b.verts.ensure_lookup_table(); gone = [f for f in b.faces if all(v.index in hidden for v in f.verts)]; n = len(gone)
    bmesh.ops.delete(b, geom=gone, context="FACES"); b.to_mesh(skin.data); b.free()
    print("LEGS", o.name, "hem", round(min(v.co.z for v in o.data.vertices), 3), "knee", round(knee["l"].z, 3), moved, "points moved off the skin,", n, "hidden faces of", n + len(skin.data.polygons), "taken away")

def worn_over(top, rig, skirt, room=.007):
    """The hem of a jacket that hangs over a skirt moves as the skirt under it does, or the skirt would come through."""
    B = rig.data.bones; z = B["thigh_l"].head_local.z; mid = B["pelvis"].head_local; faces = [tuple(p.vertices) for p in skirt.data.polygons]; tree = BVHTree.FromPolygons([v.co for v in skirt.data.vertices], faces)
    theirs = {g.index: g.name for g in skirt.vertex_groups}; mine = {g.index: g.name for g in top.vertex_groups}; n = 0
    for v in top.data.vertices:
        k = min(1, max(0, (z + .10 - v.co.z) / .07)); way = Vector((v.co.x - mid.x, v.co.y - mid.y, 0)); was = {mine[g.group]: g.weight for g in v.groups if g.weight > 0}
        if k <= 0 or sum(w for q, w in was.items() if q.split("_")[0] in ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")) > .3: continue
        hit = tree.ray_cast(Vector((mid.x, mid.y, v.co.z)), way.normalized(), .5)
        if hit[0] is None: hit = tree.find_nearest(v.co)
        far = Vector((hit[0].x - mid.x, hit[0].y - mid.y, 0)).length
        if way.length < far - .012: continue                  # tucked in
        if way.length < far + room: v.co += way.normalized() * (far + room - way.length) * k
        new = {}; near = [(1 / ((skirt.data.vertices[i].co - hit[0]).length + .002), skirt.data.vertices[i]) for i in faces[hit[2]]]; total = sum(x for x, _ in near)
        for x, q in near:
            for g in q.groups: new[theirs[g.group]] = new.get(theirs[g.group], 0) + g.weight * x / total
        a, b = sum(was.values()) or 1, sum(new.values()) or 1; mix = {q: w / a * (1 - k) for q, w in was.items()}
        for q, w in new.items(): mix[q] = mix.get(q, 0) + w / b * k
        best = sorted(mix.items(), key=lambda x: -x[1])[:4]; total = sum(w for _, w in best); n += 1
        for g in top.vertex_groups: g.remove([v.index])
        for q, w in best: (top.vertex_groups.get(q) or top.vertex_groups.new(name=q)).add([v.index], w / total, "REPLACE")
    print("OVER", top.name, n, "points move with the skirt")

def picture(m):
    """The colour picture of a material, with its tint."""
    img, tint = None, (1, 1, 1)
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            todo, seen = [n.outputs["Color"]], set()
            while todo:                      # does it lead to the colour of the surface?
                for l in todo.pop().links:
                    if l.to_node in seen: continue
                    seen.add(l.to_node)
                    if l.to_node.type in ("BSDF_PRINCIPLED", "EMISSION", "BACKGROUND", "MIX_SHADER") and l.to_socket.name in ("Base Color", "Color", "Shader"): img = img or n.image
                    elif l.to_node.type in ("MIX", "MIX_RGB", "VECT_MATH"):
                        for s in l.to_node.inputs:
                            if s.type == "RGBA" and not s.links and s.name in ("B", "Color2"): tint = tuple(s.default_value)[:3]
                    todo += [o for o in l.to_node.outputs if o.type in ("RGBA", "SHADER")]
    return img, tint

def plain(m, name, size, see):
    """A picture and no shine. see: "solid", "cut" or "soft" at its edges."""
    img, tint = picture(m); n = bpy.data.materials.new(name); n.use_nodes = True; t = n.node_tree
    b = next(q for q in t.nodes if q.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = .85; b.inputs["Specular IOR Level"].default_value = .2
    if not img: print("NO PICTURE", m.name); return n
    glass = "lenses" in m.name
    if glass: size = 32
    i = img.copy(); i.name = name; i.scale(min(size, i.size[0]), min(size, i.size[1]))
    if glass:                                     # its picture has no room for see-through
        j = bpy.data.images.new(name, *i.size, alpha=True); j.pixels[:] = i.pixels[:]; i = j
    if see == "solid" or glass or tint != (1, 1, 1):
        p = np.empty(len(i.pixels), dtype=np.float32); i.pixels.foreach_get(p); p = p.reshape(-1, 4)
        if see == "solid": p[:, 3] = 1
        if glass: p[:, 3] = .14
        k = np.array([x * 12.92 if x < .0031308 else 1.055 * x ** (1 / 2.4) - .055 for x in tint]); p[:, :3] *= k
        i.pixels.foreach_set(p.ravel()); i.update()
    i.pack(); x = t.nodes.new("ShaderNodeTexImage"); x.image = i; t.links.new(x.outputs["Color"], b.inputs["Base Color"])
    if see == "cut":
        g = t.nodes.new("ShaderNodeMath"); g.operation = "GREATER_THAN"; g.inputs[1].default_value = .5
        t.links.new(x.outputs["Alpha"], g.inputs[0]); t.links.new(g.outputs[0], b.inputs["Alpha"])
    elif see == "soft": t.links.new(x.outputs["Alpha"], b.inputs["Alpha"])
    n.use_backface_culling = False
    print("SURFACE", name, img.size[:], "->", i.size[:], [round(q, 2) for q in tint], see); return n

def lighter(o, most):
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > most:
        only(o); d = o.modifiers.new("less", "DECIMATE"); d.ratio = most / n
        while o.modifiers[0] != d: bpy.ops.object.modifier_move_up(modifier="less")
        bpy.ops.object.modifier_apply(modifier="less")

# The expressions the game uses (scripts/face.gd), and what Mazat calls them.
SHAPES = {"blink": "Fcl_EYE_Close", "wink_l": "Fcl_EYE_Close_L", "wink_r": "Fcl_EYE_Close_R", "joy": "Fcl_ALL_Joy", "smile": "Fcl_ALL_Fun", "angry": "Fcl_ALL_Angry", "sad": "Fcl_ALL_Sorrow",
          "startled": "Fcl_ALL_Surprised", **{v: "Fcl_MTH_" + k for k, v in dict(A="aa", I="ih", U="ou", E="ee", O="oh").items()}}

def few_shapes(o, most=None):
    """Keeps those expressions that move anything here. With `most` the mesh is made lighter first, and every point that is left moves as
    the old points around it did."""
    from mathutils.kdtree import KDTree
    keys = o.data.shape_keys.key_blocks; base = [k.co.copy() for k in keys[0].data]; moved = {}
    for name, theirs in SHAPES.items():
        d = [k.co - b for k, b in zip(keys[theirs].data, base)]
        if max(x.length for x in d) > 1e-4: moved[name] = d
    o.shape_key_clear()
    for v, c in zip(o.data.vertices, base): v.co = c
    if most: lighter(o, most)
    if not moved: return
    tree = KDTree(len(base))
    for i, c in enumerate(base): tree.insert(c, i)
    tree.balance(); near = []
    for v in o.data.vertices:
        found = tree.find_n(v.co, 3); w = [1 / (d + 1e-5) ** 2 for _, _, d in found]; near.append([(i, x / sum(w)) for (_, i, _), x in zip(found, w)] if found[0][2] > 1e-6 else [(found[0][1], 1)])
    o.shape_key_add(name="Basis")
    for name, d in moved.items():
        k = o.shape_key_add(name=name, from_mix=False)
        for q, v, n in zip(k.data, o.data.vertices, near): q.co = v.co + sum((d[i] * x for i, x in n), Vector())
        k.value = 0

def through(rig, body, clothes, made):
    """How far the forearms and hands sink into the clothes on the trunk and the legs, in every motion: millimetres, and how many points."""
    groups = {g.index: g.name for g in body.vertex_groups}; arms = {"l": [], "r": []}
    for v in body.data.vertices:
        g = max(v.groups, key=lambda g: g.weight, default=None); n = groups[g.group] if g else ""
        if n.split("_")[0] in ("lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"): arms[n[-1]].append(v.index)
    faces = {}
    for o in clothes:
        g = {x.index: x.name.split("_")[0] for x in o.vertex_groups}; sleeve = {v.index for v in o.data.vertices if sum(x.weight for x in v.groups if g[x.group] in ("upperarm", "lowerarm", "hand", "clavicle")) > .35}
        faces[o] = [tuple(p.vertices) for p in o.data.polygons if not any(i in sleeve for i in p.vertices)]
    out = {}
    for name, act in made:
        if name == "jog": continue
        rig.animation_data.action = act
        if act.slots: rig.animation_data.action_slot = act.slots[0]
        first, last = act.frame_range; worst = {"l": [0, 0], "r": [0, 0]}
        for i in range(5):
            bpy.context.scene.frame_set(round(first + (last - first) * i / 5)); dg = bpy.context.evaluated_depsgraph_get(); skin = body.evaluated_get(dg).data.vertices; axis = rig.pose.bones["spine_01"].head
            for o in clothes:
                if not faces[o]: continue
                tree = BVHTree.FromPolygons([v.co.copy() for v in o.evaluated_get(dg).data.vertices], faces[o])
                for s in "lr":
                    n = 0
                    for q in arms[s]:
                        p = skin[q].co; way = Vector((p.x - axis.x, p.y - axis.y, 0)); hit = tree.ray_cast(p, way.normalized(), .15)      # is there cloth further out?
                        if hit[0] is not None and hit[3] > .002: n += 1; worst[s][0] = max(worst[s][0], round(hit[3] * 1000))
                    worst[s][1] = max(worst[s][1], n)
        out[name] = worst
    rig.animation_data.action = None
    for p in rig.pose.bones: p.matrix_basis.identity()
    return out

def split(o):
    only(o); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
    return list(bpy.context.selected_objects)

def aim(b, names):
    kids = [k for k in b.children if k.name in names]
    if b.name.startswith("hand_"): kids = [k for k in kids if k.name.startswith("middle")]
    return ((kids[0].head_local - b.head_local) if len(kids) == 1 else (b.tail_local - b.head_local)).normalized()

def motions(rig, src, acts, fore=0, held=(), out=(0, 0)):
    """Copies each motion bone by bone, allowing for the different resting poses. Returns how each bone rests differently."""
    turn = src.matrix_world.to_3x3().normalized(); size = src.matrix_world.to_scale().x
    order = [b for b in rig.data.bones if b.name in src.data.bones]; names = {b.name for b in order}; swing, fix = {}, {}
    for b in order:
        s = src.data.bones[b.name]; kind = b.name.split("_")[0]
        to = Matrix.Identity(3)
        if kind in ("clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf"): to = aim(b, names).rotation_difference((turn @ aim(s, names)).normalized()).to_matrix()
        elif kind in ("index", "middle", "ring", "pinky", "thumb"):      # by the joints: the last one has nothing after it
            up = b if any(k.name in names for k in b.children) else b.parent; o = src.data.bones[up.name]
            to = aim(up, names).rotation_difference((turn @ aim(o, names)).normalized()).to_matrix()
        swing[b.name] = to; fix[b.name] = (turn @ s.matrix_local.to_3x3()).inverted() @ to @ b.matrix_local.to_3x3()
    old_hip = src.matrix_world @ src.data.bones["pelvis"].head_local; k = rig.data.bones["pelvis"].head_local.z / old_hip.z; made = []
    for t in src.animation_data.nla_tracks if src.animation_data else []: t.mute = True
    for act in acts:
        name = act.name.split("_Human")[0].split(".")[0]; src.animation_data_create(); src.animation_data.action = act
        if act.slots: src.animation_data.action_slot = act.slots[0]
        new = bpy.data.actions.new("new_" + name); new.use_fake_user = True; rig.animation_data_create(); rig.animation_data.action = new
        first, last = [int(round(x)) for x in act.frame_range]
        for fr in range(first, last + 1, 2):
            bpy.context.scene.frame_set(fr); want = {}
            for b in order:
                p = rig.pose.bones[b.name]; p.rotation_mode = "QUATERNION"
                world = turn @ src.pose.bones[b.name].matrix.to_3x3().normalized() @ fix[b.name]
                if fore and b.name[-2:] in held and b.name.split("_")[0] in ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"):
                    chest = want["spine_03"] @ rig.data.bones["spine_03"].matrix_local.to_3x3().inverted()
                    world = chest @ Matrix.Rotation(-math.radians(fore), 3, "X") @ chest.inverted() @ world
                aside = -out[0] if b.name.endswith("_l") else out[1]         # an arm that hangs, off the skirt or coat
                if aside and b.name.split("_")[0] in ("upperarm", "lowerarm", "hand", "index", "middle", "ring", "pinky", "thumb"):
                    chest = want["spine_03"] @ rig.data.bones["spine_03"].matrix_local.to_3x3().inverted(); world = chest @ Matrix.Rotation(math.radians(aside), 3, "Y") @ chest.inverted() @ world
                want[b.name] = world; up = b.parent
                rest = (up.matrix_local.to_3x3().inverted() @ b.matrix_local.to_3x3()) if up else b.matrix_local.to_3x3()
                q = (rest.inverted() @ (want[up.name] if up else Matrix.Identity(3)).inverted() @ world).to_quaternion()
                if fr > first and q.dot(was[b.name]) < 0: q.negate()
                if fr == first and b == order[0]: was = {}
                was[b.name] = q.copy(); p.rotation_quaternion = q; p.keyframe_insert("rotation_quaternion", frame=fr - first)
            p = rig.pose.bones["pelvis"]; move = (src.matrix_world @ src.pose.bones["pelvis"].head - old_hip) * k
            p.location = rig.data.bones["pelvis"].matrix_local.to_3x3().inverted() @ move; p.keyframe_insert("location", frame=fr - first)
        made.append((name, new)); print("MOTION", name, first, last)
    rig.animation_data.action = None
    for p in rig.pose.bones: p.matrix_basis.identity()
    return swing, made

def on_bone(o, rig, bone):
    o.vertex_groups.clear(); g = o.vertex_groups.new(name=bone); g.add(range(len(o.data.vertices)), 1, "REPLACE"); to_rig(o, rig)

def to_rig(o, rig):
    o.parent = rig; o.matrix_parent_inverse.identity(); o.matrix_basis.identity()
    for m in list(o.modifiers): o.modifiers.remove(m)
    o.modifiers.new("a", "ARMATURE").object = rig

def journal(o, rig, src, swing):
    """The same book, in the same hand, at the size of this hand."""
    side = "hand_" + ("l" if any(g.name == "hand_l" and any(x.group == g.index and x.weight > .5 for x in o.data.vertices[0].groups) for g in o.vertex_groups) else "r")
    was = src.matrix_world @ src.data.bones[side].head_local; now = rig.data.bones[side].head_local; back = swing[side].inverted(); mw = o.matrix_world.copy()
    size = lambda r, m: ((m @ r.data.bones["middle_01" + side[4:]].head_local) - (m @ r.data.bones[side].head_local)).length
    k = size(rig, Matrix.Identity(4)) / size(src, src.matrix_world)
    for v in o.data.vertices: v.co = now + back @ ((mw @ v.co) - was) * k
    o.name = "Journal"; on_bone(o, rig, side); return o

def badge(old, rig, clothes, down, k):
    """The school badge, laid on the chest where the opening looks for it."""
    img = next(n.image for m in old.data.materials for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image)
    neck = rig.data.bones["neck_01"].head_local; tops = [o for o in clothes if o.name.startswith("Tops")]; trees = []
    for o in tops: trees.append((o, BVHTree.FromPolygons([v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])))
    c = neck + Vector((.074 / k, 0, -down / k)); mw = old.matrix_world; was = [mw @ v.co for v in old.data.vertices]
    mid = [(min(v[i] for v in was) + max(v[i] for v in was)) / 2 for i in (0, 2)]; vs, near = [], []
    fs = [tuple(p.vertices) for p in old.data.polygons]; uvs = [tuple(l.uv) for l in old.data.uv_layers.active.data]
    for v in was:                                 # its outline is cut in the mesh, not in the picture
        x, z = c.x + (v.x - mid[0]) / k, c.z + (v.z - mid[1]) / k
        hits = [(h[0].y, o, h[2]) for o, t in trees if (h := t.ray_cast(Vector((x, c.y - 1, z)), Vector((0, 1, 0))))[0]]
        y, o, face = min(hits, key=lambda h: h[0]) if hits else (c.y - .1, None, None)
        vs.append(Vector((x, y - .004, z))); near.append((o, face))
    me = bpy.data.meshes.new("badge"); me.from_pydata(vs, [], fs); o = bpy.data.objects.new("badge", me); bpy.context.collection.objects.link(o)
    uv = me.uv_layers.new(name="UVMap")
    for l in me.loops: uv.data[l.index].uv = uvs[l.index]
    groups = {}
    for i, (t, face) in enumerate(near):          # moves with the cloth under it
        w = {}
        if t:
            for v in t.data.polygons[face].vertices:
                for g in t.data.vertices[v].groups: q = t.vertex_groups[g.group].name; w[q] = w.get(q, 0) + g.weight
        for q, x in (w or {"spine_03": 1}).items():
            if q not in groups: groups[q] = o.vertex_groups.new(name=q)
            groups[q].add([i], x / (sum(w.values()) or 1), "REPLACE")
    m = bpy.data.materials.new("badge"); m.use_nodes = True; t = m.node_tree; b = next(q for q in t.nodes if q.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = .7
    x = t.nodes.new("ShaderNodeTexImage"); x.image = img
    t.links.new(x.outputs["Color"], b.inputs["Base Color"])
    me.materials.append(m); to_rig(o, rig); print("BADGE", img.name, img.size[:]); return o

SHORT = ("Player", "Rogue")                       # skirts that end about the knee

def build(name, c):
    town = c.get("town", False); most = MOST[town]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    tmp = tempfile.mkdtemp(); glb = os.path.join(tmp, name + ".glb"); shutil.copy(os.path.join(NEW, name + ".vrm"), glb)
    mine, idle = bring(glb); shutil.rmtree(tmp)
    rig = next(o for o in mine if o.type == "ARMATURE"); bones = {b for b in rig.data.bones.keys()}
    parts = [o for o in mine if o.type == "MESH" and any(g.name in bones for g in o.vertex_groups)]
    for o in parts:                                # everything in the space of the skeleton
        only(o); mw = o.matrix_world.copy(); o.parent = None; o.data.transform(rig.matrix_world.inverted() @ mw)
        o.matrix_world = Matrix.Identity(4)
    only(rig); rig.parent = None; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in mine:
        if o not in parts and o != rig: bpy.data.objects.remove(o)
    chains, hits = springs(os.path.join(NEW, name + ".vrm"), rig, parts, bool(c.get("sewn"))); fewer_bones(rig, parts, [n for q in chains for n in q["bones"]]); rig.name = "Human.rig"
    print("SPRINGS", [q["bones"][0] for q in chains])
    pieces = [p for o in parts for p in split(o)]; cloth, rest, swings = [], [], []
    if c.get("sewn"):                             # off with the ready-made clothes, before anything is made lighter
        first = lambda o: o.data.materials[o.data.polygons[0].material_index].name
        for o in [o for o in pieces if first(o).startswith(("Tops", "Bottoms", "Inner"))]: pieces.remove(o); bpy.data.objects.remove(o)
        skin = next(o for o in pieces if "Body_00_SKIN" in first(o)); to_rig(skin, rig)
        import bmesh; b = bmesh.new(); b.from_mesh(skin.data); n = len(b.verts)      # one whole skin: the file parts it along the edges of its picture
        bmesh.ops.remove_doubles(b, verts=b.verts[:], dist=.0002); print("SKIN", n, "->", len(b.verts), "open edges", sum(e.is_boundary for e in b.edges)); b.to_mesh(skin.data); b.free()
        sewn = uniforms.sew(c["sewn"][0], skin, rig, False, c["sewn"][1], flare=.05, slight=.74, collar=.03, sink=.012, behind=.065, folds=.009)
        for o in sewn: o.name = "Sewn"; o.data.materials[0].name = o.data.materials[0].name if "print" in o.data.materials[0].name else "cloth_sewn"
    else: sewn = []
    count = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons); word = lambda o: (o.data.materials[o.data.polygons[0].material_index].name.split(" ") + [""])[0]; sums = {}
    for o in pieces: sums[word(o)] = sums.get(word(o), 0) + count(o)
    share = {o: count(o) / sums[word(o)] for o in pieces}      # an outfit of many pieces is no heavier than one of a few
    for o in pieces:
        m = o.data.materials[0] if len(o.data.materials) == 1 else o.data.materials[o.data.polygons[0].material_index]; w = m.name
        kind = next((k for k in ("FaceMouth", "EyeIris", "EyeHighlight", "Face_00_SKIN", "EyeWhite", "FaceBrow", "FaceEyeline", "Body_00_SKIN", "HairBack", "Hair_00_HAIR") if k in w), w.split(" ")[0])
        if any(x in w.lower() for x in ("skirt", "trench")): swings.append(o)
        see = {"EyeHighlight": "soft", "FaceBrow": "soft", "FaceEyeline": "soft", "Face_00_SKIN": "solid", "EyeWhite": "solid"}.get(kind, "soft" if m.surface_render_method == "BLENDED" else "cut")
        size = {"Body_00_SKIN": 1024, "Tops": 1024, "Onepiece": 1024, "Face_00_SKIN": 1024, "Hair_00_HAIR": 512, "HairBack": 512}.get(kind, 512) // (2 if town and kind not in ("Face_00_SKIN", "EyeIris") else 1)
        o.data.materials.clear(); o.data.materials.append(plain(m, kind.replace("_00_", "_").lower(), size, see))
        for f in o.data.polygons: f.material_index = 0
        if kind == "Mazat": kind = "Lenses" if "lenses" in m.name else "Whiskers" if "Whiskers" in m.name else "Worn"; o.data.materials[0].name = kind.lower()
        o.name = kind
        shaped = bool(o.data.shape_keys)
        if shaped: few_shapes(o, most["mouth"] if kind == "FaceMouth" else None)
        if kind in ("Hair_00_HAIR",): lighter(o, most["hair"])
        elif kind == "HairBack": lighter(o, most["back"])
        elif kind == "Body_00_SKIN": lighter(o, most["skin"])
        elif kind in ("Tops", "Bottoms", "Shoes", "Onepiece"): lighter(o, max(60, int(most["cloth"] * share[o] * (1.6 if kind == "Tops" else 2.2 if o in swings else 1)))); cloth.append(o)
        elif not shaped: lighter(o, most["other"] * (4 if any(w in m.name.lower() for w in ("hat", "cap", "beret")) else 1))
        rest.append(o)
        print("PIECE", kind, sum(len(p.vertices) - 2 for p in o.data.polygons), bool(o.data.shape_keys))
    face, white = (next(o for o in rest if o.name.startswith(n)) for n in ("Face_00", "EyeWhite"))      # the lids: one piece, and the lashes
    only(face, white); bpy.ops.object.join(); rest.remove(white)
    rest += sewn
    if name in SHORT or sewn:
        follow(rig, chains)
        for q in chains:
            if q["skirt"]: q["hits"] = [h for h in q["hits"] if not hits[h]["bone"].startswith("thigh")]      # they go with it now; two that push each other only shake
        for o in swings + [x for x in sewn if "print" not in x.data.materials[0].name]: over_legs(o, rig, next(p for p in rest if p.name.startswith("Body_00")))
    for o in swings + sewn: hang(o, rig, chains, .22 if o in sewn else .34, .1 if name in SHORT else .02)      # nothing may lift the waist
    if name in SHORT:
        for o in cloth:
            if o.name.startswith("Tops"): worn_over(o, rig, swings[0])
    for o in rest: to_rig(o, rig)
    theirs, acts = bring(os.path.join(OLD, name + ".glb")); src = next(o for o in theirs if o.type == "ARMATURE"); bpy.context.view_layer.update()
    if c.get("town"): acts = [a for a in acts if a.name.split("_Human")[0].split(".")[0] in ("idle", "talk", "run")]
    swing, made = motions(rig, src, acts, c.get("fore", 0), ("_l", "_r") if name == "Mage" else ("_l",), c.get("out", (0, 0)))
    for i, (n, a) in enumerate(made):              # a real walk; the old one is a jog, which only the player has a use for
        if n == "walk" and not town:
            new, fast = gait.stroll(rig, a, name, {"Mage": ("_l", "_r"), "Player": (), "Barbarian": ()}.get(name, ("_l",)), [max(4, x) for x in c.get("out", (0, 0))], .74 if name == "Mage" else 1); made[i] = (n, new)
            if name == "Player": made.append(("jog", a))
            break
    if os.environ.get("ARMS"): print("ARMS", name, c.get("fore", 0), through(rig, next(o for o in rest if o.name.startswith("Body_00")), cloth + [o for o in sewn if "print" not in o.data.materials[0].name], made))
    top = max(v.co.z for o in rest if o.name.startswith("Face_00") for v in o.data.vertices); k = c["tall"] / top
    old_badge = next((o for o in theirs if o.name.startswith("print_badge")), None); book = next((o for o in theirs if o.name.startswith("Journal")), None)
    if old_badge and not sewn: badge(old_badge, rig, cloth, c["badge"], k)
    if book:
        side = journal(book, rig, src, swing).vertex_groups[0].name[-1]; still = next(x for n, x in made if n == "idle"); rig.animation_data.action = still
        if still.slots: rig.animation_data.action_slot = still.slots[0]
        bpy.context.scene.frame_set(0); bpy.context.view_layer.update(); skin = next(o for o in rest if o.name.startswith("Body_00"))
        turns = grip.grip(rig, skin, book, side, name == "Knight", ("r" if side == "l" else "l") if name == "Mage" else None); arm = ("clavicle", "upperarm", "lowerarm", "hand")
        grip.hold([x for _, x in made], {b: q for b, q in turns.items() if b.split("_")[0] not in arm}); grip.hold([x for n, x in made if n != "jog"], turns)
        rig.animation_data.action = None
        for b in rig.pose.bones: b.matrix_basis.identity()
    for o in theirs:
        if o != book: bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        if a not in [x for _, x in made]: bpy.data.actions.remove(a)
    for n, a in made:
        a.name = n; t = rig.animation_data.nla_tracks.new(); t.name = n; t.strips.new(n, 0, a)
    rig.scale = (k,) * 3; bpy.context.scene.frame_set(0)
    os.makedirs(OUT, exist_ok=True); path = os.path.join(OUT, name + ".glb"); bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animation_mode="NLA_TRACKS", export_force_sampling=False, export_apply=False, export_morph_normal=False)
    if os.environ.get("KEEP") and not town: keep(name)
    if not town: speeds = json.load(open(WALK)) if os.path.exists(WALK) else {}; speeds[name] = round(fast * k, 3); json.dump(speeds, open(WALK, "w"), sort_keys=True)
    every = json.load(open(SPRINGS)) if os.path.exists(SPRINGS) else {}; every[name] = dict(chains=chains, hits=hits); json.dump(every, open(SPRINGS, "w"), indent=None, separators=(",", ":"), sort_keys=True)
    print("PERSON", name, sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons), "triangles", os.path.getsize(path) // 1024, "KB", "scale", round(k, 3))

if os.environ.get("FORE"): CAST[ONLY[0]]["fore"] = float(os.environ["FORE"])
for n in ONLY or CAST: build(n, CAST[n])
