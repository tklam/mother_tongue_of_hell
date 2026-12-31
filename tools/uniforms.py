"""Hong Kong school uniforms, sewn around a body: a loose, plain summer cut.
"uk": white shirt, striped tie, knitted vest, pleated skirt. "sailor": sailor collar, pleated skirt.
"cheungsam": the traditional long gown with a standing collar. Skirts end below the knee.
"gakuran": the Japanese boys' dark jacket with a standing collar and gold buttons.
Boys wear long trousers. Tops hang straight from the shoulders:
they follow a plain rounded block and never the body."""
import bpy, bmesh, math, os
from mathutils import Vector
from mathutils.kdtree import KDTree
WHITE, NAVY, BLUE, GREY = (.86, .88, .92), (.035, .05, .13), (.42, .6, .82), (.2, .21, .25)
INK, GOLD = (.03, .036, .07), (.8, .55, .12)

def printed(name, draw):
    """Cloth with a pattern: front and back side by side, drawn in metres from the middle and below the neck."""
    import numpy as np
    w, h = 1024, 512
    y, x = np.mgrid[0:h, 0:w]; front = x < w / 2
    X = ((x % (w / 2)) / (w / 2) - .5) * .8; D = (1 - y / h) * .6 - .06
    p = np.ones((h, w, 4), dtype=np.float32); p[..., :3] = (np.array(WHITE) ** (1 / 2.2))
    def paint(mask, colour): p[mask, :3] = np.array(colour) ** (1 / 2.2)
    draw(np.abs(X), D, front, paint)
    p[..., :3] *= 1 - .03 * ((x + y) % 4 < 2)[..., None]          # a hint of weave
    i = bpy.data.images.new(name, w, h); i.pixels.foreach_set(p.ravel()); i.update(); i.pack()
    m = cloth(name, WHITE); t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = i
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])

def vest(X, D, front, paint):
    body = (X < .128 + .32 * (D - .07).clip(0)) | (D > .24)
    v = front & (X < (.175 - D) * .44)
    paint(body & ~v & (D > -.005), NAVY)
    edge = (abs(X - (.175 - D) * .44) < .0045) & front & (D < .18)
    paint(edge, (.75, .5, .08))

def sailor(X, D, front, paint):
    inner = (.17 - D) * .36; outer = .118 * (1 - (D / .18).clip(0, 1) ** 2)
    f = front & (X > inner) & (X < outer) & (D < .175); b = ~front & (X < .118) & (D < .15)
    paint(f | b, NAVY)
    for a in (.009, .017):
        paint(front & (abs(X - (outer - a)) < .002) & (X > inner) & (D < .16), WHITE)
        paint(b & (((abs(X - (.118 - a)) < .002) & (D < .15 - a)) | ((abs(D - (.15 - a)) < .002) & (X < .118 - a))), WHITE)

def shield(v):
    """Half the width of the badge at a height, 0 at the top and 1 at the point."""
    return 1.0 if v < .42 else math.sqrt(max(0, 1 - ((v - .42) / .58) ** 2.1))

def emblem(name, file):
    """One of the pictures drawn by tools/badges/draw.py."""
    i = bpy.data.images.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "badges", file + ".png")); i.name = name; i.pack()
    m = cloth(name, WHITE); t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = i
    b = next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED"); m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])

def cloth(name, colour):
    m = bpy.data.materials.get("cloth_" + name)
    if not m:
        m = bpy.data.materials.new("cloth_" + name); m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*colour, 1); b.inputs["Roughness"].default_value = .9
    return m

def round_(verts, ring, times):
    """Takes the corners off a closed line, at the same height."""
    for _ in range(times):
        now = [verts[i].copy() for i in ring]
        for k, i in enumerate(ring):
            a, b = now[k - 1], now[(k + 1) % len(ring)]; verts[i].x = now[k].x / 2 + (a.x + b.x) / 4; verts[i].y = now[k].y / 2 + (a.y + b.y) / 4

class Tailor:
    def __init__(self, body, rig, fit=False):
        self.body, self.rig, self.made, self.fit = body, rig, [], fit
        self.names = {g.index: g.name for g in body.vertex_groups if g.name in rig.data.bones}
        self.w = [{self.names[g.group]: g.weight for g in v.groups if g.group in self.names} for v in body.data.vertices]
        self.tree = KDTree(len(body.data.vertices))
        for v in body.data.vertices: self.tree.insert(v.co, v.index)
        self.tree.balance()
        h = lambda b: rig.data.bones[b].head_local
        self.neck, self.hip, self.knee = h("neck_01").z, h("thigh_l").z, h("calf_l").z
        self.waist = h("spine_01").z + .03
        self.shoulder, self.elbow = h("upperarm_l"), h("lowerarm_l")
        if fit:                     # the shape of the trunk from hip to shoulder, smoothed over height
            zs = [self.hip + (self.shoulder.z + .05 - self.hip) * k / 40 for k in range(41)]
            raw = [self.around(z) for z in zs]
            prof = []
            for k, z in enumerate(zs):
                acc, tot = [0.0] * 3, 0.0
                for q, zz in zip(raw, zs):
                    t = math.exp(-((zz - z) / .022) ** 2 / 2)
                    if t < .01: continue
                    tot += t
                    for m in range(3): acc[m] += q[m] * t
                prof.append(tuple(x / tot for x in acc))
            self._profile = (zs, prof)
    def torso(self, i):
        return sum(x for n, x in self.w[i].items() if n.startswith(("spine", "clavicle", "pelvis", "thigh", "neck")))
    def profile(self, z):
        """Half width, front and back of the trunk at a height, from the smoothed body."""
        zs, prof = self._profile
        z = max(zs[0], min(zs[-1], z))
        step = zs[1] - zs[0]
        k = min(len(zs) - 2, int((z - zs[0]) / step))
        t = (z - zs[k]) / step
        return tuple(a + (b - a) * t for a, b in zip(prof[k], prof[k + 1]))
    def block(self, z):
        """Half width, depth and middle of a plain trunk at a height: straight between shoulders and hips."""
        if self.fit:
            _, deep, back = self.profile(z)
            return deep, back
        if not hasattr(self, "_block"):
            up, low = self.shoulder.z - .03, self.hip
            a, b = self.around(up), self.around(low); m = [self.around(up + (low - up) * k / 8) for k in range(9)]
            deep, back = min(q[1] for q in m), max(q[2] for q in m)
            self._block = (up, low, a, b, deep, back)
        up, low, a, b, deep, back = self._block
        return deep, back
    def sleeve(self, i, part):
        """Is this vertex on the arm, above `part` of the way to the elbow? The wrist is near 1.9."""
        if sum(x for n, x in self.w[i].items() if n.startswith(("upperarm", "lowerarm") if part > 1 else "upperarm")) < .3: return False
        c = self.body.data.vertices[i].co.copy(); c.x = abs(c.x); d = self.elbow - self.shoulder
        return (c - self.shoulder).dot(d) / d.length_squared < part
    def add(self, name, verts, faces, colour, weights, thick=0, smooth=True):
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.validate()
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
        for i, w in enumerate(weights):
            for b, x in w.items():
                if x > .01: (o.vertex_groups.get(b) or o.vertex_groups.new(name=b)).add([i], x, "REPLACE")
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        if thick:
            t = o.modifiers.new("t", "SOLIDIFY"); t.thickness = thick; t.offset = 0; bpy.ops.object.modifier_apply(modifier="t")
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
        if smooth: bpy.ops.object.shade_smooth()
        me.materials.append(cloth(name, colour)); o.parent = self.rig
        a = o.modifiers.new("a", "ARMATURE"); a.object = self.rig
        self.made.append(o); return o
    def near(self, p):
        w = {}
        for _, i, d in self.tree.find_n(p, 4):
            for b, x in self.w[i].items(): w[b] = w.get(b, 0) + x / (d + .005)
        s = sum(w.values()) or 1; return {b: x / s for b, x in w.items()}
    def top(self, name, colour, ease, low, sleeves=0, high=None, rounds=14, cut=None):
        """A loose upper garment: the body's own surface, smoothed until no shape shows, and let out."""
        me = self.body.data; high = high or self.neck + .032
        keep = {v.index for v in me.vertices if low < v.co.z < high and (self.torso(v.index) > .5 or self.sleeve(v.index, sleeves + (.45 if 0 < sleeves < 1 else 0))) and not (cut and cut(v.co))}
        faces = [p for p in me.polygons if all(i in keep for i in p.vertices)]
        used = sorted({i for p in faces for i in p.vertices}); at = {i: k for k, i in enumerate(used)}
        verts = [me.vertices[i].co.copy() for i in used]; normals = [me.vertices[i].normal.copy() for i in used]
        fs = [[at[i] for i in p.vertices] for p in faces]
        near = [set() for _ in verts]
        for f in fs:
            for a, b in zip(f, f[1:] + f[:1]): near[a].add(b); near[b].add(a)
        flat = [v.copy() for v in verts]
        for _ in range(rounds):
            flat = [v.lerp(sum((flat[n] for n in near[i]), Vector()) / len(near[i]), .5) if near[i] else v for i, v in enumerate(flat)]
        # The front and back are one even curve from side to side; a fitted top tapers with the body down the height.
        deep, back = self.block(self.waist if self.fit else 0); mid = (deep + back) / 2; edge = self.shoulder.x
        for i, v in enumerate(flat):
            if abs(v.x) > edge or v.z > self.shoulder.z + .02: continue
            up = min(1, max(0, (self.shoulder.z + .02 - v.z) / .13)); up = up * up * (3 - 2 * up)     # eases in below the shoulders
            if self.fit:
                w, f, b = self.profile(v.z); span, m = w * 1.02, (f + b) / 2
            else:
                span, f, b, m = edge * 1.02, deep, back, mid
            side = min(1, abs(v.x) / span); curve = math.sqrt(max(0, 1 - side ** 2.6))
            y = m + ((f - .004) - m) * curve if v.y < m else m + ((b + .002) - m) * curve
            side_fade = 1 - max(0, (side - .75) / .25)
            flat[i] = Vector((v.x, v.y + (y - v.y) * up * side_fade, v.z)); normals[i] = normals[i].lerp(Vector((v.x, (v.y - m) * 1.5, 0)).normalized(), up).normalized()
        for _ in range(6):
            flat = [v.lerp(sum((flat[n] for n in near[i]), Vector()) / len(near[i]), .5) if len(near[i]) > 3 else v for i, v in enumerate(flat)]
        out = []
        arm = self.elbow - self.shoulder
        for i, v, f, n in zip(used, verts, flat, normals):
            if 0 < sleeves < 1 and self.sleeve(i, 9):           # a sleeve stays outside the arm
                far = (Vector((abs(v.x), v.y, v.z)) - self.shoulder).dot(arm) / arm.length_squared
                f = f.lerp(v + me.vertices[i].normal * .004, min(1, max(0, far / .3)))
            out.append(f + n * ease)
        o = self.add(name, out, fs, colour, [self.w[i] for i in used]); uv = o.data.uv_layers.new(name="UVMap")
        arms = {k for k, i in enumerate(used) if 0 < sleeves < 1 and self.sleeve(i, 9) and not self.sleeve(i, .27)}
        for f in o.data.polygons:
            side = 0 if f.center.y < mid else .5; arm = all(k in arms for k in f.vertices)
            for l in f.loop_indices:
                c = o.data.vertices[o.data.loops[l].vertex_index].co
                if arm: c = Vector((math.copysign(max(abs(c.x), .21), c.x), c.y, max(c.z, self.neck - .2)))      # plain cloth
                uv.data[l].uv = (side + max(.002, min(.498, (c.x / .8 + .5) / 2)), 1 - (self.neck - c.z + .06) / .6)
        if 0 < sleeves < 1: self.even_sleeves(o, sleeves)
        return o
    def even_sleeves(self, o, part):
        """Cuts short sleeves off straight."""
        b = bmesh.new(); b.from_mesh(o.data)
        for s in (1, -1):
            a, e = (Vector((q.x * s, q.y, q.z)) for q in (self.shoulder, self.elbow)); d = (e - a).normalized()
            arm = [f for f in b.faces if f.calc_center_median().x * s > self.shoulder.x * 1.02]
            geom = list({v for f in arm for v in f.verts}) + list({q for f in arm for q in f.edges}) + arm
            bmesh.ops.bisect_plane(b, geom=geom, plane_co=a + (e - a) * part, plane_no=d, clear_outer=True)
        b.to_mesh(o.data); b.free()
    def lengthen(self, o, name, colour, cut, hem, flare, ease, behind=0.0, folds=0.0):
        """Carries a top on down to the hem in one piece: the skirt grows out of the edge it is cut at."""
        b = bmesh.new(); b.from_mesh(o.data)
        bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(0, 0, cut), plane_no=(0, 0, -1), clear_outer=True)
        bmesh.ops.remove_doubles(b, verts=[v for v in b.verts if abs(v.co.z - cut) < .001], dist=.002)
        b.verts.index_update(); layer = b.verts.layers.deform.active; groups = {g.index: g.name for g in o.vertex_groups}
        verts = [v.co.copy() for v in b.verts]; weights = [{groups[k]: x for k, x in v[layer].items()} for v in b.verts]
        faces = [[v.index for v in f.verts] for f in b.faces]
        rim = [q for q in b.edges if q.is_boundary and all(abs(v.co.z - cut) < .001 for v in q.verts)]
        nexts = {}
        for q in rim:
            for v, u in (tuple(q.verts), tuple(q.verts)[::-1]): nexts.setdefault(v.index, []).append(u.index)
        start = max(nexts, key=lambda i: verts[i].x); ring = [start]
        while True:
            more = [i for i in nexts[ring[-1]] if i not in ring]
            if not more: break
            ring.append(more[0])
        b.free(); print("GOWN edge", len(rim), "ring", len(ring))
        hipz = self.hip - .02; w, f, k = self.around(hipz); deep, back = self.block(cut)
        f = min(f, min(verts[i].y for i in ring)); my, d = (f + k) / 2, (k - f) / 2
        ay = [verts[i].y for i in ring]; am, ad, aw = (min(ay) + max(ay)) / 2, (max(ay) - min(ay)) / 2, max(abs(verts[i].x) for i in ring)
        rows, n, last = 18, len(ring), ring
        if folds:                       # four times as many points around, or folds would be corners
            more, fine = 4, []
            for a, i in enumerate(ring):
                j = ring[(a + 1) % n]; fine.append(i)
                for q in range(1, more):
                    mix = {g: weights[i].get(g, 0) * (1 - q / more) + weights[j].get(g, 0) * q / more for g in {*weights[i], *weights[j]}}
                    fine.append(len(verts)); verts.append(verts[i].lerp(verts[j], q / more)); weights.append(mix)
            for f in list(faces):         # the row above gets the new points too
                for a in range(n):
                    i, j = ring[a], ring[(a + 1) % n]
                    if i in f and j in f:
                        k = f.index(i); between = fine[a * more + 1:(a + 1) * more]
                        if f[(k + 1) % len(f)] == j: f[k + 1:k + 1] = between
                        elif f[k - 1] == j: f[k:k] = between[::-1]
            ring = last = fine; n = len(ring); rows = 24; round_(verts, ring, 40); joint = [ring]
        turns = [math.atan2((verts[i].y - am) / ad, verts[i].x / aw) for i in ring]
        for r in range(1, rows + 1):
            z = cut + (hem - cut) * r / rows; t = min(1, (cut - z) / (cut - hipz + .16)); t = t * t * (3 - 2 * t)
            down = max(0, (hipz - z) / (hipz - hem)); grow = 1 + flare * down; legs = min(.9, down * 1.5); new = []
            for i, q in zip(ring, turns):
                x = math.cos(q) * (w + ease) * grow; y = my + math.sin(q) * (d + ease) * (1 + flare * .8 * down) + max(0, math.sin(q)) * behind * down
                if folds:                # soft and uneven, deeper behind and towards the hem, nearly none in front where it lies on the legs
                    rear = .5 + .5 * math.sin(q); wave = math.sin(9 * q + .8 * math.sin(2 * q + 1) + .5 * down) + .45 * math.sin(14 * q + 2 + 1.1 * math.sin(q))
                    fall = folds * min(1, max(0, (cut - .05 - z) / (cut - .05 - hem))) ** .9 * (.45 + .55 * rear) * wave
                    x += math.cos(q) * fall; y += math.sin(q) * fall
                x, y = verts[i].x + (x - verts[i].x) * t, verts[i].y + (y - verts[i].y) * t
                s = max(0, min(1, .5 + x / (w * 1.1))); mine = {"pelvis": 1 - legs, "thigh_l": legs * s, "thigh_r": legs * (1 - s)}
                if folds:                # behind, a rising heel pushes the hem out
                    calf = min(1, max(0, (self.knee + .12 - z) / .2)) * max(0, math.sin(q)) ** .6 * .85
                    for g in "lr": mine["calf_" + g] = mine["thigh_" + g] * calf; mine["thigh_" + g] *= 1 - calf
                mix = {g: v * (1 - t) for g, v in weights[i].items()}
                for g, v in mine.items(): mix[g] = mix.get(g, 0) + v * t
                new.append(len(verts)); verts.append(Vector((x, y, z))); weights.append(mix)
            if folds and r < 8: round_(verts, new, 40 - 5 * r); joint.append(new)
            for i in range(n): faces.append([last[i], last[(i + 1) % n], new[(i + 1) % n], new[i]])
            last = new
        self.made.remove(o); bpy.data.objects.remove(o)
        o = self.add(name, verts, faces, colour, weights)
        b = bmesh.new(); b.from_mesh(o.data); print("GOWN holes", len(bmesh.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary], sides=10)["faces"]))                      # no crease where the two met
        for _ in range(0 if folds else 10): bmesh.ops.smooth_vert(b, verts=[v for v in b.verts if abs(v.co.z - cut) < .07 and not v.is_boundary], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=False)
        b.verts.ensure_lookup_table()
        for _ in range(14 if folds else 0):                  # the same, with points four times as close below the seam as above it
            bmesh.ops.smooth_vert(b, verts=[v for v in b.verts if cut - .06 < v.co.z < cut + .09 and not v.is_boundary], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=False)
            for line in joint[:5]: round_([v.co for v in b.verts], line, 12)
        b.to_mesh(o.data); b.free(); return o
    def around(self, z):
        """Half width, front and back of the trunk at a height."""
        c = [v.co for v in self.body.data.vertices if abs(v.co.z - z) < .02 and self.torso(v.index) > .5 and sum(x for n, x in self.w[v.index].items() if n.startswith("neck")) < .5]
        return max(abs(p.x) for p in c), min(p.y for p in c), max(p.y for p in c)
    def skirt(self, name, colour, hem, flare, pleats=0, ease=.012, start=None):
        start = start or self.waist; hipz = self.hip - .02
        a, b = self.around(start), self.around(hipz); deep, back = self.block(start)
        a = (a[0], min(a[1], deep), max(a[2], back - .02))
        n = pleats * 4 if pleats else 48; rows = 13; verts, weights, faces = [], [], []
        for r in range(rows):
            z = start + (hem - start) * r / (rows - 1)
            t = min(1, (start - z) / (start - hipz)); t = math.sin(t * math.pi / 2); down = max(0, (hipz - z) / (hipz - hem))
            w = a[0] + (b[0] - a[0]) * t; f = a[1] + (b[1] - a[1]) * t; k = a[2] + (b[2] - a[2]) * t
            my, d = (f + k) / 2, (k - f) / 2; grow = 1 + flare * down
            legs = min(.9, down * 1.5)
            for i in range(n):
                q = math.tau * i / n; fold = 0
                if pleats: fold = (.5 if i % 4 in (1, 2) else -.5) * .016 * min(1, .25 + down)
                x = math.cos(q) * ((w + ease) * grow + fold); y = my + math.sin(q) * ((d + ease) * (grow + flare * .35 * down) + fold)
                verts.append((x, y, z)); s = max(0, min(1, .5 + x / (w * 1.1)))
                weights.append({"pelvis": 1 - legs, "thigh_l": legs * s, "thigh_r": legs * (1 - s)})
                if r: faces.append(((r - 1) * n + i, (r - 1) * n + (i + 1) % n, r * n + (i + 1) % n, r * n + i))
        return self.add(name, verts, faces, colour, weights, thick=.004, smooth=not pleats)
    def trousers(self, name, colour, ankle, ease=.012, top=9):
        me = self.body.data
        keep = {v.index for v in me.vertices if ankle < v.co.z < min(top, self.waist + .08) and sum(x for n, x in self.w[v.index].items() if n.startswith(("thigh", "calf", "pelvis", "spine", "foot"))) > .5}
        faces = [p for p in me.polygons if all(i in keep for i in p.vertices)]; used = sorted({i for p in faces for i in p.vertices}); at = {i: k for k, i in enumerate(used)}
        flat = [me.vertices[i].co.copy() for i in used]; normals = [me.vertices[i].normal.copy() for i in used]; fs = [[at[i] for i in p.vertices] for p in faces]
        near = [set() for _ in flat]
        for f in fs:
            for a, b in zip(f, f[1:] + f[:1]): near[a].add(b); near[b].add(a)
        first = [v.copy() for v in flat]
        for _ in range(25): flat = [v.lerp(sum((flat[n] for n in near[i]), Vector()) / max(1, len(near[i])), .5) if near[i] else v for i, v in enumerate(flat)]
        out = []
        for v, n in zip(flat, normals):
            low = max(0, min(1, (self.knee + .1 - v.z) / (self.knee - ankle))); p = v + n * (ease + .012 + .024 * low)
            end = max(0, 1 - (v.z - ankle) / .5); p.z -= .27 * min(1, end); out.append(p)       # falls over the shoe
        o = self.add(name, out, fs, colour, [self.w[i] for i in used])
        b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary], sides=24)
        for _ in range(12): bmesh.ops.smooth_vert(b, verts=[v for v in b.verts if abs(v.co.x) < .05 and v.co.z < self.hip + .05 and not v.is_boundary], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        b.to_mesh(o.data); b.free()
        return o
    def front(self, x, z, off):
        """A point on the chest, `off` in front of whatever cloth is there."""
        o, best = Vector((x, -1, z)), None
        for m in [self.body] + self.made:
            hit, p, *_ = m.ray_cast(o, Vector((0, 1, 0)))
            if hit and (best is None or p.y < best): best = p.y
        return Vector((x, (best if best is not None else -.08) - off, z))
    def strip(self, name, colour, points, width, off=.004, thick=.003):
        """A band laid on the chest along points (x, z)."""
        verts, faces = [], []
        for i, (x, z) in enumerate(points):
            q = points[min(i + 1, len(points) - 1)]; o = points[max(i - 1, 0)]; d = Vector((q[0] - o[0], q[1] - o[1])).normalized()
            w = width[i] if isinstance(width, (list, tuple)) else width
            for s in (-1, 1): verts.append(self.front(x - d.y * s * w / 2, z + d.x * s * w / 2, off))
            if i: faces.append((2 * i - 2, 2 * i - 1, 2 * i + 1, 2 * i))
        return self.add(name, verts, faces, colour, [self.near(v) for v in verts], thick=thick)
    def crest(self, file, x, down, wide=.07):
        """The school badge, on the left of the chest."""
        name = "print_badge"; emblem(name, file); verts, faces, uvs = [], [], []; rows, cols = 14, 8
        if file not in ("lion_dragon", "samtaegeuk"):                     # round, from the middle outwards
            rows, cols = 5, 24; high = wide
            at = lambda r, c: (.5 + math.sin(math.tau * c / cols) * r / rows * .485, .5 + math.cos(math.tau * c / cols) * r / rows * .485)
        else:
            high = wide * 1.2; at = lambda r, c: (.5 + (c / cols - .5) * shield(r / rows * .985) * .97, 1 - r / rows * .985)
        for r in range(rows + 1):
            for c in range(cols + 1):
                u, v = at(r, c); uvs.append((u, v))
                verts.append(self.front(x + (u - .5) * wide, self.neck - down - (1 - v) * high, .004))
                if r and c: i = r * (cols + 1) + c; faces.append((i - cols - 2, i - cols - 1, i, i - 1))
        o = self.add(name, verts, faces, WHITE, [self.near(v) for v in verts]); uv = o.data.uv_layers.new(name="UVMap")
        for l in o.data.loops: uv.data[l.index].uv = uvs[l.vertex_index]
        if sum(f.normal.y for f in o.data.polygons) > 0: o.data.flip_normals()
    def band(self, name, colour, height, lean=.0, ease=.006, gap=0, drop=0.0):
        """A collar standing round the neck."""
        z0 = self.neck + drop; c = [v.co for v in self.body.data.vertices if abs(v.co.z - self.neck - .02) < .012 and self.w[v.index].get("neck_01", 0) > .3]
        cx = 0; y0, y1 = min(p.y for p in c), max(p.y for p in c); rx = max(abs(p.x) for p in c) + ease; ry = (y1 - y0) / 2 + ease; my = (y0 + y1) / 2
        n = 32; verts, faces = [], []
        for i in range(n + 1):
            q = -math.pi / 2 + gap + (math.tau - 2 * gap) * i / n
            for z, g in ((z0 - .012, 1.12), (z0 + height, 1.0 + lean)):
                back = (math.sin(q) + 1) / 2 * (.02 if drop >= 0 or z > z0 else -.012)      # a sunk collar reaches down into the gown behind
                verts.append((cx + math.cos(q) * rx * g, my + math.sin(q) * ry * g, z + back))
            if i: faces.append((2 * i - 2, 2 * i, 2 * i + 1, 2 * i - 1))
        return self.add(name, verts, faces, colour, [{"neck_01": .6, "spine_03": .4} if i % 2 else {"spine_03": .8, "neck_01": .2} for i in range(len(verts))], thick=.004)

def sew(style, body, rig, boy, badge, fit=False, flare=.24, slight=1, collar=.04, sink=0.0, behind=0.0, folds=0.0):
    """slight: how narrow the chest is beside the usual one. collar: its height; sink: how much lower it starts. behind: more room for the calves.
    folds: how deep the cloth of a gown falls in folds, in metres at the hem; 0 is a smooth cone."""
    t = Tailor(body, rig, fit); hem = t.knee - .07; n = t.neck
    if boy:
        t.trousers("trousers", GREY if style == "uk" else INK, rig.data.bones["foot_l"].head_local.z - .025)
    if style == "cheungsam":
        t.lengthen(t.top("gown_top", BLUE, .012, t.waist - .11, .5, rounds=30), "gown", BLUE, t.waist + (.1 if folds else .02), hem - .06, flare, .012, behind, folds)
        t.band("gown_collar", BLUE, collar, ease=.01, drop=-sink)
        t.band("gown_edge", NAVY, .004, drop=collar + .01 - sink, ease=.011)
        # The flap crosses from the collar to the right side, closed with knots.
        line = [(x * slight, z) for x, z in ((0, n - .012), (-.03, n - .035), (-.07, n - .06), (-.105, n - .1))]
        t.strip("gown_piping", NAVY, line, .006, off=.003)
        for x, z in (line[0], line[2], line[3]): t.strip("gown_knot", NAVY, [(x - .016, z), (x + .016, z)], .009, off=.006, thick=.006)
    elif style == "uk":
        printed("print_uk", vest); t.top("print_uk", WHITE, .016, t.hip + .05, .5, rounds=26)
        if not boy: t.skirt("skirt_grey", GREY, hem, .28, 20)
        t.band("shirt_collar", WHITE, .022, lean=.03, gap=.12)
        for s in (1, -1): t.strip("shirt_flap", WHITE, [(s * .008, n + .012), (s * .022, n - .006), (s * .034, n - .034)], [.012, .024, .004], off=.012)
        for i in range(7): t.strip("tie_gold" if i % 2 else "tie_red", (.75, .5, .08) if i % 2 else (.32, .02, .04), [(0, n - .012 - i * .022), (0, n - .034 - i * .022)], .021 + .001 * i, off=.013)
        t.strip("tie_red", (.32, .02, .04), [(0, n + .006), (0, n - .014)], .026, off=.02, thick=.01)
    elif style == "gakuran":
        t.top("jacket", INK, .02, t.hip - .02, 1.8, rounds=22)
        t.band("collar_lining", WHITE, .043, ease=.007, gap=.1)
        t.band("jacket_collar", INK, .038, ease=.012, gap=.1)
        end = t.hip + .01
        t.strip("jacket_edge", (.012, .014, .03), [(.012, n - .012 - (n - .012 - end) * i / 12) for i in range(13)], .004, off=.002)
        for i in range(5):
            z = n - .045 - (n - .045 - end - .05) * i / 4
            t.strip("button", GOLD, [(-.009, z), (-.004, z), (.004, z), (.009, z)], [.008, .018, .018, .008], off=.005, thick=.005)
    elif style == "sailor":
        printed("print_sailor", sailor); t.top("print_sailor", WHITE, .013, t.hip + .05, .5, rounds=28)
        t.skirt("skirt_navy", NAVY, hem, .3, 20)
    x, down = {"uk": (.08, .1), "sailor": (.08, .15), "cheungsam": (.078, .11), "gakuran": (.085, .11)}[style]
    t.crest(badge, x * slight, down, .07 * min(1, slight + .15))
    # Join by colour, so a uniform costs few draws.
    groups = {}
    for o in t.made: groups.setdefault(o.data.materials[0].name if "print" in o.data.materials[0].name else tuple(o.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value) if "Principled BSDF" in o.data.materials[0].node_tree.nodes else o.data.materials[0].name, []).append(o)
    out = []
    for g in groups.values():
        bpy.ops.object.select_all(action="DESELECT")
        for o in g: o.select_set(True)
        bpy.context.view_layer.objects.active = g[0]
        if len(g) > 1: bpy.ops.object.join()
        o = bpy.context.object
        for f in o.data.polygons: f.material_index = 0
        while len(o.data.materials) > 1: o.data.materials.pop()
        out.append(o)
    hide(t, "trousers" if boy else "", hem, 1.6 if style == "gakuran" else .2); return out

def hide(t, boy, hem, sleeve):
    """Takes away the skin under the clothes, so that it cannot show through."""
    b = bmesh.new(); b.from_mesh(t.body.data); b.verts.ensure_lookup_table()
    gone = [v for v in b.verts if v.co.z < t.neck + .005 and v.co.z > (t.rig.data.bones["foot_l"].head_local.z + .16 if boy == "trousers" else hem + .05) and not any(n.startswith((("lowerarm",) if sleeve < 1 else ()) + ("hand", "thumb", "index", "middle", "ring", "pinky")) and x > .3 for n, x in t.w[v.index].items()) and (not t.sleeve(v.index, 9) or t.sleeve(v.index, sleeve))]
    bmesh.ops.delete(b, geom=gone, context="VERTS"); b.to_mesh(t.body.data); b.free()
