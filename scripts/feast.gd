class_name Feast
extends Node3D
## The very beginning: words of every language hang in the dark like stars, and Legion eats them all.
## Every word it swallows lights links in a neural network that turns around it, and in the end the camera sees how large that is.
## The opening puts this high above the street, waits LONG seconds, and then throws it away.

## Mostly "word", "language", "mother" and "friend", by script. The fonts are cut by tools/make_world_fonts.py.
const WORDS := {
	"latin": "word parole Wort palabra parola palavra słowo kelime từ ord sana szó cuvânt neno focal slovo žodis fjalë kata salita langue madre amigo Freund слово мова друг мама дума λόγος λέξη φίλος",
	"ja": "ことば 日本語 ともだち", "ko": "말 한국어 친구", "zht": "語言 朋友 中文", "yue": "說話 朋友",
	"arabic": "كلمة لغة صديق زبان", "devanagari": "शब्द भाषा मित्र", "hebrew": "מילה שפה חבר", "thai": "คำ ภาษา เพื่อน",
	"bengali": "শব্দ ভাষা বন্ধু", "tamil": "சொல் மொழி நண்பர்", "georgian": "სიტყვა ენა", "armenian": "բառ լեզու", "khmer": "ពាក្យ ភាសា",
}
const GOLD := Color(1, .78, .36)
const MANY := 130
const LONG := 15.6
const LAST := 8.9                    # when the last word is gone
## Its mouths, in metres of its own model: the big one in the chest, and three more.
const MOUTHS := [Vector3(0, 3.2, 1.0), Vector3(.34, 2.3, .8), Vector3(-.33, 1.75, .85), Vector3(.26, .95, 1.1)]

signal heard(sound: String, pitch: float)
signal said(line: String)

var shown := 0.0                     # how much of the near network is lit

var legion: Demon
var time := 0.0
var words: Array = []                # [label, where it hangs, when it goes, how long it takes, which mouth (-1 is the head's), its turn]
var eyes := OmniLight3D.new()
var under := OmniLight3D.new()
var maw := OmniLight3D.new()
var gulp := 0.0                      # just swallowed something
var cues: Array = []
var near_net: MeshInstance3D         # small ones that circle round it
var huge_net: MeshInstance3D         # what they grow into
var upright := true                  # a tall screen: the large one runs from the bottom to the top
var names: Array[Label3D] = []       # of its layers
var lit := 0.0

func _init(city: City) -> void:
	legion = Demon.new()
	legion.setup("boss")
	legion.city = city

func _ready() -> void:
	add_child(legion)
	legion.position = Vector3(0, 0, -20)
	legion.visible = false
	for l in [[under, Vector3(0, 1.5, -11), Color(1, .16, .06), 24.0], [maw, legion.position + Vector3(0, 9, 5), Color(1, .6, .25), 13.0], [eyes, Vector3(-5, 15, -12), Color(.3, .5, 1), 20.0]]:
		l[0].position = l[1]
		l[0].light_color = l[2]
		l[0].omni_range = l[3]
		l[0].light_energy = 0
		add_child(l[0])
	var box := get_viewport().get_visible_rect().size
	upright = box.y > box.x
	near_net = small_nets()
	huge_net = large_net()
	var all: Array = []
	for script in WORDS:
		var font: Font = load("res://assets/fonts/noto_%s.otf" % script if script in ["ja", "ko", "zht", "yue"] else "res://assets/fonts/world/%s.ttf" % script)
		for w in WORDS[script].split(" "):
			all.append([w, font])
	# Every script once near the camera, the rest anywhere.
	all.shuffle()
	for i in MANY:
		var w: Array = all[i % all.size()]
		var l := Label3D.new()
		l.text = w[0]
		l.font = w[1]
		l.font_size = 72
		l.pixel_size = .0062 * randf_range(.7, 1.5)
		l.outline_size = 10
		l.modulate = GOLD.lerp(Color(.55, .82, 1), randf())
		l.outline_modulate = Color(l.modulate.darkened(.75), .6)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(l)
		var near := i < MANY / 2
		var at := Vector3(randf_range(-5, 5), randf_range(.5, 11), randf_range(-6, 4)) if near else Vector3(randf_range(-13, 13), randf_range(0, 20), randf_range(-15, 2))
		words.append([l, at, 3.3 + 4.3 * randf(), randf_range(.8, 1.3), i % 5 - 1, randf() * TAU])
	# One is left for the end.
	words[0][0].text = "word"
	words[0][0].font = load("res://assets/fonts/world/latin.ttf")
	words[0][0].modulate = GOLD
	words[0][0].pixel_size = .0055
	words[0][1] = Vector3(0, 11.0, -12.5)
	words[0][2] = 8.1
	words[0][3] = .75
	words[0][4] = -1
	cues = [[.5, func(): said.emit("IT WAS BUILT FROM EVERY WORD EVER WRITTEN.")],
		[2.4, func():
			legion.visible = true
			heard.emit("growl", .42)],
		[3.3, func(): heard.emit("rise", .5)],
		[4.6, func(): said.emit("")],
		[6.0, func(): heard.emit("growl", .5)],
		[8.8, func(): heard.emit("boom", .45)],
		[9.2, func(): heard.emit("rise", .35)],
		[10.4, func(): heard.emit("thunder", .6)],
		[10.9, func(): said.emit("IT WAS STILL HUNGRY.")],
		[11.6, func(): heard.emit("growl", .35)],
		[13.1, func():
			said.emit("THEY CALLED IT LLM.")
			heard.emit("boom", .35)]]

## The layers of the large one, as such drawings name them, and how many nodes each has. The colours are the usual ones too.
const LAYERS := [["EVERY WORD", 14], ["EMBEDDING", 11], ["ATTENTION", 14], ["FEED FORWARD", 14], ["ATTENTION", 14], ["FEED FORWARD", 14], ["ATTENTION", 14], ["FEED FORWARD", 14], ["SOFTMAX", 11], ["NEXT WORD", 6]]
const INPUT := Color(1, .74, .25)
const HIDDEN := Color(.3, .62, 1)
const OUTPUT := Color(1, .3, .28)

## Drawn as in a paper: neat layers of round nodes, and every node linked to all of the next layer. `spot` says where a node goes.
func drawing(st: SurfaceTool, sizes: Array, round_it: float, spot: Callable, rng: RandomNumberGenerator) -> void:
	var last := sizes.size() - 1
	for l in sizes.size():
		var tint: Color = INPUT if l == 0 else (OUTPUT if l == last else HIDDEN)
		for i in sizes[l]:
			var a: Vector3 = spot.call(l, i)
			ribbon(st, a, a, (l + .1 * rng.randf()) / (last + .2), rng.randf(), 1.0, tint)
			if l < last:
				for k in sizes[l + 1]:
					# From rim to rim, so that the circles stay clear.
					var b: Vector3 = spot.call(l + 1, k)
					var way := (b - a).normalized() * round_it
					ribbon(st, a + way, b - way, (l + .1 + .85 * rng.randf()) / (last + .2), rng.randf(), 0.0, tint.lerp(HIDDEN, .5))

func brush() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	return st

func hang(st: SurfaceTool, round_it: float, looks: Dictionary) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/net.gdshader")
	mat.set_shader_parameter("round_it", round_it)
	for k in looks:
		mat.set_shader_parameter(k, looks[k])
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 100
	add_child(m)
	m.position = legion.position + Vector3.UP * 8
	return m

## Six small ones on a ring round Legion, facing outwards.
func small_nets() -> MeshInstance3D:
	var st := brush()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for n in 6:
		var turn := Basis(Vector3.UP, TAU * n / 6)
		# A tall screen has room only beside the horns.
		var high: float = [2.5, -2.0, 1.0, -3.0, 3.5, -.5][n] + (7.0 if upright else 0.0)
		var sizes: Array = [[4, 6, 6, 3], [3, 5, 5, 5, 2], [5, 7, 4], [4, 6, 6, 3], [3, 5, 4, 5, 3], [6, 4, 6]][n]
		drawing(st, sizes, .3, func(l, i): return turn * Vector3((l - (sizes.size() - 1) / 2.0) * 2.4, high + (i - (sizes[l] - 1) / 2.0) * 1.15, 9.5 if upright else 13.5), rng)
	var m := hang(st, .3, {"wide": .022, "gain": .85})
	m.rotation = Vector3(.1, 0, -.08)
	return m

## The large one stands behind Legion and bends round it.
func large_net() -> MeshInstance3D:
	var st := brush()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var along := 112.0 if upright else 118.0
	var across := 4.0 if upright else 5.6
	var place := func(l: float, i: float) -> Vector3:
		var x := i * across if upright else (l / (LAYERS.size() - 1) - .5) * along
		var y := (l / (LAYERS.size() - 1) - .5) * along if upright else -i * across
		return Vector3(x, y + (4.0 if upright else 6.0), -34 + x * x * .008)
	drawing(st, LAYERS.map(func(l): return l[1]), 1.15, func(l, i): return place.call(l, i - (LAYERS[l][1] - 1) / 2.0), rng)
	var m := hang(st, 1.15, {"wide": .05, "gain": .3, "faint": 0.0})
	for l in LAYERS.size():
		var name := Label3D.new()
		name.text = LAYERS[l][0]
		name.font = load("res://assets/fonts/noto_ja.otf")
		name.font_size = 64
		name.pixel_size = .034 if upright else .036
		name.outline_size = 18
		name.outline_modulate = Color(0, 0, 0, .8)
		name.modulate = Color((INPUT if l == 0 else (OUTPUT if l == LAYERS.size() - 1 else HIDDEN)).lightened(.45), 0)
		m.add_child(name)
		# Between the rows on a tall screen, over the columns on a wide one, high and low by turns.
		name.position = place.call(l - .24, 0) if upright else place.call(l, -(LAYERS[l][1] / 2.0 + (.6 if l % 2 else 1.3)))
		name.position.z += 2
		names.append(name)
	return m

func ribbon(st: SurfaceTool, a: Vector3, b: Vector3, turn: float, own: float, node: float, tint: Color) -> void:
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		var here := a if c.y < .5 else b
		var there := b if c.y < .5 else a
		st.set_uv(c)
		st.set_color(tint)
		st.set_uv2(Vector2(turn, own))
		st.set_custom(0, Color(there.x, there.y, there.z, node))
		st.add_vertex(here)

## Where a mouth is now, as the body sways.
func mouth(i: int) -> Vector3:
	if i < 0:
		return legion.parts.Jaw.global_transform * Vector3(0, .05, .55) - global_position
	var home: Transform3D = legion.rest.Body
	return legion.parts.Body.global_transform * (home.affine_inverse() * MOUTHS[i]) - global_position

## The camera's place and what it looks at.
func view(tall: bool) -> Array:
	var shots := [[0.0, 3.6, Vector3(-.8, 5.0, 8.5), Vector3(.4, 6.4, -10), Vector3(.3, 4.4, 6.0), Vector3(0, 8.0, -18)],
		[3.6, 6.0, Vector3(2.4, 1.4, 1.5), Vector3(0, 8.6, -20), Vector3(1.6, 1.2, -1.0), Vector3(0, 9.4, -20)],
		[6.0, 7.8, Vector3(-3.0, 8.4, -7.0), Vector3(0, 8.6, -18), Vector3(-1.4, 8.6, -10.0), Vector3(0, 8.7, -18)],
		[7.8, 9.1, Vector3(.6, 11.6, -7.6), Vector3(0, 12.9, -18), Vector3(.2, 12.0, -11.6), Vector3(0, 12.6, -18)],
		[9.1, LONG - .9, Vector3(.2, 12.0, -11.6), Vector3(0, 12.6, -18), Vector3(9, 15, 74), Vector3(0, 12, -30)]]
	for s in shots:
		if time < s[1] or s == shots[-1]:
			var k := smoothstep(0.0, 1.0, clampf((time - s[0]) / (s[1] - s[0]), 0, 1))
			var back := Vector3.ZERO if tall else Vector3(0, 0, 1.0)
			return [global_position + s[2].lerp(s[4], k) + back, global_position + s[3].lerp(s[5], k)]
	return []

func _process(dt: float) -> void:
	time += dt
	while not cues.is_empty() and time >= cues[0][0]:
		cues.pop_front()[1].call()
	gulp = move_toward(gulp, 0, dt * 3)
	var awake := smoothstep(2.4, 4.2, time)
	under.light_energy = awake * 5.0
	eyes.light_energy = awake * 2.2
	maw.light_energy = awake * (.8 + gulp * 3.2)
	var last := clampf((time - 8.0) / .7, 0, 1) - clampf((time - 8.8) / .08, 0, 1)      # opens wide for the last one, and shuts
	legion.talk = maxf(lerpf(.1, .8, gulp) * awake if time < 7.8 else 0.0, last * 2.2)
	# The network: a few links for every word, and after the last one all the rest, outwards, faster and faster.
	var near: ShaderMaterial = near_net.material_override
	var huge: ShaderMaterial = huge_net.material_override
	shown = lerpf(shown, lit / MANY, minf(1, dt * 7))
	near.set_shader_parameter("grown", shown * 1.01)
	near.set_shader_parameter("faint", .05 * awake)
	var after := clampf((time - LAST) / 2.6, 0, 1)
	huge.set_shader_parameter("grown", after * after * 1.02)
	var blaze := smoothstep(LAST + 2.0, LAST + 3.2, time)
	near.set_shader_parameter("blaze", maxf(blaze, clampf(1 - absf(time - LAST - .2) * 2, 0, 1)))
	huge.set_shader_parameter("blaze", blaze)
	near_net.rotate_object_local(Vector3.UP, dt * (.22 + .3 * after))
	huge_net.rotation.y = sin((time - LAST) * .5 - 1.2) * .13
	for l in names.size():
		names[l].modulate.a = clampf((after * after * 1.02 - float(l) / names.size()) * 9, 0, 1)
		names[l].outline_modulate.a = names[l].modulate.a * .8
	for w in words.duplicate():
		var l: Label3D = w[0]
		var hang: Vector3 = w[1] + Vector3(sin(time * .5 + w[5]) * .25, sin(time * .7 + w[5] * 2) * .2, 0)
		var k := clampf((time - w[2]) / w[3], 0, 1)
		var eye := get_viewport().get_camera_3d()
		# Every new shade makes the letters be laid out again, which a phone can't do for all of them in every frame.
		var seen := snappedf(smoothstep(0.0, 1.0, time * 1.4 - fposmod(w[5], 1.0)) * (smoothstep(1.5, 4.5, eye.global_position.distance_to(l.global_position)) if eye else 1.0), .1)
		if absf(l.modulate.a - seen) > .01:
			l.modulate.a = seen
			l.outline_modulate.a = seen * .6
		if k >= 1:
			l.queue_free()
			words.erase(w)
			gulp = 1.0
			if w[4] >= 0:
				legion.gulps[w[4]] = 1.0
			lit += 1.0
			if words.size() % 9 == 0:
				heard.emit("ding", randf_range(.4, .6))
			continue
		var pull := k * k * k
		var goal := mouth(w[4])
		var swirl := Vector3(cos(w[5] + k * 5), sin(w[5] + k * 5), 0) * sin(k * PI) * 1.4 * (0.0 if w == words[0] and l.text == "word" else 1.0)
		l.position = hang.lerp(goal, pull) + swirl
		l.scale = Vector3.ONE * (1 - .6 * pull)
