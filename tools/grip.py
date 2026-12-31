"""Closes a hand round a book. The book is seated on the palm; then every finger bends, joint by joint, until its skin touches the cover and
no further, and the thumb looks for the nearest place outside. Used by make_mazat_people.py."""
import math
import numpy as np
from mathutils import Matrix, Vector, Quaternion
FINGERS = ("index", "middle", "ring", "pinky"); GAP = .0012

class Box:
    def __init__(s, pts):
        s.c = pts.mean(0); _, _, s.axes = np.linalg.svd(pts - s.c, full_matrices=False); q = (pts - s.c) @ s.axes.T
        lo, hi = q.min(0), q.max(0); s.c = s.c + ((lo + hi) / 2) @ s.axes; s.half = (hi - lo) / 2
    def local(s, p): return (p - s.c) @ s.axes.T

class Hand:
    """One hand's skin, posed by hand in the space of its own bone."""
    def __init__(s, rig, skin, side):
        s.side, s.names = side, ["hand_" + side] + [f"{f}_0{j}_{side}" for f in ("thumb",) + FINGERS for j in (1, 2, 3)]
        s.rest = {n: rig.data.bones[n].matrix_local.copy() for n in s.names}; groups = {g.index: g.name for g in skin.vertex_groups}; vs, ws = [], []
        for v in skin.data.vertices:
            w = {groups[g.group]: g.weight for g in v.groups if g.weight > .01}
            if sum(x for n, x in w.items() if n in s.names) < .5: continue
            row = [w.get(n, 0) for n in s.names]; row[0] += sum(x for n, x in w.items() if n not in s.names); vs.append(v.co[:]); ws.append(row)
        s.v, s.w = np.array(vs), np.array(ws); s.w /= s.w.sum(1, keepdims=True); s.of = np.array([s.names[i] for i in s.w.argmax(1)])
        s.pose = {n: rig.pose.bones["hand_" + side].matrix.inverted() @ rig.pose.bones[n].matrix for n in s.names}
    def skin(s, pose=None):
        pose = pose or s.pose; h = np.c_[s.v, np.ones(len(s.v))]; out = np.zeros_like(s.v)
        for i, n in enumerate(s.names):
            if s.w[:, i].any(): out += s.w[:, i:i + 1] * (h @ np.array(pose[n] @ s.rest[n].inverted()).T)[:, :3]
        return out
    def turned(s, f, j, axis, angle):
        """The pose with a joint, and all beyond it, turned."""
        at = s.pose[f"{f}_0{j}_{s.side}"].translation; m = Matrix.Translation(at) @ Matrix.Rotation(angle, 4, Vector(axis)) @ Matrix.Translation(-at); p = dict(s.pose)
        for q in range(j, 4): p[f"{f}_0{q}_{s.side}"] = m @ s.pose[f"{f}_0{q}_{s.side}"]
        return p
    def of_finger(s, f, j=1): return np.isin(s.of, [f"{f}_0{q}_{s.side}" for q in range(j, 4)])
    def turns(s, rig):
        """What the bones of the rig have to be set to."""
        out = {}
        for n in s.names[1:]:
            up = rig.data.bones[n].parent; base = s.pose[up.name] @ s.rest[up.name].inverted() @ s.rest[n]; out[n] = (base.inverted() @ s.pose[n]).to_quaternion()
        return out

def boxes(pts, opened):
    if not opened: return [Box(pts)]
    whole = Box(pts); x = whole.local(pts)[:, 0]; return [Box(pts[x > 0]), Box(pts[x < 0])]

def inside(bs, p, gap=0.0): return sum(int((np.abs(b.local(p)) < b.half + gap).all(1).sum()) for b in bs)

def grip(rig, skin, book, side, opened, other=None):
    """Moves the book; returns the finger rotations. `other`: a second hand that rests on it too."""
    hand = Hand(rig, skin, side); to_hand = np.array(hand.rest["hand_" + side].inverted()); co = np.array([v.co[:] for v in book.data.vertices])
    pts = (np.c_[co, np.ones(len(co))] @ to_hand.T)[:, :3]; bs = boxes(pts, opened); before = inside(bs, hand.skin())
    def close(h, bs, seat):
        """Which face of each box this hand lies against: the one it is furthest outside of."""
        palm = h.skin()[h.of == "hand_" + h.side]; mid = np.concatenate([palm, h.skin()[h.of_finger("middle") & (np.char.find(h.of.astype(str), "_01_") > 0)]]).mean(0); face = []
        for b in bs:
            q = b.local(mid[None])[0]; i = 2 if opened else int(np.argmax(np.abs(q) - b.half)); face.append((b, i, 1.0 if q[i] > 0 else -1.0))
        def clear(p, slack=0.0):
            """How far outside its face each point is; far, if it is not over the face at all."""
            out = np.full(len(p), 9.0)
            for b, i, sg in face:
                q = b.local(p); over = np.ones(len(p), bool)
                for a in range(3):
                    if a != i: over &= np.abs(q[:, a]) < b.half[a] + slack
                out = np.where(over, np.minimum(out, q[:, i] * sg - b.half[i]), out)
            return out
        out_of = sum(b.axes[i] * sg for b, i, sg in face); out_of = out_of / np.linalg.norm(out_of); moved = np.zeros(3)
        if seat:
            deep = clear(palm).min(); deep = deep if deep < 8 else 0; moved = out_of * (deep - GAP)                # up from the palm, or down onto it
            moved = moved if abs(deep) < .06 else moved * 0
            for b in bs: b.c = b.c + moved
        for f in FINGERS:
            for j in (1, 2, 3):
                me = h.of_finger(f, j); a, b2 = h.pose[f"{f}_0{j}_{h.side}"].translation, h.skin()[h.of_finger(f, 3)].mean(0)
                axis = np.cross(np.array(b2) - np.array(a), out_of); axis /= np.linalg.norm(axis) + 1e-9; best = None
                for deg in range(-64, 65, 2):
                    if j > 1 and abs(deg) > 50: continue
                    d = clear(h.skin(h.turned(f, j, axis, math.radians(deg)))[me], .001).min(); cost = (max(0, GAP - d) * 4000 + (min(d, .03) - GAP) * (60 if d < 8 else 0) * (d > GAP) + abs(deg) * .012)
                    if best is None or cost < best[0]: best = (cost, deg)
                h.pose = h.turned(f, j, axis, math.radians(best[1]))
        me = h.of_finger("thumb"); best = None; base = dict(h.pose)            # the thumb: the smallest turn that takes it out
        for x in range(-60, 61, 6):
            for y in range(-60, 61, 6):
                m = Quaternion((1, 0, 0), math.radians(x)) @ Quaternion((0, 0, 1), math.radians(y)); axis, angle = m.to_axis_angle(); h.pose = base; p = h.turned("thumb", 1, axis, angle); s = h.skin(p)
                bad = inside(bs, s[me], .0008); d = min(np.maximum(np.abs(b.local(s[me])) - b.half, 0).__pow__(2).sum(1).min() ** .5 for b in bs); others = s[~me & (h.of != "hand_" + h.side)]
                crowd = (np.linalg.norm(s[me][::3, None] - others[None, ::4], axis=2) < .004).sum(); cost = bad * 3 + angle * 1.2 + d * 60 + crowd * .4
                if best is None or cost < best[0]: best = (cost, p)
        h.pose = best[1]; return moved
    moved = close(hand, bs, True); back = hand.rest["hand_" + side]; shift = back.to_3x3() @ Vector(moved)
    for v in book.data.vertices: v.co += shift
    print("GRIP", side, "in the book before", before, "now", inside(bs, hand.skin()), "of", len(hand.v), "moved %.3f" % np.linalg.norm(moved)); turns = hand.turns(rig)
    if other:
        # First the forearm turns a little, until the palm lies beside the book and not in it.
        import bpy
        arm = rig.pose.bones["lowerarm_" + other]; arm.rotation_mode = "QUATERNION"; base = arm.rotation_quaternion.copy(); best = None; first = bs
        for x in range(-12, 13, 3):
            for z in range(-12, 13, 3):
                arm.rotation_quaternion = base @ Quaternion((1, 0, 0), math.radians(x)) @ Quaternion((0, 0, 1), math.radians(z)); bpy.context.view_layer.update()
                h = Hand(rig, skin, other); m = np.array(rig.pose.bones["hand_" + side].matrix.inverted() @ rig.pose.bones["hand_" + other].matrix); p = h.skin()[h.of == "hand_" + other]
                p = (np.c_[p, np.ones(len(p))] @ m.T)[:, :3]; far = min((np.maximum(np.abs(b.local(p)) - b.half, 0) ** 2).sum(1).min() ** .5 for b in bs); cost = inside(bs, p, .001) + (abs(x) + abs(z)) * .04 + far * 150
                if best is None or cost < best[0]: best = (cost, arm.rotation_quaternion.copy())
        arm.rotation_quaternion = best[1]; bpy.context.view_layer.update()
        h = Hand(rig, skin, other); m = np.array(rig.pose.bones["hand_" + other].matrix.inverted() @ rig.pose.bones["hand_" + side].matrix)
        for b in bs: b.c = (np.append(b.c, 1) @ m.T)[:3]; b.axes = b.axes @ m[:3, :3].T
        n = inside(bs, h.skin()); palm = h.skin()[h.of == "hand_" + other]; print("GRIP", other, "palm inside", inside(bs, palm)); close(h, bs, False); print("GRIP", other, "in the book before", n, "now", inside(bs, h.skin())); turns.update(h.turns(rig))
        # Two hands on one book: the arms stay as they are in "idle" while the legs walk.
        for s in (side, other):
            for n in ("clavicle_", "upperarm_", "lowerarm_", "hand_"): turns[n + s] = rig.pose.bones[n + s].matrix_basis.to_quaternion()
    return turns

def hold(actions, turns):
    """The fingers stay like that in every motion."""
    for a in actions:
        curves = a.fcurves if hasattr(a, "fcurves") else [c for l in a.layers for s in l.strips for b in s.channelbags for c in b.fcurves]
        for c in curves:
            for n, q in turns.items():
                if c.data_path == f'pose.bones["{n}"].rotation_quaternion':
                    for k in c.keyframe_points: k.co.y = q[c.array_index]; k.handle_left.y = k.handle_right.y = q[c.array_index]
