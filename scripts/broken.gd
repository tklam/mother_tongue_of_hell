class_name Broken
extends Demon
## A thing that has lost its name: a wrecked car, a fallen tree. Spelling the word mends it. It takes a
## demon's place at the board, but never moves or strikes.

const LOST := Color(.55, .3, 1)
# What it is called in English (as in the word lists), its model, how high it stands, how it lies when broken.
const THINGS := [
	["car", "city/car_sedan", 1.7, Vector3(.1, 0, .32)], ["taxi", "city/car_taxi", 1.7, Vector3(-.12, 0, -.3)],
	["tree", "kits/suburb/tree-small", 3.6, Vector3(0, 0, 1.0)], ["chair", "kits/dungeon/chair", 1.3, Vector3(1.45, 0, 0)],
	["box", "city/box_A", 1.1, Vector3(.5, 0, .4)], ["traffic light", "city/trafficlight_A", 4.2, Vector3(0, 0, .7)],
	["candle", "kits/halloween/shrine_candles", 1.5, Vector3(0, 0, .5)], ["grave", "kits/halloween/grave_A", 1.5, Vector3(-.4, 0, .2)],
	["rubbish", "city/trash_A", .9, Vector3(.5, 0, .2)], ["fire", "kits/nature/campfire_stones", .6, Vector3(.3, 0, .2)],
	["wood", "kits/nature/log_large", .9, Vector3(0, .4, .35)], ["stone", "kits/nature/rock_largeA", 1.3, Vector3(.4, 0, .3)],
]

var gloss := ""
var decided := false              # whether its word is written or only heard
var glow: MeshInstance3D
var veil := StandardMaterial3D.new()

func become(thing: Array, word: Dictionary) -> void:
	kind = "broken"
	set_process(false)
	set_physics_process(false)
	gloss = thing[0]
	entry = word
	stats = {"speed": 0.0, "words": 1, "damage": 0, "height": thing[2], "run": 0.0}
	collision_layer = 0
	collision_mask = 0
	model = Themes.make(thing[1])
	var box := Themes.size_of(thing[1])
	var k: float = thing[2] / maxf(.01, box.size.y)
	model.scale *= k
	add_child(model)
	model.rotation = thing[3]
	model.position.y = .1 + absf(sin(thing[3].z)) * minf(box.size.x * k * .3, .4)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil.albedo_color = Color(.07, .03, .12, .72)
	for m in model.find_children("*", "MeshInstance3D", true, false) + ([model] if model is MeshInstance3D else []):
		m.material_overlay = veil
	glow = Effects.halo(self, LOST, 2.2 + thing[2] * .5, .7, Vector3.UP * minf(1.4, thing[2] * .5))
	# Solid, but narrower than it looks.
	var body := StaticBody3D.new()
	body.collision_layer = City.CLUTTER
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(minf(box.size.x * k * .8, 3.6), 1.6, minf(box.size.z * k * .8, 3.6)) if thing[0] not in ["tree", "traffic light"] else Vector3(.5, 1.6, .5)
	c.shape = shape
	c.position.y = .8
	body.add_child(c)
	add_child(body)

func label_point() -> Vector3:
	return global_position + Vector3.UP * minf(2.4, height() + .5)

func advance(dt: float, _target: Vector3, _heading: Vector3, _pace: float, _real := dt) -> int:
	word_age += dt
	return 0

## The name is back: it stands up straight and its colours return.
func hurt() -> bool:
	words_left = 0
	dead = true
	var t := create_tween().set_parallel()
	t.tween_property(model, "rotation", Vector3.ZERO, .8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(model, "position:y", 0.0, .8)
	t.tween_property(veil, "albedo_color:a", 0.0, .6)
	t.chain().tween_callback(func():
		for m in model.find_children("*", "MeshInstance3D", true, false) + ([model] if model is MeshInstance3D else []):
			m.material_overlay = null)
	glow.queue_free()
	Effects.halo(self, Color(1, .85, .45), 2.6 + height() * .5, .5, Vector3.UP * minf(1.4, height() * .5))
	return true
