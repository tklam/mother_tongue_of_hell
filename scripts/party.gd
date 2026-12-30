class_name Party
extends SubViewportContainer
## The dance floor behind the quiet practice: the player, two friends and four demons, some light, nothing else. The town is not
## drawn meanwhile, so this is easier on the battery than the game itself.

## Who may stand where: small ones to the front.
const FRONT := ["imp", "hound", "bones", "rogue", "witch"]
const BACK := ["brute", "wraith", "gazer", "knight", "necromancer", "titan", "boss"]
const LIGHTS := {"waltz": [Color(.95, .8, .6), Color(.45, .35, .8)], "lofi": [Color(1, .65, .35), Color(.3, .35, .7)], "bossa": [Color(1, .6, .35), Color(.1, .7, .65)],
	"synthwave": [Color(1, .15, .65), Color(.1, .6, 1)], "chip": [Color(.3, 1, .4), Color(1, .8, .15)], "jig": [Color(.45, .95, .35), Color(1, .55, .2)],
	"tango": [Color(1, .1, .12), Color(.65, .3, .1)], "reggae": [Color(1, .8, .1), Color(.15, .8, .25)], "disco": [Color(1, .35, .85), Color(1, .75, .2)], "swing": [Color(1, .75, .35), Color(.75, .15, .2)]}
const TOGETHER := .35              # how often they all do the same

var world := SubViewport.new()
var camera := Camera3D.new()
var dancers: Array[Dancer] = []
var moves: Array = []              # one for each
var bar := -1
var lamps: Array[OmniLight3D] = []
var floor_mat := ShaderMaterial.new()
var env := Environment.new()

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_2X
	world.handle_input_locally = false
	add_child(world)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.035, .015, .035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.6, .5, .65)
	env.ambient_light_energy = .55
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	camera.fov = 40
	world.add_child(camera)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(18, 18)
	floor_mat.shader = load("res://shaders/floor.gdshader")
	plane.material = floor_mat
	ground.mesh = plane
	world.add_child(ground)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-.75, .35, 0)
	key.light_energy = .8
	world.add_child(key)
	for x in [-1, 1]:
		var l := OmniLight3D.new()
		l.position = Vector3(x * 3.2, 3.4, 1.2)
		l.omni_range = 9
		l.light_energy = 2.4
		world.add_child(l)
		lamps.append(l)

## New music, new guests.
func invite(song: Dictionary) -> void:
	for d in dancers:
		d.queue_free()
	dancers.clear()
	var colours: Array = LIGHTS.get(song.style, LIGHTS.lofi)
	for i in 2:
		lamps[i].light_color = colours[i]
	floor_mat.set_shader_parameter("one", colours[0])
	floor_mat.set_shader_parameter("two", colours[1])
	var front := FRONT.duplicate()
	var back := BACK.duplicate()
	front.shuffle()
	back.shuffle()
	if "witch" in front.slice(0, 2):
		back.erase("necromancer")        # they share a face
	# The player in the middle, two friends beside, and the demons around and behind them.
	var friends := Wardrobe.HEROES.filter(func(h): return h != "Player")
	friends.shuffle()
	var spots := [["Player", Vector3(0, 0, 1.5), 0.0], [friends[0], Vector3(-1.15, 0, 1.0), 0.0], [friends[1], Vector3(1.15, 0, 1.0), 0.0],
		[front[0], Vector3(-2.1, 0, -.5), 2.0], [front[1], Vector3(2.1, 0, -.5), 2.0], [back[0], Vector3(-1.2, 0, -2.3), 3.2], [back[1], Vector3(1.2, 0, -2.3), 3.2]]
	for s in spots:
		var d := Dancer.new()
		world.add_child(d)
		d.setup(s[0])
		# Giants come in dancing size, the students as they are.
		if s[2] > 0:
			d.scale = Vector3.ONE * minf(1.15, s[2] / d.tall)
		d.home = s[1]
		d.face = atan2(-s[1].x, 9 - s[1].z)
		d.side = 1.0 if dancers.size() % 2 else -1.0
		dancers.append(d)
	bar = -1
	step(0, 0)

func step(beat: float, dt: float) -> void:
	# Something else every eight beats.
	var now := int(floorf(beat / 8))
	if now != bar or moves.size() != dancers.size():
		bar = now
		var same: String = Dancer.MOVES[randi() % Dancer.MOVES.size()]
		var all := randf() < TOGETHER
		moves = dancers.map(func(_d): return same if all else Dancer.MOVES[randi() % Dancer.MOVES.size()])
	for i in dancers.size():
		dancers[i].dance(beat, moves[i], dt)
	floor_mat.set_shader_parameter("beat", fposmod(beat, 4096.0))
	for i in 2:
		lamps[i].light_energy = 2.2 + .35 * sin(beat * TAU / 8 + i * PI)      # a slow swell from side to side, no flashes
	# Room for everyone, whatever shape the window has.
	var wide := size.x / maxf(1, size.y)
	var far := maxf(7.6, 7.4 / maxf(.3, wide) + 1.2)
	camera.position = Vector3(sin(beat * .05) * .7, 2.1 + far * .06, far)
	camera.look_at(Vector3(0, 1.6, -.4))
