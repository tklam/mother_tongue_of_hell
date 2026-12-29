extends SceneTree
## Magic, weak blows, planned swaps, the early board and the revision rounds, through real buttons.
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	Learner.save_path = "user://mp.json"
	load("res://scripts/main.gd").settings_path = "user://mp.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	seed(11)
	run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func foe(at: float) -> Demon:
	g.horde.clear()
	g.horde.crowd = -99
	var d: Demon = g.horde.spawn("bones", g.city.settle(g.player.position + Vector3(0, 0, -at)))
	d.rising = 0
	return d

## Lays the word out so that `off` swaps finish it, then drags with the finger.
func finish_word(d: Demon, off: int, rest := false) -> void:
	var w: String = Learner.tiles(d.entry.word)
	for i in 30:
		g.board.cells[i] = "·"
	for k in w.length():
		g.board.cells[k] = w[k]
	var last := w.length() - 1
	for i in off:
		g.board.swap(last + i * 6, last + (i + 1) * 6)
	g.measure()
	var v: BoardView = g.view
	var from := last + off * 6
	if rest:
		# Lift the finger halfway.
		v.held = from
		v.moves = 0
		v.dragging = true
		v.pointer = v.centre(from)
		from -= off / 2 * 6
		v.trail.assign([v.centre(from)])
		v.finish()
	v.held = from
	v.moves = 0
	v.dragging = true
	v.pointer = v.centre(from)
	v.trail.assign([v.centre(last)])
	v.finish()

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ko", 1)
	g.explore()
	var full: int = g.mp
	check(full == g.max_mp() and full == 60, "starts with full magic (%d)" % full)
	var d := foe(17)
	d.hunting = true
	for i in 90:
		await physics_frame
	check(g.mode == 1 and d in g.foes and g.prompts.has(d), "the word shows before the board")
	g.toggle_board()
	check(g.mode == 2 and g.view.visible, "the board is up while the demon is %.0f m away" % d.position.distance_to(g.player.position))
	var t := 0.0
	while g.hp == g.max_hp() and t < 90:
		await physics_frame
		t += 1 / 60.0
	check(t > 12, "%.0f s to think before the first blow" % t)
	g.mp = 40
	finish_word(d, 2)
	await frames(2)
	check(g.kills == 1, "a word spelled in two swaps kills")
	check(g.mp > 38, "planned swaps give some magic back (40 -> %d)" % g.mp)
	check(g.toast.text.begins_with("ONE STROKE!") and g.mp == 43, "one stroke is free, on top of that (%d)" % g.mp)
	# The same word, in one stroke, in two, and with a single swap.
	var got := {}
	for how in ["one", "two", "swap", "empty"]:
		g.explore()
		d = foe(9)
		g.begin_fight([d])
		g.mp = 2 if how == "empty" else 30
		g.combo = 0
		var was: int = g.score
		var worth: float = 50.0 * d.entry.word.length() * (g.learner.stage(d.entry.word) + 1)
		finish_word(d, 1 if how == "swap" else 4, how == "two")
		got[how] = [g.toast.text.begins_with("ONE STROKE!"), (g.score - was) / worth, g.mp]
		await frames(2)
	check(got.one[0] and is_equal_approx(got.one[1], 1.5), "one stroke scores half as much again (%s)" % [got.one])
	check(not got.two[0] and is_equal_approx(got.two[1], 1), "two strokes spell it too, without the bonus (%s)" % [got.two])
	check(got.one[2] == got.two[2] + 4, "the stroke's four MP come back")
	check(not got.swap[0], "a single swap is no feat")
	check(not got.empty[0], "nor is a stroke without the magic for it")
	g.clear_foes()
	g.kills = 1
	g.explore()
	d = foe(9)
	g.begin_fight([d])
	g.mp = 40
	g.view.held = 14
	g.view.touch(g.view.centre(17))
	check(g.mp == 37, "three wasted swaps cost three")
	g.view.cancel()
	g.mp = 1
	finish_word(d, 3)
	await frames(2)
	check(g.mp == 0 and g.kills == 1 and not d.dead, "without magic the first word only cracks it")
	g.mp = 0
	finish_word(d, 2)
	await frames(2)
	check(g.kills == 2, "the second word finishes it: never stuck")
	g.explore()
	d = foe(9)
	g.horde.roamers.erase(d)
	d.free()
	d = g.horde.spawn("brute+", g.city.settle(g.player.position + Vector3(0, 0, -9)))
	d.rising = 0
	g.begin_fight([d])
	g.mp = 60
	check(d.words_all == 5 and d.queue.size() == 2 and g.prompts[d].life.text == "■■■■■", "a big brute takes five words and shows the next two")
	var worn := []
	for n in 5:
		check(not d.dead, "alive with %d words left" % d.words_left)
		var next: String = d.queue[0].word if not d.queue.is_empty() else ""
		worn.append(d.entry.word)
		var far: float = d.position.distance_to(g.player.position)
		finish_word(d, 1)
		if n < 4:
			check(d.entry.word == next, "it puts on the word it promised")
			for i in 30:
				await physics_frame
			if n == 0:
				check(d.position.distance_to(g.player.position) > far + 1.5, "a word knocks it back")
			check(g.prompts[d].life.text.count("■") == 4 - n, "its card shows %s" % g.prompts[d].life.text)
	check(d.dead and worn.size() == 5, "it dies with the last word: %s" % [worn])
	g.pause()
	g.journal(2)
	check(g.menu_inner.get_parent() != null and g.menu_box.find_children("*", "Button", true, false).filter(func(b): return b.text == "Revise")[0].disabled, "no revising in a fight")
	for w in g.learner.words.slice(0, 9):
		g.learner.introduce(w.word)
	g.clear_foes()
	g.explore()
	g.mp = 5
	g.hp = 50
	g.open_journal()
	var press := func(name: String):
		for b in g.menu_box.find_children("*", "Button", true, false):
			if b.text == name and not b.disabled:
				b.pressed.emit()
				return
		check(false, "button " + name)
	press.call("Revise")
	var turns := 0
	var kinds := []
	while turns < 60 and g.menu_inner.get_child(0) is Revision:
		var r: Revision = g.menu_inner.get_child(0)
		var q: Array = r.queue[r.asked - 1]
		var now := r.asked
		if now > kinds.size():
			kinds.append(q[0])
		var boxes: Array = r.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("word") and not b.disabled)
		if q[0] == "match":
			for w in q[1]:
				for side in 2:
					for b in boxes:
						if b.get_meta("word") == w.word and b.get_meta("side") == side:
							b.pressed.emit()
		else:
			var given := {}
			for b in boxes:
				given[b.get_meta("word")] = true
			var many := 3 if q[0] == "which" else 4
			check(boxes.size() == many and given.size() == many, "%d different answers (%s)" % [many, q[0]])
			for b in boxes:
				if b.get_meta("word") == q[1][0].word:
					b.pressed.emit()
		while is_instance_valid(r) and r.asked == now and g.menu_inner.get_child(0) == r and turns < 60:
			await create_timer(.2).timeout
			turns += 1
	check("match" in kinds, "rounds mix: %s" % [kinds])
	check(g.mp > 35 and g.hp > 65, "a perfect round gives %d MP and %d HP" % [g.mp - 5, g.hp - 50])
	var before: int = g.mp
	var w: Dictionary = g.learner.words[0]
	var one := Revision.new()
	one.game = g
	one.learner = g.learner
	g.learner.memory[w.word]["revised"] = Time.get_unix_time_from_system()
	one.settle(w, true)
	check(g.mp - before <= 3, "a word just revised gives little")
	one.free()
	press.call("Done")
	check(g.mode == 4, "back in the journal")
	# No more than a handful of new words in one chapter.
	g.play_chapter("ko", 5)
	var known: int = g.learner.memory.size()
	for i in 80:
		g.learner.correct(g.learner.pick([]).word, false, 3)
	check(g.learner.memory.size() - known <= Learner.PER_CHAPTER, "%d new words in a long chapter" % (g.learner.memory.size() - known))
	# Empty magic seeps back, slowly, only to a point, and never while paused.
	g.clear_foes()
	g.horde.clear()
	g.explore()
	g.mp = 0
	g.trickle = 0
	await frames(60 * 9)
	check(g.mp == 1, "one MP back after 9 seconds (%d)" % g.mp)
	g.pause()
	await frames(60 * 9)
	check(g.mp == 1, "none while paused")
	g.explore()
	for i in 200:
		g.seep(1)
	check(g.mp == 10, "it stops at 10 (%d)" % g.mp)
	g.mp = 30
	g.seep(100)
	check(g.mp == 30, "and does nothing above that")
	# The map: another floor, zoom, touch.
	g.play_chapter("ko", 2)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	var tower: Tower = g.city.towers.values()[0]
	g.player.position = tower.global_position + Tower.cell(2, 1, 5) + Vector3.UP * .2
	await frames(3)
	var near: int = g.map.near
	g.map_near.pressed.emit()
	check(g.map.near == near + 1, "minimap zooms in")
	g.toggle_map()
	await frames(4)
	g.map.press("0")
	check(g.map.level_of(tower) == 0, "a floor tab shows the ground floor")
	var z: float = g.map.zoom
	for e in [[0, true, Vector2(200, 300)], [1, true, Vector2(300, 300)]]:
		var touch := InputEventScreenTouch.new()
		touch.index = e[0]
		touch.pressed = e[1]
		touch.position = e[2]
		g.map._gui_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(400, 300)
	g.map._gui_input(drag)
	check(is_equal_approx(g.map.zoom, z * 2), "pinching zooms the big map")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
