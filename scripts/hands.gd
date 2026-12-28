class_name Hands
extends Node3D
## The player's own hands, seen while dragging tiles. Every swap makes another seal and feeds the
## light between them; a spelled word is thrown at the demon. Each hand is one skinned mesh, so the
## pair costs two draws.

const SPREAD := [40.0, 4.0, 0.0, -4.0, -9.0]     # degrees, thumb first
const QUICK := 26.0               # how fast the fingers reach the next seal
const LINGER := .45               # seconds the hands stay up after the drag

## For each hand: place of the wrist, turn in degrees, and how far thumb, index, middle, ring and
## little finger curl (0 straight, 1 in the fist). Written for the left hand; the right is its
## mirror image unless given too. Last, how the pair is turned. Fingers point up (+Y), the palm faces the other hand (+X), the thumb the player (+Z).
const SEALS := {
	"prayer": [[Vector3(-.016, -.07, 0), Vector3(-8, 0, 0), [.1, 0, 0, 0, 0]], [], Vector3(-6, 42, 6)],
	"spear": [[Vector3(-.017, -.07, 0), Vector3(-4, 0, 0), [.7, 0, 0, 1, 1]], [], Vector3(-4, -40, -4)],
	"needle": [[Vector3(-.017, -.07, 0), Vector3(-4, 0, 0), [.8, 0, 1, 1, 1]], [], Vector3(-4, 38, 4)],
	"knot": [[Vector3(-.03, -.05, 0), Vector3(0, 0, -14), [.9, 1, 1, 1, 1]], [], Vector3(8, -28, 0)],
	"sun": [[Vector3(-.085, -.07, 0), Vector3(0, 90, -24), [0, .05, .1, .15, .25]], [], Vector3.ZERO],
	"horns": [[Vector3(-.055, -.07, 0), Vector3(0, 35, -22), [.9, 0, 1, 1, 0]], [], Vector3.ZERO],
	"arrow": [[Vector3(-.018, -.02, .06), Vector3(-58, 0, 0), [.3, 0, 0, 0, 0]], [], Vector3(12, -32, 0)],
	"gate": [[Vector3(-.012, -.03, -.02), Vector3(0, 20, 0), [.8, 0, 0, 1, 1]], [Vector3(-.11, -.05, .03), Vector3(0, 20, -80), [.9, 0, 1, 1, 1]], Vector3.ZERO],
	"stone": [[Vector3(-.1, .035, .01), Vector3(0, 0, -84), [.1, 0, 0, 0, 0]], [Vector3(-.005, -.1, 0), Vector3(0, 25, 0), [.9, 1, 1, 1, 1]], Vector3(10, 0, 0)],
	"claw": [[Vector3(-.075, -.06, 0), Vector3(0, 40, -10), [.3, .45, .4, .45, .5]], [], Vector3.ZERO],
}
const REST := [Vector3(-.09, -.42, .05), Vector3(-20, 20, -10), [.3, .3, .35, .4, .45]]
const THROW := [Vector3(-.1, -.05, -.12), Vector3(-12, 78, -6), [.3, .05, 0, .05, .1]]

static var skin_of_hand: Skin

var bones: Array[Skeleton3D] = []
var at: Array = [_copy(REST), _copy(REST)]      # where each hand is
var to: Array = [REST, REST]                    # and where it is going
var seal := ""
var spin := Quaternion.IDENTITY   # how the pair is turned
var spin_to := Quaternion.IDENTITY
var charge := 0.0                 # light gathered, 0 to 1
var tint := Color(1, .5, .15)
var left_up := 0.0                # seconds until the hands sink
var throwing := 0.0
var parted := 0.0                 # 1 as a new seal starts: the hands draw apart, then meet
var light: MeshInstance3D

func _init() -> void:
	var skin_mat := ShaderMaterial.new()
	skin_mat.shader = load("res://shaders/hand.gdshader")
	skin_mat.set_shader_parameter("skin", load("res://assets/hands/skin.png"))
	for side in 2:
		var s := Skeleton3D.new()
		add_child(s)
		var m := MeshInstance3D.new()
		m.mesh = build(s)
		m.material_override = skin_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(m)
		m.skin = skin_of_hand
		m.skeleton = NodePath("..")
		bones.append(s)
	light = Effects.halo(self, tint, 1.0, 1.0)
	visible = false

static func _copy(p: Array) -> Array:
	return [p[0], Quaternion(turn(p[1])), p[2].duplicate()]

static func turn(deg: Vector3) -> Basis:
	return Basis.from_euler(deg * PI / 180, EULER_ORDER_ZYX)

## Bone 0 is the wrist; then three for each finger, thumb first. The skin comes from the same body
## as the students (tools/make_hands.py), bare to the elbow as in a summer uniform.
static func build(s: Skeleton3D) -> ArrayMesh:
	var model: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/hands/hand.json"))
	var arrays: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array(), PackedFloat32Array(), PackedInt32Array()]
	var uvs := PackedVector2Array()
	for v in model.verts:
		# The forearm runs on, so that its end is never on the screen.
		arrays[0].append(Vector3(v[0], v[1] - (.4 if v[1] < -.23 else 0.0), v[2]))
		arrays[1].append(Vector3(v[3], v[4], v[5]).normalized())
		arrays[2].append(Color(1, 1, 1, 1))
		arrays[3].append_array(PackedInt32Array([int(v[8]), int(v[9]), int(v[10]), int(v[11])]))
		arrays[4].append_array(PackedFloat32Array([v[12], v[13], v[14], v[15]]))
		uvs.append(Vector2(v[6], v[7]))
	for i in model.tris:
		arrays[5].append(int(i))
	uvs.resize(arrays[0].size())
	s.add_bone("wrist")
	var binds: Array[Transform3D] = [Transform3D()]
	for f in 5:
		var parent := 0
		var spot := Transform3D()
		for k in 3:
			var j: Dictionary = model.joints[f * 3 + k]
			var at_rest := Transform3D(Basis(_v(j.x), _v(j.y), _v(j.z)).orthonormalized(), _v(j.at))
			binds.append(at_rest)
			# The model's fingers are a little bent; at rest these are straight and slightly spread.
			if k == 0:
				spot = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(SPREAD[f])), at_rest.origin)
			var b := s.add_bone("f%d%d" % [f, k])
			s.set_bone_parent(b, parent)
			s.set_bone_rest(b, spot)
			parent = b
			spot = Transform3D(Basis(), Vector3(0, j.length, 0))
	s.reset_bone_poses()
	var out := ArrayMesh.new()
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = arrays[0]
	a[Mesh.ARRAY_NORMAL] = arrays[1]
	a[Mesh.ARRAY_COLOR] = arrays[2]
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_BONES] = arrays[3]
	a[Mesh.ARRAY_WEIGHTS] = arrays[4]
	a[Mesh.ARRAY_INDEX] = arrays[5]
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	skin_of_hand = Skin.new()
	for i in binds.size():
		skin_of_hand.add_bind(i, binds[i].affine_inverse())
	return out

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

## Another seal, never the same twice running.
func next_seal(colour: Color) -> void:
	var names := SEALS.keys().filter(func(n): return n != seal)
	take(names[randi() % names.size()])
	tint = tint.lerp(colour, .5) if charge > 0 else colour
	charge = minf(1, charge + .13)

func take(name: String) -> void:
	seal = name
	var p: Array = SEALS[name]
	to = [p[0], p[1] if not p[1].is_empty() else p[0]]
	spin_to = Quaternion(turn(p[2]))
	left_up = LINGER
	throwing = 0
	parted = 1

## The word is spelled: both palms forward.
func cast() -> void:
	to = [THROW, THROW]
	spin_to = Quaternion.IDENTITY
	throwing = .32
	charge = 1
	left_up = .4

func hold() -> void:
	if seal != "":
		left_up = LINGER

func drop() -> void:
	to = [REST, REST]
	seal = ""

## Keeps the hands at a point of the screen, `tall` pixels high, whatever the camera's zoom.
func step(dt: float, camera: Camera3D, point: Vector2, tall: float) -> void:
	left_up -= dt
	if left_up <= 0 and seal != "":
		drop()
	if seal == "":
		charge = move_toward(charge, 0, dt * 3)
	throwing = maxf(0, throwing - dt)
	visible = seal != "" or at[0][0].distance_to(REST[0]) > .02
	if not visible:
		return
	var far := .5
	var s := camera.get_viewport().get_visible_rect().size
	# Metres that fill the wanted height at that distance; a hand with its wrist is about .3 tall.
	var view := 2 * far * tan(deg_to_rad(camera.fov) / 2)
	var size := view * tall / s.y / .24
	global_transform = Transform3D(camera.global_basis.orthonormalized().scaled_local(Vector3.ONE * size), camera.project_position(point, far))
	var k := 1 - exp(-QUICK * (1.0 if seal != "" else .35) * dt)
	spin = spin.slerp(spin_to, k)
	parted = move_toward(parted, 0, dt * 5)
	var pair := Transform3D(Basis(spin), Vector3(0, -.02 * sin(parted * PI), 0))
	for side in 2:
		var a: Array = at[side]
		var goal: Array = to[side]
		a[0] = a[0].lerp(goal[0], k)
		a[1] = a[1].slerp(Quaternion(turn(goal[1])), k)
		for f in 5:
			a[2][f] = lerpf(a[2][f], goal[2][f], k)
		var b := bones[side]
		var spot := Transform3D(Basis(a[1]), a[0] + Vector3(-.045, 0, 0) * sin(parted * PI))
		b.transform = pair * spot if side == 0 else pair * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO) * spot
		for f in 5:
			var curl: float = a[2][f]
			for j in 3:
				var bone := 1 + f * 3 + j
				var most: float = [.15, .3, .3][j] if f == 0 else [1.45, 1.75, 1.1][j]
				var way := Quaternion(Vector3.BACK, -most * curl)
				if f == 0 and j == 0:
					# The thumb lies down beside the fingers.
					way = Quaternion(Vector3.RIGHT, -.6 * curl) * way
				b.set_bone_pose_rotation(bone, b.get_bone_rest(bone).basis.get_rotation_quaternion() * way)
	light.visible = charge > .02
	light.material_override = Effects.light_mat("halo", tint, .7)
	var thrown := 1 - throwing / .32 if throwing > 0 else 0.0
	light.position = Vector3(0, .04, -.09).lerp(Vector3(0, .12, -.5), thrown)
	light.scale = Vector3.ONE * (.1 + .22 * charge + thrown * .3)
