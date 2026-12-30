extends SceneTree
## The model viewer: hidden until the story is finished, then everyone can be picked, turned and zoomed.
## Run: godot --headless --path . --fixed-fps 60 -s tests/model_room_check.gd [-- <folder for pictures>]
var g
var bad := 0

func _initialize() -> void:
	Learner.save_path = "user://model_room_check.json"
	DirAccess.remove_absolute(Learner.save_path)
	load("res://scripts/main.gd").settings_path = "user://model_room_check.cfg"
	DirAccess.remove_absolute("user://model_room_check.cfg")
	run()

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func button(text: String) -> Button:
	for b in g.menu_box.find_children("*", "Button", true, false):
		if b.text.begins_with(text):
			return b
	return null

func snap(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/model_%s.png" % [a[0], n])

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.show_menu()
	check(button("Model viewer") == null, "not offered before the end")
	g.play_chapter("zht", 22)
	g.explore()
	g.won = true
	g.honoured = true
	g.learner.story = 23
	g.learner.save()
	g.chapter_over()
	check(button("Look at the models") != null, "offered after the final boss")
	button("Look at the models").pressed.emit()
	await process_frame
	var r: ModelRoom = g.model_room
	check(r != null and r.chosen == ["demon", "boss"], "opens on Legion")
	for k in Demon.KINDS:
		if not r.buttons.has(["demon", k]):
			check(false, "%s is in the list" % k)
	var fine := 0
	for k in r.buttons:
		r.buttons[k].pressed.emit()
		for i in 3:
			await process_frame
		var c := r.camera
		# Head and feet both on the stage.
		var inside := true
		for y in [r.box.position.y, r.box.end.y]:
			inside = inside and Rect2(Vector2.ZERO, Vector2(r.world.size)).has_point(c.unproject_position(Vector3(0, y, 0)))
		var ok: bool = r.chosen == k and r.table.get_child_count() == 1 and r.box.size.y > .5 and inside
		fine += int(ok)
		if not ok:
			check(false, "%s: %s" % [k, r.box])
		await snap("_".join(k))
	check(fine == r.buttons.size() and fine == 29, "all %d can be seen whole" % fine)
	r.pick("demon", "titan")
	var from := r.yaw
	await process_frame
	await process_frame
	check(r.yaw != from, "turns by itself at first")
	from = r.yaw
	var e := InputEventScreenDrag.new()
	e.relative = Vector2(80, 30)
	r.pad.gui_input.emit(e)
	check(absf(angle_difference(from, r.yaw) - .8) < .01 and r.pitch > .3, "a finger turns it")
	from = r.yaw
	for i in 5:
		await process_frame
	check(r.yaw == from, "then it stays as it was left")
	r.fingers.clear()
	for i in 2:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.pressed = true
		t.position = Vector2(100 + i * 100, 100)
		r.pad.gui_input.emit(t)
	e = InputEventScreenDrag.new()
	e.index = 1
	e.position = Vector2(300, 100)
	r.pad.gui_input.emit(e)
	check(absf(r.zoom - .5) < .01, "two fingers bring it closer")
	await snap("turned")
	var heard := []
	for i in 5:
		heard.append(r.song())
		await process_frame
		if not g.music[r.song()].playing:
			check(false, r.song() + " plays")
		r.played = 9999
		await process_frame
	check(heard == ["titan", "battle", "hunt", "siege", "titan"], "the fight music goes round: %s" % [heard])
	r.back.pressed.emit()
	await process_frame
	check(g.model_room == null and button("Look at the models") != null and not root.disable_3d, "back to the end")
	g.show_menu()
	check(button("Model viewer") != null, "and from now on in the main menu")
	button("Model viewer").pressed.emit()
	await process_frame
	g.leave_quiet()
	await process_frame
	check(button("Model viewer") != null and g.mode == 0, "Esc leads back there")
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://model_room_check.cfg")
	quit(1 if bad else 0)
