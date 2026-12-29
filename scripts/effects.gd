class_name Effects
extends RefCounted
## Short-lived visual effects, and the weather.

const HEIGHT := {"rain": 9.0, "snow": 6.0, "ash": 5.0, "embers": -.5, "motes": 1.5, "dust": 2.0}

static var _mats := {}

## Shared by everything of one colour, so that the phone can draw them together.
## Banks of cloud, lit from below in the colour of the horizon.
static func clouds(sky: ProceduralSkyMaterial, horizon: Color) -> void:
	sky.sky_cover = load("res://assets/sky/clouds.png")
	sky.sky_cover_modulate = Color(horizon.r, horizon.g, horizon.b, .55)

static func light_mat(shader: String, tint: Color, strength := 1.0, beat := 0.0) -> ShaderMaterial:
	var key := "%s %s %s %s" % [shader, tint, strength, beat]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % shader)
		m.set_shader_parameter("tint", tint)
		if shader == "halo":
			m.set_shader_parameter("strength", strength)
			m.set_shader_parameter("beat", beat)
		_mats[key] = m
	return _mats[key]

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

static func specks(tint: Color, size: float, strength := 2.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2
	m.radial_segments = 5
	m.rings = 2
	m.material = Rift.glow(tint, strength)
	return m

## The look of falling things: their colour plus their glow, and gone right before the eye.
static func fleck(tint: Color, strength: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fleck.gdshader")
	var c := tint.srgb_to_linear() * (.35 + strength)
	m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	return m

static func trail(on: Node3D, tint: Color) -> void:
	var p := CPUParticles3D.new()
	p.mesh = sprite(light_mat("halo", tint, 1.3), .75)
	p.amount = 16
	p.lifetime = .55
	p.local_coords = false
	p.spread = 180
	p.gravity = Vector3.UP
	p.initial_velocity_min = .2
	p.initial_velocity_max = .8
	p.scale_amount_curve = fading()
	on.add_child(p)

static func fading() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c

## A burst of sparks with an expanding ring of light.
static func blast(at_node: Node, at: Vector3, size: float, tint := Color(1, .5, .12)) -> void:
	var p := CPUParticles3D.new()
	p.mesh = sprite(light_mat("halo", tint, 2.2), .34 * size + .1)
	p.amount = 26
	p.one_shot = true
	p.explosiveness = 1
	p.lifetime = .6
	p.spread = 180
	p.initial_velocity_min = 2 * size
	p.initial_velocity_max = 7 * size
	p.scale_amount_curve = fading()
	at_node.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	var flash := halo(at_node, tint.lerp(Color.WHITE, .3), 1.0, 2.0)
	flash.global_position = at
	flash.scale = Vector3.ONE * 2.4 * size
	var f := flash.create_tween()
	f.tween_property(flash, "scale", Vector3.ONE * .05, .3).set_ease(Tween.EASE_IN)
	f.tween_callback(flash.queue_free)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .85
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 6
	var mat := Rift.glow(tint, 3)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = mat
	ring.mesh = torus
	at_node.add_child(ring)
	ring.global_position = at
	ring.scale = Vector3.ONE * .1
	var t := ring.create_tween().set_parallel()
	t.tween_property(ring, "scale", Vector3.ONE * 2.6 * size, .4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(mat, "albedo_color:a", 0.0, .4)
	t.chain().tween_callback(ring.queue_free)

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
		var m := BoxMesh.new()
		m.size = Vector3(.012, .55, .012)
		m.material = fleck(look[0], look[2])
		p.mesh = m
		p.spread = 1
	else:
		p.mesh = specks(look[0], look[1], look[2])
		p.mesh.material = fleck(look[0], look[2])
	p.amount = look[3] / (2 if OS.has_feature("mobile") else 1)
	p.lifetime = look[4]
	p.preprocess = look[4]
	p.direction = look[5].normalized()
	p.initial_velocity_min = look[5].length() * .7
	p.initial_velocity_max = look[5].length() * 1.2
	p.emission_box_extents = look[6]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
