class_name Effects
extends RefCounted
## Short-lived visual effects, and the weather.

const HEIGHT := {"rain": 9.0, "snow": 6.0, "ash": 5.0, "embers": -.5, "motes": 1.5, "dust": 2.0}

static var _mats := {}

## Banks of cloud, lit from below in the colour of the horizon.
static func clouds(sky: ProceduralSkyMaterial, horizon: Color) -> void:
	sky.sky_cover = load("res://assets/sky/clouds.png")
	sky.sky_cover_modulate = Color(horizon.r, horizon.g, horizon.b, .55)

## Shared by everything of one colour, so that the phone can draw them together.
static func light_mat(shader: String, tint: Color, strength := 1.0, beat := 0.0) -> ShaderMaterial:
	var key := "%s %s %s %s" % [shader, tint, strength, beat]
	if not _mats.has(key):
		var m := raw(shader, tint)
		if shader == "halo":
			m.set_shader_parameter("strength", strength)
			m.set_shader_parameter("beat", beat)
		_mats[key] = m
	return _mats[key]

## One of the shaders for light and fire, with the pictures it reads.
static func raw(shader: String, tint: Color, more := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("tint", tint)
	if shader != "halo" and shader != "streak":
		m.set_shader_parameter("wisps", load("res://assets/effects/wisps.png"))
	if shader == "puff":
		m.set_shader_parameter("blast", load("res://assets/effects/blast.png"))
	for k in more:
		m.set_shader_parameter(k, more[k])
	return m

static func shared(name: String, shader: String, tint: Color, more := {}) -> ShaderMaterial:
	var key := "%s %s" % [name, tint]
	if not _mats.has(key):
		_mats[key] = raw(shader, tint, more)
	return _mats[key]

## A flat square on the ground (or upright, when its owner turns it) for a shader to draw on.
static func flat(mat: Material, half: float) -> MeshInstance3D:
	var p := PlaneMesh.new()
	p.size = Vector2(half, half) * 2
	p.material = mat
	var m := MeshInstance3D.new()
	m.mesh = p
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static var _meshes := {}

static func triangles(corners: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)                 # sharp edges
	for c in corners:
		st.add_vertex(c)
	st.generate_normals()
	return st.commit()

## A splinter of rock, about as long as 1.
static func shard() -> ArrayMesh:
	if not _meshes.has("shard"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var ring: Array[Vector3] = []
		for i in 5:
			var a := -TAU * i / 5
			ring.append(Vector3(cos(a) * rng.randf_range(.16, .34), rng.randf_range(-.16, .16), sin(a) * rng.randf_range(.16, .34)))
		var top := Vector3(.07, .5, -.04)
		var low := Vector3(-.09, -.42, .06)
		var c := PackedVector3Array()
		for i in 5:
			c.append_array([top, ring[(i + 1) % 5], ring[i], low, ring[i], ring[(i + 1) % 5]])
		_meshes["shard"] = triangles(c)
	return _meshes["shard"]

## A cluster of crystals standing round a tall one, `size.y` high.
static func crystal(tint: Color, size: Vector3, glowing := 1.0, alone := false) -> MeshInstance3D:
	var key := "crystal %s" % alone
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var c := PackedVector3Array()
		for n in 1 if alone else 6:
			var tilt := Basis() if n == 0 else Basis(Vector3.UP, TAU * n / 5 + rng.randf_range(-.3, .3)) * Basis(Vector3.RIGHT, rng.randf_range(.4, .75))
			var tall := 1.0 if n == 0 else rng.randf_range(.4, .62)
			var wide := .3 if n == 0 else rng.randf_range(.13, .19)
			var foot := Vector3.DOWN * (.5 if n == 0 else .42)
			var tip := Vector3(rng.randf_range(-.3, .3) * wide, tall, 0)
			var low: Array[Vector3] = []
			var high: Array[Vector3] = []
			for i in 6:
				var a := -TAU * i / 6 + rng.randf_range(-.12, .12)
				var out := Vector3(cos(a), 0, sin(a)) * wide
				low.append(out * (.55 if n == 0 else .8) + Vector3.UP * tall * (.16 if n == 0 else 0.0))
				high.append(out + Vector3.UP * tall * rng.randf_range(.62, .76))
			for i in 6:
				var j := (i + 1) % 6
				var q: Array = [tip, high[j], high[i], high[i], high[j], low[i], low[i], high[j], low[j], low[i], low[j], Vector3.ZERO]
				for v in q:
					c.append(tilt * v + foot)
		_meshes[key] = triangles(c)
	var m := MeshInstance3D.new()
	m.mesh = _meshes[key]
	m.scale = size
	m.material_override = shared("crystal %s" % glowing, "crystal", tint, {"glowing": glowing})
	return m

static func sprite(mat: Material, size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	return q

## A soft glow around something bright.
static func halo(on: Node3D, tint: Color, size: float, strength := 1.0, at := Vector3.ZERO, beat := .06) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = sprite(light_mat("halo", tint, strength, beat), size)
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 60
	on.add_child(m)
	return m

## The look of falling things: their colour plus their glow, and gone right before the eye.
static func fleck(tint: Color, strength: float, form: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fleck.gdshader")
	var c := tint.srgb_to_linear() * (.35 + strength)
	m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("form", form)
	return m

## Particles thrown out all at once, that clean up after themselves.
static func throw(on: Node, at: Vector3, mesh: Mesh, amount: int, life: float, fast: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.emitting = false                # or they would all start where the parent is
	p.one_shot = true
	p.explosiveness = 1
	p.lifetime = life
	p.lifetime_randomness = .45
	p.spread = 180
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.initial_velocity_min = fast.x
	p.initial_velocity_max = fast.y
	on.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p

## Splinters that fly, turn, fall, and stop glowing.
static func splinters(on: Node, at: Vector3, amount: int, size: float, fast: float, tint: Color) -> void:
	var p := throw(on, at, shard(), amount, 1.1, Vector2(fast * .4, fast))
	p.material_override = shared("shard", "ember_rock", tint, {"cooling": true, "often": .6, "glowing": 5.0})
	p.gravity = Vector3.DOWN * 13
	p.particle_flag_rotate_y = false
	p.particle_flag_align_y = true
	p.scale_amount_min = size * .4
	p.scale_amount_max = size
	p.scale_amount_curve = fading(.7)

## Fire and smoke left behind by something that burns as it flies.
static func trail(on: Node3D, tint: Color, smoke := .4) -> void:
	var p := CPUParticles3D.new()
	p.mesh = sprite(shared("trail %s" % smoke, "puff", tint, {"smoke": smoke, "hot": .5 if smoke < .9 else .25, "from": .12}), 1.5)
	p.amount = 14
	p.lifetime = .6
	p.local_coords = false
	p.spread = 180
	p.gravity = Vector3.UP * 1.2
	p.angle_max = 360
	p.initial_velocity_min = .1
	p.initial_velocity_max = .6
	p.scale_amount_min = .6
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(p)
	var s := CPUParticles3D.new()
	s.mesh = streak(shared("spark", "streak", tint), .035, .3)
	s.amount = 12
	s.lifetime = .45
	s.local_coords = false
	s.spread = 180
	s.gravity = Vector3.DOWN * 4
	s.initial_velocity_min = 1
	s.initial_velocity_max = 3
	s.particle_flag_align_y = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(s)

static func streak(mat: Material, wide: float, long: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(wide, long)
	q.material = mat
	return q

## Full size until `from`, then down to nothing.
static func fading(from := 0.0) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	if from > 0:
		c.add_point(Vector2(from, 1))
	c.add_point(Vector2(1, 0))
	return c

## The ways in which something can go up, and the colour that suits each.
const MANNERS := {"fire": Color(1, .5, .12), "ice": Color(.45, .8, 1), "storm": Color(.68, .5, 1), "rune": Color(1, .78, .3), "ink": Color(.95, .12, .3), "spirit": Color(.35, 1, .6)}
static var _last := ""

## Any of them, but not the same one twice running.
static func any_manner() -> String:
	var others := MANNERS.keys().filter(func(m): return m != _last)
	_last = others.pick_random()
	return _last

## The one that goes with a colour.
static func manner_of(tint: Color) -> String:
	if tint.g > tint.r and tint.g > tint.b:
		return ["spirit", "ink"].pick_random() if randf() < .4 else "spirit"
	if tint.b > tint.r:
		return "storm" if tint.r > .45 and tint.g < .7 else ["ice", "storm", "rune"].pick_random()
	return "rune" if tint.g > .7 else "fire"

## Something bursts: a flash and a wave of its own kind, then flames, ice, lightning, runes, ink or mist.
static func blast(at_node: Node, at: Vector3, size: float, tint := Color(1, .5, .12), manner := "") -> void:
	var few := OS.has_feature("mobile")
	if manner == "":
		manner = manner_of(tint)
	var shock := MeshInstance3D.new()
	var mat := raw("shock", tint, {"seed": randf(), "form": ["fire", "ice", "rune", "storm", "ink", "spirit"].find(manner)})
	shock.mesh = sprite(mat, 6.4 * size)
	shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at_node.add_child(shock)
	shock.global_position = at
	var t := shock.create_tween()
	t.tween_method(func(k): mat.set_shader_parameter("age", k), 0.0, 1.0, {"rune": .85, "spirit": .9, "ice": .7}.get(manner, .5))
	t.tween_callback(shock.queue_free)
	match manner:
		"fire":
			puffs(at_node, at, size, shared("puff", "puff", tint), 5 if few else 8, 1.0, .9)
			sparks(at_node, at, size, tint, 20 if few else 32, 9)
			if size >= .6:
				splinters(at_node, at, 5 if few else 9, .3 * sqrt(size), 5.5 * sqrt(size), tint)
		"ice":
			puffs(at_node, at, size, shared("mist", "puff", tint, {"smoke": .18, "hot": .22, "from": .25}), 3 if few else 5, 1.2, -.4)
			var p := throw(at_node, at, shard(), 9 if few else 15, 1.0, Vector2(2.5, 7) * size)
			p.material_override = shared("ice", "crystal", tint, {"glowing": .8, "flying": true})
			p.particle_flag_align_y = true
			p.gravity = Vector3.DOWN * 11
			p.scale_amount_min = .18 * sqrt(size)
			p.scale_amount_max = .55 * sqrt(size)
			p.scale_amount_curve = fading(.6)
			flakes(at_node, at, size, tint, 1, 14, Vector3.DOWN * .8)
		"storm":
			sparks(at_node, at, size * 1.35, tint, 26 if few else 44, 2)
			puffs(at_node, at, size * .8, shared("thunderhead", "puff", tint, {"smoke": .5, "hot": .35, "from": .3}), 3, .8, .4)
		"rune":
			var p := throw(at_node, at, streak(shared("spark", "streak", tint), .05, .55 * size), 16 if few else 26, 1.0, Vector2(.4, 1.6) * size)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = .9 * size
			p.gravity = Vector3.UP * 5
			p.particle_flag_align_y = true
			p.scale_amount_curve = fading(.5)
			flakes(at_node, at, size, tint, 2, 12, Vector3.UP * 1.5)
		"ink":
			puffs(at_node, at, size, shared("ink", "puff", tint, {"smoke": 1.0, "hot": .22, "from": .12}), 5 if few else 7, 1.1, -.6)
			var p := throw(at_node, at, sprite(fleck(Color(.05, .01, .03).lerp(tint, .25), .1, 5), .2 * size + .06), 16 if few else 28, .9, Vector2(2, 7) * size)
			p.gravity = Vector3.DOWN * 12
			p.scale_amount_min = .3
			p.scale_amount_max = 1.3
			flakes(at_node, at, size, Color(.9, .84, .7), 0, 9, Vector3.DOWN * 1.2)        # torn pages
		"spirit":
			puffs(at_node, at, size, shared("ghost", "puff", tint, {"smoke": .12, "hot": .34, "from": .2}), 4 if few else 6, 1.3, 2.4)
			var p := throw(at_node, at, streak(shared("spark", "streak", tint), .06, .7 * size), 14 if few else 22, 1.2, Vector2(1, 3) * size)
			p.particle_flag_align_y = true
			p.gravity = Vector3.UP * 3
			p.tangential_accel_min = 6                 # they curl round each other
			p.tangential_accel_max = 11
			p.radial_accel_min = -5
			p.radial_accel_max = -3
			p.scale_amount_curve = fading(.5)

static func puffs(on: Node, at: Vector3, size: float, mat: Material, n: int, life: float, rise: float) -> void:
	var p := throw(on, at, sprite(mat, 1.8 * size + .25), n, life, Vector2(.4, 1.9) * size)
	p.gravity = Vector3.UP * rise * size
	p.damping_min = 1.5 * size
	p.damping_max = 2.5 * size
	p.angle_max = 360
	p.scale_amount_min = .5
	p.scale_amount_max = 1.15

static func sparks(on: Node, at: Vector3, size: float, tint: Color, n: int, fall: float) -> void:
	var p := throw(on, at, streak(shared("spark", "streak", tint), .045 + .02 * size, .3 + .3 * size), n, .75, Vector2(2.5, 9.5) * size)
	p.particle_flag_align_y = true
	p.gravity = Vector3.DOWN * fall
	p.damping_min = 2
	p.damping_max = 5
	p.scale_amount_min = .5
	p.scale_amount_curve = fading(.5)

## Snowflakes, embers or scraps of paper that hang in the air a little longer than the rest.
static func flakes(on: Node, at: Vector3, size: float, tint: Color, form: int, n: int, pull: Vector3) -> void:
	var key := "flakes %s %d" % [tint, form]
	if not _mats.has(key):
		_mats[key] = fleck(tint, .8, form)
	var p := throw(on, at, sprite(_mats[key], .16 * sqrt(size)), n, 1.7, Vector2(1, 4) * size)
	p.gravity = pull
	p.damping_min = 2 * size
	p.damping_max = 4 * size
	p.scale_amount_min = .5
	p.scale_amount_max = 1.4
	p.scale_amount_curve = fading(.6)

## Everything once, too small to see, so that phones prepare it while nothing is happening and not in the middle of a fight.
static func warm(eye: Camera3D) -> void:
	var at := eye.global_transform * Vector3(0, 0, -6)
	for m in MANNERS:
		blast(eye, at, .012, MANNERS[m], m)
	splinters(eye, at, 2, .01, .01, MANNERS.fire)

## The characters of a spelled word tear loose from the demon and fly up.
static func letters(at_node: Node, at: Vector3, word: String, font: Font) -> void:
	# Side by side as they are read, from wherever the camera is: overlapping, two characters look like a third.
	var cam := at_node.get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	for i in word.length():
		var l := Label3D.new()
		l.text = word[i]
		l.font = font
		l.font_size = 120
		l.pixel_size = .007
		l.outline_size = 20
		l.modulate = Color(1, .9, .5)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		at_node.add_child(l)
		var place := i - (word.length() - 1) / 2.0
		l.global_position = at + right * place * .86
		var t := l.create_tween().set_parallel()
		t.tween_property(l, "global_position", at + right * place * 1.35 + Vector3.UP * (1.8 + randf() * .5), .9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(l, "modulate:a", 0.0, .4).set_delay(.5)
		t.tween_property(l, "outline_modulate:a", 0.0, .4).set_delay(.5)
		t.chain().tween_callback(l.queue_free)

## Particles that surround the player. kind: rain, snow, ash, embers, motes, dust
static func weather(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.local_coords = false
	p.gravity = Vector3.ZERO
	p.spread = 12
	var look: Array = {   # colour, size, glow, amount, lifetime, velocity, box
		"rain": [Color(.6, .7, .9), .012, .3, 320, .8, Vector3(-1, -16, 0), Vector3(12, 1, 12)],
		"snow": [Color(1, 1, 1), .035, .5, 360, 5.0, Vector3(.8, -1.7, .3), Vector3(15, 3, 15)],
		"ash": [Color(.5, .42, .4), .03, .2, 140, 6.0, Vector3(.5, -1.0, .2), Vector3(14, 3, 14)],
		"embers": [Color(1, .4, .08), .03, 4, 160, 4.0, Vector3(.4, 1.5, .2), Vector3(14, 1, 14)],
		"motes": [Color(.6, 1, .6), .025, 3, 60, 5.0, Vector3(.2, .2, .1), Vector3(12, 2, 12)],
		"dust": [Color(.75, .6, .5), .025, .2, 180, 3.0, Vector3(4, -.1, 1), Vector3(14, 3, 14)],
	}[kind]
	if kind == "rain":
		p.mesh = streak(fleck(look[0], look[2], 4), .022, .75)
		p.spread = 1
	else:
		p.mesh = sprite(fleck(look[0], look[2], {"snow": 1, "embers": 2, "motes": 3}.get(kind, 0)), look[1] * (4.5 if kind == "ash" else 3.4))
		p.scale_amount_min = .5
		p.scale_amount_max = 1.3
	p.amount = look[3] / (2 if OS.has_feature("mobile") else 1)
	p.lifetime = look[4]
	p.preprocess = look[4]
	p.direction = look[5].normalized()
	p.initial_velocity_min = look[5].length() * .7
	p.initial_velocity_max = look[5].length() * 1.2
	p.emission_box_extents = look[6]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
