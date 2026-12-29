extends SceneTree
## One-character words, spelled with the blank tile. With "-- <folder> <tag>", takes pictures (in a window).
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	var tag := "_".join(OS.get_cmdline_user_args().slice(1))
	Learner.save_path = "user://blank%s.json" % tag
	load("res://scripts/main.gd").settings_path = "user://blank%s.cfg" % tag
	DirAccess.remove_absolute(Learner.save_path)     # known words may be spoken only, which hides the tiles
	run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func foe(word: String, x: float) -> Demon:
	var d: Demon = g.horde.spawn("bones", g.city.settle(g.player.position + Vector3(x, 0, -10)))
	d.rising = 0
	d.queue = g.learner.words.filter(func(w): return w.word == word)
	return d

func run() -> void:
	seed(5)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for row in [["zht", "她", "馬"], ["yue", "佢", "水"], ["ko", "물", "손"], ["ja", "き", "て"]]:
		var code: String = row[0]
		g.play_chapter(code, 0)
		g.explore()
		g.horde.clear()
		g.horde.crowd = -99
		var one: Array = g.learner.words.filter(func(w): return w.word.length() == 1)
		check(one.size() >= 100 and one.all(func(w): return w.reading.strip_edges() != "" and g.font.has_char(w.word.unicode_at(0))), "%s: %d one-character words" % [code, one.size()])
		check(g.font.has_char(Learner.BLANK.unicode_at(0)), "the font has the blank")
		var a := foe(row[1], -1.2)
		var b := foe(row[2], 1.2)
		g.begin_fight([a, b])
		g.toggle_board() if g.mode != 2 else null
		await frames(20)
		check(a.entry.word == row[1] and g.prompts[a].word.text == row[1] + "☆", "the card shows what to spell: " + g.prompts[a].word.text)
		check(g.board.cells.count("☆") == 2, "one blank for each word")
		check(g.board.find_line(row[1] + "☆").is_empty(), "not spelled yet")
		check(g.guides().all(func(x): return x[0].length() == 2 and x[1].size() == 2), "both tiles lit")
		var args := OS.get_cmdline_user_args()
		if args.size() == 2:
			await create_timer(.6).timeout
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [args[0], args[1], code])
			g.pause()
			g.quit_to_menu()
			await frames(5)
			continue
		var steps := 0
		while steps < 12 and not g.board.next_drag(row[1] + "☆").is_empty():
			var way: Array = g.board.next_drag(row[1] + "☆")
			for k in range(1, way.size()):
				g.board.swap(way[k - 1], way[k])
			steps += 1
		g.on_release()
		await frames(5)
		check(not is_instance_valid(a) or a.dead, "spelling it beats the demon")
		check(g.learner.memory.has(row[1]) and not g.learner.memory.has(row[1] + "☆"), "and it is remembered without the blank")
		g.learner.introduce(row[2])
		g.learner.memory[row[2]]["stage"] = 2
		g.show_card(b, 2, false)
		check(g.prompts[b].word.text == "＿☆", "once known, only the blank is shown")
		check(g.board.missing(g.wanted()).is_empty(), "the board can still spell the other")
		g.pause()
		g.quit_to_menu()
		await frames(5)
	# Progress made under an earlier spelling.
	var f := FileAccess.open(Learner.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"zht": {"memory": {"很大": {"stage": 2, "streak": 0, "due": 9, "weak": 0, "level": 3, "next": 1}}}, "ja": {"memory": {"みなと": {"stage": 1, "streak": 0, "due": 9, "weak": 0, "level": 1, "next": 1}}}}))
	f.close()
	var z := Learner.new("zht")
	var j := Learner.new("ja")
	check(z.memory.keys() == ["大"] and z.level("大") == 3 and j.memory.keys() == ["港"], "progress follows a word to its new spelling")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
