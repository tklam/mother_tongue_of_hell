extends SceneTree
## Plays a short scripted scene for the README, using the same touches a player would. Record it with
## tools/make_gif.sh.
var g: Node
var finger := Control.new()
var at := Vector2.ZERO
var down := false
var shot := 0
var screen: Viewport               # where the game runs, and the touches go

func _initialize() -> void:
	screen = root
	Learner.save_path = "user://gif.json"
	load("res://scripts/main.gd").settings_path = "user://gif.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://gif.cfg")
	load("res://scripts/main.gd").fake_inset = Vector4(0, 64, 0, 30)     # the camera hole
	run()

func wait(s: float) -> void:
	for i in int(s * 30):
		await process_frame

## Presses or lifts the finger, sending what a touchscreen sends: a touch, and the click made from it.
func press(pressed: bool) -> void:
	down = pressed
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = pressed
	t.position = at
	screen.push_input(t, true)
	if g.mode == 1 and at.x < 360:
		return                        # the walking thumb; a PC would grab the mouse here
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.pressed = pressed
	e.position = at
	e.global_position = at
	screen.push_input(e, true)

func move_to(p: Vector2, speed: float) -> void:
	while at.distance_to(p) > 1:
		var was := at
		at = at.move_toward(p, speed / 30)
		if down:
			var t := InputEventScreenDrag.new()
			t.index = 0
			t.position = at
			t.relative = at - was
			screen.push_input(t, true)
			var e := InputEventMouseMotion.new()
			e.position = at
			e.global_position = at
			e.relative = at - was
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
			screen.push_input(e, true)
		await process_frame

func tap(b: Control) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	at = b.get_global_rect().get_center()
	press(true)
	await wait(.14)
	press(false)

## Drags until the word is spelled.
func spell(word: String) -> void:
	var v: BoardView = g.view
	var d: Demon = g.foes.filter(func(f): return f.entry.word == word)[0]
	var left := d.words_left
	for tries in 12:
		if not is_instance_valid(d) or d.dead or d.words_left != left:
			return
		var path: Array = g.board.next_drag(Learner.tiles(word))
		if path.size() < 2:
			return
		await move_to(v.global_position + v.centre(path[0]), 2600)
		press(true)
		for i in path.slice(1):
			await move_to(v.global_position + v.centre(i), 520)
		await wait(.12)
		press(false)
		await wait(.12)

func foe(kind: String, word: String, off: Vector3) -> Demon:
	var d: Demon = g.horde.spawn(kind, g.city.settle(g.player.position + off))
	d.rising = 0
	d.hunting = true
	d.queue = g.learner.words.filter(func(w): return w.word == word)
	return d

func run() -> void:
	seed(8)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	finger.draw.connect(func():
		if down:
			finger.draw_circle(at, 40, Color(1, 1, 1, .35))
			finger.draw_arc(at, 40, 0, TAU, 40, Color(1, 1, 1, .8), 3, true))
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finger.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.ui.add_child(finger)
	process_frame.connect(finger.queue_redraw)
	g.play_chapter("ja", 3)               # one with a goal on the map
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.radio_in = 999
	g.voices_on = false
	g.kills = 16                      # well-scrambled words
	for w in g.learner.words.slice(0, 40):
		g.learner.introduce(w.word)
	g.toast.modulate.a = 0
	g.player.position = g.city.settle(Vector3(0, 0, 40))
	g.player.yaw = 0
	g.city.update_around(g.player.position, 1000)
	at = Vector2(170, 1200)
	await wait(1.2)                   # everything loads
	# Godot's own film writer ignores the window's shape, so the pictures are saved one by one.
	RenderingServer.frame_post_draw.connect(func():
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [OS.get_cmdline_user_args()[0], shot], .95)
		shot += 1)
	var a := foe("imp", "ひつじ", Vector3(-1.6, 0, -21))
	var b := foe("bones", "き", Vector3(1.8, 0, -23))
	press(true)
	await move_to(at + Vector2(6, -80), 500)
	await wait(.7)
	press(false)
	await wait(.8)
	await tap(g.sword_button)
	await wait(.7)
	await spell(a.entry.word)
	await wait(.5)
	# The other throws fire while its word is being spelled.
	if is_instance_valid(b) and not b.dead:
		var bolt := Bolt.new()
		g.add_child(bolt)
		b.stats = b.stats.duplicate()
		b.stats["bolt"] = 6
		bolt.launch(b, g.player)
		await spell(b.entry.word)
	await wait(1.7)
	g.voices_on = true                # or the journal says that they are off
	await tap(g.book_button)
	await wait(2.3)
	DirAccess.remove_absolute(Learner.save_path)
	quit()
