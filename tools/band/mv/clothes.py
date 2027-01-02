"""What Mazat's files have not got, as the students wear it in the game: the school badges, Odile's 長衫, and a jacket that hangs over its skirt.
The cutting and the pictures are the game's own: tools/uniforms.py and tools/badges/."""
import math, os, sys
import bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); import uniforms
BADGE = dict(Player=("lion_dragon", 1.66, .14, .074), Rogue=("chrysanthemum", 1.64, .115, .055), Barbarian=("cherry", 1.84, .145, .074), Knight=("sharon", 1.78, .15, .074))      # picture, height of the student, how far below the neck and beside the middle
GOWN = dict(Mage="samtaegeuk")
NAMES = {"C_Hips": "pelvis", "C_Spine": "spine_01", "C_Chest": "spine_02", "C_UpperChest": "spine_03", "C_Neck": "neck_01", "C_Head": "head"}          # the names that uniforms.py knows
for s in "LR":
    for a, b in dict(Shoulder="clavicle", UpperArm="upperarm", LowerArm="lowerarm", Hand="hand", UpperLeg="thigh", LowerLeg="calf", Foot="foot", ToeBase="ball").items(): NAMES[f"{s}_{a}"] = f"{b}_{s.lower()}"
    for a, b in dict(Thumb="thumb", Index="index", Middle="middle", Ring="ring", Little="pinky").items(): NAMES.update({f"{s}_{a}{i}": f"{b}_0{i}_{s.lower()}" for i in "123"})
smooth = lambda x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, x)))

def of(o, *words): return [f for f in o.data.polygons if (m := o.data.materials[f.material_index]) and any(w in m.name for w in words)]
def weights(o, i): names = {g.index: g.name for g in o.vertex_groups}; return {names[g.group]: g.weight for g in o.data.vertices[i].groups if g.weight > 0}
def give(o, i, w):
    for g in list(o.data.vertices[i].groups): o.vertex_groups[g.group].remove([i])
    for b, x in w.items():
        if x > 1e-4: (o.vertex_groups.get(b) or o.vertex_groups.new(name=b)).add([i], x, "REPLACE")
def join(into, others):
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in (into, *others)]; bpy.context.view_layer.objects.active = into; bpy.ops.object.join()
def without(o, gone):
    b = bmesh.new(); b.from_mesh(o.data); b.faces.ensure_lookup_table(); bmesh.ops.delete(b, geom=[b.faces[i] for i in gone], context="FACES"); b.to_mesh(o.data); b.free()

def finish(name, rig, body, face):
    """Before anything else is measured on the student."""
    if name in GOWN: gown(name, rig, body)
    elif name in BADGE: badge(name, rig, body, face)

def badge(name, rig, body, face):
    """On the left of the chest, lying on the cloth and moving with it."""
    file, tall, down, aside = BADGE[name]; k = tall / max((face.matrix_world @ v.co).z for v in face.data.vertices); wide = .07 / k; round_ = file != "lion_dragon"; high = wide * (1 if round_ else 1.2); rows, cols = (5, 24) if round_ else (14, 8)
    M = rig.matrix_world.inverted() @ body.matrix_world; co = [M @ v.co for v in body.data.vertices]; tops = of(body, "Tops"); tree = BVHTree.FromPolygons(co, [tuple(f.vertices) for f in tops]); neck = rig.data.bones["J_Bip_C_Neck"].head_local; verts, faces, uvs, wear = [], [], [], []
    for r in range(rows + 1):
        for c in range(cols + 1):
            a = math.tau * c / cols; u, v = (.5 + math.sin(a) * r / rows * .485, .5 + math.cos(a) * r / rows * .485) if round_ else (.5 + (c / cols - .5) * uniforms.shield(r / rows * .985) * .97, 1 - r / rows * .985); uvs.append((u, v)); x, z = neck.x + aside / k + (u - .5) * wide, neck.z - down / k + (v - .5) * high
            p, _, f, _ = tree.ray_cast(Vector((x, neck.y - 1, z)), Vector((0, 1, 0))); w = {}
            if p is None: p, _, f, _ = tree.find_nearest(Vector((x, neck.y - .1, z)))
            for i in tops[f].vertices:
                for b, q in weights(body, i).items(): w[b] = w.get(b, 0) + q / len(tops[f].vertices)
            folds = [h[0].y for dx in (-.008, 0, .008) for dz in (-.008, 0, .008) if (h := tree.ray_cast(Vector((x + dx / k, neck.y - 1, z + dz / k)), Vector((0, 1, 0))))[0]]          # on top of every fold near it
            verts.append(Vector((x, min([p.y, *folds]) - .004 / k, z))); wear.append(w)
            if r and c: i = r * (cols + 1) + c; faces.append((i - cols - 2, i - cols - 1, i, i - 1))
    back = M.inverted(); me = bpy.data.meshes.new("badge"); me.from_pydata([back @ v for v in verts], [], faces); o = bpy.data.objects.new("badge", me); bpy.context.scene.collection.objects.link(o); o.matrix_world = body.matrix_world; uv = me.uv_layers.new(name=body.data.uv_layers.active.name)
    for l in me.loops: uv.data[l.index].uv = uvs[l.vertex_index]
    me.update()
    if sum(f.normal.y for f in me.polygons) > 0: me.flip_normals()
    for i, w in enumerate(wear): give(o, i, w)
    uniforms.emblem("print_badge", file); m = bpy.data.materials["cloth_print_badge"]; m.name = f"badge_{name}"; me.materials.append(m); join(body, [o])

def gown(name, rig, body):
    """Off with the ready-made clothes, and the 長衫 is sewn around her."""
    skin = body.copy(); skin.data = body.data.copy(); bpy.context.scene.collection.objects.link(skin); mine = {f.index for f in of(body, "Body_00_SKIN")}; without(skin, [f.index for f in skin.data.polygons if f.index not in mine]); without(body, [*mine, *(f.index for f in of(body, "Tops", "Bottoms", "Inner"))])
    b = bmesh.new(); b.from_mesh(skin.data); bmesh.ops.delete(b, geom=[v for v in b.verts if not v.link_faces], context="VERTS"); bmesh.ops.remove_doubles(b, verts=b.verts[:], dist=.0002); b.to_mesh(skin.data); b.free()
    bones = rig.data.bones; was = {q: "J_Bip_" + p for p, q in NAMES.items() if "J_Bip_" + p in bones}
    for q, p in was.items(): bones[p].name = q
    sewn = uniforms.sew("cheungsam", skin, rig, False, GOWN[name], flare=.05, slight=.74, collar=.03, sink=.012, behind=.065, folds=.009)
    for o in sewn:
        m = o.data.materials[0]
        if "print" in m.name: m.name = f"badge_{name}"; continue
        long = len(o.data.vertices) > 1000; m.name = "Bottoms · Cheungsam, its skirt and all" if long else "Tops · Cheungsam trimming"
        if long: off_legs(o, rig, skin)
    for q, p in was.items(): bones[q].name = p
    for o in sewn:
        if not o.data.uv_layers: o.data.uv_layers.new(name="UVMap")
        o.data.uv_layers[0].name = body.data.uv_layers.active.name
    join(body, [skin, *sewn])

def off_legs(o, rig, skin, room=.014, hem=.05, above=.15):
    """The gown keeps off the skin, and the skin that it always hides is taken away. As over_legs in tools/make_mazat_people.py."""
    B = rig.data.bones; hip, knee = ({s: B[n + s].head_local.copy() for s in "lr"} for n in ("thigh_", "calf_")); tree = BVHTree.FromPolygons([v.co for v in skin.data.vertices], [tuple(f.vertices) for f in skin.data.polygons])
    def axis(p, s): k = min(1, max(0, (hip[s].z - p.z) / (hip[s].z - knee[s].z))); a = hip[s].lerp(knee[s], k); return Vector((a.x, a.y, p.z)), Vector((p.x - a.x, p.y - a.y, 0))
    for v in o.data.vertices:
        low = smooth((hip["l"].z - .08 - v.co.z) / .14); a, way = axis(v.co, "l" if v.co.x > 0 else "r")
        if low <= 0 or way.length < .001: continue
        hit = tree.ray_cast(a, way.normalized(), .3)
        if hit[0] is not None and way.length < hit[3] + room * low: v.co += way.normalized() * (hit[3] + room * low - way.length)
    cloth = BVHTree.FromPolygons([v.co for v in o.data.vertices], [tuple(f.vertices) for f in o.data.polygons]); hidden = set()
    for v in skin.data.vertices:
        w = weights(skin, v.index); g = max(w, key=w.get, default="")
        if g in ("thigh_l", "thigh_r") and v.co.z > knee[g[-1]].z + above:
            a, way = axis(v.co, g[-1])
            if all(cloth.ray_cast(a - Vector((0, 0, d)), way.normalized(), .5)[0] is not None for d in (0, hem)): hidden.add(v.index)
    without(skin, [f.index for f in skin.data.polygons if all(i in hidden for i in f.vertices)])

def over_skirt(rig, body, coat=("Sweater", "Buttons"), room=.008):
    """A long jacket hangs over the skirt, goes round it where the skirt is the wider one, and moves as the skirt under it does. After the skirt has got its springs."""
    skirt, top = of(body, "skirt"), {v: w for w in coat for f in of(body, w) for v in f.vertices}
    if not skirt or not top: return 0
    M = body.matrix_world; back = M.inverted(); W = rig.matrix_world; co = [M @ v.co for v in body.data.vertices]; tree = BVHTree.FromPolygons(co, [tuple(f.vertices) for f in skirt]); mid = W @ rig.data.bones["J_Bip_C_Hips"].head_local; z = (W @ rig.data.bones["J_Bip_L_UpperLeg"].head_local).z; most = 0
    for i, kind in top.items():
        p = co[i]; k = smooth((z + .12 - p.z) / .09); way = Vector((p.x - mid.x, p.y - mid.y, 0)); was = weights(body, i)
        if k <= 0 or sum(w for b, w in was.items() if "Arm" in b or "Hand" in b) > .3: continue
        d = way.normalized(); hit, _, f, _ = tree.ray_cast(Vector((mid.x, mid.y, p.z)) + d * .5, -d, .5)
        if hit is None: hit, _, f, _ = tree.find_nearest(p)
        more = max(0, Vector((hit.x - mid.x, hit.y - mid.y, 0)).length + room + (.004 if kind == "Buttons" else 0) - way.length) * k; most = max(most, more); body.data.vertices[i].co = back @ (p + d * more)
        near = [(1 / ((co[j] - hit).length + .002), j) for j in skirt[f].vertices]; s = sum(x for x, _ in near); a = sum(was.values()) or 1; mix = {b: w / a * (1 - k) for b, w in was.items()}
        for x, j in near:
            theirs = weights(body, j); n = sum(theirs.values()) or 1
            for b, w in theirs.items(): mix[b] = mix.get(b, 0) + w / n * x / s * k
        give(body, i, mix)
    return most
