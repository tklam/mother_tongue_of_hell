extends SceneTree
## Coloured tile hints: right tiles, colours that stick to them, no giving away hidden letters.
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	Learner.save_path = "user://hint.json"
	load("res://scripts/main.gd").settings_path = "user://hint.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://hint.cfg")
	run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

## Letters coloured with a hue, sorted.
func lit(hue: int) -> Array:
	var out: Array = g.view.marks.keys().filter(func(i): return g.view.marks[i] == hue).map(func(i): return g.board.cells[i])
	out.sort()
	return out

func letters(w: String) -> Array:
	var out := Array(w.split(""))
	out.sort()
	return out

func run() -> void:
	seed(5)
	for code in ["ja", "ko", "zht", "yue"]:
		g = load("res://main.tscn").instantiate()
		root.add_child(g)
		await process_frame
		g.play_chapter(code, 0)
		g.explore()
		g.horde.clear()
		g.horde.crowd = -99
		var foes := []
		for x in 3:
			var d: Demon = g.horde.spawn("bones", g.city.settle(g.player.position + Vector3(x * 2 - 2, 0, -12)))
			d.rising = 0
			foes.append(d)
		g.begin_fight(foes)
		await frames(3)
		check(g.tile_hints, code + ": on by default")
		var hues: Array = g.foes.map(func(d): return d.hue)
		hues.sort()
		check(hues == [0, 1, 2], code + ": three demons, three colours")
		check(g.foes.all(func(d): return lit(d.hue) == letters(Learner.tiles(d.entry.word))), code + ": every word's tiles lit in its colour")
		check(g.foes.all(func(d): return g.prompts[d].edge == BoardView.HUES[d.hue]), code + ": cards match")
		# A drag across half the board must leave every colour on its own tile.
		var before := range(3).map(func(h): return lit(h))
		g.view.held = 12
		g.view.dragging = true
		g.view.pointer = g.view.centre(12)
		for to in [16, 22, 21, 8]:
			g.view.touch(g.view.centre(to))
		check(range(3).map(func(h): return lit(h)) == before, code + ": colours stick to tiles in a drag")
		g.view.cancel()
		# Hidden letters stay dark until the hint.
		var d: Demon = g.foes[0]
		g.learner.memory[d.entry.word] = {"stage": 1}
		await frames(3)
		var shown := Learner.tiles(Learner.mask(d.entry.word, 1)).replace("＿", "")
		check(lit(d.hue) == letters(shown), code + ": half-hidden word lights only its visible letters")
		g.learner.memory[d.entry.word] = {"stage": 2}
		await frames(3)
		check(lit(d.hue) == ([Learner.BLANK] if d.entry.word.length() == 1 else []), code + ": hidden word lights nothing but the blank")
		d.hinted = true
		await frames(3)
		check(lit(d.hue) == letters(Learner.tiles(d.entry.word)), code + ": and all of it once hinted")
		if code == "yue":
			g.pause()
			g.toggle_hints(2)
			g.resume(2)
			await frames(3)
			check(g.mode == 2 and g.view.marks.is_empty() and g.prompts[d].edge != BoardView.HUES[d.hue], "switched off: nothing lit")
			var cfg := ConfigFile.new()
			cfg.load("user://hint.cfg")
			check(cfg.get_value("play", "tile_hints") == false, "and remembered")
		g.queue_free()
		await process_frame
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://hint.cfg")
	quit(1 if bad else 0)
