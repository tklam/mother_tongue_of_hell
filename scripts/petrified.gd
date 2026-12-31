class_name Petrified
extends Broken
## Someone the gate could not name, turned to stone in the middle of running away. Saying who
## it was brings them back; they say thanks and run home.

# English name (as in the word lists), model, what they say, how they thank you.
const PEOPLE := [
	["grandmother", "granny", "My soup is still on the stove! Bless you, child.", "heal"],
	["grandfather", "grandpa", "I was a night watchman. Let me watch your back.", "cover"],
	["mother", "mother", "My little one is waiting at home. Thank you!", "heal"],
	["father", "engineer", "I promised my daughter I'd be back. Thank you!", "cover"],
	["teacher", "teacher", "I had forgotten every word. Take some of mine.", "magic"],
	["doctor", "doctor", "Hold still a moment. There, good as new.", "heal"],
	["singer", "singer", "Listen: a lullaby. It works on demons too.", "calm"],
	["farmer", "farmer", "Who's been feeding my hens? Here, eat something.", "heal"],
	["driver", "driver", "I'll draw them off. I know every street here.", "cover"],
	["boss", "boss", "I'm late for a meeting! Send me the bill.", "score"],
	["artist", "artist", "All that grey! I'll paint you, when this is over.", "magic"],
	["engineer", "engineer", "So that's how the gate does it. Remarkable!", "magic"],
	["scientist", "scientist", "Stone to flesh, by a noun. I must write this down.", "magic"],
	["actor", "singer", "My longest pause yet. Watch me play dead for them.", "calm"],
	["lawyer", "boss", "I shall be suing that gate. Allow me.", "score"],
	["writer", "scientist", "I lost my last word, and you had it.", "magic"],
	["aunt", "mother", "My sister must be sick with worry. Thank you!", "heal"],
	["uncle", "driver", "Is my nephew safe? Then stay behind me.", "cover"],
	["neighbour", "grandpa", "We only ever nodded. I'm glad you knew me.", "calm"],
	["customer", "artist", "I only came for bread! Keep the change.", "score"],
]
const THANKS := {"heal": "All your health is back.", "magic": "All your magic is back.", "cover": "The next hit will be blocked.",
	"calm": "Demons slow down for a while.", "score": "1000 points."}
const PACE := 4.6

static var _stone := {}            # the picture of a surface -> the stone in its shape

var row: Array
var wait := 0.0
var ran := 0.0
var flesh := []                    # mesh, surface, what it wore before the stone

func become(person: Array, word: Dictionary) -> void:
	row = person
	kind = "stone"
	set_process(false)
	set_physics_process(false)
	gloss = person[0]
	entry = word
	stats = {"speed": 0.0, "words": 1, "damage": 0, "height": 1.75, "run": 0.0}
	collision_layer = 0
	collision_mask = 0
	model = Wardrobe.citizen(person[1])
	add_child(model)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ["idle", "talk", "run"]:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	anim.play("run" if randf() < .7 else "talk")
	anim.seek(randf() * anim.current_animation_length, true)
	anim.pause()
	Face.fix(model, "startled" if randf() < .7 else "sad", randf_range(.75, 1))
	for m in model.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var skin := m.mesh.surface_get_material(i) as BaseMaterial3D
			flesh.append([m, i, m.get_surface_override_material(i)])
			m.set_surface_override_material(i, stone(skin.albedo_texture if skin and skin.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else null))
	model.process_mode = Node.PROCESS_MODE_DISABLED
	glow = Effects.halo(self, LOST, 2.6, .55, Vector3.UP)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = City.CLUTTER
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .4
	shape.height = 1.7
	c.shape = shape
	c.position.y = .85
	body.add_child(c)
	add_child(body)

static func stone(picture: Texture2D) -> ShaderMaterial:
	if not _stone.has(picture):
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/stone.gdshader")
		if picture:
			s.set_shader_parameter("picture", picture)
		_stone[picture] = s
	return _stone[picture]

func label_point() -> Vector3:
	return global_position + Vector3.UP * 2.05

func hurt() -> bool:
	words_left = 0
	dead = true
	for f in flesh:
		f[0].set_surface_override_material(f[1], f[2])
	model.process_mode = Node.PROCESS_MODE_INHERIT
	anim.play("talk", .4)
	Face.show(model, "joy", .8, 1.6)
	Gaze.follow(model, null, true)
	burst(40)
	glow.queue_free()
	get_node("Body").queue_free()
	return true

## Off home, once they have caught their breath. Not towards whoever stands in the way.
func flee(city: City, from: Vector3) -> void:
	rotation.y = atan2(from.x - position.x, from.z - position.z)
	wait = 1.8
	var best := INF
	for attempt in 6:
		var p := city.random_point(position, 25, 55)
		if p == Vector3.INF or city.tower_at(p):
			continue
		var road := city.route(position, p)
		if road.size() > 1 and (road[1] - position).normalized().dot((from - position).normalized()) < best:
			best = (road[1] - position).normalized().dot((from - position).normalized())
			way = Array(road)
			# Not back to the start of the road they are already on.
			if flat_gap(way[1]) < Vector2(way[0].x - way[1].x, way[0].z - way[1].z).length() + .2:
				way.pop_front()
	self.city = city

## True once out of sight.
func run_on(dt: float, player: Vector3) -> bool:
	wait -= dt
	if wait > 0:
		return false
	ran += dt
	if way.is_empty() or ran > 14:
		return true
	if anim.current_animation != "run":
		anim.play("run", .25)
	var to: Vector3 = way[0] - position
	to.y = 0
	if to.length() < .3:
		way.remove_at(0)
		return false
	position = city.settle(position + to.normalized() * minf(PACE * dt, to.length()))
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1, dt * 8))
	return position.distance_to(player) > 45
