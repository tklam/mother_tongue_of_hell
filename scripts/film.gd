class_name Film
extends Control
## A short film between two chapters, played live like the opening: a full scene where a new act begins and
## at the very end, and a few seconds of arriving everywhere else. A touch skips it. It has a small world of
## its own; the town of the game is not drawn meanwhile.
## Everything happens at a set second (`cue`), so a film that is skipped leaves nothing waiting.

signal over

const GOLD := Color(1, .75, .3)
const SPOKEN := [["ja", "ことば"], ["ko", "말"], ["zht", "語言"], ["yue", "說話"]]
const FRIENDS := [["Mage", -1.5, .7], ["Barbarian", -.75, .25], ["Knight", .8, .3], ["Rogue", 1.55, .75]]     # who, and where beside her
const TOWN := ["granny", "grandpa", "mother", "engineer", "teacher", "doctor", "singer", "farmer", "driver", "boss", "artist", "scientist"]
const GLAD := ["engineer", "teacher", "singer", "farmer", "driver", "artist", "scientist"]      # who jumps for joy at the end
const SCENES := {4: "anchor", 11: "factory", 15: "legion", 18: "leap", 23: "ending"}      # before which chapter, counted from 0
const PLACES := {"anchor": "suburb", "factory": "industrial", "legion": "outpost", "leap": "outpost", "ending": "downtown"}
const SONGS := {"anchor": "siege", "factory": "battle", "legion": "titan", "leap": "hunt", "ending": "explore"}

var game: Node
var number := 0                    # the chapter to come; one more than the last for the ending
var scene := "arrival"
var place := "downtown"
var clock := -1.0                  # below 0 until the street stands
var length := 5.0
var cues: Array = []               # [second, what happens], in order
var ended := false
var box := SubViewportContainer.new()
var world := SubViewport.new()
var stage := Node3D.new()
var cam := Camera3D.new()
var env: Environment
var sky := ProceduralSkyMaterial.new()
var sun := DirectionalLight3D.new()
var sunny := 1.0
var flash := 0.0
var shake := 0.0
var storm := Lightning.new()
var city := City.new()
var falling: CPUParticles3D        # ash, rain or snow
var from := [Vector3.ZERO, Vector3.ZERO]     # where the camera is and looks,
var to := [Vector3.ZERO, Vector3.ZERO]       # and where both go
var shot_at := 0.0
var shot_for := 1.0
var girl: Node3D
var body: AnimationPlayer
var sealer := Sealer.new()
var walkers: Array = []            # [who, metres a second along z, the z to stop at, what to do there]
var talker: Demon                  # moves its jaw
var words: Array[Label3D] = []     # rushing past her as she falls
var gate: Rift
var bars: Array[ColorRect] = []
var black := ColorRect.new()
var card := VBoxContainer.new()
var line := Label.new()

## Is there a film before this chapter?
static func before(n: int) -> bool:
	return n > 0

func open(g: Node, n: int) -> void:
	game = g
	number = n
	scene = SCENES.get(n, "arrival")
	place = PLACES[scene] if scene != "arrival" else String(game.tale.chapters[n].theme)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	build_stage()
	build_frame()
	call("film_" + scene)
	cues.sort_custom(func(a, b): return a[0] < b[0])

func song() -> String:
	return SONGS.get(scene, game.WALKS.get(place, "explore"))

func finish() -> void:
	if not ended:
		ended = true
		over.emit()

# ---------------------------------------------------------------- the stage

func build_stage() -> void:
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_DISABLED if game.saver else Viewport.MSAA_2X
	world.scaling_3d_scale = game.get_viewport().scaling_3d_scale
	world.handle_input_locally = false
	box.add_child(world)
	world.add_child(stage)
	env = game.env.duplicate()
	env.sky = Sky.new()
	env.sky.sky_material = sky
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var look: Dictionary = Themes.ALL[place]
	paint(look.sky[0], look.sky[1], look.fog[0], look.ambient)
	Effects.clouds(sky, look.sky[1])
	env.fog_density = look.fog[1]
	Surface.rain(game.WET.get(place, 0.0), look.sky)
	sun.rotation = Vector3(-.65, .6, 0)
	sun.light_color = look.sun[0]
	sunny = look.sun[1]
	sun.shadow_enabled = not game.saver
	sun.directional_shadow_max_distance = 40
	stage.add_child(sun)
	city.world_seed = 7
	city.theme_name = place
	city.theme = look
	city.font = game.font
	city.runes = game.learner.pool
	city.blight = 0
	stage.add_child(city)
	falling = Effects.weather(look.weather)
	falling.visible = not game.saver
	stage.add_child(falling)
	storm.often = [4.0, 8.0]
	stage.add_child(storm)
	stage.add_child(cam)
	cam.current = true
	girl = person("Player", 0, 4)
	body = girl.find_children("*", "AnimationPlayer", true, false)[0]
	give_hands(girl, sealer)
	# As in the opening: a warm light on her face, a cool one behind.
	for l in [[Vector3(-1.4, 2.2, 1.6), Color(1, .86, .76), 1.2], [Vector3(1.6, 2.6, 6.2), Color(.6, .7, 1), 1.4]]:
		var lamp := OmniLight3D.new()
		lamp.position = l[0] - Vector3(0, 0, 4)
		lamp.light_color = l[1]
		lamp.light_energy = l[2]
		lamp.omni_range = 5
		girl.add_child(lamp)
		lamp.global_position = girl.global_position + lamp.position

func paint(top: Color, horizon: Color, fog: Color, ambient: Color) -> void:
	sky.sky_top_color = top
	sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon.darkened(.2)
	sky.ground_bottom_color = horizon.darkened(.2)      # the street ends sooner than in the game: no edge to be seen
	env.fog_light_color = fog
	env.ambient_light_color = ambient

func build_frame() -> void:
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b)
		bars.append(b)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.modulate.a = 0
	add_child(card)
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	dress(line, 40, Color(1, .9, .8))
	line.modulate.a = 0
	add_child(line)

func dress(l: Label, px: int, tint: Color) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", game.font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	l.add_theme_color_override("font_outline_color", Color(.08, .01, 0))
	l.add_theme_constant_override("outline_size", px / 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE

func arrange() -> void:
	var s := size
	var tall := s.y > s.x
	var bar := s.y * (.07 if tall else .1)
	bars[0].position = Vector2.ZERO
	bars[0].size = Vector2(s.x, bar)
	bars[1].position = Vector2(0, s.y - bar)
	bars[1].size = Vector2(s.x, bar)
	card.position = Vector2(s.x * .06, s.y * (.13 if tall else .14))
	card.size = Vector2(s.x * .88, 0)
	line.size = Vector2(s.x * .84, 0)
	line.position = Vector2(s.x * .08, s.y - bar - 40 - line.get_combined_minimum_size().y)
	cam.fov = 62.0 if tall else 48.0       # tall screens see less to the sides

# ---------------------------------------------------------------- people and things

func on(x: float, up: float, z: float) -> Vector3:
	return city.settle(Vector3(x, 0, z)) + Vector3.UP * up

func person(who: String, x: float, z: float, away := true) -> Node3D:
	var n := Wardrobe.citizen(who) if who in TOWN else Wardrobe.model(who)
	stage.add_child(n)
	n.position = on(x, 0, z)
	n.rotation.y = PI if away else 0.0
	move(n, "idle")
	if who not in TOWN:
		Manner.give(n, who)
	return n

## Starts one of a person's motions, if they have it.
func move(n: Node3D, what: String, pace := 1.0) -> void:
	var a: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	if a.has_animation(what):
		a.get_animation(what).loop_mode = Animation.LOOP_LINEAR
		a.play(what, .25, pace)
		a.seek(randf() * a.get_animation(what).length)

func give_hands(n: Node3D, s: Sealer) -> void:
	var bones := n.find_children("*", "Skeleton3D", true, false)
	(bones[0] if not bones.is_empty() and Sealer.fits(bones[0]) else n).add_child(s)

func demon(kind: String, x: float, z: float) -> Demon:
	var d := Demon.new()
	d.setup(kind)
	d.city = city
	stage.add_child(d)
	d.position = on(x, 0, z)
	Gaze.follow(girl, d)               # the last one to come is the one she looks at
	return d

func anchor(x: float, z: float, upright := false, colour := Color(1, .25, .1)) -> Rift:
	var r := Rift.new()
	stage.add_child(r)
	r.setup(game.font, game.learner.pool, upright, colour)
	r.position = on(x, 0, z)
	return r

func letter(text: String, at: Vector3, tint := GOLD, px := 110, font: Font = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font if font else game.font
	l.font_size = px
	l.pixel_size = .005
	l.outline_size = px / 5
	l.modulate = tint
	l.outline_modulate = Color(.4, .1, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	stage.add_child(l)
	l.position = at
	return l

## Letters set free: they fly up from `at` and home over the roofs.
func release(at: Vector3, many: int, wide := 9.0) -> void:
	for i in many:
		var l := letter(game.learner.pool.pick_random(), at + Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1)), GOLD.lerp(Color(.7, .9, 1), randf()), randi_range(70, 130))
		var t := l.create_tween()
		var up := at + Vector3(randf_range(-wide, wide), randf_range(7, 20), randf_range(-wide, wide))
		t.tween_property(l, "position", up, randf_range(2.2, 4.5)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.parallel().tween_property(l, "modulate:a", 0.0, 1.0).set_delay(2.0)
		t.parallel().tween_property(l, "outline_modulate:a", 0.0, 1.0).set_delay(2.0)
		t.tween_callback(l.queue_free)

func boom(at: Vector3, big := 1.6, tint := Color(1, .5, .12)) -> void:
	Effects.blast(stage, at, big, tint)
	game.play("boom", randf_range(.8, 1.2))
	shake = maxf(shake, .5)

func strike() -> void:
	flash = 1.0
	storm.strike(cam.global_transform, randf_range(-.15, .15), false)
	game.play("thunder", randf_range(.9, 1.1))

# ---------------------------------------------------------------- the timeline

func cue(at: float, what: Callable) -> void:
	cues.append([at, what])

func shot(at: float, a: Vector3, look: Vector3, b: Vector3, look_b: Vector3, secs: float) -> void:
	cue(at, func():
		from = [a, look]
		to = [b, look_b]
		shot_at = at
		shot_for = secs)

func sound(at: float, s: String, pitch := 1.0) -> void:
	cue(at, func(): game.play(s, pitch))

func fade(at: float, alpha: float, secs: float, tint := Color.BLACK) -> void:
	cue(at, func():
		black.color = Color(tint, black.color.a)
		create_tween().tween_property(black, "color:a", alpha, secs))

func say(at: float, text: String, secs: float) -> void:
	cue(at, func():
		line.text = text
		var t := create_tween()
		t.tween_property(line, "modulate:a", 1.0, .3)
		t.tween_interval(secs)
		t.tween_property(line, "modulate:a", 0.0, .3))

## The name of what comes next, over the picture until the film ends.
func title(at: float, small: String, large: String, under := "") -> void:
	for row in [[small, 26, GOLD], [large, 54, Color(1, .93, .85)], [under, 26, Color(1, .8, .65)]]:
		if row[0] != "":
			var l := Label.new()
			dress(l, row[1], row[2])
			l.text = row[0]
			card.add_child(l)
	cue(at, func(): create_tween().tween_property(card, "modulate:a", 1.0, .6))

func act_title(at: float) -> void:
	var c: Dictionary = game.tale.chapters[number]
	title(at, "ACT %d" % int(c.act), String(game.tale.acts[int(c.act)]).to_upper(), "Chapter %d: %s" % [number + 1, c.title])

func done_at(secs: float) -> void:
	length = secs
	fade(secs - .6, 1.0, .5)
	fade(0, 0.0, .7)

# ---------------------------------------------------------------- the films

## She walks into the next place; its demons are there already.
func film_arrival() -> void:
	var c: Dictionary = game.tale.chapters[number]
	title(1.2, "CHAPTER %d" % (number + 1), String(c.title).to_upper())
	move(girl, "walk", 1.35)
	Face.show(girl, "startled", .5)
	cue(1.1, func(): Face.show(girl, "angry", .6))
	walkers.append([girl, -1.18, -99, Callable()])
	var kinds: Array = c.kinds
	for i in 5:
		var side := -1 if i % 2 else 1
		var d := demon(kinds[i % kinds.size()], side * (1.6 + i * .7), -13 - i * 3.2)
		walkers.append([d, [.9, .0, .7, .0, 1.1][i], -7.5, Callable()])
	if c.goal in ["rift", "reach"]:
		gate = anchor(0, -26, c.has("gate"), Color(1, .25, .1) if c.goal == "rift" else Color(.3, 1, .5))
	elif c.goal == "words":
		for i in 4:
			Effects.halo(stage, Color(.3, .6, 1), 1.6, .8, on([-2.6, 2.4, -1.4, 3.2][i], .5, [-2, -5, -9, -11][i]))
	match number % 4:
		0:                             # from behind her, and up
			shot(0, on(.9, .8, 6.6), on(0, 1.2, -4), on(1.6, 4.2, 6.2), on(0, .8, -9), 5.2)
		1:                             # down from the roofs
			shot(0, on(-2.6, 7.5, 9.5), on(0, 0, -12), on(-1.1, 1.6, 5.4), on(.1, 1.3, -6), 4.6)
		2:                             # her face first, then what she sees
			shot(0, on(-.7, 1.3, .3), on(0, 1.35, 4), on(-.5, 1.4, -.6), on(0, 1.35, 3), 2.0)
			shot(2.0, on(-1.0, 1.7, 4.6), on(.2, 1.2, -8), on(-.7, 1.9, 3.2), on(.2, 1.2, -9), 3.4)
			cue(.4, func(): Blink.soon(girl, .3))
		3:                             # along the ground
			shot(0, on(1.7, .35, 3.0), on(-.2, .9, -5), on(1.5, .5, .2), on(-.3, 1.2, -9), 5.2)
	sound(.5, "growl", .8)
	cue(2.6, strike)
	done_at(5.6)

## The first anchor breaks, and the letters go home.
func film_anchor() -> void:
	gate = anchor(0, -5)
	var hole := on(0, .6, -5)
	shot(0, on(.9, .8, 8.6), on(0, 1.5, -5), on(.6, 1.2, 7.8), on(0, 1.5, -5), 2.8)
	sound(.4, "rise", .6)
	shot(2.8, on(-.9, 1.05, 1.0), on(0, 1.15, 4), on(-.55, 1.15, 1.5), on(0, 1.2, 4), 2.6)
	cue(2.9, func(): Blink.soon(girl, .5))
	Face.show(girl, "angry", .6)
	for i in 3:
		cue(3.1 + i * .6, func():
			sealer.take(["prayer", "gate", "spear"][i])
			game.play("ding", .9 + .15 * i))
	cue(5.0, func(): Face.speak(girl, .7))
	cue(5.2, func(): sealer.open_palms())
	shot(5.4, on(-.9, 1.7, 8.0), on(0, 1.4, -5), on(-.7, 1.6, 7.4), on(0, 1.8, -5), 1.3)
	for i in SPOKEN.size():            # one word from each language
		cue(5.4 + i * .16, func():
			var l := letter(SPOKEN[i][1], on([-.6, .6, -.2, .3][i], 1.9, 3.2), GOLD, 110, load("res://assets/fonts/noto_%s.otf" % SPOKEN[i][0]))
			game.play("shot", .9 + .1 * i)
			var t := l.create_tween()
			t.tween_property(l, "position", hole, .4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			t.tween_callback(func():
				l.queue_free()
				boom(hole, 1.2 + i * .4)))
	cue(6.5, func():
		strike()
		shake = 1.0
		game.play("death", .6)
		gate.close()
		release(hole, 46))
	shot(6.8, on(0, 2.2, 9.5), on(0, 2.5, -5), on(0, 2.6, 10.8), on(0, 4.6, -8), 5.0)
	cue(7.4, func(): sealer.rest())
	sound(8.0, "ding", .7)
	act_title(8.4)
	done_at(12.4)

## The line in the factory makes demons, all alike, all in step.
func film_factory() -> void:
	girl.position = on(3.4, 0, 2.2)
	girl.rotation.y = PI + .5
	for i in 14:
		var d := demon("brute" if i % 7 == 6 else "imp", -1.3 if i % 2 else 1.1, -5 - floorf(i / 2.0) * 3.4)
		d.step = 0
		d.clock = 0
		walkers.append([d, 1.7, 30, Callable()])
	shot(0, on(-2.6, .4, 2.5), on(.2, .8, -9), on(-2.6, .5, 1.2), on(.2, 1.0, -9), 3.0)
	for i in 9:
		sound(.5 + i * .62, "boom", .45 + .04 * (i % 2))
	cue(.6, func(): shake = .3)
	shot(3.0, on(0, 7.5, 5.0), on(0, 0, -7), on(0, 9.0, 1.5), on(0, 0, -13), 2.8)
	shot(5.8, on(1.7, 1.35, -.6), on(3.4, 1.35, 2.2), on(2.0, 1.4, -.2), on(3.4, 1.4, 2.2), 2.0)
	cue(5.9, func(): Blink.soon(girl, .7))
	Face.show(girl, "sad", .7)
	cue(6.8, func(): Face.show(girl, "startled", 1.0))
	sound(6.6, "growl", .5)
	cue(7.8, func():                   # all of them stop at once: something is coming behind them
		for w in walkers:
			w[0].visible = w[0].position.z < -4
		walkers.clear()
		var d := demon("titan", 0, -31)
		walkers.append([d, 2.2, -19, Callable()])
		d.trod.connect(func(_d):
			game.play("boom", .5)
			shake = .55))
	shot(7.8, on(2.2, 1.7, 7.2), on(.6, 3.2, -16), on(1.8, 1.9, 6.6), on(.4, 4.6, -18), 4.6)
	cue(8.6, strike)
	act_title(8.8)
	done_at(12.6)

## The anchors were holding something in.
func film_legion() -> void:
	gate = anchor(0, -9)
	var legion := demon("boss", 0, -15)
	legion.position.y -= 13
	legion.visible = false
	shot(0, on(.9, .8, 8.6), on(0, 1.4, -9), on(.6, 1.0, 7.8), on(0, 1.5, -9), 2.6)
	sound(.3, "rise", .5)
	for i in 4:
		cue(1.2 + i * .4, func():
			boom(on(randf_range(-2, 2), .3, -9 + randf_range(-1, 1)), 1.0 + i * .3)
			shake = .3 + .15 * i)
	shot(2.6, on(-.6, 1.25, 1.3), on(0, 1.35, 4), on(-.45, 1.3, 1.9), on(0, 1.4, 4), 1.7)
	cue(2.7, func(): Blink.soon(girl, .4))
	Face.show(girl, "angry", .5)
	cue(3.2, func(): Face.show(girl, "startled", 1.0))
	cue(4.3, func():
		strike()
		legion.visible = true
		create_tween().tween_property(legion, "position:y", on(0, 0, -15).y, 3.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		game.play("death", .4))
	cue(5.3, func(): gate.close())     # it has let go of what it held
	shot(4.3, on(.7, .4, 7.8), on(0, 3.0, -13), on(.9, .35, 8.6), on(0, 5.4, -13), 3.4)
	for i in 5:
		cue(4.6 + i * .55, func():
			game.play("boom", .5)
			shake = .6)
	shot(7.7, on(-1.8, 6.0, -3.5), on(0, 7.6, -15), on(-.8, 6.6, -5.5), on(0, 7.9, -15), 2.6)
	cue(7.8, func():
		talker = legion
		game.play("growl", .4))
	say(7.9, "\"THEY WERE HOLDING ME IN.\"", 2.0)
	cue(10.2, strike)
	shot(10.3, on(.4, 1.1, 8.8), on(0, 4.0, -12), on(.2, 1.9, 10.6), on(0, 4.6, -12), 4.0)
	act_title(10.7)
	done_at(14.4)

## Through the gate, and down through every word there is.
func film_leap() -> void:
	gate = anchor(0, -14, true)
	girl.position = on(0, 0, 7)
	shot(0, on(2.6, .8, 11.0), on(0, 3.6, -14), on(1.8, 1.0, 9.6), on(0, 4.2, -14), 2.2)
	sound(.2, "rise", .5)
	cue(.5, func(): Blink.soon(girl, 0))
	Face.show(girl, "angry", .7)
	cue(1.0, func():
		move(girl, "jog" if girl.find_children("*", "AnimationPlayer", true, false)[0].has_animation("jog") else "walk", 2.6)
		walkers.append([girl, -4.6, -11.2, Callable()]))
	shot(2.2, on(-3.0, .7, -1.5), on(0, 1.1, 1.5), on(-3.0, .8, -6.5), on(0, 1.2, -5.0), 1.5)
	shot(3.7, on(.5, 1.5, -1.5), on(0, 2.6, -14), on(.2, 1.9, -5.5), on(0, 3.6, -14), 1.6)
	cue(4.95, func():
		game.play("shot", .5)
		var t := girl.create_tween()
		t.tween_property(girl, "position", on(0, 3.0, -14.2), .5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD))
	fade(5.2, 1.0, .25, Color(.8, .92, 1))
	cue(5.5, fall)
	fade(5.6, 0.0, .5, Color(.8, .92, 1))
	sound(5.5, "thunder", .6)
	shot(5.5, Vector3(1.6, 301.5, 3.4), Vector3(0, 300.6, 0), Vector3(-1.8, 299.0, 3.2), Vector3(0, 300.7, 0), 3.4)
	shot(8.9, Vector3(.2, 304.6, 1.2), Vector3(0, 298, 0), Vector3(-.2, 307.5, .8), Vector3(0, 296, 0), 3.8)
	sound(8.9, "growl", .35)
	cue(9.1, func():                   # the title must be read through them
		for w in words:
			create_tween().tween_property(w, "modulate:a", .3, .4)
			create_tween().tween_property(w, "outline_modulate:a", .15, .4))
	act_title(9.3)
	done_at(12.8)

## Far above the street and out of its sight: nothing there but words, rushing upwards.
func fall() -> void:
	walkers.clear()
	city.visible = false
	falling.visible = false
	gate.visible = false
	storm.often = [99, 99]
	storm.next = 99
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.02, .01, .05)
	env.fog_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.6, .65, .9)
	girl.position = Vector3(0, 300, 0)
	girl.rotation = Vector3(-.9, PI, .2)
	move(girl, "idle", .6)
	Face.show(girl, "startled", .8)
	sealer.open_palms()
	Effects.halo(stage, Color(1, .2, .05), 34, .9, Vector3(0, 268, 0))       # what she is falling towards
	for i in 90:
		var s: Array = SPOKEN[i % 4]
		var a := randf() * TAU
		var r := randf_range(1.8, 9)
		var l := letter(s[1] if i % 3 == 0 else game.learner.pool.pick_random(), Vector3(cos(a) * r, 300 + randf_range(-18, 12), sin(a) * r),
			GOLD.lerp(Color(.5, .8, 1), randf()), randi_range(60, 150), load("res://assets/fonts/noto_%s.otf" % s[0]) if i % 3 == 0 else null)
		l.set_meta("rush", randf_range(8, 17))
		words.append(l)

## Legion goes back to letters; the morning finds everybody in the street.
func film_ending() -> void:
	gate = anchor(0, -22, true)
	var legion := demon("boss", 0, -15)
	legion.words_left = 1
	var friends: Array = []
	var hands: Array = []
	for f in FRIENDS:
		var n := person(f[0], f[1], 4 + f[2])
		for b in n.find_children("*Journal*", "MeshInstance3D", true, false):
			b.visible = false
		var s := Sealer.new()
		give_hands(n, s)
		friends.append(n)
		Face.show(n, "angry", .6)
		Gaze.follow(n, legion)
		hands.append(s)
	hands.append(sealer)
	Face.show(girl, "angry", .6)
	shot(0, on(.4, 1.2, 11.6), on(0, 6.2, -14), on(.2, 1.5, 10.8), on(0, 6.6, -14), 2.4)
	cue(.2, func():
		talker = legion
		game.play("growl", .4))
	cue(1.2, func():
		for i in 5:
			hands[i].take(["sun", "horns", "gate", "knot", "spear"][i])
		game.play("ding", .8))
	shot(2.4, on(-.3, 1.1, -.9), on(0, 1.2, 4.4), on(.3, 1.1, -.6), on(0, 1.2, 4.4), 1.4)
	for i in 5:
		cue(2.5, func(): Blink.soon(girl if i == 4 else friends[i], .1 + .15 * i))
	cue(3.3, func():
		for n in friends + [girl]:
			Face.speak(n, .9))
	cue(3.7, func():
		for s in hands:
			s.open_palms()
		game.play("shot", .7))
	shot(3.8, on(1.4, 2.0, 11.0), on(0, 6.6, -15), on(.9, 2.6, 10.2), on(0, 6.9, -15), 2.2)
	for i in 5:
		cue(4.0 + i * .2, func(): boom(legion.position + Vector3(randf_range(-2, 2), 3 + i * 1.3, 1.5), 1.6 + i * .35))
	cue(5.1, func():
		strike()
		shake = 1.0
		talker = null
		game.play("death", .4)
		legion.hurt()
		release(on(0, 5, -15), 60, 14))
	cue(5.9, func(): gate.close())
	fade(6.7, 1.0, .5, Color(1, .95, .85))
	cue(7.3, morning.bind(friends, hands))
	fade(7.4, 0.0, 1.0, Color(1, .95, .85))
	shot(7.3, on(-.5, 1.3, 1.6), on(.2, 1.3, -7), on(.3, 1.6, .2), on(0, 1.4, -8), 3.6)
	shot(10.9, on(.9, 1.4, -.4), on(0, 1.3, 3.4), on(.2, 1.4, -.9), on(0, 1.3, 3.4), 2.4)
	cue(11.0, func(): Blink.soon(girl, .8))
	cue(11.0, func():                  # and so do two of her friends, and then she
		Joy.give(friends[3], 0, .3)
		Joy.give(friends[1], .35, .24)
		Joy.give(girl, .9, .26))
	sound(9.0, "ding", 1.0)
	sound(9.3, "ding", 1.25)
	shot(13.3, on(0, 2.0, 7.5), on(0, 1.6, -6), on(0, 9.0, 11.5), on(0, 3.0, -12), 5.4)
	title(14.6, "", "THE GATE IS CLOSED", "And everyone starts talking at once.")
	done_at(18.8)

func morning(friends: Array, hands: Array) -> void:
	paint(Color(.25, .5, .85), Color(1, .82, .62), Color(.9, .74, .6), Color(.6, .6, .68))
	Surface.rain(0, [Color(.25, .5, .85), Color(1, .82, .62)])
	Effects.clouds(sky, Color(1, .9, .8))
	env.fog_density = .004
	sun.light_color = Color(1, .9, .74)
	sunny = 1.35
	falling.visible = false
	storm.often = [99, 99]
	storm.next = 99
	for s in hands:
		s.rest()
	for i in friends.size():
		friends[i].rotation.y = [.5, 2.5, -2.4, -.6][i]       # to one another
		Face.show(friends[i], "")
		Gaze.follow(friends[i], girl)
		move(friends[i], ["talk", "cheer", "talk", "cheer"][i])
	girl.rotation.y = PI
	Face.show(girl, "smile")
	for i in TOWN.size():
		var n := person(TOWN[i], [-3.4, -2.3, 2.6, 3.5, -.9, .6, -3.6, -2.5, 1.9, 3.1, -.6, .9][i], [-3, -3.6, -2.4, -3.2, -6.5, -6.2, -8.5, -8, -8.8, -8.2, -11, -11.4][i])
		n.rotation.y = [1.3, -1.6, 1.2, -1.5, 1.4, -1.3, 1.5, -1.4, 1.2, -1.6, .4, -.5][i]
		move(n, "talk", randf_range(.85, 1.15))
		if TOWN[i] in GLAD:                                    # they can't keep their feet on the ground
			Joy.give(n, .7 + randf() * 1.2, randf_range(.2, .36))
	for x in [[-2.0, "mother"], [2.2, "driver"]]:             # and some run home
		var n := person(x[1], x[0], -16, false)
		move(n, "run")
		Face.show(n, "joy", .7)
		walkers.append([n, 3.6, 12, Callable()])
	for i in 26:                                              # the words come down where they belong
		var end := on(randf_range(-7, 7), randf_range(1.5, 5), randf_range(-14, 1))
		var l := letter(game.learner.pool.pick_random(), end + Vector3.UP * randf_range(5, 10), GOLD, randi_range(50, 90))
		var t := l.create_tween()
		t.tween_property(l, "position", end, randf_range(3, 8)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		t.tween_property(l, "modulate:a", 0.0, 1.0)
		t.parallel().tween_property(l, "outline_modulate:a", 0.0, 1.0)

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if ended:
		return
	arrange()
	if clock < 0:
		# A part of the street in each frame, behind the black.
		city.update_around(Vector3(0, 0, 4), 1)
		if city.chunks.size() < 9:
			return
		clock = 0
		for car in get_tree().get_nodes_in_group("cars"):
			if city.is_ancestor_of(car):
				car.visible = absf(car.global_position.x) > 5
	clock += minf(dt, .1)
	while not cues.is_empty() and cues[0][0] <= clock:
		cues.pop_front()[1].call()
	for w in walkers:
		var n = w[0]
		if not is_instance_valid(n) or (n is Demon and n.dead):
			continue
		var step: float = w[1] * dt
		if (w[2] - n.position.z) * signf(w[1]) > absf(step):
			n.position = city.settle(Vector3(n.position.x, 0, n.position.z + step))
	if talker and is_instance_valid(talker):
		talker.talk = .5 + .5 * sin(clock * 19) * sin(clock * 7)
	for l in words:
		l.position.y += l.get_meta("rush") * dt
		if l.position.y > 314:
			l.position.y -= 34
	if not words.is_empty():
		girl.rotation.y += dt * .5
		girl.rotation.x = -.9 + sin(clock * 1.3) * .25
		girl.position = Vector3(0, 300.7, 0) - girl.basis.y * .95        # turning about her middle
	flash = move_toward(flash, 0, dt * 2.2)
	sun.light_energy = (sunny * (1 + storm.glow * .5) + flash * 2.5) * Surface.sunlight(sun)
	shake = move_toward(shake, 0, dt * 1.2)
	var k := smoothstep(0.0, 1.0, clampf((clock - shot_at) / shot_for, 0, 1))
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * shake * .12
	var eye: Vector3 = from[0].lerp(to[0], k) + jolt
	var look: Vector3 = from[1].lerp(to[1], k) + jolt
	if eye.distance_to(look) > .01:
		cam.look_at_from_position(eye, look)
	storm.step(dt, cam.global_transform)
	if clock >= length:
		finish()

func _input(e: InputEvent) -> void:
	var pressed: bool = (e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventKey or e is InputEventJoypadButton) and e.pressed
	if not pressed or e.is_echo() or clock < .4 or ended:
		return
	if e is InputEventMouseButton and e.device == InputEvent.DEVICE_ID_EMULATION:
		return                        # the touch itself has been seen already
	get_viewport().set_input_as_handled()
	finish()
