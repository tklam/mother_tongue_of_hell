extends SceneTree
## The journal opening like a book. With "-- <folder> <tag>", takes pictures (run in a window).
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	var tag := "_".join(OS.get_cmdline_user_args().slice(1))
	Learner.save_path = "user://book%s.json" % tag
	load("res://scripts/main.gd").settings_path = "user://book%s.cfg" % tag
	DirAccess.remove_absolute(Learner.save_path)
	run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)     # already in the game's own coordinates

func run() -> void:
	seed(5)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	for w in g.learner.words.slice(0, 40):
		g.learner.introduce(w.word)
	await frames(10)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		g.open_journal()
		g.book.set_process(false)
		for k in 8:
			g.book.at = [.08, .2, .32, .5, .62, .78, .95, 1.22][k]
			g.menu.modulate.a = smoothstep(BookFx.length() - BookFx.FADE, BookFx.length(), g.book.at)
			g.book.queue_redraw()
			await frames(3)
			root.get_texture().get_image().save_png("%s/%s_book%d.png" % [args[0], args[1], k])
		g.book.done()
		g.turn_page(1, "weak", "", 1, true)
		g.book.turning = .14
		g.book.queue_redraw()
		await frames(3)
		root.get_texture().get_image().save_png("%s/%s_book8.png" % [args[0], args[1]])
		quit()
		return
	g.open_journal()
	check(g.mode == 4 and g.menu.visible and g.book.busy() and g.menu.modulate.a == 0, "the book covers a journal that is already there")
	var n := 0
	while g.book.busy() and n < 300:
		await process_frame
		n += 1
	check(n > 40 and n < 90 and g.menu.modulate.a == 1, "it opens in %.1f s and leaves the menu showing" % (n / 60.0))
	check(g.book.mouse_filter == Control.MOUSE_FILTER_IGNORE, "and out of the way of taps")
	g.explore()
	g.open_journal()
	await frames(6)
	# Right on top of the hidden Words button.
	var under: Button = g.menu_box.find_children("*", "Button", true, false).filter(func(b): return b.text == "Words")[0]
	var pressed := [false]
	under.pressed.connect(func(): pressed[0] = true)
	tap(under.get_global_rect().get_center())
	await frames(2)
	check(not g.book.busy() and not pressed[0] and g.menu.visible and g.menu.modulate.a == 1 and g.mode == 4, "a tap skips it without pressing what lies beneath")
	tap(under.get_global_rect().get_center())
	await frames(2)
	check(pressed[0], "the next tap reaches the button")
	g.explore()
	g.open_journal()
	await frames(6)
	g.explore()
	await frames(2)
	check(not g.book.busy() and g.mode == 1, "leaving at once stops it")
	g.pause()
	check(g.menu.modulate.a == 1 and not g.book.busy(), "the next menu is not see-through")
	g.word_page(1, "weak", "", 0)
	var next: Array = g.menu_box.find_children("*", "Button", true, false).filter(func(b): return b.text == "▶")
	next[0].pressed.emit()
	check(g.book.turning >= 0 and g.menu.modulate.a == 1, "a page turns over the word list")
	await frames(30)
	check(g.book.turning < 0, "and is gone")
	g.journal(1)
	check(not g.book.busy(), "going back to the journal does not replay it")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
