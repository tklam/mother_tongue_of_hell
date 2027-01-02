"""The demons dance. The same joints and some of the moves of the game's scripts/dancer.gd, and louder ones for rock. Inside Blender."""
import os
from looks import *
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
BONES = dict(hips="pelvis", spine="spine_02", head="head", arm_l="upperarm_l", arm_r="upperarm_r", fore_l="lowerarm_l", fore_r="lowerarm_r", leg_l="thigh_l", leg_r="thigh_r", knee_l="calf_l", knee_r="calf_r", foot_l="foot_l", foot_r="foot_r")
PIECES = dict(spine="Body", head="Head", arm_l="ArmL", arm_r="ArmR", leg_l="LegL", leg_r="LegR", jaw="Jaw")
TALL = dict(imp=1.5, hound=1.35, gazer=1.5, wraith=2.0, brute=2.35, titan=2.5, bones=1.7, knight=1.8, rogue=1.75, witch=1.8, boss=6.5)      # metres on the stage; the students are 1.55
CALM, ROCK, BURST = ("sway", "nod", "waltz", "conduct"), ("bang", "stomp", "fist", "nod"), ("jump", "wave", "fist", "spin", "bang")
def euler(x=0, y=0, z=0): return Matrix.Rotation(y, 3, "Z") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(z, 3, (0, -1, 0))          # the game's angles: x forward, y round, z sideways

class Dancer:
    def __init__(self, kind, home, face=0.0, side=1, tall=None):
        before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{ROOT}/assets/demons/{kind}.glb"); new = [o for o in bpy.data.objects if o not in before]; self.kind, self.home, self.face, self.side = kind, Vector(home), face, side
        for o in [o for o in new if o.name.startswith("Icosphere")]: new.remove(o); bpy.data.objects.remove(o)
        self.root = bpy.data.objects.new(kind, None); bpy.context.scene.collection.objects.link(self.root); self.skel = next((o for o in new if o.type == "ARMATURE"), None); self.rest, self.pose = {}, {}; self.hop = self.turn = self.lean = 0.0; self.shift = Vector()
        bpy.context.view_layer.update(); meshes = [o for o in new if o.type == "MESH"]; top = max((o.matrix_world @ Vector(c)).z for o in meshes for c in o.bound_box); self.size = (tall or TALL[kind]) / top; self.tall = top
        for o in [o for o in new if o.parent is None]: o.parent = self.root
        for o in meshes: outlined(o, .0035 / self.size); [drawn(m) for m in o.data.materials[:len(o.data.materials) // 2]]
        if self.skel:
            act = next((a for a in bpy.data.actions if a.name.split(".")[0].startswith("idle") and a.users), None); rig = self.skel
            if rig.animation_data:
                strips = [s for t in rig.animation_data.nla_tracks for s in t.strips if s.action and s.action.name.startswith("idle")]; act = strips[0].action if strips else act
                for t in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(t)
                if act: rig.animation_data.action = act; (hasattr(rig.animation_data, "action_suitable_slots") and rig.animation_data.action_suitable_slots) and setattr(rig.animation_data, "action_slot", rig.animation_data.action_suitable_slots[0])
                bpy.context.scene.frame_set(0); bpy.context.view_layer.update(); kept = {b.name: b.matrix_basis.copy() for b in rig.pose.bones}; rig.animation_data_clear()
                for b in rig.pose.bones: b.matrix_basis = kept[b.name]
                bpy.context.view_layer.update()
            for j, b in BONES.items():
                b = rig.pose.bones.get(b)
                if b: up = b.parent.matrix.to_3x3().normalized() if b.parent else Matrix.Identity(3); base = (b.parent.bone.matrix_local.inverted() @ b.bone.matrix_local if b.parent else b.bone.matrix_local).to_3x3(); self.rest[j] = (b, up, up.inverted() @ b.matrix.to_3x3().normalized(), base.inverted()); b.rotation_mode = "QUATERNION"
        else:
            named = {o.name.split(".")[0]: o for o in new}
            for j, p in PIECES.items():
                if p in named: o = named[p]; o.rotation_mode = "QUATERNION"; self.rest[j] = (o, o.matrix_basis.to_3x3().normalized())
        self.legs = "leg_l" in self.rest
    def bend(self, j, a):
        if self.skel: b, up, was, base = self.rest[j]; b.rotation_quaternion = (base @ up.inverted() @ euler(*a) @ up @ was).to_quaternion()
        else: o, was = self.rest[j]; o.rotation_quaternion = (euler(*a) @ was).to_quaternion()
    def dance(self, beat, move, dt, strength=1.0, on_=1.0):
        """beat counts from the beginning of the song; strength: small in quiet parts; on_: 0 when the music stops, and then they stand still."""
        on = beat % 1; even = int(beat // 1) % 2 == 0; dip = math.exp(-on * 4) if on < .8 else (on - .8) * 2.2; swing = math.sin(beat * math.pi) * self.side; fast = math.sin(beat * math.tau); p = {}; up = spin = tilt = 0.0; away = Vector(); bar = beat % 4
        if move == "sway": tilt = swing * .12; p = dict(spine=(0, swing * .25, swing * .14), arm_l=(0, 0, .6 + swing * .5), arm_r=(0, 0, -.6 + swing * .5), head=(0, 0, -swing * .25))
        elif move == "waltz": a = beat * math.tau / 8 * self.side; away = Vector((math.sin(a) * .3, .22 - math.cos(a) * .22, 0)); spin = math.sin(a) * .7; p = dict(arm_l=(-1.1, 0, .5), fore_l=(-1.1, 0, 0), arm_r=(-.35, 0, -1.25), fore_r=(-.25, 0, 0), head=(-.08, 0, swing * .1))
        elif move == "conduct": ask = math.sin(beat * math.tau / 8); p = dict(arm_r=(-1.15 + dip * .4, 0, -.35 - swing * .3), fore_r=(-.9 + dip * .35, 0, 0), arm_l=(-.9 - ask * .35, 0, .35 + ask * .2), fore_l=(-.95, 0, 0), head=(dip * .12, swing * .12, 0))
        elif move == "wave": tilt = swing * .08; p = dict(arm_l=(0, 0, 2.6 - swing * .45), arm_r=(0, 0, -2.6 - swing * .45), spine=(0, 0, -swing * .12), head=(-.15, 0, -swing * .2))
        elif move == "spin": u = min(1, max(0, (bar - 2) / 1.5)); spin = math.tau * smooth(u) * self.side; up = math.sin(u * math.pi) * .16; wide = math.sin(min(1, max(0, (bar - 1.5) / 2.3)) * math.pi); p = dict(arm_l=(-.3, 0, .3 + wide * 1.2), arm_r=(-.3, 0, -.3 - wide * 1.2), head=(dip * .15, 0, 0))
        elif move == "nod": p = dict(head=(dip * .5, 0, 0), spine=(dip * .12, 0, 0), arm_l=(-1.0 - fast * .12, 0, .1), arm_r=(-1.0 + fast * .12, 0, -.1), fore_l=(-.7, 0, 0), fore_r=(-.7, 0, 0))
        elif move == "bang": p = dict(head=(-.25 + dip * .95, 0, swing * .12), spine=(.10 + dip * .38, 0, 0), arm_l=(-.5 - dip * .3, 0, .35), arm_r=(-.5 - dip * .3, 0, -.35), fore_l=(-1.3, 0, 0), fore_r=(-1.3, 0, 0))          # hair or no hair
        elif move == "fist": r, l = ("arm_r", "arm_l") if self.side > 0 else ("arm_l", "arm_r"); p = {r: (-2.75 + dip * .75, 0, -.12 * self.side), r.replace("arm", "fore"): (-.25 - dip * .7, 0, 0), l: (-.3, 0, .3 * self.side), l.replace("arm", "fore"): (-.9, 0, 0), "head": (-.2 + dip * .25, 0, 0), "spine": (dip * .1, 0, -.06 * self.side)}
        elif move == "stomp": tilt = swing * .10; p = dict(spine=(.18, swing * .2, 0), arm_l=(-.6 + swing * .6, 0, .5), arm_r=(-.6 - swing * .6, 0, -.5), fore_l=(-1.2, 0, 0), fore_r=(-1.2, 0, 0), head=(dip * .3, 0, -swing * .1))
        elif move == "jump": air = math.sin(on * math.pi); up = air * .20; p = dict(arm_l=(-.4, 0, 2.3 + air * .5), arm_r=(-.4, 0, -2.3 - air * .5), head=(-.15 + dip * .2, 0, 0), spine=(dip * .15, 0, 0))
        strength *= on_; up *= on_; tilt *= on_; away *= on_; spin *= on_; fast *= on_; swing *= on_
        p = {j: tuple(x * strength for x in a) for j, a in p.items()}; knee = (.10 + dip * .34) * strength; lift = dict(stomp=.75, jump=0.0).get(move, .35) * strength
        if self.skel:
            for s, mine in (("_l", even), ("_r", not even)): k = knee + (lift * math.sin(on * math.pi) if mine else 0); p["leg" + s], p["knee" + s], p["foot" + s] = (-k, 0, 0), (k * 2, 0, 0), (-k, 0, 0)
            up -= self.tall * .47 * (1 - math.cos(knee)) / (self.tall / 2)
        elif self.legs: step = (lift + .05) * .7 * math.sin(on * math.pi); p["leg_l"], p["leg_r"] = (-step * even, 0, 0), (-step * (not even), 0, 0)
        else: up += .18 + .12 * on_ * math.sin(beat * math.pi)                # those without legs float
        p["jaw"] = (max(0, fast) * .25, 0, 0); e = 1.0 if dt <= 0 else 1 - math.exp(-dt * 14)
        for j in self.rest: old, new = self.pose.get(j, (0, 0, 0)), p.get(j, (0, 0, 0)); self.pose[j] = tuple(a + (b - a) * e for a, b in zip(old, new)); self.bend(j, self.pose[j])
        self.hop += (up - self.hop) * e; self.turn = spin if move == "spin" else self.turn % math.tau * (1 - e) + spin * e if self.turn % math.tau < math.pi else (self.turn % math.tau - math.tau) * (1 - e) + spin * e; self.lean += (tilt - self.lean) * e; self.shift += (away - self.shift) * e
        self.root.location = self.home + self.shift + Vector((swing * .08, 0, self.hop * self.tall * self.size / 2)); self.root.rotation_euler = (0, 0, 0); self.root.matrix_world = Matrix.Translation(self.root.location) @ euler(0, self.face + self.turn, self.lean).to_4x4() @ Matrix.Scale(self.size, 4)
