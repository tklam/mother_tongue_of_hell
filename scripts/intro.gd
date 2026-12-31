extends Node3D
## What comes before the game: the student fights in the street, then the title waits for a touch.
## A touch during the fight goes straight to the title.

const WORDS := [["ja", "ひかり", "hikari", "light"], ["ko", "용기", "yonggi", "courage"], ["zht", "朋友", "péngyou", "friend"]]
const LAST := ["yue", "未來", "mei6 loi4", "future"]
## The friends: who, where they land, and their seal.
const FRIENDS := [["Barbarian", Vector3(-.75, 0, 4.6), "horns"], ["Knight", Vector3(.75, 0, 4.6), "gate"],
	["Mage", Vector3(-1.4, 0, 5.0), "sun"], ["Rogue", Vector3(1.4, 0, 5.0), "knot"]]
const MOB := [["rogue", -4.2, -19.0], ["imp", -2.0, -21.0], ["brute", 3.4, -23.0], ["bones", .6, -20.0], ["wraith", -3.2, -26.0], ["knight", 1.6, -25.0], ["gazer", 4.6, -28.0]]
const GOLD := Color(1, .75, .3)
const SOUNDS := ["shot", "death", "growl", "boom", "rise", "ding", "thunder", "bolt"]
const GIANT_AT := -20.0              # where it stops

## The parts of the town that the film can see, the nearest first (rays from the camera all through the film never met the others).
const PARTS := [Vector2i(0, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(0, -2), Vector2i(-1, -2),
	Vector2i(0, 2), Vector2i(-2, 0), Vector2i(-2, -1), Vector2i(-2, -2)]
const FINEST := 1080.0               # points across the short side of the screen; more only makes a phone slow

var stage := Node3D.new()            # the street and all who stand in it, hidden and still during the feast
var jobs: Array = []                 # what is left to build of it: [the models it needs, how]
var saver := false
var sharp := 1.0                     # how finely the world is drawn, less when the phone can't keep up
var slow_for := 0.0
var time := 0.0
var titled := false
var leaving := false
var cam := Camera3D.new()
var from := [Vector3.ZERO, Vector3.ZERO]     # the shot: where the camera is and looks,
var to := [Vector3.ZERO, Vector3.ZERO]       # where both go,
var shot_for := 1.0                          # in how long,
var shot_at := 0.0                           # and when it began
var shake := 0.0
var girl: Node3D
var body: AnimationPlayer
var sealer := Sealer.new()
var manner: Manner
var manners: Array = []                      # of the friends; nothing for a model with other bones
var glow: MeshInstance3D
var hand_light := OmniLight3D.new()
var letters: Array[Label3D] = []
var foes: Array[Demon] = []
var giant: Demon
var friends: Array[Node3D] = []
var seals_of: Array[Sealer] = []  # theirs
var mob: Array[Demon] = []        # the crowd behind the first three
var cards := {}                   # demon -> its word card, as in the game
var card_layer := Control.new()
var sun := DirectionalLight3D.new()
var sunny := 1.0
var flash := 0.0                  # lightning
var storm := Lightning.new()
var city := City.new()
var feast: Feast                   # before the street, as long as it lasts
var env := Environment.new()
var said: Label
var black := ColorRect.new()
var title := Control.new()
var touch := Label.new()
var fonts := {}
var sounds := {}
var music := AudioStreamPlayer.new()

func _ready() -> void:
	var cfg := ConfigFile.new()
	var kept := cfg.load("user://settings.cfg") == OK
	saver = kept and cfg.get_value("play", "saver", false)
	if OS.has_feature("mobile"):
		var box := get_window().size
		sharp = minf(1.0, FINEST / maxf(1, minf(box.x, box.y)))
	draw_as_fine()
	var quick: Array = SOUNDS.map(func(s): return "res://assets/sounds/%s.wav" % s)
	quick.append_array(["ja", "ko", "zht", "yue"].map(func(c): return "res://assets/fonts/noto_%s.otf" % c))
	for path in quick + [file_of("boss")]:
		ResourceLoader.load_threaded_request(path)       # side by side, they take as long as the longest
	for code in ["ja", "ko", "zht", "yue"]:
		fonts[code] = load("res://assets/fonts/noto_%s.otf" % code)
	set_the_scene()
	build_title()
	for s in SOUNDS:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sounds/%s.wav" % s)
		p.max_polyphony = 3
		add_child(p)
		sounds[s] = p
	add_child(music)
	if not kept or cfg.get_value("audio", "music", true):
		music.stream = load("res://assets/music/battle.ogg")
		music.stream.loop = true
		music.volume_db = -6
	film()

func draw_as_fine() -> void:
	var v := get_viewport()
	v.scaling_3d_scale = minf(sharp, .7 if saver else 1.0)
	v.msaa_3d = Viewport.MSAA_DISABLED if saver else Viewport.MSAA_2X

static func file_of(who: String) -> String:
	return "res://assets/%s/%s.glb" % [Wardrobe.kind_of(who), who]

func play(s: String, pitch := 1.0) -> void:
	sounds[s].pitch_scale = pitch
	sounds[s].play()

# ---------------------------------------------------------------- the street

## Sky, sun and camera; the feast needs no more.
func set_the_scene() -> void:
	var look: Dictionary = Themes.ALL.downtown
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = look.sky[0]
	sky.sky_horizon_color = look.sky[1]
	sky.ground_horizon_color = look.sky[1].darkened(.2)
	sky.ground_bottom_color = look.sky[0]
	Effects.clouds(sky, look.sky[1])
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = look.ambient
	env.ambient_light_energy = .8
	env.fog_enabled = true
	env.fog_light_color = look.fog[0]
	env.fog_density = look.fog[1]
	env.fog_sky_affect = .25
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = look.sun[0]
	sun.light_energy = look.sun[1]
	sunny = look.sun[1]
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	add_child(sun)
	add_child(storm)
	storm.often = [1.8, 3.6]
	storm.next = .5
	add_child(cam)
	cam.current = true
	stage.visible = false
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(stage)
	city.world_seed = 7
	city.theme_name = "downtown"
	city.theme = look
	city.font = fonts.ja
	plan_street()

## The street is built during the feast, a little in every frame, so that nobody has to wait for it in the dark.
func plan_street() -> void:
	jobs.append([[], func(): stage.add_child(city)])
	jobs.append([["Player"], place_girl])
	for c in PARTS:
		jobs.append([[], city.build.bind(c)])
	jobs.append([[], func():
		for car in get_tree().get_nodes_in_group("cars"):
			car.visible = absf(car.global_position.x) > 5 and car.global_position.distance_to(Vector3(0, 0, 4)) > 9
		stage.add_child(Effects.weather("ash"))])
	var i := 0
	for k in [["imp", -1.9, -11.0], ["bones", .3, -13.5], ["hound", 2.3, -12.0]]:
		jobs.append([[k[0]], func():
			var d := demon(k[0], Vector3(k[1], 0, k[2]))
			foes.append(d)
			wear(d, WORDS[i])])
		i += 1
	for k in MOB:
		jobs.append([[k[0]], func(): mob.append(demon(k[0], Vector3(k[1], 0, k[2])))])
	jobs.append([["titan"], place_giant])
	# The friends come later; now is the time to read their files.
	for f in FRIENDS:
		jobs.append([[f[0]], func(): Wardrobe.model(f[0]).free()])
	for j in jobs:
		for who in j[0]:
			if not Wardrobe.own(who):
				ResourceLoader.load_threaded_request(file_of(who))

## One more piece, if its files are there.
func build_on() -> void:
	if jobs.is_empty():
		return
	for who in jobs[0][0]:
		if ResourceLoader.load_threaded_get_status(file_of(who)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	jobs.pop_front()[1].call()
	if jobs.is_empty():
		ResourceLoader.load_threaded_request("res://main.tscn")       # last: it is large, and only wanted after the title

func finish_street() -> void:
	while not jobs.is_empty():
		jobs.pop_front()[1].call()
		if jobs.is_empty():
			ResourceLoader.load_threaded_request("res://main.tscn")
	stage.visible = true
	stage.process_mode = Node.PROCESS_MODE_INHERIT

func place_girl() -> void:
	girl = Wardrobe.model("Player")
	stage.add_child(girl)
	girl.position = Vector3(0, 0, 4)
	girl.rotation.y = PI
	body = girl.find_children("*", "AnimationPlayer", true, false)[0]
	body.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	body.play("idle")
	manner = Manner.give(girl, "Player")
	var bones := girl.find_children("*", "Skeleton3D", true, false)
	if not bones.is_empty() and Sealer.fits(bones[0]):      # a player's own model may have other bones
		bones[0].add_child(sealer)
	else:
		stage.add_child(sealer)
	glow = Effects.halo(stage, Color(1, .55, .18), .55, .6)
	glow.visible = false
	# The spell lights her face; a cool light from behind parts her from the dark.
	hand_light.light_color = Color(1, .72, .42)
	hand_light.omni_range = 3.2
	stage.add_child(hand_light)
	for l in [[Vector3(-1.4, 2.2, 1.6), Color(1, .86, .76), 1.5], [Vector3(1.6, 2.6, 6.2), Color(.6, .7, 1), 1.6]]:
		var lamp := OmniLight3D.new()
		lamp.position = l[0]
		lamp.light_color = l[1]
		lamp.light_energy = l[2]
		lamp.omni_range = 5
		stage.add_child(lamp)

func place_giant() -> void:
	giant = demon("titan", Vector3(0, 0, -46))
	giant.trod.connect(func(_d):
		if giant.visible:
			play("boom", .5)
			shake = .5)
	giant.visible = false
	wear(giant, LAST, 5)

func demon(kind: String, at: Vector3) -> Demon:
	var d := Demon.new()
	d.setup(kind)
	d.city = city
	stage.add_child(d)
	d.position = at
	return d

## The word a demon wears, on the same card as in the game.
func wear(d: Demon, w: Array, blocks := 1) -> void:
	var c := Prompt.new(fonts[w[0]])
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layer.add_child(c)
	c.show_entry({"word": w[1], "reading": w[2], "gloss": w[3]}, 0, false, blocks, blocks)
	c.visible = false
	cards[d] = c

func place_cards() -> void:
	var taken: Array[Rect2] = []
	var wide := get_viewport().get_visible_rect().size
	for d in cards.keys():
		var c: Prompt = cards[d]
		if not is_instance_valid(d) or d.dead:
			c.queue_free()
			cards.erase(d)
			continue
		var at: Vector3 = d.label_point() + Vector3.UP * .15
		c.visible = not titled and d.visible and not cam.is_position_behind(at)
		if not c.visible:
			continue
		var r := Rect2(cam.unproject_position(at) - Vector2(c.size.x / 2, c.size.y), c.size)
		if r.end.x < 0 or r.position.x > wide.x:
			c.visible = false
			continue
		if d == giant:
			# Beside it: the machine is worth seeing.
			r.position = cam.unproject_position(d.position + cam.global_basis.x * d.height() * .3 + Vector3.UP * d.height() * .4)
		r.position.x = clampf(r.position.x, 6, maxf(6, wide.x - r.size.x - 6))
		r.position.y = maxf(r.position.y, 60)
		for t in taken:
			if r.intersects(t):
				r.position.y = t.position.y - r.size.y - 5
		taken.append(r)
		c.position = r.position

# ---------------------------------------------------------------- the film

func shot(a: Vector3, at: Vector3, b: Vector3, bt: Vector3, secs: float) -> void:
	from = [a, at]
	to = [b, bt]
	shot_for = secs
	shot_at = time
	if cam.is_inside_tree():
		cam.look_at_from_position(a, at)     # at once, not a frame late

func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout

## The blow lands in slow motion.
func linger(speed: float, secs: float) -> void:
	Engine.time_scale = speed
	await get_tree().create_timer(secs, true, false, true).timeout
	Engine.time_scale = 1.0

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func strike_sky() -> void:
	flash = 1.0
	storm.strike(cam.global_transform, randf_range(-.15, .15), false)
	play("thunder", randf_range(.9, 1.1))

## The last word goes on through the crowd, one after another.
func sweep() -> void:
	shot(Vector3(-1.4, 1.5, 6.4), Vector3(.2, 1.4, -18), Vector3(-.5, 2.3, 4.6), Vector3(.2, 1.2, -20), 1.7)
	mob.sort_custom(func(a, b): return a.position.z > b.position.z)
	for d in mob:
		if titled:
			return
		var manner := Effects.any_manner()
		Effects.blast(self, d.position + Vector3.UP * d.height() * .6, 1.6, Effects.MANNERS[manner], manner)
		play("boom", randf_range(1.1, 1.5))
		shake = .45
		d.words_left = 1
		d.hurt()
		await wait(.13)
	mob.clear()
	await wait(.4)

## The giant's fire, stopped by two bare hands.
func hold_fire() -> void:
	giant.lunge = 1
	play("bolt", .6)
	var fire := Node3D.new()
	add_child(fire)
	var tint := Color(1, .4, .08)
	var m := MeshInstance3D.new()
	m.mesh = Effects.sprite(Effects.light_mat("flame", tint), 4.2)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.add_child(m)
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.omni_range = 9
	lamp.light_energy = 3
	fire.add_child(lamp)
	Effects.trail(fire, tint)
	fire.global_position = giant.position + Vector3.UP * giant.height() * .65
	var hands := girl.position + Vector3(0, 1.35, -1.5)
	shot(Vector3(1.5, .7, 7.6), Vector3(0, 2.6, -8), Vector3(1.7, .9, 6.6), Vector3(-.1, 1.3, 2.4), 1.0)
	fire.create_tween().tween_property(fire, "position", hands, .95).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await wait(.45)
	sealer.open_palms()
	await wait(.5)
	fire.queue_free()
	if titled:
		return
	for i in 2:
		Effects.blast(self, hands, .9 + i * .6, [Color(1, .9, .6), tint][i])
	strike_sky()
	shake = 1.0
	await linger(.22, .6)

func bring(who: Array) -> Node3D:
	var n := Wardrobe.model(who[0])
	add_child(n)
	n.position = who[1]
	n.rotation.y = PI
	var a: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	a.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	a.play("idle")
	a.seek(randf() * a.get_animation("idle").length)
	var m := Manner.give(n, who[0])
	manners.append(m)
	var s := Sealer.new()
	s.pace = .7 + .1 * [3, 1, 0, 7][friends.size() % 4]
	s.fore = [.29, .25, .24, .28][friends.size() % 4]
	var bones := n.find_children("*", "Skeleton3D", true, false)
	(bones[0] if not bones.is_empty() and Sealer.fits(bones[0]) else n).add_child(s)
	friends.append(n)
	seals_of.append(s)
	return n

## A seal needs both hands, so the journal goes away first.
func free_hands(n: Node3D) -> void:
	for b in n.find_children("*Journal*", "MeshInstance3D", true, false):
		b.visible = false

## She does not stand alone: the others leap in and land around her.
func gather() -> void:
	shot(Vector3(.5, .7, -2.3), Vector3(0, 1.35, 4.4), Vector3(0, .95, -1.5), Vector3(0, 1.25, 4.4), 2.6)
	sealer.rest()
	Face.show(girl, "startled", .9)
	Gaze.follow(girl, giant)
	Blink.soon(girl, 1.6)
	play("growl", .5)
	await wait(.5)
	for i in FRIENDS.size():
		if titled:
			return
		var place: Vector3 = FRIENDS[i][1]
		var n := bring(FRIENDS[i])
		Face.show(n, "smile" if i % 2 else "angry", .8)
		n.position = place + Vector3(signf(place.x) * 2.2, 3.6, 1.8)
		var secs: float = [.4, .33, .44, .27][i]          # heavy or light, high or low
		n.position.y = [3.2, 3.6, 4.3, 2.7][i]
		n.rotation.y = PI + [.5, -.4, .2, -.9][i]
		var t := n.create_tween().set_parallel()
		t.tween_property(n, "position:x", place.x, secs)
		t.tween_property(n, "position:z", place.z, secs)
		t.tween_property(n, "rotation:y", PI, secs + .12)
		t.tween_property(n, "position:y", 0.0, secs).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(func():
			if manners[i]:
				manners[i].hit([3.4, 2.4, 1.8, 4.2][i])
			Effects.blast(self, place + Vector3.UP * .1, .45, GOLD)
			play("boom", 1.5)
			shake = maxf(shake, .4)).set_delay(secs)
		await wait([.34, .2, .3, .2][i])
	Face.show(girl, "joy", .9)
	await wait(.5)
	await badges()
	if titled:
		return
	shot(Vector3(0, 1.0, -1.7), Vector3(0, 1.25, 4.4), Vector3(0, .95, -1.4), Vector3(0, 1.25, 4.4), 1.2)
	for i in friends.size():
		Blink.soon(friends[i], .3 + .13 * i)
		Face.show(friends[i], "angry", .65)
		Gaze.follow(friends[i], giant)
	Face.show(girl, "angry", .65)
	Blink.soon(girl, .45)
	await wait(.15)
	# Five people, one seal each.
	if titled:
		return
	sealer.take("spear")
	play("ding", .8)
	for x in [[3, .07], [1, .16], [0, .09], [2, .2]]:       # who, and how long after the one before
		await wait(x[1])
		if titled:
			return
		var i: int = x[0]
		seals_of[i].take(FRIENDS[i][2])
		free_hands(friends[i])
		Effects.blast(self, FRIENDS[i][1] + Vector3(0, 1.15, -.3), .25, GOLD)
		play("ding", .85 + .08 * i)
	await wait(.5)

## Where the school badge is: on the left of the chest, a hand below the neck.
func badge_of(n: Node3D, down: float, front := .12) -> Vector3:
	var at := n.position + Vector3(-.085, 1.25, -front)
	var bones := n.find_children("*", "Skeleton3D", true, false)
	if not bones.is_empty() and bones[0].find_bone("spine_03") >= 0 and bones[0].find_bone("neck_01") >= 0:
		var s: Skeleton3D = bones[0]
		var chest := s.find_bone("spine_03")
		# From the resting pose, carried along by the chest as it moves.
		var spot := s.get_bone_global_rest(s.find_bone("neck_01")).origin + Vector3(.08, -down, front)
		at = s.global_transform * (s.get_bone_global_pose(chest) * s.get_bone_global_rest(chest).affine_inverse() * spot)
	return at

## Where the journal is, in the hand that carries it.
func book_of(n: Node3D, side: String) -> Vector3:
	var bones := n.find_children("*", "Skeleton3D", true, false)
	if not bones.is_empty():
		var s: Skeleton3D = bones[0]
		var b := s.find_bone("middle_01_" + side)
		if b >= 0:
			return s.global_transform * s.get_bone_global_pose(b).origin
	return n.position + Vector3(0, 1.05, -.25)

## Each friend in turn: first with the journal, slowly, then close to the badge.
func badges() -> void:
	const NEAR := .23
	# Who, how far the badge is below the neck, the hand with the book, where to see that from, and the chest's depth.
	var row := [[friends[3], .115, "l", Vector3(.1, .2, -.62), .15], [friends[1], .14, "l", Vector3(-.12, .02, -.66), .12], [girl, .14, "", Vector3.ZERO, .142],
		[friends[0], .145, "r", Vector3(.62, .14, -.3), .12], [friends[2], .15, "l", Vector3(.1, .22, -.72), .142]]
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1, .9, .78)
	lamp.light_energy = .45
	lamp.omni_range = 2.5
	add_child(lamp)
	shake = 0
	var was := Vector3.INF
	for r in row:
		if titled:
			break
		if r[2] != "":
			var book := book_of(r[0], r[2])
			var look := book.lerp(badge_of(r[0], r[1], r[4]), .3)
			var from_here: Vector3 = book + r[3]
			girl.visible = r[2] != "r"           # she would stand in the way of that one
			lamp.position = from_here + Vector3(.15, .3, -.1)
			if was == Vector3.INF:
				shot(from_here + Vector3(.2, .1, -.5), look, from_here, look, .2)
			else:
				shot(cam.position, was, from_here, look, .2)
			await wait(.2)
			if titled:
				break
			shot(from_here, look, from_here.lerp(look, .07), look, .5)
			was = look
			await wait(.5)
			if titled:
				break
		var at := badge_of(r[0], r[1], r[4])
		var eye := at + Vector3(0, .01, -NEAR)
		lamp.position = eye + Vector3(.15, .25, -.1)
		shot(cam.position, was, eye, at, .4)
		was = at
		await wait(.95)
	girl.visible = true
	lamp.queue_free()

## One word from everybody: the one the giant wears.
func together() -> void:
	if titled:
		return
	shot(Vector3(.2, 1.6, 12.2), Vector3(0, 2.6, -8), Vector3(0, 1.9, 11.4), Vector3(0, 3.0, -10), 2.6)
	giant.words_left = FRIENDS.size() + 1
	for i in friends.size():               # each turns to the giant in their own time
		friends[i].create_tween().tween_property(friends[i], "rotation:y", PI + [-.1, .16, -.26, .3][i], [.7, .4, .9, .3][i]).set_trans(Tween.TRANS_SINE)
	await wait(.35)
	for i in FRIENDS.size():
		if titled:
			return
		seals_of[i].open_palms()
		Face.speak(friends[i], .6)
		if manners[i]:
			manners[i].hit([-1.6, -2.2, -1.2, -2.8][i])
		var l := Label3D.new()
		l.text = LAST[1]               # the word on its card
		l.font = fonts[LAST[0]]
		l.font_size = 110
		l.pixel_size = .005
		l.outline_size = 22
		l.modulate = GOLD
		l.outline_modulate = Color(.5, .12, 0)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(l)
		l.position = FRIENDS[i][1] + Vector3(0, 2.1, -.5)
		play("shot", .9 + .1 * i)
		var chest := giant.position + Vector3(FRIENDS[i][1].x, giant.height() * .55, 1.5)
		var t := l.create_tween()
		t.tween_property(l, "position", chest, .4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(func():
			l.queue_free()
			if titled:
				return
			Effects.blast(self, chest, 2.2)
			play("death", .6)
			shake = .6
			giant.hurt()
			if cards.has(giant):
				cards[giant].show_entry({"word": LAST[1], "reading": LAST[2], "gloss": LAST[3]}, 0, false, giant.words_left, 5))
		await wait([.3, .15, .32, .2][i])
	await wait(.35)
	await linger(.3, .5)
	await wait(.5)

## High above the street, out of its sight: words of every language, and what eats them.
func devour() -> void:
	feast = Feast.new(city)
	feast.position.y = 300
	add_child(feast)
	feast.heard.connect(play)
	feast.said.connect(func(what):
		var t := create_tween()
		t.tween_property(said, "modulate:a", 0.0, .25)
		t.tween_callback(func(): said.text = what)
		if what != "":
			t.tween_property(said, "modulate:a", 1.0, .5))
	card_layer.visible = false
	sun.visible = false
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.012, .006, .02)
	env.fog_enabled = false
	env.ambient_light_energy = .12
	create_tween().tween_property(black, "color:a", 0.0, .8)
	while feast and feast.time < Feast.LONG:
		await get_tree().process_frame
	if titled:
		return
	black.color = Color.BLACK
	shot(Vector3(1.5, .75, 8.2), Vector3(-.2, 1.35, -6), Vector3(1.5, .75, 8.2), Vector3(-.2, 1.35, -6), 1)     # drawn once behind the black, so the cut is smooth
	to_street()
	await wait(.7)

func to_street() -> void:
	finish_street()
	sun.visible = true
	if feast:
		feast.queue_free()
		feast = null
	said.visible = false
	card_layer.visible = true
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.ambient_light_energy = .8
	if music.stream and not music.playing:
		music.play()

func film() -> void:
	await devour()
	if titled:
		return
	# Three demons come down the street towards one student.
	shot(Vector3(1.5, .75, 8.2), Vector3(-.2, 1.35, -6), Vector3(1.1, 1.15, 7.2), Vector3(-.1, 1.2, -6), 3.6)
	for d in foes + mob:
		d.gait = 1
	create_tween().tween_property(black, "color:a", 0.0, .9)
	play("growl", .8)
	await wait(1.5)
	if titled:
		return
	strike_sky()
	await wait(1.9)
	# Word after word, each character with its own seal.
	var seals := [["prayer", "sun", "spear"], ["horns", "gate"], ["knot", "claw"]]
	for n in 3:
		if titled:
			return
		if n == 0:
			shot(Vector3(-1.1, 1.0, .5), Vector3(0, .88, 4), Vector3(-.5, 1.05, .9), Vector3(0, .92, 4), 2.4)
		elif n == 1:
			shot(Vector3(2.1, 1.25, 2.2), Vector3(0, 1.0, 4), Vector3(1.5, 1.2, 1.7), Vector3(0, 1.0, 4), 1.5)
		else:
			shot(Vector3(-1.5, 1.35, 1.9), Vector3(0, 1.2, 4), Vector3(-.9, 1.3, 1.6), Vector3(0, 1.2, 4), 1.4)
		Face.show(girl, "angry", [.45, .6, .75][n])
		Gaze.follow(girl, foes[n])
		Blink.soon(girl, [.7, .35, .3][n])       # while her face is seen
		var word: String = WORDS[n][1]
		for i in word.length():
			sealer.take(seals[n][i])
			write(word[i], fonts[WORDS[n][0]], i, word.length())
			play("ding", .9 + .15 * i)
			await wait(.55 if n == 0 else .42)
			if titled:
				return
		Face.speak(girl, .5)
		await strike(foes[n], word, fonts[WORDS[n][0]], n)
	if titled:
		return
	await sweep()
	if titled:
		return
	# The ground shakes.
	giant.visible = true
	giant.position.z = -30
	giant.gait = 1
	shot(Vector3(1.2, .55, 7.4), Vector3(0, 3.4, -14), Vector3(.9, .5, 7.0), Vector3(0, 4.6, -14), 3.6)
	sealer.rest()
	await wait(2.2)
	if titled:
		return
	play("growl", .5)
	shake = .6
	await wait(1.4)
	if titled:
		return
	await hold_fire()
	if titled:
		return
	await gather()
	await together()
	show_title()

func write(ch: String, font: Font, i: int, n: int) -> void:
	var l := Label3D.new()
	l.text = ch
	l.font = font
	l.font_size = 96
	l.pixel_size = .0032
	l.outline_size = 18
	l.modulate = GOLD
	l.outline_modulate = Color(.5, .12, 0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(l)
	l.position = girl.position + Vector3((i - (n - 1) / 2.0) * -.43, 2.0, -.35)
	l.scale = Vector3.ONE * .1
	l.create_tween().tween_property(l, "scale", Vector3.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	letters.append(l)

func strike(d: Demon, word: String, font: Font, n: int) -> void:
	sealer.open_palms()
	await wait(.16)
	if titled:
		return
	# Cut to the street: the word flies, the demon falls.
	shot(Vector3([-1.6, 1.3, -1.2][n], 1.7, 6.6), Vector3(d.position.x, 1.0, d.position.z), Vector3([-1.2, 1.0, -.9][n], 1.6, 6.0), Vector3(d.position.x, 1.0, d.position.z), 1.2)
	play("shot")
	if cards.has(d):
		cards[d].queue_free()          # the word is in the air now, not on the card
		cards.erase(d)
	var chest := d.position + Vector3.UP * d.height() * .6
	for i in letters.size():
		var l := letters[i]
		# Seen from behind now, so the word turns round to be read.
		l.position.x = (i - (letters.size() - 1) / 2.0) * .36
		var t := l.create_tween()
		t.tween_property(l, "position", chest + Vector3.RIGHT * l.position.x, .28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(l.queue_free)
	letters.clear()
	await wait(.28)
	if titled:
		return
	var manner: String = ["rune", "storm", "ice"][n]
	Effects.blast(self, chest, 1.4, Effects.MANNERS[manner], manner)
	Effects.letters(self, chest, word, font)
	play("death", [1.2, 1.0, 1.1][n])
	shake = .5
	d.words_left = 1
	d.hurt()
	await linger(.25, .35)
	await wait(.5 if n < 2 else .1)

## A phone that can't keep up draws the world a little coarser, as in the game itself.
func keep_pace(dt: float) -> void:
	if not OS.has_feature("mobile") or time < 2 or not jobs.is_empty():
		return
	slow_for = slow_for + dt if dt > 1 / 44.0 else maxf(0, slow_for - dt * 2)
	if slow_for > 1 and sharp > .56:
		slow_for = 0
		sharp -= .12
		draw_as_fine()

func _process(dt: float) -> void:
	time += dt
	keep_pace(dt)
	if feast:
		build_on()
		var wide := get_viewport().get_visible_rect().size
		var v := feast.view(wide.y > wide.x)
		cam.fov = 62.0 if wide.y > wide.x else 50.0
		cam.look_at_from_position(v[0], v[1])
		return
	for d in foes:
		if is_instance_valid(d) and not d.dead and d.position.z < -4:
			d.position.z += 1.1 * dt
			d.rotation.y = atan2(-d.position.x, 4 - d.position.z)
	for d in mob:
		if is_instance_valid(d) and not d.dead and d.position.z < -13:
			d.position.z += .8 * dt
	flash = move_toward(flash, 0, dt * 2.2)
	sun.light_energy = (sunny * (1 + storm.glow * .5) + flash * 3.5) * Surface.sunlight(sun)
	if giant.visible:
		if giant.position.z < GIANT_AT:
			giant.position.z += 1.9 * dt
			giant.gait = 1
		else:
			giant.gait = 0
	var k := smoothstep(0.0, 1.0, clampf((time - shot_at) / shot_for, 0, 1))
	# Tall screens see less to the sides, so the camera widens.
	var s := get_viewport().get_visible_rect().size
	cam.fov = 62.0 if s.y > s.x else 50.0
	shake = move_toward(shake, 0, dt * 1.2)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * shake * .12
	cam.look_at_from_position(from[0].lerp(to[0], k) + jolt, from[1].lerp(to[1], k) + jolt)
	storm.step(dt, cam.global_transform)
	place_cards()
	glow.visible = sealer.amount > .1
	glow.position = girl.position + Vector3(0, 1.3, -.4)
	hand_light.position = girl.position + Vector3(0, 1.26, -.75)
	hand_light.light_energy = 1.3 * sealer.amount
	glow.scale = Vector3.ONE * (.7 + .12 * sin(time * 9)) * sealer.amount
	if titled and not leaving:
		touch.modulate.a = .65 + .35 * sin(time * 3)

# ---------------------------------------------------------------- the title

func build_title() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.visible = false
	card_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(card_layer)
	layer.add_child(title)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(.03, 0, .01, .92))
	g.set_color(1, Color(.03, 0, .01, .88))
	g.add_point(.42, Color(.03, 0, .01, .12))
	g.add_point(.72, Color(.03, 0, .01, .12))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 512
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(shade)
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 70
	top.add_theme_constant_override("separation", -8)
	title.add_child(top)
	for t in [["MOTHER TONGUE", 74, Color(1, .88, .72), "ja"], ["OF HELL", 104, Color(1, .25, .1), "ja"]]:
		top.add_child(line(t[0], t[1], t[2], fonts[t[3]]))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	top.add_child(row)
	for t in [["ことば", "ja"], ["말", "ko"], ["語言", "zht"], ["說話", "yue"]]:
		row.add_child(line(t[0], 30, GOLD, fonts[t[1]]))
	touch = line("Touch to begin", 34, Color(1, .93, .85), fonts.ja)
	touch.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	touch.offset_top = -150
	touch.offset_bottom = -90
	title.add_child(touch)
	layer.add_child(black)
	said = line("", 36, Color(1, .93, .85), fonts.ja)
	said.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	said.offset_left = 24
	said.offset_right = -24
	said.offset_top = -230
	said.offset_bottom = -90
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.modulate.a = 0
	var behind := StyleBoxFlat.new()
	behind.bg_color = Color(0, 0, 0, .55)
	behind.shadow_color = Color(0, 0, 0, .45)
	behind.shadow_size = 26
	behind.set_corner_radius_all(20)
	said.add_theme_stylebox_override("normal", behind)
	layer.add_child(said)

func line(s: String, px: int, tint: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	l.add_theme_color_override("font_outline_color", Color(.12, .01, 0))
	l.add_theme_constant_override("outline_size", px / 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## The five face the giant, for as long as nobody touches the screen.
func show_title() -> void:
	if titled:
		return
	titled = true
	to_street()
	Engine.time_scale = 1.0
	for l in letters:
		l.queue_free()
	letters.clear()
	for d in foes:
		if is_instance_valid(d) and not d.dead:
			d.queue_free()
	foes.clear()
	for d in mob:
		if is_instance_valid(d) and not d.dead:
			d.queue_free()
	mob.clear()
	giant.visible = true
	giant.position.z = GIANT_AT
	giant.gait = 0
	for n in friends:
		n.queue_free()                # some may still be in the air
	friends.clear()
	seals_of.clear()
	manners.clear()
	for i in FRIENDS.size():
		var n := bring(FRIENDS[i])
		n.rotation.y = PI + [-.1, .16, -.26, .3][i]
		free_hands(n)
	sealer.take("spear")
	for i in seals_of.size():
		seals_of[i].take(FRIENDS[i][2])
	shot(Vector3(.3, .8, 12.4), Vector3(0, 3.1, -6), Vector3(0, .75, 11.7), Vector3(0, 3.1, -6), 14)
	title.visible = true
	play("thunder")
	black.color = Color(1, .8, .5, .9)
	create_tween().tween_property(black, "color:a", 0.0, .7)

func _input(e: InputEvent) -> void:
	var pressed: bool = (e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventKey or e is InputEventJoypadButton) and e.pressed
	if not pressed or leaving or time < .3 or e.is_echo():
		return
	if e is InputEventMouseButton and e.device == InputEvent.DEVICE_ID_EMULATION:
		return                        # the touch itself has been seen already
	get_viewport().set_input_as_handled()
	if not titled:
		show_title()
		return
	enter()

func enter() -> void:
	leaving = true
	play("rise", .8)
	black.color = Color(0, 0, 0, black.color.a)
	var t := create_tween().set_parallel()
	t.tween_property(black, "color:a", 1.0, .5)
	t.tween_property(music, "volume_db", -40.0, .5)
	await t.finished
	var game: PackedScene = ResourceLoader.load_threaded_get("res://main.tscn")
	get_tree().change_scene_to_packed(game)
