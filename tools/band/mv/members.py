"""Pictures of each member of the band playing: blender -b --factory-startup -P tools/band/mv/members.py -- <folder> <style> <seed> <who> <bar> ...     who: Lead Rhythm Bassist Keys Drummer"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + "/.."]; args = sys.argv[sys.argv.index("--") + 1:]; sys.argv = ["members"]
import bpy; bpy.ops.wm.read_factory_settings(use_empty=True)
import band; from looks import *; import compose
song = compose.compose(args[1], int(args[2]))[0]; who = args[3]; s = getattr(band, who)(dict(Lead="Rogue", Rhythm="Player", Bassist="Knight", Keys="Mage", Drummer="Barbarian")[who], song, (0, 0, 0)); [print("SHAPE", p[:5], f.round(3)) for p, f in {q[4]: (q, f) for q, f in zip(s.plan, s.fit)}.values()] if who == "Bassist" and "shapes" in args else None; args = [a for a in args if a != "shapes"]; sc = bpy.context.scene; k = s.size; sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = 960, 720; w = sc.world = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.16, .12, .26, 1)
for at, p, c in (((1.5, -2.6, 2.6), 160, (1, .95, .9)), ((-1.8, 1, 2.2), 90, (.4, .55, 1)), ((1.8, 1.3, 1.8), 70, (1, .4, .6))): l = bpy.data.lights.new("l", "AREA"); l.energy = p; l.color = c; l.size = .8; o = bpy.data.objects.new("l", l); sc.collection.objects.link(o); o.location = at; o.rotation_euler = (Vector((0, 0, 1)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .01; z = time.time(); worst = {}
N = 300
for i in range(N):
    t = song.seconds(song.bars * 8) * (i + .5) / N; s.play(t)
    for a, b in s.off_by.items(): worst.setdefault(a, []).append((float(b) * 1000, round(t, 2)))
print("MEMBER", who, "size", round(k, 2), "furthest from where they should be, mm", {a: [(round(v, 1), t) for v, t in sorted(b)[:-4:-1]] + [f'over 5 mm: {sum(v > 5 for v, _ in b)}'] for a, b in worst.items()}, "one pose", round((time.time() - z) / N * 1000), "ms", flush=True)
VIEWS = dict(Keys=dict(front=((1.5, -1.9, 1.75), (0, -.1, .95), 45), hands=((.45, .25, 1.75), (0, -.33, .9), 42)), Drummer=dict(front=((1.3, -2.9, 1.7), (0, -.4, .8), 42), hands=((-1.1, -.9, 1.9), (0, -.35, .9), 35))).get(who, dict(front=((.5 * k, -2.5 * k, 1.1 * k), (.08, 0, .82 * k), 42), hands=((.5 * k, -.95 * k, 1.18 * k), (.12 * k, -.2, 1.04 * k), 42)))
for b in map(float, args[4:]):
    t = song.seconds(b * 8); s.flying = {}; s.show(t, 1 / 24)
    for n, (p, q, f) in VIEWS.items(): cam.location = p; cam.rotation_euler = (Vector(q) - Vector(p)).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = f; sc.render.filepath = f"{os.path.abspath(args[0])}/m_{who}_{n}_{b:g}.png"; bpy.ops.render.render(write_still=True)
