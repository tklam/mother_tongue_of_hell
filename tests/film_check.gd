extends SceneTree
## The films between chapters: each one runs to its end, a touch skips it, and the right chapter follows.
## Run: godot --headless --path . --fixed-fps 60 -s tests/film_check.gd -- [<first> <last> [<folder for pictures>]]
## Several ranges can run side by side.
var bad := 0
var g: Node

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[0]) if a.size() > 1 else 1
	var last := int(a[1]) if a.size() > 1 else 23
	Learner.save_path = "user://film_%d.json" % first
	load("res://scripts/main.gd").settings_path = "user://film_%d.cfg" % first
	for f in [Learner.save_path, "user://film_%d.cfg" % first]:
		DirAccess.remove_absolute(f)
	run(first, last, a[2] if a.size() > 2 else "")

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	bad += int(not ok)

func touch() -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = Vector2(200, 300)
		Input.parse_input_event(e)
		await process_frame

func run(first: int, last: int, folder: String) -> void:
	seed(3)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for n in range(first, last + 1):
		var after := [false]
		g.learner = Learner.new("ja")
		g.font = load("res://assets/fonts/noto_ja.otf")
		g.show_film(n, func(): after[0] = true)
		var f: Film = g.film
		var frames := 0
		var shot := 0
		while not after[0] and frames < 60 * 40:
			await process_frame
			frames += 1
			if folder != "" and is_instance_valid(f) and f.clock > shot * .8 + .4:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/film%02d_%02d.png" % [folder, n, shot])
				shot += 1
		check(after[0] and g.film == null and not root.disable_3d, "film %d (%s) ends after %.0f s" % [n, Film.SCENES.get(n, "arrival"), frames / 60.0])
		await process_frame
	if first > 1:
		quit(1 if bad else 0)
		return
	# From the end of a chapter to the next.
	g.go_on("ja", 1, true)
	check(g.film != null and not g.menu.visible, "a film before chapter 2")
	for i in 60:
		await process_frame
	await touch()
	check(g.film == null and g.chapter == 1 and g.mode == 5, "a touch skips it and the chapter begins")
	g.go_on("ja", 1)
	check(g.film == null, "from the menu it is shown only once")
	g.go_on("ja", 0)
	check(g.film == null, "none before the first chapter")
	g.go_on("ja", 1, true)
	for i in 60:
		await process_frame
	g.leave_quiet()
	check(g.film == null and g.mode == 5, "Esc skips it too")
	g.level = 2
	g.keep("play", "level", 2)
	g.explore()
	g.pause()
	g.toggle_music(1)
	var cfg := ConfigFile.new()
	cfg.load(g.settings_path)
	check(cfg.get_value("play", "level", 1) == 2 and cfg.get_value("films", "ja_1", false), "the music switch forgets nothing else")
	g.explore()
	g.play_chapter("ja", 22)
	g.explore()
	g.finish_chapter(true)
	for i in 240:
		await process_frame
		if g.film:
			break
	check(g.film != null and g.film.scene == "ending", "the last chapter ends in a film")
	if g.film:
		g.film.finish()
	check(g.mode == 5 and g.menu.visible, "and the story goes on after it")
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute(g.settings_path)
	quit(1 if bad else 0)
