extends SceneTree
## The hands that form seals. With "-- <folder> <tag>", takes pictures (run in a window).
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	var tag := "_".join(OS.get_cmdline_user_args().slice(1))
	Learner.save_path = "user://hands%s.json" % tag
	load("res://scripts/main.gd").settings_path = "user://hands%s.cfg" % tag
	run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	seed(5)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	var d: Demon = g.horde.spawn("bones", g.city.settle(g.player.position + Vector3(0, 0, -11)))
	d.rising = 0
	g.begin_fight([d])
	await frames(30)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		d.stats = d.stats.duplicate()
		d.stats.speed = 0
		d.cooldown = 999
		for name in Hands.SEALS:
			g.hands.take(name)
			g.hands.charge = .35
			g.hands.left_up = 99
			await create_timer(.35).timeout
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [args[0], args[1], name])
		g.hands.cast()
		await create_timer(.12).timeout
		root.get_texture().get_image().save_png("%s/%s_cast.png" % [args[0], args[1]])
		quit()
		return
	check(not g.hands.visible, "no hands before the first swap")
	var v: BoardView = g.view
	v.held = 0
	v.dragging = true
	v.pointer = v.centre(0)
	var seals := []
	for to in [1, 2, 8, 14, 13]:
		v.touch(v.centre(to))
		seals.append(g.hands.seal)
		await frames(3)
	check(g.hands.visible and seals.all(func(s): return s != ""), "every swap makes a seal: %s" % [seals])
	check(range(1, 5).all(func(i): return seals[i] != seals[i - 1]), "never the same twice running")
	check(g.hands.charge > .5, "light gathers")
	await frames(90)
	check(g.hands.visible and g.hands.seal != "", "they wait while the tile is held")
	v.finish()
	await frames(90)
	check(not g.hands.visible, "and sink once it is let go")
	# A spelled word is thrown.
	var w: String = Learner.tiles(d.entry.word)
	for k in w.length():
		g.board.cells[k] = w[k]
	d.words_left = 3
	g.hands.next_seal(Color.WHITE)
	g.on_release()
	check(g.hands.throwing > 0, "a spelled word is thrown")
	await frames(3)
	g.toggle_board()
	await frames(2)
	check(not g.hands.visible, "gone with the board")
	check(g.hands.bones.all(func(b): return b.get_bone_count() == 16), "two hands of sixteen bones")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
