extends SceneTree
## Questions by ear: every kind turns up, has one right answer, and never two words that sound the same.
## Run: godot --headless --path . --fixed-fps 60 -s tests/listen_check.gd [-- <picture>]
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func _initialize() -> void:
	Learner.save_path = "user://listen.json"
	load("res://scripts/main.gd").settings_path = "user://listen.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for code in ["ja", "ko", "zht", "yue"]:
		g.play_chapter(code, 0)
		g.explore()
		for w in g.learner.words.slice(0, 120): g.learner.introduce(w.word)
		var seen := {}
		var wrong := 0
		var unhinted := 0
		var ears := 0
		var all := 0
		for n in 60:
			var r := Revision.new()
			g.menu_inner.add_child(r)
			r.begin(g, [], 2 if n % 3 == 0 else Revision.ROUND, n % 3 == 2)
			while r.asked <= r.queue.size():
				var q: Array = r.queue[r.asked - 1]
				seen[q[0]] = int(seen.get(q[0], 0)) + 1
				all += 1
				ears += int(q[0] in Revision.EARS)
				if q[0] in Revision.EARS:
					var hints := r.get_children().filter(func(c): return c.has_meta("hint") and not c.is_queued_for_deletion())
					if hints.size() != 1 or hints[0].text != (q[1][0].gloss if q[0] == "spot" else q[1][0].reading):
						unhinted += 1
				if q[0] != "match":
					var grid: Array = r.get_children().filter(func(c): return c is GridContainer and not c.is_queued_for_deletion())
					var given: Array = grid[0].get_children().filter(func(b): return b.has_meta("word")).map(func(b): return g.learner.words.filter(func(w): return w.word == b.get_meta("word"))[0])
					var readings := {}
					for w in given: readings[w.reading] = true
					if given.size() != (3 if q[0] == "which" else 4) or readings.size() != given.size() or given.filter(func(w): return w.word == q[1][0].word).size() != 1:
						wrong += 1
				if r.asked == r.queue.size(): break
				r.next()
			r.free()
		check(seen.size() == 5, "%s: %s" % [code, seen])
		check(wrong == 0, "one right answer, no two alike (%d wrong)" % wrong)
		check(unhinted == 0, "every question by ear has its hint")
		check(ears * 2 > all, "%d of %d by ear" % [ears, all])
	# Answering, for real.
	for right in [true, false]:
		var r := Revision.new()
		g.blank_menu("LISTENING")
		g.menu_inner.add_child(r)
		r.begin(g, [], Revision.ROUND, true)
		while r.queue[r.asked - 1][0] != "which": r.next()
		var w: Dictionary = r.queue[r.asked - 1][1][0]
		var grid: GridContainer = r.get_children().filter(func(c): return c is GridContainer and not c.is_queued_for_deletion())[0]
		if right and not OS.get_cmdline_user_args().is_empty():
			for i in 10: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
		grid.get_child(0).pressed.emit()
		var pick: Array = grid.get_children().filter(func(b): return b.has_meta("word") and (b.get_meta("word") == w.word) == right)
		pick[0].pressed.emit()
		check(r.right == int(right) and grid.get_child(0).text != "♪  ▶", "choosing %s recording: %d right, and it is written out" % ["the right" if right else "a wrong", r.right])
		await create_timer(2.6).timeout
	g.voices_on = false
	var q := Revision.new()
	g.menu_inner.add_child(q)
	q.begin(g, [], Revision.ROUND, true)
	check(q.queue.all(func(x): return x[0] == "recall"), "with voices off, nothing needs ears")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
