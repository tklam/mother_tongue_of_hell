class_name Manner
extends SkeletonModifier3D
## A way of standing and moving of one's own, laid over the motion that everybody shares: how somebody
## leans, holds the head and sets the feet, a slow sway at their own pace, and a body that gives way when it is hit.

## Degrees. lean, head: forward, turn, tilt. feet: apart, left forward, right forward. pace: 1 is the shared one.
const WAYS := {
	"Player": {lean = Vector3(3, 0, 0), head = Vector3(-2, 0, 1), feet = Vector3(1, 4, -3), pace = 1.0, sway = .8, quick = 4.0},
	"Barbarian": {lean = Vector3(-4, 5, 1), head = Vector3(3, -7, -2), feet = Vector3(6, 0, 2), pace = .72, sway = .6, quick = 2.6},
	"Knight": {lean = Vector3(1, -7, -4), head = Vector3(-3, 9, 5), feet = Vector3(0, -5, 7), pace = .9, sway = 1.0, quick = 3.4},
	"Mage": {lean = Vector3(-1, 4, 2), head = Vector3(5, -4, -7), feet = Vector3(-1, 3, 0), pace = .82, sway = 1.2, quick = 3.0},
	"Rogue": {lean = Vector3(6, -5, 3), head = Vector3(-7, 6, 4), feet = Vector3(3, 8, -5), pace = 1.28, sway = 1.5, quick = 5.6},
}
var way: Dictionary = WAYS.Player
var time := randf() * 100
var bend := 0.0                    # how far the body gives way just now, in degrees
var speed := 0.0
var anim: AnimationPlayer
var stands := 1.0                  # 0 when walking: the feet have their own places then

## Gives a model its manner, if it has the bones. Call it before anything else that moves the arms.
static func give(model: Node, who: String) -> Manner:
	var bones := model.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty() or not WAYS.has(who) or ["spine_01", "spine_03", "neck_01", "head", "thigh_l", "thigh_r"].any(func(b): return bones[0].find_bone(b) < 0):
		return null
	var m := Manner.new()
	m.way = WAYS[who]
	bones[0].add_child(m)
	for a: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		a.speed_scale = m.way.pace
		m.anim = a
	return m

## Bends the body: forward when landing (above 0), back when something flies from the hands (below 0).
func hit(force: float) -> void:
	speed += force * 60

func turn(s: Skeleton3D, bone: String, by: Vector3) -> void:
	var i := s.find_bone(bone)
	var t := s.get_bone_global_pose(i)
	t.basis = Basis.from_euler(by * PI / 180) * t.basis
	s.set_bone_global_pose(i, t)

func _process_modification_with_delta(dt: float) -> void:
	var s := get_skeleton()
	if s == null:
		return
	dt = minf(dt, .05)
	time += dt * way.pace
	speed += (-bend * 70 - speed * 9) * dt
	bend = clampf(bend + speed * dt, -14, 26)
	var a := time * .9
	var drift: Vector3 = Vector3(sin(a * .83), sin(a * .57 + 1) * 1.6, sin(a * .71 + 2)) * way.sway
	# Now and then the eyes go somewhere else, and the head with them.
	var look: Vector3 = Vector3(sin(a * .41 + 4) * 1.5, (smoothstep(.2, .6, sin(a * .67)) - smoothstep(.3, .7, sin(a * .49 + 3))) * 7, sin(a * .37) * 2) * way.sway
	var walks := is_instance_valid(anim) and anim.current_animation in ["walk", "jog"]
	stands = move_toward(stands, 0.0 if walks else 1.0, dt * 4)
	for side in 2:
		var leg: String = ["thigh_l", "thigh_r"][side]
		turn(s, leg, Vector3(-way.feet[1 + side], 0, way.feet.x * (1 if side == 0 else -1)) * stands)
	var lean: Vector3 = way.lean + drift + Vector3(bend, 0, 0)
	turn(s, "spine_01", lean * .5)
	turn(s, "spine_03", lean * .5)
	turn(s, "neck_01", (way.head + look) * .4)
	turn(s, "head", (way.head + look) * .6 - Vector3(bend * .5, 0, 0))
