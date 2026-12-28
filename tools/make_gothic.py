"""Models the gothic growths of demon-held streets and exports them as assets/kits/gothic/*.glb.
Run: blender -b --factory-startup -P tools/make_gothic.py"""
import bpy, math, os, random
from mathutils import Vector
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "kits", "gothic"); os.makedirs(OUT, exist_ok=True)

def mat(name, col, rough=.85, metal=0, emit=0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = emit
    return m
def done(o, m): o.data.materials.append(m); parts.append(o); return o
def tube(a, b, r1, r2, m, v=8):
    a, b = Vector(a), Vector(b); d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r1, radius2=r2, depth=d.length, location=(a + b) / 2, rotation=d.to_track_quat("Z", "Y").to_euler())
    return done(bpy.context.object, m)
def box(p, s, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=p, rotation=rot); o = bpy.context.object; o.scale = s; return done(o, m)
def ball(p, r, s, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=p, rotation=rot); o = bpy.context.object; o.scale = s; return done(o, m)
def spike(p, h, r, m): return tube(p, (p[0], p[1], p[2] + h), r, .01, m, 4)
def path(points, r, m, taper=False, v=7):
    n = len(points) - 1
    for i in range(n): tube(points[i], points[i + 1], r * (1 - i / n if taper else 1), max(.01, r * (1 - (i + 1) / n if taper else 1)), m, v)
def candle(p, h): tube(p, (p[0], p[1], p[2] + h), .07, .06, WAX, 7); ball((p[0], p[1], p[2] + h + .1), .07, (.7, .7, 1.6), FIRE)
def wing(side, root):
    x, y, z = root; tip = (x + side * 1.5, y + .5, z + 1.0); elbow = (x + side * .7, y + .35, z + 1.25)
    path([root, elbow, tip], .06, STONE)
    ends = [tip, (x + side * 1.25, y + .45, z - .1), (x + side * .8, y + .4, z - .45), (x + side * .15, y + .2, z - .4)]
    for e in ends[1:]: path([elbow, e], .035, STONE, True, 5)
    vs = [root, elbow] + ends; me = bpy.data.meshes.new("w"); me.from_pydata(vs, [], [(1, 2, 3), (1, 3, 4), (1, 4, 5), (1, 5, 0)]); me.update()
    o = bpy.data.objects.new("w", me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; k = o.modifiers.new("s", "SOLIDIFY"); k.thickness = .05; bpy.ops.object.modifier_apply(modifier="s"); done(o, STONE)

def arch():
    W, H = 5.7, 4.2
    for s in (-1, 1):
        box((s * W, 0, .35), (1.5, 1.5, .7), STONE)
        for dx, dy in ((-.35, -.35), (.35, -.35), (-.35, .35), (.35, .35)): tube((s * W + dx, dy, .7), (s * W + dx, dy, H), .2, .18, STONE)
        tube((s * W, 0, .7), (s * W, 0, H), .32, .3, DARK)
        box((s * W, 0, H + .15), (1.35, 1.35, .3), STONE); box((s * W, 0, H + .9), (.8, .8, 1.3), DARK); spike((s * W, 0, H + 1.5), 2.6, .5, STONE)
        for dx in (-.5, .5): spike((s * W + dx, 0, H + .3), 1.1, .16, STONE)
        # Each half is an arc centred on the far side: a true pointed arch.
        for r, off, m in ((.3, 0, STONE), (.13, -.45, DARK)):
            R = 2 * W * .8 + off; cx = s * (W - 2 * W * .8)
            top = math.acos(min(1, abs(cx) / R)); path([(cx + s * R * math.cos(a), 0, H + .2 + R * math.sin(a)) for a in [top * i / 7 for i in range(8)]], r, m)
        for i in range(1, 6):
            R = 2 * W * .8; a = math.acos(abs(cx) / R) * i / 6; p = Vector((cx + s * R * math.cos(a), 0, H + .2 + R * math.sin(a))); d = Vector((s * math.cos(a), 0, math.sin(a)))
            tube(p + d * .2, p + d * 1.0, .14, .01, STONE, 4)
    peak = H + .2 + math.sqrt((2 * W * .8) ** 2 - (W - 2 * W * .8) ** 2)
    ball((0, -.1, peak - .3), .6, (.85, .8, 1), BONE); box((0, -.35, peak - .85), (.6, .5, .3), BONE)
    for s in (-1, 1): ball((s * .22, -.52, peak - .28), .15, (1, .6, 1), GLOW); path([(s * .45, 0, peak), (s * 1.0, 0, peak + .35), (s * 1.15, -.1, peak + 1.0)], .2, BONE, True)
    for x, n in ((-2.6, 6), (2.2, 8), (-1.2, 4)):
        z = peak - abs(x) * .75 - .3
        for i in range(n):
            bpy.ops.mesh.primitive_torus_add(major_radius=.12, minor_radius=.035, major_segments=8, minor_segments=5, location=(x, 0, z - i * .2), rotation=(math.pi / 2, 0, (i % 2) * math.pi / 2)); done(bpy.context.object, IRON)
def gargoyle():
    box((0, 0, .2), (1.5, 1.5, .4), STONE); box((0, 0, .85), (1.1, 1.1, .95), DARK); box((0, 0, 1.4), (1.4, 1.4, .2), STONE)
    ball((0, .15, 2.05), .5, (.85, 1.0, 1.1), STONE, (.5, 0, 0)); ball((0, -.3, 2.65), .34, (.9, 1.1, .9), STONE); ball((0, -.62, 2.55), .2, (1, 1, .7), STONE)
    for s in (-1, 1):
        ball((s * .14, -.6, 2.72), .06, (1, 1, 1), GLOW); path([(s * .2, -.15, 2.85), (s * .45, 0, 3.15), (s * .42, -.2, 3.45)], .1, STONE, True)
        path([(s * .4, 0, 2.2), (s * .55, -.45, 1.9), (s * .35, -.6, 1.5)], .13, STONE); path([(s * .35, .3, 1.8), (s * .65, -.1, 1.95), (s * .5, -.25, 1.5)], .18, STONE)
        for k in (-.1, 0, .1): tube((s * .35 + k, -.62, 1.53), (s * .35 + k, -.85, 1.45), .05, .01, STONE, 4)
        wing(s, (s * .25, .3, 2.45))
def spire():
    z, w = 0, 2.6
    for h in (2.6, 2.4, 2.2):
        box((0, 0, z + .15), (w + .3, w + .3, .3), STONE); box((0, 0, z + h / 2), (w * .8, w * .8, h), DARK)
        for a in range(4):
            c, s = [(1, 1), (1, -1), (-1, 1), (-1, -1)][a]; tube((c * w * .42, s * w * .42, z), (c * w * .42, s * w * .42, z + h + .3), .2, .17, STONE, 6); spike((c * w * .42, s * w * .42, z + h + .3), 1.3, .24, STONE)
            r = a * math.pi / 2; p = Vector((math.sin(r), -math.cos(r), 0)) * w * .41
            box((p.x, p.y, z + h * .5), (.35, .06, h * .5), GLOW, (0, 0, r)); bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=.25, radius2=0, depth=.4, location=(p.x, p.y, z + h * .75 + .2), rotation=(0, 0, r + math.pi / 4)); done(bpy.context.object, GLOW)
        z += h; w *= .72
    spike((0, 0, z), 4.0, .95, STONE); box((0, 0, z + 3.7), (.8, .1, .1), IRON); box((0, 0, z + 3.7), (.1, .1, 1.2), IRON)
def candelabra():
    tube((0, 0, 0), (0, 0, .15), .5, .35, IRON); tube((0, 0, .1), (0, 0, 2.2), .07, .05, IRON); candle((0, 0, 2.2), .35)
    for i in range(3): ball((0, 0, .5 + i * .6), .12, (1, 1, .7), IRON)
    for i in range(6):
        a = i * math.tau / 6; r = .75 if i % 2 else .5; z = 1.55 if i % 2 else 1.85
        path([(0, 0, z - .35), (math.cos(a) * r * .7, math.sin(a) * r * .7, z - .4), (math.cos(a) * r, math.sin(a) * r, z)], .035, IRON); candle((math.cos(a) * r, math.sin(a) * r, z), .25 + .1 * (i % 3))
def tendrils():
    rng = random.Random(4)
    for i in range(6):
        a = i * math.tau / 6 + rng.random(); r = rng.uniform(.2, .9); h = rng.uniform(1.4, 3.4); b = rng.uniform(-1, 1)
        pts = [(math.cos(a + b * t) * r * (1 + t * .7), math.sin(a + b * t) * r * (1 + t * .7), -.2 + h * math.sin(t * 1.9) / .95) for t in [k / 7 for k in range(8)]]
        path(pts, rng.uniform(.18, .32), FLESH, True)
        for k in range(2, 6): ball(pts[k], .09, (1, 1, 1), GLOW)
    ball((0, 0, 0), 1.0, (1.2, 1.1, .35), FLESH)
def gibbet():
    path([(0, 0, 0), (0, 0, 4.2)], .13, WOOD); path([(-.3, 0, 4.0), (1.7, 0, 4.0)], .1, WOOD); path([(0, 0, 3.1), (.9, 0, 4.0)], .07, WOOD); box((0, 0, .1), (.8, .8, .2), STONE)
    path([(1.4, 0, 4.0), (1.4, 0, 3.4)], .03, IRON)
    for i in range(8):
        a = i * math.tau / 8; c, s = math.cos(a), math.sin(a); path([(1.4, 0, 3.4), (1.4 + c * .45, s * .45, 3.0), (1.4 + c * .45, s * .45, 1.9), (1.4, 0, 1.7)], .025, IRON, v=5)
    ball((1.4, -.05, 2.75), .2, (.85, .9, 1), BONE); path([(1.4, 0, 2.6), (1.4, 0, 2.0)], .07, BONE)
    for s in (-1, 1): ball((1.4 + s * .08, -.21, 2.77), .045, (1, 1, 1), GLOW)

for f in (arch, gargoyle, spire, candelabra, tendrils, gibbet):
    bpy.ops.wm.read_factory_settings(use_empty=True); parts = []
    STONE = mat("stone", (.13, .12, .15)); DARK = mat("dark", (.055, .05, .065)); BONE = mat("bone", (.6, .54, .42)); IRON = mat("iron", (.05, .05, .06), .5, .6)
    GLOW = mat("glow", (1, .12, .04), emit=5); FIRE = mat("fire", (1, .55, .12), emit=6); WAX = mat("wax", (.65, .58, .45)); FLESH = mat("flesh", (.22, .035, .05), .4); WOOD = mat("wood", (.1, .065, .045))
    f()
    bpy.ops.object.select_all(action="SELECT"); bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.join(); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.context.object.name = f.__name__
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{f.__name__}.glb", export_format="GLB", export_apply=True)
    print("GOTHIC", f.__name__, len(bpy.context.object.data.polygons), [round(x, 1) for x in bpy.context.object.dimensions])
