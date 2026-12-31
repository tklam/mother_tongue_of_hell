class_name Joy
extends SkeletonModifier3D
## Jumps for joy, arms in the air, over whatever motion is playing: knees bend, up, down, and again.

const ROUND := .95                 # seconds from one jump to the next
const LEG := .82                   # metres of leg that bend

var who: Node3D
var ground := 0.0
var high := .28                    # metres
var clock := 0.0
var pace := 1.0
var much := 0.0                    # eases in
var left := 99                     # jumps still to do

## Makes somebody jump, after `wait` seconds.
static func give(n: Node3D, wait := 0.0, height := .28, times := 99) -> Joy:
	var bones := n.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty() or ["upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"].any(func(b): return bones[0].find_bone(b) < 0):
		return null
	var j := Joy.new()
	j.who = n
	j.ground = n.position.y
	j.high = height
	j.clock = -wait
	j.pace = randf_range(.9, 1.1)
	j.left = times
	bones[0].add_child(j)
	Face.show(n, "joy")
	return j

## How deep the knees bend (radians at the hip), how high the feet are, and how far the arms are up, at a moment of the round.
static func at(t: float, height: float) -> Array:
	if t < .3:
		var k := sin(t / .3 * PI)
		return [.62 * k, 0.0, lerpf(.55, .15, k) if t < .15 else lerpf(.15, 1.0, (t - .15) / .15)]
	if t < .8:
		var a := (t - .3) / .5
		return [.18 * sin(a * PI), height * 4 * a * (1 - a), 1.0]
	var b := (t - .8) / .2
	return [.42 * sin(b * PI), 0.0, lerpf(1.0, .55, b)]

func _process_modification_with_delta(dt: float) -> void:
	var s := get_skeleton()
	if s == null or not is_instance_valid(who):
		return
	clock += minf(dt, .05) * pace
	if clock <= 0:
		return
	var over := clock / ROUND >= left
	much = move_toward(much, 0.0 if over else 1.0, dt * 5)
	var now := at(fposmod(clock, ROUND) / ROUND, high) if not over else [0.0, 0.0, .55]
	var k: float = now[0] * much
	who.position.y = ground + now[1] * much - LEG * (1 - cos(k)) * who.scale.y
	for e in ["_l", "_r"]:
		var side := 1.0 if e == "_l" else -1.0
		spin(s, "thigh" + e, Quaternion(Vector3.RIGHT, -k))
		spin(s, "calf" + e, Quaternion(Vector3.RIGHT, k * 2 + (.7 * now[1] / maxf(.01, high)) * much))      # in the air the heels go back
		spin(s, "foot" + e, Quaternion(Vector3.RIGHT, -k + .5 * now[1] / maxf(.01, high) * much))
		point(s, "upperarm" + e, "lowerarm" + e, Vector3(side * .55, .95, .3), now[2] * much)
		point(s, "lowerarm" + e, "hand" + e, Vector3(side * .15, 1, .12), now[2] * much)

func spin(s: Skeleton3D, bone: String, by: Quaternion) -> void:
	var i := s.find_bone(bone)
	var t := s.get_bone_global_pose(i)
	t.basis = Basis(by) * t.basis
	s.set_bone_global_pose(i, t)

## Turns a bone so that the next one lies in a direction.
func point(s: Skeleton3D, bone: String, next: String, to: Vector3, share: float) -> void:
	var i := s.find_bone(bone)
	var t := s.get_bone_global_pose(i)
	var now := (s.get_bone_global_pose(s.find_bone(next)).origin - t.origin).normalized()
	# By way of the side, never through the body.
	var way := now.slerp(Vector3(signf(to.x), 0, .25).normalized(), minf(1, share * 2)) if share < .5 else Vector3(signf(to.x), 0, .25).normalized().slerp(to.normalized(), share * 2 - 1)
	t.basis = Basis(Quaternion(now, way.normalized())) * t.basis
	s.set_bone_global_pose(i, t)
