class_name Dancer
extends Node3D
## A demon off duty, or a student. Their limbs are moved here, to the beat.
## Skeletons (students and the dead) are turned bone by bone, the others piece by piece.

const MOVES := ["sway", "waltz", "conduct", "bow", "wave", "spin", "nod"]
const BONES := {"hips": "pelvis", "spine": "spine_02", "head": "head", "arm_l": "upperarm_l", "arm_r": "upperarm_r", "fore_l": "lowerarm_l", "fore_r": "lowerarm_r",
	"leg_l": "thigh_l", "leg_r": "thigh_r", "knee_l": "calf_l", "knee_r": "calf_r", "foot_l": "foot_l", "foot_r": "foot_r"}
const PIECES := {"spine": "Body", "head": "Head", "arm_l": "ArmL", "arm_r": "ArmR", "leg_l": "LegL", "leg_r": "LegR", "jaw": "Jaw"}

var kind := ""
var model: Node3D
var skel: Skeleton3D
var rest := {}                     # joint -> how it stands when still
var frame := {}                    # bone index -> its parent's turn, when still
var joints := {}                   # joint -> bone index or piece
var tall := 2.0
var home := Vector3.ZERO
var face := 0.0
var side := 1.0                    # some do it mirrored
var pose := {}                     # joint -> angles, eased from one move to the next
var hop := 0.0
var turn := 0.0
var lean := 0.0
var shift := Vector3.ZERO          # a step away from its place
var student := false
var own: AnimationPlayer           # a player's own model with other bones dances its own dance

func setup(k: String) -> void:
	kind = k
	student = k in Wardrobe.HEROES
	model = Wardrobe.model(k if student else Demon.KINDS[k].get("model", k))
	add_child(model)
	tall = maxf(.5, Wardrobe.reach(model).end.y)
	var anims := model.find_children("*", "AnimationPlayer", true, false)
	if not anims.is_empty():
		anims[0].play("idle")
		anims[0].seek(0, true)
		anims[0].active = false       # stands as in "idle", and from there on the beat takes over
	var bones := model.find_children("*", "Skeleton3D", true, false)
	if not bones.is_empty():
		skel = bones[0]
		for j in BONES:
			var b := skel.find_bone(BONES[j])
			if b >= 0:
				joints[j] = b
				rest[j] = skel.get_bone_pose_rotation(b)
				frame[j] = skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.get_rotation_quaternion() if skel.get_bone_parent(b) >= 0 else Quaternion.IDENTITY
	if joints.is_empty():
		skel = null
		for j in PIECES:
			var n := model.find_child(PIECES[j], true, false) as Node3D
			if n:
				joints[j] = n
				rest[j] = n.transform
	if joints.is_empty() and not anims.is_empty() and anims[0].has_animation("cheer"):
		own = anims[0]
		own.active = true
		own.get_animation("cheer").loop_mode = Animation.LOOP_LINEAR
		own.play("cheer")

func bend(joint: String, angles: Vector3) -> void:
	if not joints.has(joint):
		return
	if skel:
		# Turned about the model's own axes, whichever way the bone lies.
		var f: Quaternion = frame[joint]
		skel.set_bone_pose_rotation(joints[joint], f.inverse() * Quaternion.from_euler(angles) * f * rest[joint])
	else:
		var t: Transform3D = rest[joint]
		joints[joint].transform = Transform3D(Basis.from_euler(angles) * t.basis, t.origin)

## `beat` counts the beats since the music began, `move` is one of MOVES.
func dance(beat: float, move: String, dt: float) -> void:
	var on := fposmod(beat, 1.0)
	var even := int(floorf(beat)) % 2 == 0
	var dip := exp(-on * 4) if on < .8 else (on - .8) * 2.2        # down on the beat, up between
	var swing := sin(beat * PI) * side                    # left on one beat, right on the next
	var fast := sin(beat * TAU)
	var p := {}
	var up := 0.0
	var spin := 0.0
	var tilt := 0.0
	var away := Vector3.ZERO
	# Arms: x swings them to the front (minus), z lifts them out to the side.
	match move:
		"sway":
			tilt = swing * .12
			p = {"spine": Vector3(0, swing * .25, swing * .14), "arm_l": Vector3(0, 0, .6 + swing * .5), "arm_r": Vector3(0, 0, -.6 + swing * .5), "head": Vector3(0, 0, -swing * .25)}
		"waltz":
			# In a small round, one arm as if about somebody's waist, the other held out.
			var a := beat * TAU / 8 * side
			away = Vector3(sin(a) * .3, 0, cos(a) * .22 - .22)
			spin = sin(a) * .7
			tilt = swing * .05
			p = {"arm_l": Vector3(-1.1, 0, .5), "fore_l": Vector3(-1.1, 0, 0), "arm_r": Vector3(-.35, 0, -1.25), "fore_r": Vector3(-.25, 0, 0), "head": Vector3(-.08, 0, swing * .1)}
		"conduct":
			# Beats time with one hand, and with the other asks for more, or for less.
			var ask := sin(beat * TAU / 8)
			p = {"arm_r": Vector3(-1.15 + dip * .4, 0, -.35 - swing * .3), "fore_r": Vector3(-.9 + dip * .35, 0, 0), "arm_l": Vector3(-.9 - ask * .35, 0, .35 + ask * .2), "fore_l": Vector3(-.95, 0, 0), "head": Vector3(dip * .12, swing * .12, 0), "spine": Vector3(0, swing * .08, 0)}
		"bow":
			# Down for two beats, up again, and a while of swaying with the arms open.
			var low := smoothstep(0, 1.6, fposmod(beat, 8.0)) - smoothstep(2.4, 4.0, fposmod(beat, 8.0))
			p = {"spine": Vector3(low * .75, 0, swing * .08 * (1 - low)), "head": Vector3(low * .3, 0, -swing * .1), "arm_l": Vector3(-low * .7, 0, .35 + low * .3), "fore_l": Vector3(-low * 1.2, 0, 0), "arm_r": Vector3(low * .3, 0, -.4 - low * .6)}
		"wave":
			# Both arms overhead, from side to side.
			tilt = swing * .08
			p = {"arm_l": Vector3(0, 0, 2.6 - swing * .45), "arm_r": Vector3(0, 0, -2.6 - swing * .45), "spine": Vector3(0, 0, -swing * .12), "head": Vector3(-.15, 0, -swing * .2)}
		"spin":
			# Two beats in place, a full turn, and a landing.
			var bar := fposmod(beat, 4.0)
			spin = TAU * smoothstep(0, 1, clampf((bar - 2) / 1.5, 0, 1)) * side
			up = sin(clampf((bar - 2) / 1.5, 0, 1) * PI) * .16
			var open := sin(clampf((bar - 1.5) / 2.3, 0, 1) * PI)
			p = {"arm_l": Vector3(-.3, 0, .3 + open * 1.2), "arm_r": Vector3(-.3, 0, -.3 - open * 1.2), "head": Vector3(dip * .15, 0, 0)}
		"nod":
			p = {"head": Vector3(dip * .5, 0, 0), "spine": Vector3(dip * .12, 0, 0), "arm_l": Vector3(-1.0 - fast * .12, 0, .1), "arm_r": Vector3(-1.0 + fast * .12, 0, -.1), "fore_l": Vector3(-.7, 0, 0), "fore_r": Vector3(-.7, 0, 0)}
	# The feet keep the beat whatever the arms do: knees give, and one heel lifts, then the other.
	var knee := .06 + dip * .2 if student else .12 + dip * .38
	if skel:
		for s in [["_l", even], ["_r", not even]]:
			var k := knee + ((.2 if student else .35) * sin(on * PI) if s[1] else 0.0)
			p["leg" + s[0]] = Vector3(-k, 0, 0)
			p["knee" + s[0]] = Vector3(k * 2, 0, 0)
			p["foot" + s[0]] = Vector3(-k, 0, 0)
		up -= tall * .47 * (1 - cos(knee))
	elif own:
		up = 0.0
	elif joints.has("leg_l"):
		var step := .22 * sin(on * PI)
		p["leg_l"] = Vector3(-step if even else 0.0, 0, 0)
		p["leg_r"] = Vector3(0.0 if even else -step, 0, 0)
	else:
		up += .18 + .12 * sin(beat * PI)         # those without legs float
	p["jaw"] = Vector3(maxf(0, fast) * .25, 0, 0)
	var ease_in := 1.0 if dt <= 0 else 1 - exp(-dt * 7.0)
	for j in joints:
		pose[j] = pose.get(j, Vector3.ZERO).lerp(p.get(j, Vector3.ZERO), ease_in)
		bend(j, pose[j])
	hop = lerpf(hop, up * tall / 2, ease_in)
	turn = spin if move == "spin" else lerp_angle(turn, spin, ease_in)
	lean = lerpf(lean, tilt, ease_in)
	shift = shift.lerp(away, ease_in)
	position = home + shift + Vector3(swing * .1, hop, 0)
	rotation = Vector3(0, face + turn, lean)
