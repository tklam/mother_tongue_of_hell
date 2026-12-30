class_name Rift
extends Node3D
## A hole into LLM Hell with stolen characters spiralling into it. Small ones are the anchors
## (flat on the road); the big upright one is the gate.

var ring := MeshInstance3D.new()
var hole := MeshInstance3D.new()    # the dark disc inside the ring
var letters: Array[Label3D] = []
var clock := 0.0
var reach := 3.0
var upright := false
var closing := false

func setup(font: Font, characters: Array, is_gate: bool, colour := Color(1, .25, .1)) -> void:
	upright = is_gate
	reach = 5.2 if is_gate else 2.6
	var tint := Color(.25, .6, 1) if is_gate else colour
	var hoop := TorusMesh.new()
	hoop.outer_radius = reach
	hoop.inner_radius = reach * .86
	hoop.material = glow(tint, 3)
	ring.mesh = hoop
	add_child(ring)
	var disc := CylinderMesh.new()
	disc.top_radius = reach * .87
	disc.bottom_radius = reach * .87
	disc.height = .06
	disc.material = glow(tint.darkened(.75), .5)
	hole.mesh = disc
	ring.add_child(hole)
	if upright:
		ring.rotation.x = PI / 2
		ring.position.y = reach + .3
	else:
		ring.position.y = .12
		# A beam that can be seen over the rooftops.
		var beam := MeshInstance3D.new()
		var shaft := CylinderMesh.new()
		shaft.top_radius = .5
		shaft.bottom_radius = 1.2
		shaft.height = 60
		shaft.cap_top = false
		shaft.cap_bottom = false
		shaft.material = Effects.light_mat("beam", tint)
		beam.mesh = shaft
		beam.position.y = 30
		add_child(beam)
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = 3
	lamp.omni_range = 18
	lamp.position = Vector3(0, reach if upright else 2.0, 2 if upright else 0)
	add_child(lamp)
	Effects.halo(self, tint, reach * 3.4, .8, Vector3(0, reach + .3 if upright else .6, 0))
	for i in 26 if is_gate else 14:
		var l := Label3D.new()
		l.text = characters[randi() % characters.size()]
		l.font = font
		l.font_size = 96
		l.pixel_size = .008
		l.outline_size = 12
		l.modulate = Color(1, .85, .6)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(l)
		letters.append(l)

static func glow(c: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = strength
	return m

func _process(dt: float) -> void:
	clock += dt
	for i in letters.size():
		# 0 = far out, 1 = swallowed. When closing they fly back out.
		var t := fposmod(clock * .22 + float(i) / letters.size(), 1.0)
		if closing:
			t = 1 - t
		var a := t * TAU * 1.5 + i * 2.4
		var r := lerpf(reach * 2.2, .2, t)
		if upright:
			letters[i].position = Vector3(cos(a) * r, reach + .3 + sin(a) * r * .8, lerpf(5, 0, t))
		else:
			letters[i].position = Vector3(cos(a) * r, lerpf(5.5, .2, t), sin(a) * r)
		letters[i].modulate.a = minf(1, (1 - t) * 4) * minf(1, t * 6)

## The dark disc clears while it would hide one of these from someone at `eye`.
func clear_for(eye: Vector3, who: Array) -> void:
	hole.visible = not (upright and who.any(func(d): return is_instance_valid(d) and between(eye, d.position)))

func between(eye: Vector3, at: Vector3) -> bool:
	var a := to_local(eye)
	var b := to_local(at)
	return a.z * b.z < 0 and absf(lerpf(a.x, b.x, a.z / (a.z - b.z))) < reach + 1.5

func close() -> void:
	closing = true
	var t := create_tween()
	t.tween_interval(.8)
	t.tween_property(self, "scale", Vector3.ONE * .01, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(queue_free)
