"""Builds the survivors and the undead: natural human bodies, clothes and motions, all CC0.
Bodies and clothes: MPFB / MakeHuman asset packs. Motions: Quaternius' Universal Animation Library.
Run (see docs/DEVELOPMENT.md for the folder):
  BLENDER_USER_RESOURCES=<people>/blender blender -b -P tools/make_people.py -- <people folder> [name ...]"""
import bpy, glob, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import uniforms
from keep_blend import keep
from mathutils import Matrix, Vector
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService as H
from bl_ext.user_default.mpfb.services.targetservice import TargetService as T
ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC, ONLY = ARGS[0], ARGS[1:]
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets")
ASIA = {"asian": 1.0, "caucasian": 0.0, "african": 0.0}
EURO = {"asian": 0.0, "caucasian": 1.0, "african": 0.0}
CALM = {"Idle_Loop": "idle", "Dance_Loop": "cheer", "Idle_Talking_Loop": "talk", "Walk_Loop": "walk"}
FIERCE = {"Sword_Idle": "idle", "Walk_Loop": "walk", "Jog_Fwd_Loop": "run", "Sword_Attack": "attack", "Hit_Chest": "hit", "Death01": "death"}
CASTER = dict(FIERCE, Spell_Simple_Shoot="attack", Spell_Simple_Idle_Loop="idle"); [CASTER.pop(k) for k in ("Sword_Attack", "Sword_Idle")]
DEAD = (.95, 1.05, .82)

def look(gender, age, muscle, weight, height, race, **more):
    return dict(gender=gender, age=age, muscle=muscle, weight=weight, height=height, proportions=.5, cupsize=.3, firmness=.5, race=race, **more)

# tall: metres in the game. dye: clothes multiplied by a colour. grey: take the colour out first.
TEEN = look(0, .32, .45, .42, .75, ASIA); TEEN.update(cupsize=0.0, firmness=.5)
BOY = look(1, .33, .5, .42, .85, ASIA)
# Rounder, younger faces with the large eyes of a comic.
FACE = {"eye-scale-incr": .8, "eye-height1-incr": .7, "eye-height2-incr": 1.0, "eye-height3-incr": .7, "mouth-scale-horiz-decr": .6, "mouth-lowerlip-volume-decr": .5, "mouth-upperlip-volume-decr": .4, "head-round": .35, "chin-triangle": .4, "chin-bones-decr": .5, "nose-scale-horiz-decr": .5, "nose-scale-vert-decr": .3, "nose-volume-decr": .6, "head-age-decr": .7}
# Softer still for the girls: a small chin and jaw, a fine nose.
SOFT = {"chin-width-decr": .7, "chin-bones-decr": .8, "chin-height-decr": .4, "chin-triangle": .6, "head-oval": .3, "nose-scale-horiz-decr": .4, "nose-scale-vert-decr": .2, "nose-scale-depth-decr": .25,
        "nose-width1-decr": .2, "nose-width2-decr": .2, "nose-width3-decr": .3, "nose-hump-decr": .3, "eyebrows-trans-up": .8, "mouth-scale-horiz-decr": .6, "mouth-angles-up": .5, "mouth-scale-vert-decr": .5, "mouth-lowerlip-volume-decr": .9, "mouth-upperlip-volume-decr": .6,
        "eye-scale-incr": 1.05, "eye-height1-incr": .6, "eye-height2-incr": .8, "eye-height3-incr": .6}
RAISED_BRIDGE = {"nose-hump-decr": .76, "nose-scale-vert-decr": .16}
BOY_RAISED_BRIDGE = {"nose-hump-incr": .08, "nose-scale-vert-decr": .22}
CAST = {
    "Mage": dict(brows=(.07, .05, .1), body=TEEN, face=RAISED_BRIDGE, bust=.0275, skin="young_asian_female", hair="cortu_straight_bangs", tall=1.68, uniform="cheungsam", badge="samtaegeuk", iris=(.2, .13, .5), clothes=["shoes04"], book="both", moves=CALM),
    "Rogue": dict(brows=(.3, .15, .07), body=TEEN, face=RAISED_BRIDGE, bust=.0275, skin="young_asian_female", hair="toigo_curled_under_bob_with_bangs", tall=1.64, uniform="sailor", badge="chrysanthemum", iris=(.1, .42, .3), clothes=["shoes04"],
        dye={"toigo_curled_under_bob_with_bangs": (.85, .6, .42)}, book="upright", moves=CALM),
    "Player": dict(brows=(.17, .07, .04), body=TEEN, face=RAISED_BRIDGE, bust=.0275, skin="young_asian_female", hair="ponytail01", tall=1.66, uniform="uk", badge="lion_dragon", iris=(.45, .22, .06), clothes=["shoes04"],
        fringe="toigo_blunt_bob_with_bangs", dye={"ponytail01": (.75, .6, .55), "toigo_blunt_bob_with_bangs": (.72, .52, .46)}, moves={"Idle_Loop": "idle", "Spell_Simple_Shoot": "cast", "Walk_Loop": "walk"}),
    "Barbarian": dict(brows=(.1, .07, .045), body=dict(BOY, muscle=.65, weight=.55), face=BOY_RAISED_BRIDGE, skin="young_asian_male", hair="short02", tall=1.84, uniform="gakuran", badge="cherry", iris=(.4, .2, .08), clothes=["shoes03"], book="side", moves=CALM),
    "Knight": dict(brows=(.035, .033, .035), body=BOY, face=BOY_RAISED_BRIDGE, skin="young_asian_male", hair="short04", tall=1.78, uniform="uk", badge="sharon", iris=(.14, .3, .5), clothes=["shoes03"], book="open", moves=CALM),
    "bones": dict(body=look(1, .85, .25, .05, .5, EURO), skin="old_caucasian_male", tall=2.0, pale=DEAD,
        clothes=["rehmanpolanski_viking_pants", "o4saken_dagger"], dye={"rehmanpolanski_viking_pants": (.6, .55, .5)}, moves=FIERCE, eyes=(1, .25, .05)),
    "rogue": dict(body=look(1, .7, .45, .1, .55, EURO), skin="old_african_male", tall=2.05, pale=(1.7, 1.75, 1.6),
        clothes=["rehmanpolanski_viking_tunic", "rehmanpolanski_viking_pants", "culturalibre_male_boots", "donitz_monk_robe_hood", "joepal_crude_sword"], dye={"rehmanpolanski_viking_tunic": (1.1, .5, .45), "rehmanpolanski_viking_pants": (.5, .45, .45), "donitz_monk_robe_hood": (1.2, .45, .4)}, moves=FIERCE, eyes=(1, .7, .1)),
    "knight": dict(body=look(1, .6, .9, .6, .8, EURO), skin="old_caucasian_male", tall=2.3, pale=DEAD,
        clothes=["joachip_cyborg_suit", "joepal_crude_sword"], moves=FIERCE, eyes=(1, .15, .05)),
    "witch": dict(body=look(0, .85, .3, .1, .6, EURO), skin="old_caucasian_female", hair="long01", tall=2.25, pale=DEAD,
        clothes=["donitz_monk_robe", "donitz_monk_robe_hood", "culturalibre_magic_sceptre"], dye={"donitz_monk_robe": (.8, .7, 1.2), "donitz_monk_robe_hood": (.8, .7, 1.2), "long01": (2.6, 2.6, 2.6)}, moves=CASTER, eyes=(.4, .6, 1)),
}
# The townspeople, turned to stone until someone says who they are. Grown-ups of every age.
AFRO = {"asian": 0.0, "caucasian": 0.0, "african": 1.0}
FLED = {"Idle_Loop": "idle", "Idle_Talking_Loop": "talk", "Jog_Fwd_Loop": "run"}
def citizen(body, skin, hair, tall, clothes, brows=(.05, .04, .035), iris=(.25, .14, .06), **more):
    body.update(cupsize=0.0)
    return dict(body=body, skin=skin, hair=hair, tall=tall, clothes=clothes, brows=brows, iris=iris, moves=FLED, town=True, **more)
GREY = (.5, .5, .5)
CAST.update({
    "granny": citizen(look(0, .92, .3, .6, .3, ASIA), "old_asian_female", "rehmanpolanski_hair_bun_brown", 1.54, ["toigo_fisherman_sweater", "toigo_long_full_skirt", "shoes04"], GREY, grey=["rehmanpolanski_hair_bun_brown"], dye={"rehmanpolanski_hair_bun_brown": (3, 3, 3.1), "toigo_fisherman_sweater": (.75, .8, 1.3)}),
    "grandpa": citizen(look(1, .92, .35, .5, .4, ASIA), "old_asian_male", "short01", 1.64, ["male_casualsuit03", "shoes03", "fedora01"], GREY, grey=["short01"], dye={"short01": (3, 3, 3)}),
    "boss": citizen(look(1, .68, .45, .8, .55, EURO), "middleage_caucasian_male", "short03", 1.76, ["toigo_male_double-breasted_suit", "shoes03"], (.2, .12, .07), (.2, .35, .5)),
    "teacher": citizen(look(0, .6, .4, .45, .55, ASIA), "middleage_asian_female", "toigo_blunt_bob", 1.64, ["toigo_female_suit_2", "shoes04"], grey=["toigo_female_suit_2"], dye={"toigo_female_suit_2": (.75, .3, .38), "toigo_blunt_bob": (.3, .24, .22)}),
    "singer": citizen(look(1, .5, .55, .4, .7, AFRO), "young_african_male", "short04", 1.82, ["toigo_suit_with_jacket_and_bowtie", "shoes03"]),
    "farmer": citizen(look(1, .65, .7, .6, .6, AFRO), "middleage_african_male", None, 1.78, ["male_worksuit01", "shoes03", "fedora01"], dye={"fedora01": (1.7, 1.45, .9)}),
    "doctor": citizen(look(1, .62, .45, .5, .55, ASIA), "middleage_asian_male", "short02", 1.74, ["toigo_male_suit_3", "shoes03"], grey=["toigo_male_suit_3"], dye={"toigo_male_suit_3": (3.6, 3.8, 3.8)}),
    "mother": citizen(look(0, .58, .4, .55, .5, AFRO), "middleage_african_female", "braid01", 1.66, ["toigo_fisherman_sweater", "toigo_long_full_skirt", "shoes04"], dye={"toigo_fisherman_sweater": (1.25, 2.6, .6), "braid01": (.4, .35, .3)}),
    "driver": citizen(look(1, .55, .6, .6, .6, EURO), "middleage_caucasian_male", "cortu_short_messy_hair", 1.8, ["male_casualsuit05", "shoes03"], (.3, .18, .08), (.2, .4, .3), dye={"cortu_short_messy_hair": (.65, .45, .3)}),
    "artist": citizen(look(0, .52, .4, .4, .6, EURO), "young_caucasian_female", "long01", 1.7, ["female_sportsuit01", "shoes04"], (.35, .16, .07), (.2, .45, .35), dye={"long01": (1.5, .8, .5)}),
    "engineer": citizen(look(1, .58, .45, .45, .55, ASIA), "middleage_asian_male", "short04", 1.73, ["male_casualsuit01", "shoes03"]),
    "scientist": citizen(look(0, .8, .35, .45, .5, EURO), "old_caucasian_female", "toigo_curled_under_bob", 1.65, ["toigo_female_suit_2", "shoes04"], GREY, (.25, .4, .55), grey=["toigo_female_suit_2", "toigo_curled_under_bob"], dye={"toigo_female_suit_2": (1.3, 1.36, 1.36), "toigo_curled_under_bob": (2.4, 2.4, 2.4)}),
})
FACES = {"body": 6400, "hair": 2600, "cloth": 2600, "prop": 500}
BONES = {"pelvis": "hips", "spine_01": "spine.001", "spine_02": "spine.002", "spine_03": "spine.003", "neck_01": "neck", "head": "head"}
for s in "lr":
    for a, b in (("clavicle", "shoulder"), ("upperarm", "upper_arm"), ("lowerarm", "forearm"), ("hand", "hand"), ("thigh", "thigh"), ("calf", "shin"), ("foot", "foot"), ("ball", "toe")):
        BONES[f"{a}_{s}"] = f"{b}.{s.upper()}"
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        for i in "123": BONES[f"{f}_0{i}_{s}"] = ("thumb" if f == "thumb" else "f_" + f) + f".0{i}.{s.upper()}"

def only(o):
    bpy.ops.object.select_all(action="DESELECT"); o.hide_set(False); o.select_set(True)
    bpy.context.view_layer.objects.active = o

def find(kind, name, ext):
    return sorted(glob.glob(f"{SRC}/data/{kind}/{name}/*.{ext}"))[0]

def picture(o):
    """The main colour picture of an object's material."""
    best = None
    for m in o.data.materials:
        if not m or not m.node_tree: continue
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                if n.image.colorspace_settings.name == "Non-Color" or any(w in (n.image.name + n.image.filepath + n.name + n.label).lower() for w in ("norm", "bump", "spec", "rough", "displ")): continue
                fed = [l.to_socket.name.lower() for l in n.outputs["Color"].links]
                if best is None or any("color" in f for f in fed): best = n.image
    return best

def plain(o, name, image, size, dye=None, grey=False, cut=False, glow=None, filth=False):
    """One simple material: a small picture, no shine. Cheap on a phone."""
    import numpy as np
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = .8
    if image:
        i = image.copy(); i.name = name; i.scale(min(size, i.size[0]), min(size, i.size[1]))
        p = np.empty(len(i.pixels), dtype=np.float32); i.pixels.foreach_get(p); p = p.reshape(-1, 4)
        if grey: p[:, :3] = p[:, :3].mean(axis=1, keepdims=True)
        if dye: p[:, :3] = np.clip(p[:, :3] * np.array(dye), 0, 1)
        if filth:                                # blotches of grave dirt
            rng = np.random.default_rng(7); w, h = i.size; mask = np.zeros((h, w), dtype=np.float32)
            for n, k in ((8, .5), (24, .3), (80, .2)):
                g = rng.random((n + 1, n + 1)); y, x = np.mgrid[0:h, 0:w] / np.array([h, w]).reshape(2, 1, 1) * n
                r, q, u, v = y.astype(int), x.astype(int), y % 1, x % 1
                mask += k * ((g[r, q] * (1 - v) + g[r, q + 1] * v) * (1 - u) + (g[r + 1, q] * (1 - v) + g[r + 1, q + 1] * v) * u)
            t = np.clip((mask.ravel() - .42) * 4.5, 0, 1)[:, None]
            p[:, :3] *= (1 - t) + t * np.array([.42, .3, .26])
        if not cut: p[:, 3] = 1
        i.pixels.foreach_set(p.ravel()); i.update(); i.pack()
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = i
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if cut:
            step = m.node_tree.nodes.new("ShaderNodeMath"); step.operation = "GREATER_THAN"; step.inputs[1].default_value = .4
            m.node_tree.links.new(t.outputs["Alpha"], step.inputs[0]); m.node_tree.links.new(step.outputs[0], b.inputs["Alpha"])
    if glow:
        b.inputs["Base Color"].default_value = (*glow, 1); b.inputs["Emission Color"].default_value = (*glow, 1); b.inputs["Emission Strength"].default_value = 5
    o.data.materials.clear(); o.data.materials.append(m)
    for f in o.data.polygons: f.material_index = 0

IRIS = .145                       # its radius, in widths of the picture; more leaves hardly any white
def comic_eyes(name, iris):
    """A picture for the eyeballs: a big iris, light at the bottom, with two highlights."""
    import numpy as np
    n = 512; y, x = np.mgrid[0:n, 0:n] / n; y = 1 - y           # y down, as in the original picture
    p = np.ones((n, n, 4), dtype=np.float32); p[..., :3] = (.88, .87, .87)
    c = np.array(iris)
    for cx, cy in ((211 / 300, 89 / 300), (87 / 300, 212 / 300)):
        d = np.hypot(x - cx, y - cy) / IRIS; low = np.clip((y - cy) / IRIS * .5 + .5, 0, 1)[..., None]
        col = c * (.4 + .95 * low ** 1.5) + .05 * low
        p[d < 1, :3] = col[d < 1]
        p[(d > .86) & (d < 1), :3] = c * .18
        p[np.hypot(x - cx, (y - cy) * .85) / IRIS < .4, :3] = c * .08
        p[np.hypot(x - cx + IRIS * .29, y - cy + IRIS * .34) < IRIS * .17, :3] = .97
        p[np.hypot(x - cx - IRIS * .32, y - cy - IRIS * .32) < IRIS * .07, :3] = .8
    i = bpy.data.images.new(name, n, n); i.pixels.foreach_set(np.clip(p, 0, 1)[::1].ravel()); i.update(); i.pack(); return i

def finish(o, faces, eyes=None):
    """eyes: where the mesh keeps every corner, so that the lids can close."""
    only(o)
    if o.data.shape_keys: bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    for mod in list(o.modifiers):
        if mod.type == "ARMATURE": continue
        if mod.type == "SUBSURF": o.modifiers.remove(mod); continue
        bpy.ops.object.modifier_apply(modifier=mod.name)
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > faces:
        d = o.modifiers.new("less", "DECIMATE"); d.ratio = faces / n
        if eyes:
            g = o.vertex_groups.new(name="keep"); g.add([v.index for v in o.data.vertices if any((v.co - c).length < far * 1.9 for c, far in eyes)], 1, "REPLACE")
            near = {v.index for v in o.data.vertices if any(x.group == g.index for x in v.groups)}
            kept = sum(len(p.vertices) - 2 for p in o.data.polygons if near.issuperset(p.vertices))
            d.ratio = min(1, (faces + kept * (1 - faces / n)) / n)      # on top, not at the cost of the mouth
            d.vertex_group = "keep"; d.invert_vertex_group = True; d.vertex_group_factor = 1000
        while o.modifiers[0] != d: bpy.ops.object.modifier_move_up(modifier="less")
        bpy.ops.object.modifier_apply(modifier="less")
        if eyes: o.vertex_groups.remove(o.vertex_groups["keep"])
    bpy.ops.object.shade_smooth()

def only_fringe(o, rig):
    """Keeps the front of a hairstyle, to go with hair that is tied back."""
    import bmesh
    if o.data.shape_keys: only(o); bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    top = max(v.co.z for v in o.data.vertices); front = min(v.co.y for v in o.data.vertices)
    b = bmesh.new(); b.from_mesh(o.data)
    for co, no in (((.084, 0, 0), (1, 0, 0)), ((-.084, 0, 0), (-1, 0, 0)), ((0, front + .072, 0), (0, 1, 0)), ((0, 0, top - .235), (0, 0, -1))):
        bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=co, plane_no=no, clear_outer=True)
    b.to_mesh(o.data); b.free(); print("FRINGE", len(o.data.polygons))

def cut_fringe(o, eyes, seed):
    """Cuts the front hair into soft locks of uneven length, a little longer towards the temples."""
    import bmesh, random
    rng = random.Random(seed); half = .058; front = min(v.co.y for v in o.data.vertices)
    def near(f): c = f.calc_center_median(); return c.y < front + .06 and c.z > eyes - .2
    line = [(-half, eyes)]                                  # the edge: locks that lean, few of them parted
    while line[-1][0] < half - .012:
        x = line[-1][0]; wide = min(rng.choice((.009, .014, .02, .028)) * rng.uniform(.85, 1.15), half - x); mid = x + wide / 2
        low = eyes + .0125 - .013 * (abs(mid) / half) ** 2.2 + rng.uniform(-.0035, .0035); lean = rng.uniform(.002, .005) * (1 if mid > 0 else -1)
        ends = (low + .002 - lean / 2, low + .002 + lean / 2)[::1 if mid < 0 else -1]
        line += [(x + .001, ends[0]), (x + wide * .25, ends[0] - .0022), (x + wide * .7, ends[1] - .0022), (x + wide - .001, ends[1])]
        line.append((x + wide, ends[1] + (rng.uniform(.006, .014) if rng.random() < .35 else .0015)))
    line[-1] = (half, line[-2][1])
    b = bmesh.new(); b.from_mesh(o.data)
    for x, _ in line:
        fs = [f for f in b.faces if near(f) and min(v.co.x for v in f.verts) < x < max(v.co.x for v in f.verts)]
        bmesh.ops.bisect_plane(b, geom=list({g for f in fs for g in (*f.verts, *f.edges, f)}), plane_co=(x, 0, 0), plane_no=(1, 0, 0))
    for (x0, z0), (x1, z1) in zip(line, line[1:]):
        def mine(): return [f for f in b.faces if near(f) and x0 < f.calc_center_median().x < x1]
        bmesh.ops.bisect_plane(b, geom=list({g for f in mine() for g in (*f.verts, *f.edges, f)}), plane_co=(x0, 0, z0), plane_no=(z1 - z0, 0, x0 - x1))
        low = [f for f in mine() if (c := f.calc_center_median()).z < z0 + (z1 - z0) * (c.x - x0) / (x1 - x0)]
        bmesh.ops.delete(b, geom=low, context="FACES")
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 4])
    b.to_mesh(o.data); b.free(); print("LOCKS", len(line) // 5, len(o.data.polygons))

SOCKET = {1: .0055, 0: .005}       # how far the eyes lie back under the brow, for girls and boys
def sockets(body, girl):
    """Sets the eyes, their lids and what lies around them deeper into the face."""
    now = body.shape_key_add(name="now", from_mix=True); at = [v.co.copy() for v in now.data]; body.shape_key_remove(now)
    key = body.shape_key_add(name="sockets", from_mix=False); key.value = 1
    for side in "lr":
        g = body.vertex_groups[f"helper-{side}-eye"].index
        eye = [at[v.index] for v in body.data.vertices if any(x.group == g for x in v.groups)]
        c = sum(eye, Vector()) / len(eye); far = max((v - c).length for v in eye)
        for i, q in enumerate(at):
            if q.y > c.y + far * 1.5 or (q.x > 0) != (c.x > 0): continue
            d = math.hypot((q.x - c.x) / (far * 1.1), (q.z - c.z) / (far * (.95 if q.z > c.z else 1.05)))
            t = min(1, max(0, (1.6 - d) / .6)); key.data[i].co.y += SOCKET[girl] * t * t * (3 - 2 * t)
        print("SOCKET", side, len(eye), round(far, 4))

def upper_lashes(o):
    """Takes the lower lashes off: they look like shadows under the eyes."""
    import bmesh
    if o.data.shape_keys: only(o); bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    zs = [v.co.z for v in o.data.vertices]; middle = (min(zs) + max(zs)) / 2
    b = bmesh.new(); b.from_mesh(o.data)
    bmesh.ops.delete(b, geom=[f for f in b.faces if f.calc_center_median().z < middle], context="FACES")
    b.to_mesh(o.data); b.free(); print("LASHES", len(o.data.polygons))

def lid_shapes(body, eyes, thick=1):
    """How the skin around the eyes moves when they close: the resting mesh, and where each corner goes.
    The opening is measured, and both lids meet on one line near its lower edge."""
    from mathutils.bvhtree import BVHTree
    k = body.shape_key_add(name="now", from_mix=True); was = [v.co.copy() for v in k.data]; body.shape_key_remove(k)
    faces = [tuple(f.vertices) for f in body.data.polygons]; tree = BVHTree.FromPolygons(was, faces)
    skin = BVHTree.FromPolygons(was, [f for f in faces if max(f) < 13380]); ahead = Vector((0, 1, 0)); balls, opens = [], []
    globe = BVHTree.FromPolygons([v.co for v in eyes.vertices], [tuple(f.vertices) for f in eyes.polygons])
    for s in (1, -1):
        vs = [v.co for v in eyes.vertices if v.co.x * s > 0]; c = sum(vs, Vector()) / len(vs); far = max((v - c).length for v in vs); balls.append((c, far))
        cols = []
        for n in range(-40, 41):                     # from the front, where is the eyeball and not the skin?
            x = c.x + n / 40 * far * 1.1; seen = []
            for m in range(-60, 61):
                z = c.z + m / 60 * far; ball = globe.ray_cast(Vector((x, c.y - .1, z)), ahead)[0]; hit = skin.ray_cast(Vector((x, c.y - .1, z)), ahead)[0]
                if ball and (hit is None or hit.y > ball.y): seen.append(z)
            if seen: cols.append((x, max(seen), min(seen)))
        step = far * 1.1 / 40; ends = [(a[0] + k * step, (a[1] + a[2]) / 2, (a[1] + a[2]) / 2) for a, k in ((cols[0], -2), (cols[-1], 2))]
        opens.append([ends[0]] + cols + [ends[1]])
    lids = dict(tree=tree, faces=faces, was=was, balls=balls, opens=opens, globe=globe, thick=thick); shut = [q.copy() for q in was]
    for i, q in enumerate(was[:13380]):
        (c, far) = balls[q.x < 0]
        if (q - c).length > far * 2.2 or q.y > c.y: continue
        up, low = opening(lids, q); high = up - low
        if high < 1e-5: continue
        if q.z > (up + low) / 2: d = -high * 1.04 * max(0, 1 - max(0, q.z - up) / (far * .6)) ** 1.5
        else: d = high * .16 * max(0, 1 - max(0, low - q.z) / (far * .5)) ** 1.5
        if abs(d) < 1e-6: continue
        to = q + Vector((0, 0, d)); hit = skin.ray_cast(Vector((q.x, c.y - .1, q.z)), ahead)[0]
        ball = globe.ray_cast(Vector((to.x, c.y - .1, to.z)), ahead)[0]          # over the eyeball, not through it
        if ball: to.y = min(to.y, ball.y - ((.0013 if d < 0 else .0006) * thick if hit is not None and abs(hit.y - q.y) < .0008 else .0004))
        shut[i] = to
    print("LIDS", [(len(o), round(max(a - b for _, a, b in o), 4)) for o in opens])
    return dict(lids, shut=shut)

def opening(lids, at):
    """The upper and lower edge of the open eye at this x; the same height twice beyond its corners."""
    cols = lids["opens"][at.x < 0]
    if at.x <= cols[0][0] or at.x >= cols[-1][0]: z = sum(cols[0 if at.x <= cols[0][0] else -1][1:]) / 2; return z, z
    for a, b in zip(cols, cols[1:]):
        if a[0] <= at.x <= b[0]:
            k = (at.x - a[0]) / (b[0] - a[0]); return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k

def shift(lids, at):
    """Where a point on or near the skin goes when the eyes close."""
    from mathutils.interpolate import poly_3d_calc
    hit, _, f, _ = lids["tree"].find_nearest(at)
    ids = lids["faces"][f]; w = poly_3d_calc([lids["was"][i] for i in ids], hit)
    return sum(((lids["shut"][i] - lids["was"][i]) * x for i, x in zip(ids, w)), Vector())

def ride(lids, at):
    """Where a lash goes: onto the line where the lids meet, turned down a little."""
    c, far = lids["balls"][at.x < 0]; up, low = opening(lids, at)
    to = Vector((at.x, at.y, low + (up - low) * .02 - (at.z - up) * .3))
    ball = lids["globe"].ray_cast(Vector((to.x, c.y - .1, to.z)), Vector((0, 1, 0)))[0]
    if ball: to.y = min(to.y, ball.y - .0018 * lids["thick"])
    return to - at

def blinks(o, lids, move=shift):
    """Gives a finished mesh the shape "blink"."""
    o.shape_key_add(name="Basis"); k = o.shape_key_add(name="blink"); n = 0
    for v in o.data.vertices:
        if min((v.co - c).length for c, _ in lids["balls"]) > .05: continue
        d = move(lids, v.co)
        if d.length > 1e-5: k.data[v.index].co = v.co + d; n += 1
    k.value = 0; print("BLINK", o.name, n)

def calm_skin(img, body, lids, much):
    """The photographed skin has dark rings around the eyes, which look ill next to drawn eyes: evens the face out."""
    import numpy as np
    i = img.copy(); i.scale(512, 512); n = 512
    p = np.empty(n * n * 4, dtype=np.float32); i.pixels.foreach_get(p); p = p.reshape(n, n, 4)
    maps = np.zeros((3, n, n), dtype=np.float32)              # around the eyes, the face, the mouth
    (c, far), was = lids["balls"][0], lids["was"]; uv = body.data.uv_layers[0].data
    def step(x): x = min(1, max(0, x)); return x * x * (3 - 2 * x)
    def weights(q):
        if q.z < c.z - .16 or q.y > c.y + .07: return (0, 0, 0)
        x = abs(q.x)
        return (step((2.6 - math.hypot((x - c.x) / far, (q.z - c.z) / (far * .9))) / 1.1), step((c.y + .07 - q.y) / .05), step((c.z - .035 - q.z) / .015) * step((.04 - x) / .01))
    for f in body.data.polygons:
        if max(f.vertices) >= 13380: continue
        w = [weights(was[v]) for v in f.vertices]
        if not any(map(any, w)): continue
        t = [np.array(uv[l].uv) * n - .5 for l in f.loop_indices]
        for a, b, d in [(0, k, k + 1) for k in range(1, len(t) - 1)]:
            A, B, D = t[a], t[b], t[d]; lo = np.floor(np.minimum(np.minimum(A, B), D)).astype(int) - 1; hi = np.ceil(np.maximum(np.maximum(A, B), D)).astype(int) + 2
            area = (B[0] - A[0]) * (D[1] - A[1]) - (B[1] - A[1]) * (D[0] - A[0])
            if abs(area) < 1e-6: continue
            y, x = np.mgrid[max(lo[1], 0):min(hi[1], n), max(lo[0], 0):min(hi[0], n)]
            v = ((x - A[0]) * (D[1] - A[1]) - (y - A[1]) * (D[0] - A[0])) / area; u = ((B[0] - A[0]) * (y - A[1]) - (B[1] - A[1]) * (x - A[0])) / area
            slack = min(.5, 1 / abs(area) ** .5); inside = (v > -slack) & (u > -slack) & (v + u < 1 + slack); v, u = np.clip(v, 0, 1), np.clip(u, 0, 1)
            for m in range(3):
                old = maps[m][y, x]; new = np.clip(w[a][m] * (1 - v - u) + w[b][m] * v + w[d][m] * u, 0, 1)
                maps[m][y, x] = np.where(inside, np.maximum(old, new), old)
    eye, face, mouth = maps
    clear = (face > .9) & (eye < .05) & (mouth < .05); tone = np.median(p[clear][:, :3], axis=0)
    lips = np.clip(((p[..., 0] - p[..., 1]) - (tone[0] - tone[1])) / .1, 0, 1) * mouth
    k = np.maximum(eye * (.5 + .4 * much), face * .45 * much * (1 - lips))[..., None]
    p[..., :3] += (tone - p[..., :3]) * k
    soft = (lips * .3 * much)[..., None]; p[..., :3] += (tone * np.array((1, .86, .84)) - p[..., :3]) * soft
    i.pixels.foreach_set(p.ravel()); i.update(); i.pack(); print("SKIN", int(clear.sum()), int((eye > .5).sum()), tone.round(2)); return i

def lash_line(o, lids, keep):
    """Turns see-through lashes, too fine for a phone, into a clear line on the edge of the lid."""
    for v in o.data.vertices:
        hit, no, _, _ = lids["tree"].find_nearest(v.co)
        v.co = hit + (v.co - hit) * keep + no * .0006

# The brows of Korean actors and singers: a soft front, almost straight, highest two thirds along, and a
# short tail that never falls below the front. Heights and widths are parts of the length.
#            rise at the peak, at the tail, half the width, room above the lashes
BROW = {1: (.075, .05, .088, .0035), 0: (.12, .09, .1, .0035)}      # girls, boys

def draw_brows(o, lids, eyes, girl):
    """Lays a strip over each eye, on the skin. eyes: the corners of the lashes, which give place and length."""
    from mathutils.bvhtree import BVHTree
    skin = BVHTree.FromPolygons(lids["was"], [f for f in lids["faces"] if max(f) < 13380])   # no helpers
    peak, tail, wide, room = BROW[girl]; n, rows = 14, 4; vs, fs, uv = [], [], []
    for side in (1, -1):
        mine = [v for v in eyes if v.x * side > 0]
        inner, outer, top = min(abs(v.x) for v in mine), max(abs(v.x) for v in mine), max(v.z for v in mine)
        start = inner - .001; long = outer + .001 - start; base = len(vs)
        for i in range(n + 1):
            t = i / n; up = t / .66 if t < .66 else (1 - t) / .34
            up = up * up * (3 - 2 * up) if t >= .66 else math.sin(up * math.pi / 2) ** 1.3
            z = peak * up if t < .66 else tail + (peak - tail) * up
            half = wide * (min(1, .82 + t) if t < .45 else 1 - .8 * ((t - .45) / .55) ** 1.4)
            for j in range(rows + 1):
                k = j / rows; at = Vector((side * (start + long * t), 0, top + room + long * (wide + z + half * (2 * k - 1))))
                hit, no, _, _ = skin.ray_cast(Vector((at.x, -1, at.z)), Vector((0, 1, 0)))
                vs.append(hit + no * .0013); uv.append((t, k))
        for i in range(n):
            for j in range(rows):
                q = [base + i * (rows + 1) + j, base + (i + 1) * (rows + 1) + j, base + (i + 1) * (rows + 1) + j + 1, base + i * (rows + 1) + j + 1]
                fs.append(q if side > 0 else q[::-1])
    m = bpy.data.meshes.new("brows"); m.from_pydata(vs, [], fs); l = m.uv_layers.new()
    for c in m.loops: l.data[c.index].uv = uv[c.vertex_index]
    o.data = m; o.vertex_groups.clear(); o.vertex_groups.new(name="head").add(range(len(vs)), 1, "REPLACE")
    for mod in list(o.modifiers):
        if mod.type != "ARMATURE": o.modifiers.remove(mod)
    print("BROWS", len(vs), round(long, 4))

def brow_picture(colour, name, girl):
    """One brow, front at the left: soft edges, a front that fades in, and a hint of hairs."""
    import numpy as np
    w, h = 256, 64; v, u = np.mgrid[0:h, 0:w]; u, v = (u + .5) / w, (v + .5) / h
    edge = np.clip((1 - np.abs(2 * v - 1)) / .42, 0, 1); front = np.clip((u + .03 - .05 * np.abs(2 * v - 1)) / .2, 0, 1)
    hairs = .5 + .5 * np.sin((u * 46 - v * (5 - 4 * u)) * 2 * math.pi)
    a = edge ** 1.2 * front ** .8 * np.clip((1 - u) / .06, 0, 1) * (1 - .22 * hairs * (1 - .5 * u))
    p = np.ones((h, w, 4), dtype=np.float32); p[..., :3] = np.array(colour) * (1.15 if girl else 1) + (.03 if girl else .015); p[..., 3] = a * (.96 if girl else 1)
    i = bpy.data.images.new(name, w, h, alpha=True); i.pixels.foreach_set(p.ravel()); i.update(); i.pack(); return i

def shorten(o, rig):
    """Ends a long skirt just below the knee."""
    import bmesh
    if o.data.shape_keys: only(o); bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    z = rig.data.bones["calf_l"].head_local.z - .05
    b = bmesh.new(); b.from_mesh(o.data)
    bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, -1), clear_outer=True)
    b.to_mesh(o.data); b.free()

def ribbon(rig, colour):
    """A bow at the collar."""
    neck, chest = rig.data.bones["neck_01"].head_local, rig.data.bones["spine_03"].head_local
    body = next(o for o in bpy.data.objects if o.get("is_top"))
    z = neck.z - .055
    front = min((v.co.y for v in body.data.vertices if abs(v.co.x) < .03 and abs(v.co.z - z) < .03), default=neck.y - .1) - .008
    v = [(0, front, z)]; f = []
    for s in (1, -1):
        n = len(v); v += [(s * .05, front - .006, z + .024), (s * .055, front - .002, z - .018), (s * .03, front - .004, z - .085), (s * .012, front - .004, z - .08)]
        f += [(0, n, n + 1), (0, n + 2, n + 3)]
    me = bpy.data.meshes.new("Ribbon"); me.from_pydata(v, [], f); o = bpy.data.objects.new("Ribbon", me); bpy.context.collection.objects.link(o)
    only(o); th = o.modifiers.new("t", "SOLIDIFY"); th.thickness = .008; bpy.ops.object.modifier_apply(modifier="t")
    m = bpy.data.materials.new("ribbon"); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value = (*colour, 1); b.inputs["Roughness"].default_value = .7
    me.materials.append(m)
    g = o.vertex_groups.new(name="spine_03"); g.add(range(len(me.vertices)), 1, "REPLACE")
    o.parent = rig; a = o.modifiers.new("a", "ARMATURE"); a.object = rig
    return o

def frame(along, normal):
    along = along.normalized(); normal = (normal - along * normal.dot(along)).normalized()
    return Matrix((along, normal, along.cross(normal))).transposed()

def across(rig, side):
    """A hand at rest as three directions: along the fingers, out of the palm, and the third."""
    at = lambda n: rig.data.bones[f"{n}_{side}"].head_local
    along = at("middle_01") - at("hand"); palm = along.cross(at("index_01") - at("pinky_01"))
    return frame(along, palm if palm.z < 0 else -palm)      # at rest it faces the ground

def reach(rig, side, wrist, elbow, fingers, palm):
    """An arm with its wrist at a place, the elbow towards a side. Bone -> how it is turned from its rest, seen from the chest."""
    B = rig.data.bones; up, low, hand = (B[f"{n}_{side}"].head_local for n in ("upperarm", "lowerarm", "hand"))
    a, b = (low - up).length, (hand - low).length; way = wrist - up; far = min(way.length, (a + b) * .995); way.normalize()
    along = (a * a - b * b + far * far) / (2 * far); out = max(0, a * a - along * along) ** .5
    pole = (elbow - way * elbow.dot(way)).normalized(); bend = up + way * along + pole * out; end = up + way * far
    rest = across(rig, side)
    half = (palm.normalized() + Vector((-.3 if side == "l" else .3, .9, 0)) * .7).normalized()      # the forearm turns only part of the way
    return {f"upperarm_{side}": (low - up).normalized().rotation_difference((bend - up).normalized()).to_matrix(),
            f"lowerarm_{side}": frame(end - bend, half) @ frame(hand - low, rest.col[1]).inverted(),
            f"hand_{side}": frame(fingers, palm) @ rest.inverted()}, end

def hold(rig, way):
    """How each of them holds the journal: the arms, how far the fingers curl, and where the book is."""
    B = rig.data.bones; k = (B["hand_l"].head_local - B["lowerarm_l"].head_local).length / .24
    knuckle = lambda side: (B[f"middle_01_{side}"].head_local - B[f"hand_{side}"].head_local).length
    neck = B["neck_01"].head_local; V = Vector; turn = Matrix.Rotation
    if way == "upright":           # standing on one hand
        h, palm = V((-.92, -.38, .06)), V((0, 0, 1))
        arms, end = reach(rig, "l", V((.05, neck.y - .27 * k, neck.z - .3 * k)), V((.5, .5, -1)), h, palm)
        return dict(arms=arms, side="l", wrist=end, curl={"l": 6}, open=False, turn=turn(-.16, 3, "X") @ turn(-.12, 3, "Z"), at=end + h.normalized() * knuckle("l") + V((0, 0, .022 * k)))
    if way == "both":              # low in front, a hand on each side
        arms, ends = {}, {}
        for side, x in (("l", 1), ("r", -1)):
            more, ends[side] = reach(rig, side, V((x * .118 * k, neck.y - .26 * k, neck.z - .475 * k)), V((x, .6, 0)), V((-x * .2, -.25, -1)), V((-x, 0, .1)))
            arms.update(more)
        low = (ends["l"] + ends["r"]) / 2
        return dict(arms=arms, side="l", wrist=ends["l"], curl={"l": 12, "r": 12}, open=False, turn=turn(-.2, 3, "X"), at=low + V((0, -.05 * k, -.19 * k)))
    if way == "side":              # hanging from one hand; the arm swings as it likes
        r = across(rig, "r"); w = B["hand_r"].head_local
        return dict(arms={}, side="r", wrist=w, curl={"r": 14}, open=False, turn=r, at=w + r @ V((.07 * k, .034 * k, -.103 * k)))
    if way == "open":              # reading
        tilt = turn(.95, 3, "X"); n = tilt @ V((0, 1, 0)); h = V((-.8, -.5, 0)); h = (h - n * h.dot(n)).normalized()
        middle = V((.0, neck.y - .30 * k, neck.z - .27 * k))
        arms, end = reach(rig, "l", middle - n * .03 * k - h * knuckle("l"), V((.6, .5, -1)), h, n)
        return dict(arms=arms, side="l", wrist=end, curl={"l": 8}, open=True, turn=tilt, at=end + h * knuckle("l") + n * .03 * k - tilt @ V((0, 0, .103 * k)))

def journal(rig, way):
    """The black and gold journal, shut or open, in the hand that carries it."""
    how = hold(rig, way); side = how["side"]; hand = rig.data.bones[f"hand_{side}"].head_local
    k = (rig.data.bones["hand_l"].head_local - rig.data.bones["lowerarm_l"].head_local).length / .24
    w, h, d = .15 * k, .206 * k, .026 * k; t = d * .16
    pic = bpy.data.images.load(os.path.join(ROOT, "book", "cover.png")); pic.scale(256, 352); pic.name = "journal_cover"; pic.pack()
    def mat(n, colour, img=None):
        m = bpy.data.materials.new(n); m.use_nodes = True; b = next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*colour, 1); b.inputs["Roughness"].default_value = .55
        if img: x = m.node_tree.nodes.new("ShaderNodeTexImage"); x.image = img; m.node_tree.links.new(x.outputs["Color"], b.inputs["Base Color"])
        return m
    verts, faces, kinds, uvs = [], [], [], []
    def box(x0, x1, y0, y1, z0, z1, kind, front=None, turned=Matrix.Identity(3)):
        n = len(verts); flat = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        verts.extend(turned @ Vector(v) for v in flat); uvs.extend(((v[0] - x0) / (x1 - x0), v[2] / h) for v in flat)
        for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            faces.append([n + i for i in q]); kinds.append(front if front is not None and q == (0, 4, 5, 1) else kind)
    if how["open"]:
        for x, art in ((1, 1), (-1, None)):
            bent = Matrix.Rotation(x * .2, 3, "Z"); a, b = sorted((0, x * w)); c, e = sorted((0, x * (w - t)))
            box(a, b, 0, t, 0, h, 0, art, bent); box(c, e, t, d * .55, t, h - t, 2, None, bent)
    else:
        box(-w / 2, w / 2, -d / 2, -d / 2 + t, 0, h, 0, 1); box(-w / 2, w / 2, d / 2 - t, d / 2, 0, h, 0); box(-w / 2, -w / 2 + t, -d / 2 + t, d / 2 - t, 0, h, 0)
        box(-w / 2 + t, w / 2 - t, -d / 2 + t, d / 2 - t, t, h - t, 2)
    # Where it is in the hand, undone to the pose the arm has at rest.
    back = how["arms"].get(f"hand_{side}", Matrix.Identity(3)).inverted()
    put = [hand + back @ (how["at"] + how["turn"] @ v - how["wrist"]) for v in verts]
    me = bpy.data.meshes.new("Journal"); me.from_pydata(put, [], faces); o = bpy.data.objects.new("Journal", me); bpy.context.collection.objects.link(o)
    for m in (mat("journal_black", (.012, .011, .012)), mat("journal_front", (1, 1, 1), pic), mat("journal_pages", (.8, .7, .5))): me.materials.append(m)
    uv = me.uv_layers.new(name="UVMap")
    for p, kind in zip(me.polygons, kinds):
        p.material_index = kind
        for l in p.loop_indices: uv.data[l].uv = uvs[me.loops[l].vertex_index]
    g = o.vertex_groups.new(name=f"hand_{side}"); g.add(range(len(verts)), 1, "REPLACE")
    o.parent = rig; a = o.modifiers.new("a", "ARMATURE"); a.object = rig
    return o

def motions(rig, moves, book=None):
    """Copies whole-body motions bone by bone, allowing for the different resting poses."""
    old, had = set(bpy.data.objects), set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=glob.glob(f"{SRC}/ual/**/*.glb", recursive=True)[0])
    new = set(bpy.data.objects) - old
    src = next(o for o in new if o.type == "ARMATURE")
    acts = {a.name.split("_Armature")[0]: a for a in set(bpy.data.actions) - had}
    sb = {t: src.data.bones["DEF-" + s] for t, s in BONES.items() if t in rig.data.bones and "DEF-" + s in src.data.bones}
    order = [b for b in rig.data.bones if b.name in sb]          # parents come first
    turn = src.matrix_world.to_3x3().normalized()
    def aim(b):
        kids = [k for k in b.children if k.name in sb or k.name.startswith("DEF-")]
        return ((kids[0].head_local - b.head_local) if len(kids) == 1 else (b.tail_local - b.head_local)).normalized()
    fix = {}
    for b in order:
        s = sb[b.name]; sr = turn @ s.matrix_local.to_3x3()
        limb = b.name.split("_")[0] in ("upperarm", "lowerarm", "hand", "thigh", "calf", "index", "middle", "ring", "pinky", "thumb")
        swing = aim(b).rotation_difference((turn @ aim(s)).normalized()).to_matrix() if limb else Matrix.Identity(3)
        fix[b.name] = sr.inverted() @ swing @ b.matrix_local.to_3x3()
    hip = "pelvis"
    size = rig.data.bones[hip].head_local.z / (src.matrix_world @ sb[hip].head_local).z
    rest_hip = src.matrix_world @ sb[hip].head_local
    how = hold(rig, book) if book else {"arms": {}, "curl": {}}; held = how["arms"]
    made = []
    for a_name, name in moves.items():
        act = acts[a_name]; src.animation_data.action = act
        if hasattr(src.animation_data, "action_slot") and act.slots: src.animation_data.action_slot = act.slots[0]
        out = bpy.data.actions.new(name); out.use_fake_user = True
        rig.animation_data_create(); rig.animation_data.action = out
        first, last = [int(x) for x in act.frame_range]
        step = 2
        for fr in range(first, last + 1, step):
            bpy.context.scene.frame_set(fr)
            want = {}
            for b in order:
                p = rig.pose.bones[b.name]; p.rotation_mode = "QUATERNION"
                world = turn @ src.pose.bones[sb[b.name].name].matrix.to_3x3().normalized() @ fix[b.name]
                rest_of = b.matrix_local.to_3x3(); kind, _, side = b.name.rpartition("_")
                if b.name in held:                   # held still against the chest
                    world = want["spine_03"] @ rig.data.bones["spine_03"].matrix_local.to_3x3().inverted() @ held[b.name] @ rest_of
                elif side in how["curl"] and kind.split("_")[0] in ("index", "middle", "ring", "pinky", "thumb"):
                    grip = want[f"hand_{side}"] @ rig.data.bones[f"hand_{side}"].matrix_local.to_3x3().inverted()
                    joint = int(kind.split("_")[1]) if not kind.startswith("thumb") else 0
                    hinge = across(rig, side).col[2]
                    world = grip @ Matrix.Rotation(math.radians(how["curl"][side] * joint), 3, hinge) @ rest_of
                elif book == "open" and name == "idle" and b.name in ("neck_01", "head"):      # eyes on the page
                    world = Matrix.Rotation(.12 if b.name == "neck_01" else .3, 3, "X") @ world
                want[b.name] = world
                up = b.parent
                while up and up.name not in want: up = up.parent
                rest = (up.matrix_local.to_3x3().inverted() @ b.matrix_local.to_3x3()) if up else b.matrix_local.to_3x3()
                have = want[up.name] if up else Matrix.Identity(3)
                p.rotation_quaternion = (rest.inverted() @ have.inverted() @ world).to_quaternion()
                p.keyframe_insert("rotation_quaternion", frame=fr - first)
            move = (src.matrix_world @ src.pose.bones[sb[hip].name].head - rest_hip) * size
            p = rig.pose.bones[hip]; p.location = rig.data.bones[hip].matrix_local.to_3x3().inverted() @ move
            p.keyframe_insert("location", frame=fr - first)
        made.append(out)
    rig.animation_data.action = None
    for o in new: bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        if a not in made: bpy.data.actions.remove(a)
    for p in rig.pose.bones: p.matrix_basis.identity()
    for a in made:
        t = rig.animation_data.nla_tracks.new(); t.name = a.name; t.strips.new(a.name, 0, a)

def fuller_bust(body, depth):
    """A gentle, rounded bust on a flat teen body, before the uniform is sewn around it."""
    for v in body.data.vertices:
        p = v.co
        if p.y > -.02 or not 1.0 < p.z < 1.38:
            continue
        front = min(1.0, max(0.0, (-p.y - .02) / .09))
        w = front * math.exp(-((abs(p.x) - .072) / .055) ** 2 / 2 - ((p.z - 1.185) / .075) ** 2 / 2)
        if w < .001:
            continue
        p.y -= depth * w
        p.z -= depth * .12 * w
        p.x += math.copysign(depth * .12 * w, p.x or 1)

def build(name, c):
    town = c.get("town"); less = .55 if town else 1
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    body = H.create_human(macro_detail_dict=c["body"])
    if c.get("bust"): fuller_bust(body, c["bust"])
    if c.get("town"):               # the same comic eyes, on grown-up faces
        for k, x in {"eye-scale-incr": .9, "eye-height1-incr": .5, "eye-height2-incr": .7, "eye-height3-incr": .5}.items():
            for full in (f"l-{k}", f"r-{k}"): T.load_target(body, T.target_full_path(full), weight=x, name=full)
    if c.get("uniform"):
        girl = c["body"]["gender"] < .5
        face = (FACE | SOFT if girl else FACE) | c.get("face", {})
        for k, x in face.items():
            if c["body"]["gender"] > .5 and not k.startswith("eye"): x *= .8 if k.startswith("mouth") else .5
            for full in ([f"l-{k}", f"r-{k}"] if k.startswith("eye-") else [k]):
                if not os.path.exists(T.target_full_path(full) or ""): print("NO TARGET", full)
                else:
                    T.load_target(body, T.target_full_path(full), weight=min(x, 1), name=full)
                    if girl and x > 1:      # Blender stops at 1 unless told otherwise
                        key = body.data.shape_keys.key_blocks[full]; key.slider_max = 3; key.value = x
    if not c.get("eyes"): sockets(body, int(c["body"]["gender"] < .5))
    rig = H.add_builtin_rig(body, "game_engine")
    H.set_character_skin(find("skins", c["skin"], "mhmat"), body, skin_type="GAMEENGINE")
    parts = []
    def wear(kind, item, what, **k):
        o = H.add_mhclo_asset(find(kind, item, "mhclo"), body, asset_type=kind.capitalize(), subdiv_levels=0, material_type="GAMEENGINE")
        o.name = item; parts.append((o, what, item, k)); return o
    wear("eyes", "low-poly", "eyes")
    if not c.get("eyes"): wear("eyebrows", "eyebrow001", "brow")
    if not c.get("eyes"): wear("eyelashes", "eyelashes01", "brow")
    if c.get("hair"): wear("hair", c["hair"], "hair")
    if c.get("fringe"): wear("hair", c["fringe"], "hair")
    props = ("hammer", "sword", "dagger", "sceptre")
    for i, item in enumerate(c["clothes"]):
        o = wear("clothes", item, "prop" if any(p in item for p in props) else "cloth")
        if i == 0: o["is_top"] = True
    dye, grey = c.get("dye", {}), c.get("grey", [])
    skin = picture(body)
    body["girl"] = int(c["body"]["gender"] < .5)
    e = parts[0][0].evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    eyes_top = max(v.co.z for v in e.vertices) + .004
    lids = lid_shapes(body, e, 2.2 if town else 1) if not c.get("eyes") else None
    lashes = [v.co.copy() for o, _, item, _ in parts if item == "eyelashes01" for v in o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.vertices]
    if lids: skin = calm_skin(skin, body, lids, .5 if town else 1)
    for o, what, item, k in parts:
        img = comic_eyes(f"{name}_eyes", c["iris"]) if what == "eyes" and c.get("iris") else picture(o)
        if item in c.get("knee", []):
            shorten(o, rig)
            for mod in list(body.modifiers):      # the legs under it show now
                if mod.type == "MASK" and "helper" not in mod.name.lower() and "skirt" in (mod.name + mod.vertex_group).lower(): body.modifiers.remove(mod)
        if item == c.get("fringe"): only_fringe(o, rig)
        if what == "hair" and c.get("uniform") and c["body"]["gender"] < .5:
            locks = item == c.get("fringe") or not c.get("fringe")
        else: locks = False
        if item == "eyelashes01": upper_lashes(o)
        if what == "brow":
            if o.data.shape_keys: only(o); bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
            if item == "eyelashes01": lash_line(o, lids, .13 if body["girl"] else .07)
            else:
                draw_brows(o, lids, lashes, body["girl"])
                img = brow_picture(c["brows"], f"{name}_brows", body["girl"])
        if item == "toigo_fisherman_sweater":          # loose, so that nothing shows through the knit
            only(o)
            if o.data.shape_keys: bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
            for v in o.data.vertices: v.co += v.normal * .012
        finish(o, int({"cloth": FACES["cloth"], "hair": FACES["hair"], "prop": FACES["prop"]}.get(what, 400 / less) * less))
        if locks: cut_fringe(o, eyes_top, name)
        plain(o, f"{name}_{item}", None if what == "eyes" and c.get("eyes") else img, (256 if town else 512) if what in ("cloth", "hair") else 256,
              dye.get(item), item in grey, what in ("hair", "brow"), c.get("eyes") if what == "eyes" else None)
        if item == "eyebrow001":                       # soft edges, not cut out
            t = o.data.materials[0].node_tree; b = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
            t.links.new(next(n for n in t.nodes if n.type == "TEX_IMAGE").outputs["Alpha"], b.inputs["Alpha"])
        if item == "eyelashes01":
            m = o.data.materials[0]; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for k in ("Base Color", "Alpha"):
                for l in list(b.inputs[k].links): m.node_tree.links.remove(l)
            b.inputs["Base Color"].default_value = (*[x * .5 + .012 for x in c["brows"]], 1); b.inputs["Alpha"].default_value = 1
        if item == "eyelashes01": blinks(o, lids, ride)
        if item in c.get("flat", {}):
            m = o.data.materials[0]; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for l in list(b.inputs["Base Color"].links): m.node_tree.links.remove(l)
            b.inputs["Base Color"].default_value = (*c["flat"][item], 1)
    if c.get("uniform"):
        only(body)
        if body.data.shape_keys: bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
        for mod in list(body.modifiers):
            if mod.type == "MASK": bpy.ops.object.modifier_apply(modifier=mod.name)
        uniforms.sew(c["uniform"], body, rig, c["body"]["gender"] > .5, c["badge"], bool(c.get("bust")))
    print("MASKS", [(m.name, m.vertex_group) for m in body.modifiers if m.type == "MASK"])
    finish(body, int(FACES["body"] * less), lids and lids["balls"]); plain(body, f"{name}_skin", skin, 512, c.get("pale"), bool(c.get("pale")), filth=bool(c.get("pale")))
    if lids: blinks(body, lids)
    if c.get("ribbon"): ribbon(rig, c["ribbon"])
    book = c.get("book")
    if book: journal(rig, book)
    motions(rig, c["moves"], book)
    top = max((o.matrix_world @ v.co).z for o in [body] for v in o.data.vertices)
    rig.scale *= c["tall"] / top
    folder = os.path.join(ROOT, "town" if town else "heroes" if name[0].isupper() else "demons")
    path = f"{folder}/{name}.glb"
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animation_mode="NLA_TRACKS", export_force_sampling=False, export_image_format="JPEG" if False else "AUTO", export_apply=False)
    if not town: keep(NAMES.get(name, name))
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("PERSON", name, tris, "triangles", len([o for o in bpy.data.objects if o.type == "MESH"]), "pieces", os.path.getsize(path) // 1024, "KB")

NAMES = {"rogue": "dead_rogue", "knight": "dead_knight"}
for n, c in CAST.items():
    if not ONLY or n in ONLY: build(n, c)
