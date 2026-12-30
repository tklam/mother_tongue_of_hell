extends SceneTree
## Walking while demons show their words; raising and lowering the board.
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	Learner.save_path = "user://standoff.json"
	load("res://scripts/main.gd").settings_path = "user://standoff.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	run()

func pass_time(s: float) -> void:
	for i in int(s * 60):
		await physics_frame

func foe(kind: String, at: float, side := 0.0) -> Demon:
	var d: Demon = g.horde.spawn(kind, g.city.settle(g.player.position + Vector3(side, 0, -at)))
	d.rising = 0
	d.hunting = true
	return d

func gap(d: Demon) -> float:
	return d.position.distance_to(g.player.position)

func run() -> void:
	seed(3)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ko", 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.player.position = g.city.settle(Vector3(0, 0, 24))
	g.player.yaw = 0
	await pass_time(.3)
	check(not g.sword_button.visible, "no swords button without a demon")
	var d := foe("bones", 17)
	await pass_time(.6)
	check(g.mode == 1 and g.prompts.has(d) and g.prompts[d].visible and not g.view.visible, "word up, board down")
	check(g.sword_button.visible, "swords button offered")
	var word: String = d.entry.word
	# Walk backwards for three seconds: the demon follows but falls behind.
	var from: Vector3 = g.player.position
	var before := gap(d)
	g.player.stick = Vector2(0, 1)
	await pass_time(3)
	g.player.stick = Vector2.ZERO
	check(g.player.position.distance_to(from) > 10, "the player walks (%.0f m)" % g.player.position.distance_to(from))
	check(gap(d) > before + 4, "and gains ground (%.0f -> %.0f m)" % [before, gap(d)])
	before = gap(d)
	await pass_time(2)
	check(gap(d) < before - 2.5, "standing still, it comes closer (%.0f m)" % gap(d))
	check(d.entry.word == word, "same word throughout")
	await pass_time(maxf(0, (gap(d) - 16) / 1.8))
	g.toggle_board()
	check(g.mode == 2 and g.view.visible and d.entry.word == word, "board raised, same word")
	g.view.held = 20
	g.view.touch(g.view.centre(21))
	g.view.cancel()
	var tiles: Array = g.board.cells.duplicate()
	var mp: int = g.mp
	g.toggle_board()
	check(g.mode == 1 and not g.view.visible and d in g.foes and d in g.horde.roamers, "board lowered, still faced")
	await pass_time(.5)
	g.toggle_board()
	check(g.board.cells == tiles and g.mp == mp, "raised again: tiles and magic as they were")
	g.toggle_board()
	# Letting it come: it strikes, without that counting as a forgotten word.
	var weak: float = g.learner.weakness(word)
	var hp: int = g.hp
	var t := 0.0
	while g.hp == hp and t < 25:
		await physics_frame
		t += 1 / 60.0
	check(g.hp < hp, "waiting too long hurts (after %.0f s)" % t)
	check(t > 5, "but there is time to read")
	check(g.learner.weakness(word) == weak, "but isn't held against the word")
	g.pause()
	g.journal(1)
	check(g.menu_box.find_children("*", "Button", true, false).filter(func(b): return b.text == "Revise")[0].disabled, "no revising while faced")
	g.explore()
	# A second one joins with its own word; the board gets its tiles.
	g.toggle_board()
	g.toggle_board()
	var e := foe("imp", 15, 2)
	await pass_time(.6)
	check(e in g.foes and e.entry.word != word, "a second demon shows another word")
	g.toggle_board()
	check(g.board.missing(g.wanted()).is_empty(), "the kept board can spell both")
	g.toggle_board()
	# A newcomer whose word needs the same tile twice, with only one on the board.
	var kept: Dictionary = e.entry
	e.entry = kept.duplicate()
	e.entry.word = "いいえ"
	for i in g.board.cells.size():
		if g.board.cells[i] in ["い", "え"]:
			g.board.cells[i] = "x"
	var spare: Array = range(g.board.cells.size()).filter(func(i): return i not in g.board.tiles_for(Learner.tiles(d.entry.word), []))
	g.board.cells[spare[0]] = "い"
	g.board.cells[spare[1]] = "え"
	check(g.board.effort(e.entry.word) < 90 and e.entry.word in g.board.missing(g.wanted()), "one tile can't serve twice")
	g.toggle_board()
	check(g.board.missing(g.wanted()).is_empty(), "raising the board adds the second tile")
	g.toggle_board()
	e.entry = kept
	# Far enough away they give up, and the board is forgotten.
	g.player.position = g.city.settle(Vector3(0, 0, 24 + 48 * 2))
	g.city.update_around(g.player.position, 1000)
	await pass_time(.7)
	check(g.foes.is_empty() and g.prompts.is_empty() and not g.sword_button.visible and not g.board_live, "left behind, they give up")
	# A demon that disappears while being faced.
	d = foe("bones", 12)
	await pass_time(.6)
	g.horde.clear()
	await pass_time(.2)
	check(g.foes.is_empty() and g.prompts.is_empty(), "a vanished demon leaves nothing behind")
	# Guards never give up; winning cleans everything away.
	g.play_chapter("ko", 3)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.player.position = g.rift.position + Vector3(0, .1, 8)
	g.city.update_around(g.player.position, 1000)
	await pass_time(1.5)
	check(g.mode == 2 and g.guarding, "touching the anchor calls its guards")
	await pass_time(2)
	g.toggle_board()
	check(g.mode == 1 and g.guarding and g.foes.all(func(x): return x.sworn), "the board can be lowered before guards")
	await pass_time(1)
	check(g.mode == 1, "and stays down")
	g.finish_chapter(true)
	await pass_time(.2)
	check(g.foes.is_empty() and g.prompts.is_empty(), "winning clears the field")
	# A fight must end: only so many wanderers join, and none once the hunt is done.
	g.play_chapter("ko", 19)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	d = foe("imp", 9)
	await pass_time(.2)
	g.begin_fight([d])
	var most := 0
	for i in 12:
		var near: Demon = g.horde.spawn("imp", g.city.settle(g.player.position + g.heading * 12))
		near.rising = 0
		g.join_in = 0
		while g.foes.size() > 1:
			var x: Demon = g.foes.pop_back()
			g.prompts[x].queue_free()
			g.prompts.erase(x)
			x.queue_free()
		g.reinforce(.1, [near])
		most = maxi(most, g.joined)
	check(most == g.rule("join"), "at most %d join one fight (%d)" % [g.rule("join"), most])
	g.joined = 0
	g.done = 12
	var last: Demon = g.horde.spawn("imp", g.city.settle(g.player.position + g.heading * 12))
	last.rising = 0
	g.join_in = 0
	while g.foes.size() > 1:
		g.foes.pop_back()
	g.reinforce(.1, [last])
	check(g.foes.size() == 1 and g.hunted_enough(), "none once enough are hunted")
	g.pause()
	g.toggle_saver(1)
	var cfg := ConfigFile.new()
	cfg.load("user://standoff.cfg")
	check(cfg.get_value("play", "saver") and not g.env.glow_enabled and not g.sun.shadow_enabled and root.scaling_3d_scale < .8, "battery saver takes effect and is remembered")
	g.toggle_saver(1)
	check(g.env.glow_enabled and g.sun.shadow_enabled, "and off again")
	DirAccess.remove_absolute("user://standoff.cfg")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
