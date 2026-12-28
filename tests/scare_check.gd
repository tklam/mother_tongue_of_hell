extends SceneTree
## Jump scares: rare, harmless, gone at once. Run in a window with a folder to get pictures:
## godot --path . --resolution 1280x720 -s tests/scare_check.gd -- <folder>
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	Learner.save_path = "user://scare.json"
	load("res://scripts/main.gd").settings_path = "user://scare.cfg"
	run()

func shot(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/scare_" + name + ".png")

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ko", 1)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.clock_left = INF
	for kind in ["face", "drop", "behind"]:
		var hp: float = g.hp
		g.scare.left = 9
		g.scare.strike(kind)
		check(g.scare.busy, kind + " starts")
		if kind == "behind":
			await create_timer(2.9).timeout
			g.player.yaw += PI / 2
		var seen := false
		for f in 600:
			await process_frame
			if not seen and g.sounds["shriek"].playing:
				seen = true
				await create_timer(.3).timeout
				await shot(kind)
			if not g.scare.busy:
				break
		await process_frame
		check(seen and not g.scare.busy and g.scare.get_child_count() == 0, kind + " shrieks and is gone")
		check(g.hp == hp and g.mode == 1, kind + " does no harm")
		await create_timer(1.2).timeout
	for who in Scare.FACES:
		g.scare.rush = who
		g.scare.strike("face")
		await create_timer(.4).timeout
		await shot(who)
		while g.scare.busy:
			await process_frame
	g.scare.rush = ""
	# Twenty chapters of ten minutes' walking, by the dice alone.
	var counts := []
	var firsts := []
	for n in 20:
		var s := Scare.new()
		g.add_child(s)
		s.setup(g.player, g.city, func(_a, _b): pass)
		g.player.velocity = Vector3(0, 0, -5)
		var c := 0
		for f in 600 * 20:
			var was := s.left
			g.player.velocity = Vector3(0, 0, -5)
			s.step(.05, true)
			if s.left < was:
				c += 1
				if c == 1:
					firsts.append(int(f / 20.0))
				s.halt()
		counts.append(c)
		s.free()
	check(counts.max() <= 2, "never more than two in a chapter: %s, first after %d to %d s" % [counts, firsts.min(), firsts.max()])
	g.scare.left = 9
	g.scare.strike("behind")
	var d: Demon = g.horde.spawn("imp", g.player.position + Vector3(0, 0, -6))
	d.rising = 0
	g.begin_fight([d])
	await process_frame
	await process_frame
	check(not g.scare.busy, "a real fight ends the scare")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
