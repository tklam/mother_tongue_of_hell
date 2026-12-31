"""A walk made from recordings of real people (tools/walks.json, by tools/make_walks.py): everybody has another person's. The foot on the ground
stays on it: the hips rise and sink as the legs need. The stock motion this replaces was a jog on bent knees.
The left heel touches the ground at 0, the right one half way."""
import bpy, json, math, os
from mathutils import Matrix, Quaternion, Vector
WALKS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "walks.json")))
LEAN = {"pelvis": 1.5, "spine_01": 3, "spine_02": 5.5, "spine_03": 7.5}      # degrees forward: a soft back, not a board
# In a drawn figure the small turns of a real chest cannot be seen, and it looks stiff; so the trunk does more than it was recorded to do.
# turn: of the chest against the hips; tilt: over the leg that stands; dip: at every step; shoulders: with the arms; hips: out over the leg
# that stands; arms: how much more than recorded; lean: times LEAN. All in degrees.
LOOSE = {"Player": dict(turn=8, tilt=4.5, dip=2.2, shoulders=9, hips=2.6, arms=1.45, lean=1), "Rogue": dict(turn=9, tilt=5.5, dip=3.4, shoulders=11, hips=3, arms=1.15, lean=.8), "Mage": dict(turn=6, tilt=4.2, dip=1.6, shoulders=6, hips=3, arms=1, lean=.8),
         "Knight": dict(turn=6.5, tilt=3.8, dip=2.4, shoulders=8, hips=1.4, arms=1.2, lean=1.5), "Barbarian": dict(turn=9, tilt=6, dip=2.4, shoulders=12, hips=1.2, arms=1.1, lean=.7)}

def turn(axis, degrees): return Matrix.Rotation(math.radians(degrees), 3, axis)

def smooth(turns):
    """The turn at any time of the stride, between the recorded ones."""
    q = [Matrix((r[0:3], r[3:6], r[6:9])).to_quaternion() for r in turns]; n = len(q)
    def at(p): x = (p % 100) / 100 * n; i = int(x) % n; return q[i].slerp(q[(i + 1) % n], x - int(x)).to_matrix()
    return at

def middle(turns):
    q = [Matrix((r[0:3], r[3:6], r[6:9])).to_quaternion() for r in turns]; return Quaternion([sum(x[i] if x.dot(q[0]) >= 0 else -x[i] for x in q) for i in range(4)]).normalized().to_matrix()

def more(now, usual, k):
    """The turn away from the usual place, k times as far."""
    axis, angle = (now @ usual.inverted()).to_quaternion().to_axis_angle(); angle = (angle + math.pi) % math.tau - math.pi; return Matrix.Rotation(angle * k, 3, axis) @ usual

def stroll(rig, old, who, held=(), out=(0, 0), step=1):
    """Makes the motion "walk", and says how many metres a second it is made for, at the size of this skeleton. Arms and fingers hang as they do on average in the motion `old`; those in `held` carry something and hardly swing. `out`: how far the others keep from the body, in degrees. `step`: below 1 for
    a narrow dress, in which nobody takes long steps."""
    walk, loose = WALKS[who], LOOSE[who]; real = {n: smooth(t) for n, t in walk["turns"].items()}; mean = {n: middle(walk["turns"][n]).inverted() for n in LEAN}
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
    arms = {n: Quaternion(v[1]).normalized().to_matrix() for n, v in arms.items()}
    fps = scene.render.fps; frames = round(walk["seconds"] * fps); new = bpy.data.actions.new("stroll"); new.use_fake_user = True; rig.animation_data.action = new
    sole = {s: [Vector((head["foot_" + s].x, y, 0)) for y in (head["foot_" + s].y + .035, head["ball_" + s].y, head["ball_" + s].y - .055)] for s in "lr"}
    was, feet, highs = {}, [], []; leg = (head["thigh_l"] - head["calf_l"]).length + (head["calf_l"] - head["foot_l"]).length; ends = {"thigh": "calf_", "calf": "foot_", "upperarm": "lowerarm_", "lowerarm": "hand_"}
    like = {n: (head[ends[n[:-2]] + n[-1]] - head[n]).rotation_difference(Vector(d)).to_matrix() for n, d in walk["limbs"].items()}      # their limbs did not rest quite as these do
    hang = {n + s: middle(walk["turns"][n + s]) for n in ("upperarm_", "lowerarm_") for s in "lr"}
    short = {n + s: middle(walk["turns"][n + s]).to_quaternion() for n in ("thigh_", "calf_") for s in "lr"}; toe = Vector((0, -1, 0)); flat = {s: sum(math.degrees(math.asin(-(real["foot_" + s](q + (0 if s == "l" else 50)) @ toe).z)) for q in range(14, 32, 3)) / 6 for s in "lr"}
    def pose(p):
        w = {}; x = (p % 100) / 100 * len(walk["side"]); i = int(x) % len(walk["side"]); sway = (walk["side"][i] * (1 - x % 1) + walk["side"][(i + 1) % len(walk["side"])] * (x % 1)) * leg
        t = math.tau * p / 100; much = {"pelvis": 0, "spine_01": .25, "spine_02": .6, "spine_03": 1}
        for n, lean in LEAN.items():                   # each part a little after the one below it
            late = t - .35 * much[n]; k = much[n]; tilt = loose["tilt"] * (k - .3) * math.sin(late - .3)
            if n == "pelvis": tilt = -loose["hips"] * math.sin(t - .2)      # the free side sinks
            w[n] = turn("Z", loose["turn"] * k * math.cos(late)) @ turn("Y", tilt) @ turn("X", lean * loose["lean"] + loose["dip"] * k * math.cos(2 * late)) @ real[n](p) @ mean[n]
        front = w["spine_03"] @ toe; yaw = math.degrees(math.atan2(front.x, -front.y)); over = loose["tilt"] * math.sin(t - .75)
        w["neck_01"] = turn("Z", .45 * yaw) @ turn("Y", .3 * over) @ turn("X", 9 * loose["lean"]); w["head"] = turn("Z", .12 * yaw) @ turn("Y", -.35 * over) @ turn("X", 1.5 + .7 * loose["dip"] * math.cos(2 * t - 1.2))      # the eyes stay on the way
        for s, q in (("l", p % 100), ("r", (p + 50) % 100)):
            for n in ("thigh_", "calf_"): w[n + s] = short[n + s].slerp(real[n + s](p).to_quaternion(), step).to_matrix() @ like[n + s]
            ahead = real["foot_" + s](p) @ toe; dip = math.degrees(math.asin(-ahead.z)) - flat[s]; aim = turn("Z", math.degrees(math.atan2(ahead.x, -ahead.y)))
            if 10 < q < 34: dip *= min(1, max(0, abs(q - 22) - 6) / 6)            # flat on the ground while it carries
            w["foot_" + s] = aim @ turn("X", dip); w["ball_" + s] = aim @ turn("X", dip * (.25 if dip > 0 and q < 60 else 1 if dip < 0 else .25 + .75 * min(1, max(0, q - 60) / 12)))
        return w, sway + .004 * loose["hips"] * math.sin(t - .2)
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
                if kind == "clavicle": m = chest @ turn("Z", loose["shoulders"] * math.cos(math.tau * p / 100)) @ arms[n]
                elif "_" + s in held: m = chest @ arms[n]
                elif kind in ("upperarm", "lowerarm"):
                    w[n] = turn("Y", (-1 if s == "l" else 1) * out[0 if s == "l" else 1]) @ more(real[n](p), hang[n], loose["arms"]) @ like[n]; m = w[n] @ rest[n]
                else: m = (w["lowerarm_" + s] @ rest["lowerarm_" + s]) @ arms["lowerarm_" + s].inverted() @ arms[n]      # the hand hangs from the arm as it did
                w[n] = m @ rest[n].inverted()
            elif n not in w: w[n] = w[b.parent.name] if b.parent else Matrix.Identity(3)
            up = b.parent; local = (rest[up.name].inverted() @ rest[n]) if up else rest[n]
            q = (local.inverted() @ ((w[up.name] @ rest[up.name]).inverted() if up else Matrix.Identity(3)) @ w[n] @ rest[n]).to_quaternion()
            if n in was and q.dot(was[n]) < 0: q.negate()
            was[n] = q.copy(); b_ = rig.pose.bones[n]; b_.rotation_mode = "QUATERNION"; b_.rotation_quaternion = q; b_.keyframe_insert("rotation_quaternion", frame=f)
        b_ = rig.pose.bones["pelvis"]; b_.location = rest["pelvis"].inverted() @ Vector((sway, 0, lift)); b_.keyframe_insert("location", frame=f)
        feet.append((place(w)["foot_l"].y, p))
    carried = [y for y, p in feet if 12 <= p <= 42]; fast = (carried[-1] - carried[0]) / ((len(carried) - 1) / fps)
    print("GAIT", who, walk["source"], frames, "frames, hips", round(min(highs), 3), round(max(highs), 3), "metres a second", round(fast, 3), "slides", [round((b - a) * fps, 2) for a, b in zip(carried, carried[1:])])
    rig.animation_data.action = None
    for p in rig.pose.bones: p.matrix_basis.identity()
    return new, fast
