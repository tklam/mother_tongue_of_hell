extends SceneTree
## The opening: the film ends in the title, a touch skips it, another starts the game.
## Run: godot --headless --path . --fixed-fps 60 -s tests/intro_check.gd [-- <folder for pictures>]
func _initialize() -> void:
	Learner.save_path = "user://intro_check.json"
	run()

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)

func touch() -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = Vector2(200, 300)
		Input.parse_input_event(e)
		await process_frame

func snap(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/intro_%s.png" % [a[0], n])

func run() -> void:
	change_scene_to_file("res://intro.tscn")
	await process_frame
	await process_frame
	var i = current_scene
	var next := 1.4
	var n := 0
	var lid: Array = []
	check(i.feast != null and not i.stage.visible and i.jobs.size() > 20, "the film begins before the street is there")
	var eaten: int = i.feast.words.size()
	var ate := false
	var seen := {}                    # the shots in which her eyes close while the camera is before her
	while not i.titled and i.time < 55:
		await process_frame
		if lid.is_empty() and i.girl:
			var lids: Array = i.girl.find_children("*", "Blink", true, false)
			lid = lids[0].lids[0] if not lids.is_empty() else []
		if i.feast == null and not i.stage.visible:
			check(false, "the street is there when the feast is over")
		ate = ate or (i.feast != null and i.feast.words.is_empty())
		if not lid.is_empty() and lid[0].get_blend_shape_value(lid[1]) > .9 and i.cam.position.z < i.girl.position.z:
			seen[i.shot_at] = true
		if i.time > next:
			await snap("%02d" % n)
			n += 1
			next += .8
	check(i.titled and i.time < 50, "the film ends in the title after %.0f s" % i.time)
	check(eaten > 100 and ate and i.feast == null, "first all %d words were eaten" % eaten)
	check(seen.size() >= 4, "she blinks in %d shots that show her face" % seen.size())
	check(i.jobs.is_empty() and i.stage.can_process() and i.city.chunks.size() == i.PARTS.size(), "all of the street was built")
	check(i.friends.size() == 4, "all four friends are there")
	check(i.foes.is_empty() and i.letters.is_empty(), "with nobody but the giant left")
	for k in 90:
		await process_frame
	await snap("title")
	change_scene_to_file("res://intro.tscn")
	await process_frame
	await process_frame
	i = current_scene
	for k in 60:
		await process_frame
	await touch()
	check(i.feast == null and i.env.background_mode == Environment.BG_SKY, "the feast is gone, the sky is back")
	check(i.titled and not i.leaving, "one touch goes to the title, no further")
	for k in 40:
		await process_frame
	await touch()
	check(i.leaving, "the next one starts the game")
	for k in 300:
		await process_frame
	check(current_scene and current_scene.scene_file_path == "res://main.tscn" and current_scene.menu.visible, "and the menu is there")
	DirAccess.remove_absolute(Learner.save_path)
	quit()
