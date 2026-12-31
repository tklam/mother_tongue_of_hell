"""A walk made from how people walk: the angles of hip, knee and foot over one step with each leg, as measured on people strolling
(after Winter, "Biomechanics and Motor Control of Human Movement"), rounded and a little smaller, for a school uniform. The foot on the ground stays
on it: the hips rise and sink as the legs need. The stock motion this replaces was a jog on bent knees.
The left heel touches the ground at 0, the right one half way. One step with each leg takes `SECONDS`."""
import bpy, math
from mathutils import Matrix, Vector
SECONDS = 1.1
#        % of the time: degrees. hip: thigh forward. knee: bent. foot: toes down (below 0: up)
HIP = {0: 23, 12: 19, 25: 8, 38: -3, 50: -9, 57: -7, 66: 4, 76: 17, 87: 25, 94: 25}
KNEE = {0: 4, 12: 14, 25: 9, 38: 4, 50: 10, 60: 33, 70: 53, 78: 47, 88: 18, 95: 3}
FOOT = {0: -17, 8: -1, 20: 0, 36: 0, 48: 13, 60: 42, 68: 46, 78: 20, 88: -7, 95: -17}

def at(table, p):
    """A smooth curve through the points, that closes on itself."""
    p = p % 100; k = sorted(table); n = len(k); xs = [k[-1] - 100] + k + [k[0] + 100, k[1] + 100]; ys = [table[k[-1]]] + [table[q] for q in k] + [table[k[0]], table[k[1]]]
    xs = [k[-2] - 100] + xs; ys = [table[k[-2]]] + ys
    i = max(j for j in range(1, len(xs) - 2) if xs[j] <= p); h = xs[i + 1] - xs[i]; t = (p - xs[i]) / h
    a, b = ((ys[j + 1] - ys[j - 1]) / (xs[j + 1] - xs[j - 1]) * h for j in (i, i + 1))
    return (2*t**3 - 3*t*t + 1) * ys[i] + (t**3 - 2*t*t + t) * a + (3*t*t - 2*t**3) * ys[i + 1] + (t**3 - t*t) * b

def turn(axis, degrees): return Matrix.Rotation(math.radians(degrees), 3, axis)

def stroll(rig, old, held=()):
    """Makes the motion "walk". Arms and fingers hang as they do on average in the motion `old`; those in `held` carry something and hardly swing."""
    bones = rig.data.bones; rest = {b.name: b.matrix_local.to_3x3() for b in bones}; head = {b.name: b.head_local.copy() for b in bones}
    order = [b for b in bones if not b.name.startswith(("J_", "Mazat_", "eye_"))]; scene = bpy.context.scene; rig.animation_data.action = old
    if old.slots: rig.animation_data.action_slot = old.slots[0]
    first, last = [int(round(x)) for x in old.frame_range]; arms = {}
    for fr in range(first, last, 4):
        scene.frame_set(fr); chest = rig.pose.bones["spine_03"].matrix.to_3x3() @ rest["spine_03"].inverted()
        for b in order:
            if b.name.split("_")[0] in ("clavicle", "upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"):
                q = (chest.inverted() @ rig.pose.bones[b.name].matrix.to_3x3()).to_quaternion(); sums = arms.setdefault(b.name, [q, [0] * 4])
                s = 1 if q.dot(sums[0]) >= 0 else -1
                for i in range(4): sums[1][i] += s * q[i]
    from mathutils import Quaternion
    arms = {n: Quaternion(v[1]).normalized().to_matrix() for n, v in arms.items()}
    fps = scene.render.fps; frames = round(SECONDS * fps); out = bpy.data.actions.new("stroll"); out.use_fake_user = True; rig.animation_data.action = out
    sole = {s: [Vector((head["foot_" + s].x, y, 0)) for y in (head["foot_" + s].y + .035, head["ball_" + s].y, head["ball_" + s].y - .055)] for s in "lr"}
    was, feet, highs = {}, [], []
    def pose(p):
        w, sway = {}, math.sin(math.tau * (p - 4) / 100)               # above 0: the weight is on the left leg
        hips = turn("Z", 4 * math.cos(math.tau * p / 100) * -1) @ turn("Y", 2.2 * sway); w["pelvis"] = hips
        w["spine_01"] = turn("X", 1.5); w["spine_02"] = turn("X", 2) @ turn("Z", 1.5 * math.cos(math.tau * p / 100)); w["spine_03"] = turn("X", 2) @ turn("Z", 4 * math.cos(math.tau * p / 100))
        w["neck_01"] = turn("X", 3) @ turn("Z", 1.5 * math.cos(math.tau * p / 100)); w["head"] = turn("X", 1)
        for s, q in (("l", p), ("r", p + 50)):
            side = 1 if s == "l" else -1; inward = turn("Y", side * 2.5)       # the feet land nearly on one line
            thigh = -at(HIP, q); knee = thigh + at(KNEE, q); foot = at(FOOT, q)
            w["thigh_" + s] = inward @ turn("X", thigh); w["calf_" + s] = inward @ turn("X", knee); w["foot_" + s] = turn("Z", side * 5) @ turn("X", foot)
            w["ball_" + s] = turn("Z", side * 5) @ turn("X", foot * (.25 if foot > 0 and q % 100 < 62 else 1 if foot < 0 else .25 + .75 * min(1, (q % 100 - 62) / 12)))
        return w, sway
    def place(w):
        """Where every joint is, with the pelvis at rest height."""
        j = {"pelvis": head["pelvis"].copy()}
        for b in order:
            if b.name not in j and b.parent and b.parent.name in j and b.parent.name in w: j[b.name] = j[b.parent.name] + w[b.parent.name] @ (head[b.name] - head[b.parent.name])
        return j
    def low(w):
        j = place(w); return min((j[("ball_" if i == 2 else "foot_") + s] + w[("ball_" if i == 2 else "foot_") + s] @ (q - head[("ball_" if i == 2 else "foot_") + s])).z for s in "lr" for i, q in enumerate(sole[s]))
    for f in range(frames): highs.append(-low(pose(100 * f / frames)[0]))
    for f in range(frames + 1):
        p = 100 * f / frames; w, sway = pose(p); chest = w["spine_03"]; lift = sum(highs[(f + d) % frames] * k for d, k in ((-1, .25), (0, .5), (1, .25)))
        for b in order:
            n = b.name; kind, s = n.split("_")[0], n[-1]
            if n in arms:
                back = math.cos(math.tau * (p - (0 if s == "l" else 50) + 3) / 100) * (.12 if "_" + s in held else 1)      # an arm goes with the other leg
                m = chest @ arms[n]
                if kind not in ("clavicle",): m = chest @ turn("X", (15 * back - 2) if "_" + s not in held else 2 * back) @ arms[n]
                if "_" + s not in held and kind not in ("clavicle", "upperarm"): m = chest @ turn("X", 15 * back - 2 + 22 + 6 * back) @ arms[n]        # the elbow less bent than when jogging
                w[n] = m @ rest[n].inverted()
            elif n not in w: w[n] = w[b.parent.name] if b.parent else Matrix.Identity(3)
            up = b.parent; local = (rest[up.name].inverted() @ rest[n]) if up else rest[n]
            q = (local.inverted() @ ((w[up.name] @ rest[up.name]).inverted() if up else Matrix.Identity(3)) @ w[n] @ rest[n]).to_quaternion()
            if n in was and q.dot(was[n]) < 0: q.negate()
            was[n] = q.copy(); b_ = rig.pose.bones[n]; b_.rotation_mode = "QUATERNION"; b_.rotation_quaternion = q; b_.keyframe_insert("rotation_quaternion", frame=f)
        b_ = rig.pose.bones["pelvis"]; b_.location = rest["pelvis"].inverted() @ Vector((.014 * sway, 0, lift)); b_.keyframe_insert("location", frame=f)
        feet.append((place(w)["foot_l"].y, p))
    step = max(y for y, p in feet if p < 60) - min(y for y, p in feet if p < 60)
    print("GAIT", frames, "frames, hips", round(min(highs), 3), round(max(highs), 3), "foot travels", round(step, 3))
    rig.animation_data.action = None
    for p in rig.pose.bones: p.matrix_basis.identity()
    return out
