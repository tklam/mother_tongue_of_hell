class_name Lightning
extends Node3D
## Forked lightning far behind the rooftops, with the thunder coming after it. Whoever owns it calls
## step(), so it stands still when the game does.

const FAR := 118.0                 # the player's eye sees 140 m
const LASTS := .55                 # seconds a bolt can be seen

var glow := 0.0                    # how much it lights the street now, 0 to 1
var next := randf_range(2, 5)
var often := [6.0, 15.0]           # seconds from one to the next
var hush := false                  # someone is speaking: thunder keeps down
var age := LASTS
var rolls: Array = []              # seconds until each thunder
var mesh := MeshInstance3D.new()
var mat := ShaderMaterial.new()
var sound := AudioStreamPlayer.new()

func _init() -> void:
	mat.shader = load("res://shaders/lightning.gdshader")
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visible = false
	add_child(mesh)
	sound.stream = load("res://assets/sounds/thunder.wav")
	sound.max_polyphony = 2
	add_child(sound)

func step(dt: float, eye: Transform3D) -> void:
	next -= dt
	if next <= 0:
		next = randf_range(often[0], often[1])
		strike(eye)
	age += dt
	mesh.visible = age < LASTS
	# One stroke, a dip, one weaker stroke, then it fades: never a strobe.
	var k := age / LASTS
	var power := 0.0 if k >= 1 else (1.0 - k * 2.2 if k < .22 else .75 * (1 - (k - .22) / .78))
	mat.set_shader_parameter("power", power)
	glow = power if mesh.visible else 0.0
	for i in range(rolls.size() - 1, -1, -1):
		rolls[i] -= dt
		if rolls[i] <= 0:
			rolls.remove_at(i)
			sound.pitch_scale = randf_range(.6, .85)
			sound.volume_db = -20.0 if hush else -11.0
			sound.play()

## A new bolt, mostly where the eye is looking.
func strike(eye: Transform3D, off := INF, loud := true) -> void:
	var ahead := -eye.basis.z
	var turn := off
	if off == INF:
		turn = randf_range(-.5, .5) if randf() < .7 else randf() * TAU
	var way := Vector3(ahead.x, 0, ahead.z).normalized().rotated(Vector3.UP, turn)
	if way == Vector3.ZERO:
		way = Vector3.FORWARD
	mesh.position = Vector3(eye.origin.x, 0, eye.origin.z) + way * FAR
	mesh.basis = Basis.looking_at(way)
	mesh.mesh = draw()
	age = 0
	if loud:
		rolls.append(randf_range(.7, 1.8))

func draw() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(randf_range(-9, 9), randf_range(66, 84), 0)
	var end := Vector3(top.x + randf_range(-22, 22), -4, 0)
	var main := jagged(top, end, 6, 9.0)
	ribbon(st, main, 2.6, 1.0, .7)
	for i in randi_range(3, 5):
		var at: int = randi_range(6, int(main.size() * .7))
		var side := -1.0 if randf() < .5 else 1.0
		var long := randf_range(10, 26)
		var twig := jagged(main[at], main[at] + Vector3(side * long * randf_range(.5, .9), -long, 0), 4, long * .16)
		ribbon(st, twig, 1.5, .7, 0.0)
	# The cloud it comes from lights up.
	st.set_uv2(Vector2(1, 0))
	st.set_color(Color.WHITE)
	var c := top + Vector3(0, -3, -1)
	var q := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(q[i] * .5 + Vector2(.5, .5))
		st.add_vertex(c + Vector3(q[i].x * 52, q[i].y * 24, 0))
	return st.commit()

## A line broken in the middle again and again.
func jagged(a: Vector3, b: Vector3, times: int, sway: float) -> Array:
	var p := [a, b]
	for t in times:
		var q := [p[0]]
		for i in range(1, p.size()):
			var mid: Vector3 = p[i - 1].lerp(p[i], randf_range(.4, .6))
			q.append(mid + Vector3(randf_range(-1, 1) * sway, randf_range(-.3, .3) * sway, 0))
			q.append(p[i])
		p = q
		sway *= .52
	return p

func ribbon(st: SurfaceTool, p: Array, wide: float, bright: float, last: float) -> void:
	st.set_uv2(Vector2.ZERO)
	var sides := []
	for i in p.size():
		var d: Vector3 = (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var k := float(i) / (p.size() - 1)
		var s := Vector3(-d.y, d.x, 0) * wide * lerpf(1, .45, k) / 2
		sides.append([p[i] - s, p[i] + s, bright * lerpf(1, last, k)])
	for i in range(1, sides.size()):
		for v in [[i - 1, 0], [i - 1, 1], [i, 1], [i - 1, 0], [i, 1], [i, 0]]:
			st.set_uv(Vector2(v[1], 0))
			st.set_color(Color(1, 1, 1, sides[v[0]][2]))
			st.add_vertex(sides[v[0]][v[1]])
