"""Builds the three original demons and exports them as .glb.
Run: blender -b --factory-startup -P tools/make_demons.py
Limbs are separate objects with their origin at the joint, so the game animates them in code.
Demons face -Y in Blender, which is +Z in Godot."""
import bpy, math, os, random
from mathutils import Vector, noise
FINE = 1.7                         # how many more triangles than the first demons had
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "demons")

def mat(name, col, rough=.75, metal=0, emit=0, vcol=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*col, 1)
        b.inputs["Emission Strength"].default_value = emit
    if vcol:
        n = m.node_tree.nodes.new("ShaderNodeVertexColor"); n.layer_name = "Col"
        m.node_tree.links.new(n.outputs["Color"], b.inputs["Base Color"])
    return m

def only(o):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.context.view_layer.objects.active = o

def ball(p, r, s=(1, 1, 1), rot=(0, 0, 0), sub=3):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=p, rotation=rot)
    o = bpy.context.object; o.scale = s
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return o

def tube(a, b, r1, r2, v=20):
    a, b = Vector(a), Vector(b); d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r1, radius2=r2, depth=d.length, location=(a + b) / 2)
    o = bpy.context.object; o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o

def horn(points, r, m):
    """A curved horn, claw or tooth: round, pointed, and with rings on the big ones."""
    p = [Vector(q) for q in points]; big = r >= .055; rings, sides = (18, 14) if big else (7, 8) if r > .028 else (4, 6)
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]; n = len(points) - 1; verts, faces = [], []; side = None
    for i in range(rings + 1):
        t = i / rings; k = min(n - 1, int(t * n)); f = t * n - k; a, b, c, d = p[k:k + 4]
        at = .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3)
        to = (.5 * ((c - a) + 2 * (2 * a - 5 * b + 4 * c - d) * f + 3 * (3 * b - a - 3 * c + d) * f * f)).normalized()
        side = (side - to * side.dot(to)).normalized() if side else to.orthogonal().normalized(); up = to.cross(side)
        w = r * (1 - t) ** .8 * (1 + (.07 if i % 2 else -.05) * (big and 0 < t < .7)) + .001
        for j in range(sides):
            q = math.tau * j / sides; verts.append(at + (side * math.cos(q) + up * math.sin(q)) * w)
            if i: faces.append((i * sides - sides + j, i * sides - sides + (j + 1) % sides, i * sides + (j + 1) % sides, i * sides + j))
    faces.append(tuple(range(rings * sides, rings * sides + sides)))
    me = bpy.data.meshes.new("horn"); me.from_pydata(verts, [], faces); o = bpy.data.objects.new("horn", me); bpy.context.collection.objects.link(o)
    return join([o], m)

def join(parts, m, name="part"):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.clear(); o.data.materials.append(m)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(42))
    return o

def flesh(parts, m, base, dark, voxel=.035, faces=1400, rough=.03, seed=0):
    """Fuse blobs into one organic, lumpy, colour-mottled mesh, with sinews, and dark in its hollows."""
    voxel *= .72; faces = int(faces * FINE)
    o = join(parts, m)
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = voxel
    s = o.modifiers.new("s", "SMOOTH"); s.iterations = 4; s.factor = .5
    for mod in ("r", "s"): bpy.ops.object.modifier_apply(modifier=mod)
    off = Vector((seed * 7.3, seed * 3.1, seed))
    for v in o.data.vertices:
        sinew = 1 - abs(noise.noise(Vector((v.co.x * 7, v.co.y * 7, v.co.z * 2.6)) + off)) * 3.2         # long ridges, down the body
        v.co += v.normal * rough * (noise.fractal(v.co * 5 + off, .8, 2, 4) + .75 * max(-.4, sinew))
    if len(o.data.polygons) > faces:
        d = o.modifiers.new("d", "DECIMATE"); d.ratio = faces / len(o.data.polygons)
        bpy.ops.object.modifier_apply(modifier="d")
    near = [[] for _ in o.data.vertices]
    for e in o.data.edges: a, b = e.vertices; near[a].append(b); near[b].append(a)
    vs = o.data.vertices; hollow = [sum((vs[k].co - v.co).normalized().dot(v.normal) for k in near[v.index]) / max(1, len(near[v.index])) for v in vs]
    for _ in range(3): hollow = [.5 * h + .5 * sum(hollow[k] for k in near[i]) / max(1, len(near[i])) for i, h in enumerate(hollow)]
    c = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, v in enumerate(o.data.vertices):
        t = max(0, min(1, .55 + .8 * noise.fractal(v.co * 3.5 + off, .8, 2, 4) + .25 * v.normal.z))
        sink = max(.35, min(1.35, 1 - hollow[i] * 3.2))
        c.data[i].color = (*[(a * t + b * (1 - t)) * sink for a, b in zip(base, dark)], 1)
    bpy.ops.object.shade_smooth()
    return o

def tufts(o, m, base, dark, n, long, where=lambda p: True, seed=0):
    """Locks of hair standing out of a piece of flesh and hanging down."""
    r = random.Random(seed); vs = [v for v in o.data.vertices if where(v.co)]; verts, faces, tints = [], [], []
    for v in r.sample(vs, min(n, len(vs))):
        out = v.normal; l = long * r.uniform(.6, 1.3); side = out.cross(Vector((r.uniform(-.3, .3), r.uniform(-.3, .3), 1))).normalized(); w = l * .17; k = len(verts); t = r.random()
        root = v.co - out * .012; mid = v.co + out * l * .3 + Vector((0, 0, -l * .4)) + side * r.uniform(-.1, .1) * l; tip = v.co + out * l * .34 + Vector((0, 0, -l)) + side * r.uniform(-.25, .25) * l
        for at, wide in ((root, 1), (mid, .75)): verts += [at + side * w * wide, at - side * w * wide, at + out * w * wide * .9]
        verts.append(tip); faces += [(k, k + 2, k + 5, k + 3), (k + 2, k + 1, k + 4, k + 5), (k + 3, k + 5, k + 6), (k + 5, k + 4, k + 6)]
        for light in (.35, .35, .5, .9, .9, 1.1, 1.5): tints.append([(a * (.5 + t * .5) + b * (.5 - t * .5)) * light for a, b in zip(base, dark)])
    me = bpy.data.meshes.new("tufts"); me.from_pydata(verts, [], faces); q = bpy.data.objects.new("tufts", me); bpy.context.collection.objects.link(q)
    c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, x in enumerate(tints): c.data[i].color = (*x, 1)
    me.materials.append(m); only(q); bpy.ops.object.shade_smooth(); return q

def limb(name, pivot, parts, parent=None):
    """Join finished pieces (keeping materials) and put the origin on the joint."""
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = name; o.data.name = name
    bpy.context.scene.cursor.location = pivot
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    if parent:
        bpy.context.view_layer.update()
        o.parent = parent; o.matrix_parent_inverse = parent.matrix_world.inverted()
    return o

def mx(p): return (-p[0], p[1], p[2])

WET, DEEP = (.2, .022, .03), (.006, .001, .002)      # the inside of a mouth: at the lips, and far down

def carve(o, at, size, inside):
    """Cuts a real hollow into a piece of flesh, wet at the rim and dark in the depth."""
    cut = ball(at, 1, size, sub=4); cut.data.materials.append(inside)
    m = o.modifiers.new("cut", "BOOLEAN"); m.operation = "DIFFERENCE"; m.solver = "EXACT"; m.object = cut; m.material_mode = "TRANSFER"
    only(o); bpy.ops.object.modifier_apply(modifier="cut"); bpy.data.objects.remove(cut)
    k = o.data.materials.find(inside.name); c = o.data.color_attributes["Col"].data; deep = {i for f in o.data.polygons if f.material_index == k for i in f.vertices}
    assert k >= 0 and deep, "nothing was cut"
    front = min(o.data.vertices[i].co.y for i in deep); far = max(o.data.vertices[i].co.y for i in deep)
    for i in deep: t = min(1, (o.data.vertices[i].co.y - front) / (far - front) * 1.35) ** .7; c[i].color = (*[a * (1 - t) + b * t for a, b in zip(WET, DEEP)], 1)

def imp():
    base, dark = (.36, .13, .06), (.09, .03, .025)
    sk = mat("skin", base, vcol=True); bone = mat("bone", (.75, .66, .48), .5)
    eye = mat("eye", (1, .55, .05), emit=6)
    b = flesh([ball((0, 0, 1.28), .3, (1.15, .75, 1.05)), ball((0, .03, .95), .22, (1, .75, 1)),
               ball((.27, 0, 1.45), .15), ball((-.27, 0, 1.45), .15), tube((0, 0, 1.45), (0, -.12, 1.65), .13, .11)], sk, base, dark, seed=1)
    spikes = []
    for s in (1, -1):
        for a, l in ((0, .26), (.13, .2), (-.12, .2)):
            spikes.append(horn([(s * (.3 + a * .3), a, 1.53), (s * (.4 + a * .3), a * 1.3, 1.53 + l * .7), (s * (.41 + a * .3), a * 1.4, 1.53 + l)], .045, bone))
    for i in range(4): spikes.append(horn([(0, .2, 1.05 + i * .14), (0, .36, 1.12 + i * .14)], .035, bone))
    body = limb("Body", (0, 0, .95), [b] + spikes)
    h = flesh([ball((0, -.17, 1.76), .19, (.95, 1, 1.05)), ball((0, -.31, 1.68), .11, (1.1, .9, .7)),
               tube((.14, -.15, 1.8), (.33, -.08, 1.92), .06, .01), tube((-.14, -.15, 1.8), (-.33, -.08, 1.92), .06, .01)], sk, base, dark, voxel=.025, faces=900, rough=.015, seed=2)
    bits = [h]
    for s in (1, -1):
        bits.append(join([ball((s * .08, -.335, 1.8), .034, (1.3, .6, .75), sub=2)], eye))
        bits.append(horn([(s * .09, -.2, 1.91), (s * .16, -.24, 2.03), (s * .14, -.31, 2.12)], .04, bone))
    for i in range(6): bits.append(horn([(-.075 + i * .03, -.4, 1.69), (-.075 + i * .03, -.415, 1.63)], .013, bone))
    limb("Head", (0, -.08, 1.62), bits, body)
    for s, n in ((1, "ArmL"), (-1, "ArmR")):
        f = lambda p: p if s == 1 else mx(p)
        a = flesh([tube(f((.33, 0, 1.44)), f((.5, .06, 1.1)), .1, .075), ball(f((.5, .06, 1.1)), .085),
                   tube(f((.5, .06, 1.1)), f((.52, -.16, .78)), .085, .06), ball(f((.52, -.18, .74)), .09)], sk, base, dark, voxel=.025, faces=700, rough=.015, seed=3)
        cl = [horn([f((.46 + i * .055, -.2, .7)), f((.46 + i * .055, -.28, .6)), f((.46 + i * .055, -.27, .5))], .026, bone) for i in range(3)]
        limb(n, f((.33, 0, 1.44)), [a] + cl, body)
    for s, n in ((1, "LegL"), (-1, "LegR")):
        f = lambda p: p if s == 1 else mx(p)
        l = flesh([tube(f((.14, 0, .95)), f((.2, -.12, .52)), .14, .09), ball(f((.2, -.12, .52)), .095),
                   tube(f((.2, -.12, .52)), f((.2, .06, .14)), .085, .055), ball(f((.2, -.03, .07)), .09, (1, 1.7, .7))], sk, base, dark, voxel=.03, faces=700, rough=.015, seed=4)
        cl = [horn([f((.15 + i * .05, -.15, .06)), f((.15 + i * .05, -.25, .015))], .024, bone) for i in range(3)]
        limb(n, f((.14, 0, .95)), [l] + cl)

def gazer():
    base, dark = (.2, .1, .3), (.035, .02, .07)
    sk = mat("skin", base, vcol=True); bone = mat("bone", (.7, .62, .5), .5)
    white = mat("sclera", (.85, .75, .45), .25); iris = mat("eye", (.1, 1, .35), emit=5)
    dk = mat("pupil", (.01, .01, .01), .2); gum = mat("maw", (1, 1, 1), .62, vcol=True)
    c = (0, 0, 1.6)
    b = flesh([ball(c, .62, sub=4), ball((0, -.34, 1.98), .3, (1.35, .8, .5)), ball((.42, .1, 1.35), .28), ball((-.42, .1, 1.35), .28)], sk, base, dark, voxel=.045, faces=2200, rough=.05, seed=5)
    carve(b, (0, -.5, 1.29), (.41, .5, .17), gum)
    bits = [b, join([ball((0, -.44, 1.72), .27)], white), join([ball((0, -.66, 1.72), .12, (1, .55, 1))], iris),
            join([ball((0, -.715, 1.72), .06, (.45, .5, 1.3), sub=2)], dk)]
    for s in (1, -1):
        bits.append(horn([(s * .4, 0, 2.0), (s * .66, -.05, 2.2), (s * .72, -.18, 2.44), (s * .62, -.32, 2.6)], .1, bone))
        bits.append(horn([(s * .58, .1, 1.7), (s * .86, .12, 1.78)], .07, bone))
    for i in range(7):
        x = -.27 + i * .09
        bits.append(horn([(x, -.62 + abs(x) * .45, 1.42), (x, -.68 + abs(x) * .45, 1.28)], .032, bone))
    body = limb("Body", c, bits)
    j = flesh([ball((0, -.3, 1.1), .3, (1.35, .95, .5)), ball((0, -.05, 1.12), .3, (1.3, 1, .6))], sk, base, dark, voxel=.035, faces=800, rough=.03, seed=6)
    for v in j.data.vertices:              # its upper side is the floor of the mouth
        t = max(0, min(1, (v.co.z - 1.14) / .06)) * max(0, min(1, (v.co.y + .56) / .08)); d = j.data.color_attributes["Col"].data[v.index]; d.color = (*[a * (1 - t) + b * t for a, b in zip(d.color, WET)], 1)
    te = [horn([(-.25 + i * .1, -.5 + abs(-.25 + i * .1) * .4, 1.18), (-.25 + i * .1, -.55 + abs(-.25 + i * .1) * .4, 1.34)], .034, bone) for i in range(6)]
    limb("Jaw", (0, .1, 1.2), [j] + te, body)
    for i, x in enumerate((-.3, 0, .3)):
        t = flesh([tube((x, .15, 1.15), (x * 1.3, .2, .8), .09, .06), tube((x * 1.3, .2, .8), (x * 1.2, .08, .45), .06, .015)], sk, base, dark, voxel=.03, faces=260, rough=.015, seed=7 + i)
        limb("Tail%d" % i, (x, .15, 1.15), [t], body)

def brute():
    base, dark = (.33, .2, .18), (.1, .04, .04)
    fur, furd = (.09, .055, .045), (.025, .015, .015)
    sk = mat("skin", base, vcol=True); fm = mat("fur", fur, .95, vcol=True); bone = mat("bone", (.6, .52, .4), .5)
    iron = mat("iron", (.13, .13, .15), .4, .9); eye = mat("eye", (1, .08, .02), emit=8); hot = mat("rune", (1, .2, .02), emit=5)
    b = flesh([ball((0, 0, 1.85), .52, (1.2, .8, .95)), ball((0, -.04, 1.38), .38, (1.1, .85, 1)), ball((.52, 0, 2.1), .27), ball((-.52, 0, 2.1), .27),
               ball((.22, -.3, 1.95), .24, (1.1, .6, .85)), ball((-.22, -.3, 1.95), .24, (1.1, .6, .85)), ball((0, .15, 2.2), .33, (1.2, .9, .8))], sk, base, dark, voxel=.05, faces=2200, rough=.04, seed=11)
    belt = join([tube((0, -.02, 1.08), (0, -.02, 1.22), .4, .42, 14)], iron)
    runes = [join([tube((x + .07, -.5 + abs(x) * .1, 2.0), (x - .05, -.47 + abs(x) * .1, 1.62), .012, .026, 5)], hot) for x in (-.15, 0, .15)]
    mane = tufts(b, fm, fur, furd, 520, .27, lambda p: p.z > 1.95 and (p.y > .02 or p.z > 2.28) and abs(p.x) < .72, 3)
    body = limb("Body", (0, 0, 1.15), [b, belt, mane] + runes)
    h = flesh([ball((0, -.32, 2.4), .23, (1, 1.05, 1)), ball((0, -.54, 2.29), .15, (1.05, 1, .8)), ball((0, -.4, 2.5), .17, (1.3, .8, .5))], sk, base, dark, voxel=.03, faces=1100, rough=.02, seed=12)
    bits = [h]
    for s in (1, -1):
        bits.append(join([ball((s * .1, -.545, 2.42), .035, (1.2, .6, .7), sub=2)], eye))
        bits.append(horn([(s * .17, -.28, 2.52), (s * .42, -.27, 2.6), (s * .56, -.36, 2.8), (s * .5, -.5, 3.0)], .1, bone))
        bits.append(horn([(s * .09, -.63, 2.22), (s * .11, -.7, 2.36)], .026, bone))
    limb("Head", (0, -.15, 2.3), bits, body)
    for s, n in ((1, "ArmL"), (-1, "ArmR")):
        f = lambda p: p if s == 1 else mx(p)
        a = flesh([tube(f((.62, 0, 2.1)), f((.84, .05, 1.6)), .21, .15), ball(f((.84, .05, 1.6)), .17),
                   tube(f((.84, .05, 1.6)), f((.86, -.22, 1.12)), .18, .13), ball(f((.86, -.25, 1.03)), .19)], sk, base, dark, voxel=.04, faces=900, rough=.025, seed=13)
        cuff = join([tube(f((.852, -.09, 1.36)), f((.86, -.21, 1.15)), .2, .185, 12)], iron)
        cl = [horn([f((.76 + i * .1, -.34, .95)), f((.76 + i * .1, -.42, .8)), f((.76 + i * .1, -.38, .68))], .042, bone) for i in range(3)]
        sp = [horn([f((.56 + i * .13, 0, 2.26 - i * .04)), f((.62 + i * .17, 0, 2.52 - i * .08))], .06, iron) for i in range(2)]
        limb(n, f((.6, 0, 2.1)), [a, cuff] + cl + sp, body)
    for s, n in ((1, "LegL"), (-1, "LegR")):
        f = lambda p: p if s == 1 else mx(p)
        l = flesh([tube(f((.24, 0, 1.15)), f((.31, -.16, .68)), .26, .17), ball(f((.31, -.16, .68)), .18),
                   tube(f((.31, -.16, .68)), f((.31, .12, .32)), .15, .09), tube(f((.31, .12, .32)), f((.31, .0, .12)), .1, .12)], fm, fur, furd, voxel=.04, faces=900, rough=.05, seed=14)
        hoof = join([tube(f((.31, -.05, 0)), f((.31, -.02, .17)), .18, .12, 10)], bone)
        limb(n, f((.24, 0, 1.15)), [l, hoof, tufts(l, fm, fur, furd, 420, .17, lambda p: p.z > .2, 5)])

def titan():
    """The brute rebuilt ten metres tall: half of it is machine. Same joints, so it moves the same way."""
    base, dark = (.33, .2, .18), (.1, .04, .04)
    fur, furd = (.09, .055, .045), (.025, .015, .015)
    sk = mat("skin", base, vcol=True); fm = mat("fur", fur, .95, vcol=True); bone = mat("bone", (.6, .52, .4), .5)
    steel = mat("steel", (.13, .14, .165), .5, .3); iron = mat("iron", (.04, .04, .05), .55, .3); brass = mat("brass", (.26, .13, .035), .5, .3)
    hose = mat("hose", (.035, .035, .04), .8); eye = mat("eye", (1, .08, .02), emit=5); core = mat("core", (.03, .45, 1), emit=2.2); warn = mat("warn", (.42, .2, .015), .7)
    def ring(p, axis, r, w, m, v=16):
        a = Vector(axis).normalized() * w / 2; p = Vector(p); return join([tube(p - a, p + a, r, r, v)], m)
    def plate(p, size, m, rot=(0, 0, 0), bevel=.03):
        bpy.ops.mesh.primitive_cube_add(size=1, location=p, rotation=rot); o = bpy.context.object; o.scale = size
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 1; bpy.ops.object.modifier_apply(modifier="b"); return join([o], m)
    def pipe(points, r, m): return join([tube(points[i], points[i + 1], r, r, 8) for i in range(len(points) - 1)] + [ball(p, r, sub=1) for p in points[1:-1]], m)
    def bolts(points, r=.028): return join([ball(p, r, sub=1) for p in points], brass)
    def piston(a, b, r=.045):
        a, b = Vector(a), Vector(b); m = a.lerp(b, .55); return [join([tube(a, m, r, r, 10)], iron), join([tube(m, b, r * .55, r * .55, 8)], steel), join([ball(a, r * 1.25, sub=1), ball(b, r * 1.1, sub=1)], brass)]
    # The trunk: flesh on the left, armour over the chest and the right side, a reactor in the middle.
    b = flesh([ball((0, 0, 1.85), .52, (1.2, .8, .95)), ball((0, -.04, 1.38), .38, (1.1, .85, 1)), ball((.52, 0, 2.1), .27), ball((-.52, 0, 2.1), .27),
               ball((.22, -.3, 1.95), .24, (1.1, .6, .85)), ball((0, .15, 2.2), .33, (1.2, .9, .8))], sk, base, dark, voxel=.05, faces=2000, rough=.04, seed=11)
    bits = [b, join([tube((0, -.02, 1.02), (0, -.02, 1.24), .42, .45, 14)], iron), plate((0, -.44, 1.13), (.26, .1, .2), warn)]
    bits += [plate((-.27, -.39, 1.98), (.46, .2, .42), steel, (.12, 0, .25), .05), plate((.33, -.42, 2.14), (.3, .1, .16), steel, (.15, 0, -.3)),
             plate((-.33, -.36, 1.56), (.34, .16, .2), steel, (-.12, 0, .3)), plate((-.3, -.35, 1.36), (.32, .16, .14), iron, (-.15, 0, .3))]
    bits += [ring((0, -.47, 1.8), (0, 1, .1), .2, .16, iron), ring((0, -.54, 1.8), (0, 1, .1), .165, .06, brass), ring((0, -.56, 1.8), (0, 1, .1), .125, .06, core)]
    bits += [plate((math.cos(a) * .165, -.585, 1.8 + math.sin(a) * .165), (.04, .05, .09), steel, (0, -a + math.pi / 2, 0), .008) for a in [i * math.pi / 3 for i in range(6)]]
    bits += [bolts([(-.45, -.45, 2.13), (-.12, -.53, 2.13), (-.45, -.47, 1.84), (-.44, -.42, 1.6), (.24, -.5, 2.17), (.42, -.44, 2.17)])]
    for s in (1, -1):                            # hoses from the heart, and chimneys on the back
        bits.append(pipe([(s * .17, -.5, 1.72), (s * .34, -.5, 1.52), (s * .42, -.3, 1.32), (s * .36, 0, 1.16)], .035, hose))
        bits += [join([tube((s * .24, .38, 1.9), (s * .3, .5, 2.75), .11, .09, 12)], iron), ring((s * .3, .5, 2.72), (.06 * s, .12, .85), .12, .1, brass), ring((s * .301, .503, 2.775), (.06 * s, .12, .85), .075, .02, eye)]
    bits += [ring((0, .44 - abs(i - 2) * .04, 1.3 + i * .2), (0, .25, 1), .12, .1, steel if i % 2 else iron, 10) for i in range(5)]
    bits.append(tufts(b, fm, fur, furd, 380, .27, lambda p: p.z > 1.95 and p.y > .05 and p.x > -.1, 3))
    body = limb("Body", (0, 0, 1.15), bits)
    # The head: one eye is a lens in a steel half of the face.
    h = flesh([ball((0, -.32, 2.4), .23, (1, 1.05, 1)), ball((0, -.54, 2.29), .15, (1.05, 1, .8)), ball((0, -.4, 2.5), .17, (1.3, .8, .5))], sk, base, dark, voxel=.03, faces=1100, rough=.02, seed=12)
    bits = [h, join([ball((.1, -.545, 2.42), .035, (1.2, .6, .7), sub=2)], eye), plate((-.14, -.44, 2.46), (.24, .3, .3), steel, (.1, 0, .15), .06),
            ring((-.125, -.6, 2.44), (.12, 1, 0), .085, .1, iron), ring((-.13, -.65, 2.44), (.12, 1, 0), .058, .03, eye), plate((0, -.56, 2.17), (.3, .26, .1), iron, (.1, 0, 0), .03),
            bolts([(-.23, -.57, 2.57), (-.05, -.6, 2.57), (-.24, -.52, 2.33)], .02), pipe([(-.22, -.4, 2.3), (-.32, -.25, 2.2), (-.25, .02, 2.12)], .03, hose)]
    bits.append(horn([(.17, -.28, 2.52), (.42, -.27, 2.6), (.56, -.36, 2.8), (.5, -.5, 3.0)], .1, bone))
    bits += [horn([(-.17, -.28, 2.52), (-.42, -.27, 2.6), (-.56, -.36, 2.8), (-.5, -.5, 3.0)], .1, steel), ring((-.4, -.27, 2.595), (-1, 0, .3), .085, .07, brass)]
    bits += [horn([(s * .09, -.66, 2.2), (s * .11, -.73, 2.36)], .026, bone if s > 0 else steel) for s in (1, -1)]
    limb("Head", (0, -.15, 2.3), bits, body)
    # Left arm: flesh in braces. Right arm: all machine, with a pincer.
    a = flesh([tube((.62, 0, 2.1), (.84, .05, 1.6), .21, .15), ball((.84, .05, 1.6), .17), tube((.84, .05, 1.6), (.86, -.22, 1.12), .18, .13), ball((.86, -.25, 1.03), .19)], sk, base, dark, voxel=.04, faces=900, rough=.025, seed=13)
    bits = [a, join([tube((.852, -.09, 1.36), (.86, -.21, 1.15), .2, .185, 12)], steel), ring((.73, .025, 1.85), (.22, .05, -.5), .205, .1, iron), plate((.66, 0, 2.3), (.4, .42, .12), steel, (0, .35, 0), .04)]
    bits += piston((.95, .12, 1.78), (1.0, -.02, 1.38)) + [horn([(.76 + i * .1, -.34, .95), (.76 + i * .1, -.42, .8), (.76 + i * .1, -.38, .68)], .042, bone) for i in range(3)] + [bolts([(.55, -.2, 2.37), (.78, -.2, 2.28)])]
    limb("ArmL", (.6, 0, 2.1), bits, body)
    bits = [join([ball((-.6, 0, 2.1), .25, sub=2)], iron), plate((-.68, 0, 2.3), (.5, .54, .16), steel, (0, -.35, 0), .05), plate((-.86, 0, 2.14), (.12, .5, .28), warn, (0, -.2, 0), .03),
            join([tube((-.64, 0, 2.05), (-.84, .05, 1.62), .12, .1, 10)], steel), join([tube((-1.0, .05, 1.6), (-.68, .05, 1.6), .15, .15, 14)], brass), join([tube((-.85, .02, 1.56), (-.86, -.2, 1.16), .17, .21, 12)], iron),
            plate((-.86, -.22, 1.36), (.3, .12, .36), steel, (.45, 0, 0), .04), ring((-.86, -.21, 1.13), (0, -.5, -1), .225, .08, brass), ring((-.86, -.08, 1.42), (0, -.5, -1), .2, .05, core)]
    bits += piston((-.52, -.12, 1.98), (-.74, -.12, 1.62)) + piston((-.98, .12, 1.95), (-1.0, .02, 1.45)) + [pipe([(-.6, .2, 2.0), (-.76, .28, 1.75), (-.84, .2, 1.45)], .03, hose)]
    for x, y in ((-.72, -.3), (-1.0, -.3), (-.86, -.08)):      # three steel fingers
        out = Vector((x + .86, y + .22, 0)).normalized(); p = Vector((x, y, 1.08)); k = p + out * .1 + Vector((0, -.05, -.2)); t = k - out * .13 + Vector((0, -.04, -.24))
        bits += [join([tube(p, k, .06, .055, 8), tube(k, t, .055, .012, 8)], steel), join([ball(k, .065, sub=1)], brass)]
    limb("ArmR", (-.6, 0, 2.1), bits, body)
    # Left leg: fur with a brace. Right leg: a strut, two pistons and a steel hoof.
    l = flesh([tube((.24, 0, 1.15), (.31, -.16, .68), .26, .17), ball((.31, -.16, .68), .18), tube((.31, -.16, .68), (.31, .12, .32), .15, .09), tube((.31, .12, .32), (.31, .0, .12), .1, .12)], fm, fur, furd, voxel=.04, faces=900, rough=.05, seed=14)
    limb("LegL", (.24, 0, 1.15), [l, tufts(l, fm, fur, furd, 380, .17, lambda p: p.z > .2, 5), join([tube((.31, -.05, 0), (.31, -.02, .17), .18, .12, 10)], bone), plate((.31, -.33, .7), (.26, .1, .26), steel, (.15, 0, 0), .04), ring((.31, .02, .44), (0, .28, -.36), .14, .1, iron)])
    bits = [join([ball((-.24, 0, 1.12), .22, sub=2)], iron), join([tube((-.24, 0, 1.12), (-.31, -.16, .68), .16, .12, 12)], steel), plate((-.3, -.18, .95), (.34, .14, .36), steel, (-.35, 0, 0), .05),
            join([tube((-.47, -.16, .68), (-.15, -.16, .68), .13, .13, 14)], brass), join([tube((-.31, -.16, .68), (-.31, .12, .3), .1, .08, 10)], iron), join([ball((-.31, .12, .3), .1, sub=2)], brass),
            join([tube((-.31, .12, .3), (-.31, 0, .14), .08, .1, 10)], steel), join([tube((-.31, -.05, 0), (-.31, -.02, .18), .22, .14, 8)], iron), plate((-.31, -.2, .08), (.26, .16, .12), steel, (0, 0, 0), .03), ring((-.31, -.3, .68), (0, 1, 0), .06, .05, core)]
    bits += piston((-.2, .14, 1.02), (-.24, .16, .36)) + piston((-.44, .1, .95), (-.4, .17, .36))
    limb("LegR", (-.24, 0, 1.15), bits)

def hound():
    """Skinless four-legged runner. Legs are named so the game can gallop them."""
    base, dark = (.42, .07, .05), (.1, .02, .02)
    sk = mat("skin", base, vcol=True); bone = mat("bone", (.75, .66, .5), .5); eye = mat("eye", (1, .8, .1), emit=7)
    b = flesh([ball((0, -.35, .95), .3, (.9, 1.15, 1)), ball((0, .1, .95), .22, (.85, 1.5, .9)), ball((0, .5, .9), .24, (.9, 1.1, 1)), tube((0, -.55, 1.05), (0, -.85, 1.25), .17, .13)], sk, base, dark, voxel=.035, faces=1500, rough=.03, seed=31)
    sp = [horn([(0, -.45 + i * .2, 1.2 - abs(i - 1) * .02), (0, -.35 + i * .2, 1.45 - i * .03)], .045, bone) for i in range(6)]
    tail = horn([(0, .7, .95), (0, .95, 1.1), (0, 1.15, 1.4), (0, 1.2, 1.65)], .06, bone)
    body = limb("Body", (0, 0, .95), [b, tail] + sp)
    h = flesh([ball((0, -.98, 1.32), .17, (.9, 1.1, .95)), tube((0, -1.05, 1.32), (0, -1.42, 1.24), .13, .08)], sk, base, dark, voxel=.025, faces=800, rough=.015, seed=32)
    hb = [h] + [join([ball((s * .1, -1.1, 1.4), .032, sub=2)], eye) for s in (1, -1)] + [horn([(s * .1, -.92, 1.44), (s * .2, -.75, 1.66)], .045, bone) for s in (1, -1)]
    hb += [horn([(s * .055, -1.2 - i * .06, 1.22), (s * .06, -1.22 - i * .06, 1.12)], .016, bone) for s in (1, -1) for i in range(4)]
    head = limb("Head", (0, -.85, 1.25), hb, body)
    limb("Jaw", (0, -1.0, 1.2), [flesh([tube((0, -1.0, 1.17), (0, -1.36, 1.08), .09, .06)], sk, base, dark, voxel=.025, faces=250, rough=.01, seed=33)], head)
    for n, x, y in (("LegL", .19, -.42), ("LegR", -.19, -.42), ("ArmL", .19, .52), ("ArmR", -.19, .52)):
        k = -.1 if y < 0 else .14
        l = flesh([tube((x, y, .92), (x * 1.2, y + k, .5), .12, .07), tube((x * 1.2, y + k, .5), (x * 1.2, y - .02, .1), .065, .045), ball((x * 1.2, y - .07, .06), .075, (1, 1.5, .7))], sk, base, dark, voxel=.028, faces=420, rough=.015, seed=34)
        limb(n, (x, y, .92), [l] + [horn([(x * 1.2 + i * .035, y - .14, .05), (x * 1.2 + i * .035, y - .22, .01)], .018, bone) for i in (-1, 0, 1)])

def wraith():
    """A hooded shroud with nothing inside but a voice."""
    base, dark = (.16, .2, .26), (.02, .025, .04)
    sk = mat("skin", base, .95, vcol=True); bone = mat("bone", (.7, .72, .68), .5); eye = mat("eye", (.5, .9, 1), emit=8); void = mat("void", (.005, .005, .01), 1)
    b = flesh([ball((0, 0, 1.75), .34, (1.25, .8, 1)), ball((0, .05, 1.3), .34, (1.05, .8, 1.3)), tube((0, .05, 1.3), (0, .25, .35), .42, .3)]
              + [tube((math.cos(a) * .3, .2 + math.sin(a) * .22, .6), (math.cos(a) * .42, .35 + math.sin(a) * .3, .05 + .12 * (i % 3)), .15, .02) for i, a in enumerate([j * math.tau / 7 for j in range(7)])], sk, base, dark, voxel=.04, faces=1700, rough=.045, seed=41)
    ribs = [horn([(s * .05, -.27, 1.72 - i * .12), (s * .2, -.29, 1.68 - i * .12), (s * .29, -.2, 1.7 - i * .12)], .025, bone) for s in (1, -1) for i in range(3)]
    body = limb("Body", (0, 0, 1.4), [b] + ribs)
    h = flesh([ball((0, 0, 2.2), .27, (1, 1.1, 1.15)), tube((0, .1, 2.35), (0, .38, 2.62), .16, .02)], sk, base, dark, voxel=.03, faces=800, rough=.025, seed=42)
    limb("Head", (0, 0, 1.98), [h, join([ball((0, -.17, 2.17), .19, (.95, .75, 1.15))], void)] + [join([ball((s * .075, -.315, 2.22), .03, (1.5, .6, .7), sub=2)], eye) for s in (1, -1)], body)
    for s, n in ((1, "ArmL"), (-1, "ArmR")):
        f = lambda p: p if s == 1 else mx(p)
        a = flesh([tube(f((.36, 0, 1.85)), f((.58, -.2, 1.45)), .13, .13), tube(f((.58, -.2, 1.45)), f((.6, -.55, 1.38)), .13, .17)], sk, base, dark, voxel=.03, faces=450, rough=.03, seed=43)
        limb(n, f((.36, 0, 1.85)), [a] + [horn([f((.52 + i * .05, -.6, 1.38)), f((.5 + i * .06, -.82, 1.4 - abs(i - 1.5) * .02)), f((.5 + i * .065, -.98, 1.28))], .02, bone) for i in range(4)], body)

def boss():
    """Legion, the Large Language Monster: a towering body covered in talking mouths."""
    base, dark = (.17, .05, .07), (.03, .01, .02)
    sk = mat("skin", base, vcol=True); bone = mat("bone", (.62, .54, .42), .5); iron = mat("iron", (.1, .1, .12), .4, .9)
    eye = mat("eye", (.2, .7, 1), emit=7); gum = mat("maw", (1, 1, 1), .62, vcol=True); hot = mat("rune", (.2, .6, 1), emit=4)
    b = flesh([ball((0, 0, 3.3), .95, (1.25, .8, .9)), ball((0, .05, 2.3), .7, (1.05, .85, 1.2)), ball((0, .1, 1.3), .75, (1.2, 1, 1.1)),
               ball((0, .1, .45), 1.05, (1.35, 1.15, .55)), ball((.95, 0, 3.75), .45), ball((-.95, 0, 3.75), .45), tube((0, -.05, 3.8), (0, -.2, 4.4), .4, .3)]
              + [tube((math.cos(a) * .7, math.sin(a) * .6 + .1, .5), (math.cos(a) * 1.9, math.sin(a) * 1.5 + .1, .05), .3, .06) for a in [i * math.tau / 9 for i in range(9)]],
              sk, base, dark, voxel=.08, faces=3600, rough=.07, seed=21)
    bits = [b]
    from mathutils.bvhtree import BVHTree
    hide = BVHTree.FromPolygons([v.co.copy() for v in b.data.vertices], [tuple(f.vertices) for f in b.data.polygons]); mouths = []
    def skin(x, z, y):
        """How far forward the body comes there; no farther back than y, round the side."""
        hits = [h[0].y for h in (hide.ray_cast(Vector((x + dx, -4, z + dz)), Vector((0, 1, 0))) for dx, dz in ((0, 0), (.05, 0), (-.05, 0), (0, .05), (0, -.05))) if h[0]]
        hits = [min(h, y) for h in hits] + [y] * (5 - len(hits)); return sum(hits) / 5
    def mouth(x, y, z, w, teeth):
        """Lips that grow out of the skin round a hollow, and two rows of teeth. The shape "open" parts the lips: their outer edge stays where it is."""
        around, lip, down = 40, 9, 7
        middle = skin(x, z, y + 1); back = middle + w * .75
        def shape(gape):
            out = []
            for i in range(lip + down + 1):
                for j in range(around):
                    a = math.tau * j / around; c, d = math.cos(a), math.sin(a); wave = 1 + .05 * noise.noise(Vector((c * 2.3 + x * 9, d * 2.3, z * 5)))
                    ox, oz, ix, iz = w * 1.3 * c * wave, w * .86 * d * wave, w * .92 * c, w * gape * d
                    if i <= lip:
                        t = i / lip; px, pz = ox + (ix - ox) * t, oz + (iz - oz) * t; fold = 1 + .16 * math.sin(a * 11 + x * 5) * math.sin(t * math.pi)
                        py = skin(x + px, z + pz, back) + w * (.1 * (1 - t) ** 2 - .25 * math.sin(min(1, t * 1.15) * math.pi) ** .6 * fold)
                    else:
                        t = (i - lip) / down; k = 1 - .82 * t ** 2; px, pz = ix * k, iz * k
                        py = (skin(x + ix, z + iz, back) + w * .05) * (1 - t) + (middle + w * .95) * t
                    out.append(Vector((px, py - y, pz)))
            return out + [Vector((0, middle - y + w, 0))]
        shut, wide = shape(.16), shape(.5); n = lip + down
        faces = [(i * around + j, i * around + (j + 1) % around, (i + 1) * around + (j + 1) % around, (i + 1) * around + j) for i in range(n) for j in range(around)] + [(n * around + j, n * around + (j + 1) % around, (n + 1) * around) for j in range(around)]
        me = bpy.data.meshes.new("lips"); me.from_pydata([v * 1 for v in shut], [], faces); me.update()
        if sum(f.normal.y for f in me.polygons[around * 5:around * 6]) > 0: me.flip_normals()
        c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for k in range(len(shut)):
            i = min(k // around, n); t = min(1, i / lip); u = max(0, (i - lip) / down) ** .6
            tone = [p * (1 - t) ** 1.5 + q * (1 - (1 - t) ** 1.5) for p, q in zip([v * .8 for v in base], WET)]; c.data[k].color = (*[p * (1 - u) + q * u for p, q in zip(tone, DEEP)], 1)
        o = bpy.data.objects.new("lips", me); bpy.context.collection.objects.link(o); o.location = (x, y, z); me.materials.append(gum); uv = me.uv_layers.new().data; [setattr(uv[l.index], "uv", (me.vertices[l.vertex_index].co.x, me.vertices[l.vertex_index].co.z)) for l in me.loops]; only(o); bpy.ops.object.shade_smooth()
        o.shape_key_add(name="Basis"); key = o.shape_key_add(name="open")
        for k, v in enumerate(wide): key.data[k].co = v
        carve(b, (x, middle + w * .1, z), (w * 1.04, w * 1.2, w * .62), gum)
        rows = [[], []]
        for i in range(teeth):
            for row, s, long, shift in ((0, 1, .42, 0), (1, -1, .36, .5)):
                u = (i + shift - (teeth - 1) / 2) * 1.72 / teeth
                if abs(u) > .84: continue
                tx, tz = x + u * w, z + s * w * (.16 * math.sqrt(1 - u * u) + .07); ty = skin(tx, tz, back) + w * .02; l = w * long * (1 - .45 * u * u) * (.88 + .24 * noise.random())
                rows[row].append(horn([(tx, ty, tz + s * w * .03), (tx, ty - w * .14, tz - s * l * .5), (tx, ty - w * .06, tz - s * l)], w * (.105 if row == 0 else .09), bone))
        mouths.append(((x, y, z), o, *rows))
    mouth(0, -.72, 3.2, .5, 7); mouth(.34, -.55, 2.3, .26, 5); mouth(-.33, -.6, 1.75, .3, 5); mouth(.26, -.85, .95, .32, 5)
    for x, y, z in ((-.5, -.62, 2.55), (.62, -.6, 1.6), (-.2, -.72, 1.2), (.78, -.55, 3.0), (-.85, -.55, 2.95)):
        bits.append(join([ball((x, y, z), .1, (1, .6, 1), sub=2)], eye))
    for s in (1, -1):
        for i in range(3): bits.append(horn([(s * (.75 + i * .25), .1, 4.0 - i * .08), (s * (.95 + i * .35), .15, 4.75 - i * .25)], .12, iron))
    body = limb("Body", (0, 0, .6), bits)
    bpy.context.view_layer.update()
    for i, (at, lips, upper, lower) in enumerate(mouths):
        lips.name = lips.data.name = "Lips%d" % i; lips.parent = body; lips.matrix_parent_inverse = body.matrix_world.inverted()
        for name, pieces in (("Upper", upper), ("Lower", lower)): limb(name + str(i), at, pieces, body)
    h = flesh([ball((0, -.35, 4.75), .42, (1, 1.05, 1.1)), ball((0, -.6, 4.5), .27, (1.1, 1, .8))], sk, base, dark, voxel=.05, faces=1200, rough=.035, seed=22)
    hb = [h]
    for x, z in ((0, 5.0), (.2, 4.78), (-.2, 4.78)): hb.append(join([ball((x, -.76, z), .075, (1.2, .6, .8), sub=2)], eye))
    for i in range(7):
        a = math.pi * (i / 6); hb.append(horn([(math.cos(a) * .36, -.3, 4.85 + math.sin(a) * .3), (math.cos(a) * .7, -.3, 5.0 + math.sin(a) * .75), (math.cos(a) * .72, -.45, 5.15 + math.sin(a) * 1.05)], .09, bone))
    limb("Head", (0, -.15, 4.3), hb, body)
    j = flesh([ball((0, -.55, 4.28), .26, (1.05, 1, .5))], sk, base, dark, voxel=.05, faces=400, rough=.02, seed=23)
    limb("Jaw", (0, -.3, 4.35), [j] + [horn([(-.18 + i * .09, -.76, 4.33), (-.18 + i * .09, -.8, 4.47)], .03, bone) for i in range(5)], bpy.data.objects["Head"])
    for s, n in ((1, "ArmL"), (-1, "ArmR")):
        f = lambda p: p if s == 1 else mx(p)
        a = flesh([tube(f((1.1, 0, 3.7)), f((1.75, .1, 2.6)), .34, .22), ball(f((1.75, .1, 2.6)), .27), tube(f((1.75, .1, 2.6)), f((1.8, -.7, 1.7)), .26, .17), ball(f((1.8, -.8, 1.6)), .28)], sk, base, dark, voxel=.06, faces=1300, rough=.04, seed=24)
        cl = [horn([f((1.6 + i * .13, -.92, 1.5)), f((1.58 + i * .15, -1.12, 1.2)), f((1.6 + i * .14, -1.05, .85))], .07, bone) for i in range(4)]
        limb(n, f((1.05, 0, 3.7)), [a, join([tube(f((1.785, -.4, 2.03)), f((1.8, -.62, 1.78)), .27, .25, 12)], iron)] + cl, body)

def reset():
    noise.seed_set(7)
    bpy.ops.wm.read_factory_settings(use_empty=True)

import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from keep_blend import keep
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name, fn in (("imp", imp), ("gazer", gazer), ("brute", brute), ("titan", titan), ("boss", boss), ("hound", hound), ("wraith", wraith)):
    if ONLY and name not in ONLY: continue
    reset(); fn()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_apply=False)
    keep(name)
    print("DEMON", name, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), [o.name for o in bpy.data.objects])
