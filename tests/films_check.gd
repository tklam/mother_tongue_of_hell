extends SceneTree
## The film gallery: what is locked and what is not, watching one and coming back; and what the player is told about words still to learn.
## Run: godot --headless --path . --fixed-fps 60 -s tests/films_check.gd [-- <folder for pictures>]
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print("ok    " if ok else "FAIL  ", what)

func button(text: String) -> Button:
	for b in g.menu_box.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and not b.is_queued_for_deletion():
			return b
	return null

func tiles() -> Array:
	return g.menu_box.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("film") and not b.is_queued_for_deletion())

func shown() -> String:
	return "\n".join(g.menu_box.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text))

func snap(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	for i in 4:
		await process_frame
	if not a.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/films_%s.png" % [a[0], n])

func fits() -> bool:
	return Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1).encloses(Rect2(g.menu.position, g.menu.size))

func story(code: String, n: int) -> void:
	var l := Learner.new(code)
	l.story = n
	l.save()

func _initialize() -> void:
	Learner.save_path = "user://films_check.json"
	load("res://scripts/main.gd").settings_path = "user://films_check.cfg"
	for f in [Learner.save_path, "user://films_check.cfg"]:
		DirAccess.remove_absolute(f)
	run()

func run() -> void:
	seed(2)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.show_menu()
	check(button("Films  (1/24)") != null, "a new player has only the opening")
	button("Films").pressed.emit()
	check(tiles().size() == 24 and tiles().filter(func(b): return not b.disabled).size() == 1 and not shown().contains(g.tale.chapters[1].title), "the others are there, but secret")
	await snap("new")
	story("ko", 5)
	check(g.films_open() == [0, 1, 2, 3, 4], "films of the chapters played, not of the next: %s" % [g.films_open()])
	g.keep("films", "yue_5", true)
	check(5 in g.films_open(), "one that was seen on the way counts too")
	check(tiles().all(func(b): return ResourceLoader.exists("res://assets/films/%02d.jpg" % b.get_meta("film"))), "a picture for each")
	g.films_page(g.show_menu)
	await snap("some")
	check(fits(), "the page fits on the screen")
	g.menu_roll.scroll_vertical = 120
	var down: int = g.menu_roll.scroll_vertical
	tiles()[3].pressed.emit()
	check(g.film != null and g.film.number == 3 and g.learner.code == "ko" and not g.menu.visible, "a touch plays it, with words of the language that got farthest")
	for i in 30:
		await process_frame
	g.film.finish()
	for i in 3:
		await process_frame
	check(g.film == null and tiles().size() == 24 and not root.disable_3d and g.menu_roll.scroll_vertical == down, "and leads back to the same place in the list")
	button("Back").pressed.emit()
	check(button("Films  (6/24)") != null, "back to the menu")
	# At the end of a chapter.
	g.play_chapter("ja", 0)
	g.explore()
	g.won = true
	g.honoured = true
	g.learner.introduce(g.learner.words[0].word)
	g.chapter_over()
	var all: int = g.learner.words.size()
	check(shown().contains("%d are still new" % (all - g.learner.memory.size())) and shown().contains("again to learn new words and revise"), "after a chapter: how many words are still new, and what to do")
	check(button("Play chapter 1 again") != null and button("Next: chapter 2") != null, "play it again, or go on")
	await snap("chapter")
	check(fits(), "that fits too")
	# Again brings other words.
	for w in g.learner.lesson:
		g.learner.introduce(w)
	g.learner.save()
	var before: Array = g.learner.lesson.duplicate()
	button("Play chapter 1 again").pressed.emit()
	check(g.chapter == 0 and g.learner.lesson.filter(func(w): return w not in before).size() >= 5, "playing it again really teaches new words (%d)" % g.learner.lesson.filter(func(w): return w not in before).size())
	# At the end of the story.
	g.play_chapter("ja", 22)
	g.explore()
	g.won = true
	g.honoured = true
	g.learner.story = 23
	g.learner.save()
	g.chapter_over()
	check(shown().contains("The story is over, but the words are not") and button("Play a chapter again") != null and button("Watch the films") != null, "after the last chapter too")
	await snap("end")
	check(fits(), "and that fits")
	check(g.films_open().size() == 24, "all films are open")
	g.choose_mode("ja")
	check(button("Play a chapter again") != null and button("Continue") == null and shown().contains("still new"), "the language's menu says so from then on")
	await snap("mode")
	button("Play a chapter again").pressed.emit()
	check(shown().contains("still new") and button("1.  ") != null, "and so does the list of chapters")
	var l: Learner = g.learner
	for w in l.words:
		l.memory[w.word] = {"stage": 0, "streak": 0, "due": 0, "level": 0, "next": 99999999, "seen": 0}
	check(g.still_to_learn(l, true).begins_with("You have met all"), "all met, not all learnt")
	for w in l.words:
		l.memory[w.word].stage = Learner.LAST_STAGE
	check(g.still_to_learn(l, true).contains("learnt all") == (l.mastered() == l.words.size()), "all learnt")
	for f in [Learner.save_path, "user://films_check.cfg"]:
		DirAccess.remove_absolute(f)
	quit(1 if bad else 0)
