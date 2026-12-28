extends SceneTree
## The journal's word groups and pages, with every word of every language met.
## With "-- <folder> <tag>", takes pictures instead (run in a window).
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	# Pictures and checks may run at once, so each keeps its own files.
	var tag := "_".join(OS.get_cmdline_user_args().slice(1))
	Learner.save_path = "user://words%s.json" % tag
	load("res://scripts/main.gd").settings_path = "user://words%s.cfg" % tag
	DirAccess.remove_absolute(Learner.save_path)
	run()

func button(text: String) -> Button:
	var all: Array = g.menu_box.find_children("*", "Button", true, false).filter(func(b): return b.text == text)
	return all[0] if not all.is_empty() else null

## Words listed on the open page.
func listed() -> Array:
	return g.menu_inner.get_children().filter(func(r): return r is HBoxContainer).map(func(r): return r.get_child(0).text)

func start(code: String, share: int) -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter(code, 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	for i in g.learner.words.size():
		if i % share == 0:
			g.learner.introduce(g.learner.words[i].word)
			g.learner.memory[g.learner.words[i].word].stage = i % 3
			g.learner.memory[g.learner.words[i].word]["weak"] = (i % 5) * .5
	g.pause()

func run() -> void:
	seed(5)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2:
		for code in ["ja", "ko", "zht", "yue"]:
			await start(code, 3)
			for shot in [["topics", func(): g.word_list(1)], ["sounds", func(): g.word_list(1, "sound")], ["page", func(): g.word_page(1, "topic", "Animals", 0)], ["phrases", func(): g.phrase_page(1, 0)]]:
				shot[1].call()
				await create_timer(.4).timeout
				root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [args[0], args[1], code, shot[0]])
			g.queue_free()
			await process_frame
		quit()
		return
	for code in ["ja", "ko", "zht", "yue"]:
		await start(code, 1)
		var total: int = g.learner.words.size()
		for by in ["topic", "sound"]:
			var groups: Array = WordBook.groups(g.learner, by)
			var sum := 0
			for x in groups:
				sum += WordBook.met(g.learner, by, x[0]).size()
			check(sum == total and groups.all(func(x): return x[1] == x[2]), "%s by %s: %d words in %d groups, biggest %d" % [code, by, sum, groups.size(), groups.map(func(x): return x[1]).max()])
			check(not groups.any(func(x): return x[0] == "Other"), "none left over")
			print("      ", groups.map(func(x): return "%s %d" % [x[0], x[1]]))
		# Turning every page of the longest list shows every word once.
		g.word_page(1, "weak", "", 0)
		var seen := {}
		var pages := 0
		while true:
			pages += 1
			var now := listed()
			for w in now:
				seen[w] = true
			if now.size() > g.PAGE or pages > 200:
				break
			var next := button("▶")
			if next == null or next.disabled:
				break
			next.pressed.emit()
		check(seen.size() == total and pages == ceili(total / float(g.PAGE)), "%s: %d pages show all %d words" % [code, pages, seen.size()])
		check(button("▶").disabled and not button("◀").disabled, "the last page only goes back")
		# Revising one group asks only about that group.
		g.word_page(1, "topic", "Animals", 1)
		var animals: Array = WordBook.met(g.learner, "topic", "Animals").map(func(w): return w.word)
		button("Revise these").pressed.emit()
		var r: Revision = g.menu_inner.get_child(0)
		check(r.queue.size() == 5 and r.queue.all(func(q): return q[1].all(func(w): return w.word in animals)), "revising Animals asks about animals")
		button("Stop").pressed.emit()
		check(button("2 / %d" % ceili(animals.size() / float(g.PAGE))) != null, "and comes back to the same page")
		# Phrases: all there once every word is met, coloured, and none before.
		var all: Array = WordBook.phrases(g.learner)
		check(all.size() == WordBook.phrase_count(g.learner) and all.size() > 100, "%s: %d phrases" % [code, all.size()])
		var fine: Callable = func(p):
			var used: Array = p.parts.map(func(x): return int(x[1]))
			return used.has(1) and used.has(2) and p.words.all(func(w): return g.learner.known.has(w)) and p.reading.strip_edges() != "" and "".join(p.parts.map(func(x): return x[0])) == p.text and p.english.size() == 2
		check(all.all(fine), "each made of two listed words, with a reading")
		check(all.all(func(p): return Array(p.text.split("")).all(func(c): return g.font.has_char(c.unicode_at(0)))), "the font can write them")
		g.phrase_page(1, 1)
		check(g.menu_inner.get_child_count() == g.PHRASES and g.menu_inner.get_child(0).get_child(1).get_parsed_text().contains(all[g.PHRASES].text.strip_edges()), "a page of them")
		g.menu_inner.get_child(0).get_child(0).pressed.emit()
		check(g.to_say.size() > 0 or g.speaker.playing or g.voice_of(all[g.PHRASES].words[0]) == null, "and they can be heard")
		var first: Dictionary = all[0]
		var kept: Dictionary = g.learner.memory[first.words[0]]
		g.learner.memory.erase(first.words[0])
		check(first not in WordBook.phrases(g.learner), "hidden until both words are met")
		g.learner.memory[first.words[0]] = kept
		# Too few words, or demons about: no revising.
		g.word_page(2, "topic", "Animals", 0)
		check(button("Revise these").disabled, "not in a fight")
		g.learner.memory.clear()
		g.word_list(1)
		g.word_page(1, "weak", "", 0)
		check(listed().is_empty() and button("Revise these").disabled, "nothing met yet: empty, no error")
		g.queue_free()
		await process_frame
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
