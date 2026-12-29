extends SceneTree
## Plays with simulated keys, touches and mouse drags. Run in a window:
## godot --path . --resolution 1280x720 -s tests/play_smoke.gd -- <language>
const Solver := preload("res://tests/solver.gd")
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	var code: String = OS.get_cmdline_user_args()[0]
	Learner.save_path = "user://smoke_%s.json" % code
	load("res://scripts/main.gd").settings_path = "user://smoke_%s.cfg" % code
	DirAccess.remove_absolute(Learner.save_path)
	run(code)

func wait(s: float) -> void:
	await create_timer(s).timeout

func heard() -> Array:
	return g.music.keys().filter(func(s): return g.music[s].playing and g.music[s].volume_db > -40)

func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame

func touch(at: Vector2, down: bool) -> void:
	var a := InputEventScreenTouch.new()
	a.index = 3
	a.pressed = down
	a.position = at
	Input.parse_input_event(a)

func swipe(path: Array) -> void:
	var tf: Transform2D = root.get_final_transform()
	var at := func(i): return tf * (g.view.global_position + g.view.centre(i))
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = at.call(path[0] if down else path[-1])
		Input.parse_input_event(b)
		await process_frame
		if down:
			for i in path.slice(1):
				var m := InputEventMouseMotion.new()
				m.position = at.call(i)
				m.button_mask = MOUSE_BUTTON_MASK_LEFT
				Input.parse_input_event(m)
				await wait(.05)

func run(code: String) -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await wait(1)
	check(heard() == ["explore"], "menu music")
	g.play_chapter(code, 0)
	while g.mode == 5:
		g.menu_box.find_children("*", "Button", true, false)[0].pressed.emit()
		await process_frame
	check(g.mode == 1, "story pages lead into the game")
	g.horde.clear()
	g.horde.crowd = -99
	var z: float = g.player.position.z
	touch(Vector2(100, 500), true)
	var d := InputEventScreenDrag.new()
	d.index = 3
	d.position = Vector2(100, 380)
	d.relative = Vector2(0, -120)
	Input.parse_input_event(d)
	await wait(.5)
	check(z - g.player.position.z > 1, "thumb joystick walks")
	touch(Vector2(100, 380), false)
	await wait(.4)
	check(g.player.velocity.length() < .5, "and stops when let go")
	await key(KEY_M)
	check(g.mode == 6, "M opens the map")
	await key(KEY_M)
	check(g.mode == 1, "and closes it")
	g.learner.worn = ["binoculars"]
	await key(KEY_B)
	check(g.player.zoom, "B looks through binoculars")
	await key(KEY_B)
	for x in [-1.5, 1.5]:
		var foe: Demon = g.horde.spawn("bones", g.player.position + Basis(Vector3.UP, g.player.yaw) * Vector3(x, 0, -9))
		foe.hunting = true
		foe.rising = 0
	await wait(.6)
	check(g.mode == 1 and g.foes.size() > 0 and g.sword_button.visible, "hunters show their words while the player can still walk")
	await key(KEY_SPACE)
	await wait(.1)
	check(g.mode == 2, "Space raises the board")
	await wait(.4)
	var spoke: bool = g.speaker.playing or not g.to_say.is_empty()
	print("      demon speaks: ", spoke, " on bus ", g.speaker.bus)
	var t := 0
	while not g.foes.is_empty() and t < 20:
		var drag: Array = Solver.next_drag(g.board, g.wanted()[0])
		if drag.size() < 2:
			# Already spelled: any harmless move lets go of a tile.
			drag = [28, 29]
		await swipe(drag)
		await wait(.3)
		t += 1
	check(g.kills == 2, "both beaten with %d real drags" % t)
	check(g.view.teach == false, "the ghost hand has gone")
	await wait(2.4)
	check(g.mode == 1 and heard() == [g.WALKS.get(g.city.theme_name, "explore")], "back to exploring, calm music")
	g.pause()
	check(g.mode == 4, "pause")
	g.toggle_voices(1)
	check(not g.voices_on and g.music_on, "voices can be turned off alone")
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute(load("res://scripts/main.gd").settings_path)
	quit(1 if bad else 0)
