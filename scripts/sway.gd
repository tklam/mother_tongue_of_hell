class_name Sway
extends SpringBoneSimulator3D
## Hair and skirts that swing, on the springs that Mazat gives its people. How stiff they are, and which parts of the body they must not go
## through, is in data/springs.json, written by tools/make_mazat_people.py. A light wind keeps them from ever being quite still.
const FAR := 26.0                  # metres from the camera beyond which nobody would see it
const WIND := .05
const TRAIL := .035                # how much they stay behind when their owner moves, for each metre a second
const MOST := .3
const LOOSE := .3                 # Mazat's hair hardly moves at a walk; this is what is left of its stiffness

static var _all := {}

var who: Node3D
var was := Vector3.INF
var going := Vector3.ZERO          # metres a second, smoothed
var clock := randf() * 60

static func teach(model: Node3D, name: String) -> Sway:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string("res://data/springs.json"))
	var bones := model.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty() or not _all.has(name):
		return null
	var s := Sway.new()
	s.who = model
	s.name = "Sway"
	bones[0].add_child(s)
	s.build(bones[0], _all[name])
	return s

static func of(model: Node) -> Sway:
	var found := model.find_children("Sway", "SpringBoneSimulator3D", true, false)
	return found[0] if not found.is_empty() else null

func build(body: Skeleton3D, d: Dictionary) -> void:
	var balls := {}
	for c in d.chains:
		for h in c.hits:
			if balls.has(h):
				continue
			var ball: Dictionary = d.hits[int(h)]
			var i := body.find_bone(ball.bone)
			if i < 0:
				continue
			var n := SpringBoneCollisionSphere3D.new()
			n.radius = ball.radius
			add_child(n)
			n.bone_name = ball.bone
			# The file has it along the axes of the whole body.
			n.position_offset = body.get_bone_global_rest(i).basis.inverse() * Vector3(ball.at[0], ball.at[1], ball.at[2])
			balls[h] = n
	var chains: Array = d.chains.filter(func(c): return c.bones.all(func(b): return body.find_bone(b) >= 0))
	setting_count = chains.size()
	for i in chains.size():
		var c: Dictionary = chains[i]
		set_root_bone_name(i, c.bones[0])
		set_end_bone_name(i, c.bones[-1])
		set_extend_end_bone(i, not c.tip)
		set_end_bone_direction(i, BONE_DIRECTION_FROM_PARENT)
		set_end_bone_length(i, .07)
		set_center_from(i, CENTER_FROM_NODE)        # as in Mazat: a jump to another place does not fling them
		set_center_node(i, get_path_to(who))
		set_stiffness(i, c.stiffness * (1.0 if c.skirt else LOOSE))
		set_drag(i, maxf(c.drag, .25) if c.skirt else .35)
		set_gravity(i, 0)
		set_radius(i, c.radius)
		set_enable_all_child_collisions(i, false)
		var hits: Array = c.hits.filter(func(h): return balls.has(h))
		set_collision_count(i, hits.size())
		for k in hits.size():
			set_collision_path(i, k, get_path_to(balls[hits[k]]))

func _process(dt: float) -> void:
	if not is_instance_valid(who) or not who.is_inside_tree():
		return
	var eye := get_viewport().get_camera_3d()
	var at := who.global_position
	active = eye == null or eye.global_position.distance_to(at) < FAR
	if not active or dt <= 0:
		was = at
		return
	clock += dt
	if was != Vector3.INF and was.distance_to(at) < 2:
		going = going.lerp((at - was) / dt, minf(1, dt * 7))
	was = at
	var wind := Vector3(sin(clock * .9) + .5 * sin(clock * 2.3), 0, cos(clock * .7) + .5 * sin(clock * 1.7)) * WIND
	external_force = wind + (going * -TRAIL).limit_length(MOST)
	external_force.y = minf(external_force.y, 0)      # nothing blows a skirt upwards
