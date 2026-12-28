class_name Pickup
extends Node3D
## Something lying in the world: a chest with equipment, or an item a door asks for.

const KEY := Color(1, .55, .95)
var kind := "chest"              # chest or key
var title := ""
var body: Node3D
var clock := randf() * 6

func setup(what: String, text: String, font: Font) -> void:
	kind = what
	title = text
	var tint := Color(1, .8, .3)
	if kind == "chest":
		body = Themes.make("kits/dungeon/chest_gold")
		body.scale = Vector3.ONE * .8
	else:
		tint = KEY
		var m := MeshInstance3D.new()
		var p := PrismMesh.new()
		p.size = Vector3(.55, .75, .16)
		p.material = Rift.glow(tint, 2)
		m.mesh = p
		body = m
		var beam := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = .08
		c.bottom_radius = .25
		c.height = 24
		c.cap_top = false
		c.cap_bottom = false
		c.material = Effects.light_mat("beam", tint)
		beam.mesh = c
		beam.position.y = 12
		add_child(beam)
	add_child(body)
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.omni_range = 6
	lamp.position.y = 1.6
	add_child(lamp)
	Effects.halo(self, tint, 2.6, .7, Vector3(0, .8, 0))
	var l := Label3D.new()
	l.text = title
	l.font = font
	l.font_size = 56
	l.pixel_size = .006
	l.outline_size = 14
	l.modulate = tint
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 1.9
	add_child(l)

func _process(dt: float) -> void:
	clock += dt
	if kind == "key":
		body.position.y = 1.0 + sin(clock * 2) * .15
		body.rotation.y = clock * 1.5
