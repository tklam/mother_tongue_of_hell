class_name Gaze
extends SkeletonModifier3D
## Eyes that move: they follow something, or wander from one thing to the next in quick jumps, as eyes do.
const SIDE := 11.0                 # degrees at the most; Mazat's own limits
const UP := 9.0

var target: Node3D                 # what it looks at, if that is in front of it
var player := false                # or whoever is playing
var clock := 0.0
var next := 0.0
var away := Vector2.ZERO           # where the eyes wander, -1 to 1
var now := Vector2.ZERO

static func teach(model: Node) -> void:
	var bones := model.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty() or ["eye_l", "eye_r", "head"].any(func(b): return bones[0].find_bone(b) < 0):
		return
	var g := Gaze.new()
	g.name = "Gaze"
	bones[0].add_child(g)

static func of(model: Node) -> Gaze:
	var found := model.find_children("Gaze", "SkeletonModifier3D", true, false)
	return found[0] if not found.is_empty() else null

## `what`: a thing to look at; or null, to look at the player if `you`, or else at nothing much.
static func follow(model: Node, what: Node3D, you := false) -> void:
	var g := of(model)
	if g:
		g.target = what
		g.player = you

func _process_modification_with_delta(dt: float) -> void:
	var s := get_skeleton()
	clock += dt
	if clock > next:
		next = clock + randf_range(.5, 2.6)
		away = Vector2(randfn(0, .35), randfn(0, .2)) if randf() < .65 else Vector2.ZERO
	var head := s.global_transform * s.get_bone_global_pose(s.find_bone("head"))
	var rest := s.get_bone_global_rest(s.find_bone("head")).basis
	var turned := (head.basis * rest.inverse()).orthonormalized()      # how the head is turned from facing +z
	var want := away
	var at: Node3D = target if is_instance_valid(target) else (get_viewport().get_camera_3d() if player else null)
	if at and at.is_inside_tree():
		var way := turned.inverse() * (at.global_position + (Vector3.UP * 1.5 if at is Demon else Vector3.ZERO) - head.origin - turned.y * .06)
		if way.z > .2 * way.length() and way.length() < 60:
			want = Vector2(atan2(way.x, way.z), atan2(way.y, Vector2(way.x, way.z).length())) / (PI / 5) + away * .12
	now = now.lerp(want.limit_length(1), minf(1, dt * 28))
	var turn := Basis(Vector3.UP, deg_to_rad(now.x * SIDE)) * Basis(Vector3.RIGHT, deg_to_rad(-now.y * UP))
	var body := turned if s.global_transform.basis == Basis.IDENTITY else (s.global_transform.basis.orthonormalized().inverse() * turned)
	for b in ["eye_l", "eye_r"]:
		var i := s.find_bone(b)
		var t := s.get_bone_global_pose(i)
		t.basis = body * turn * s.get_bone_global_rest(i).basis
		s.set_bone_global_pose(i, t)
