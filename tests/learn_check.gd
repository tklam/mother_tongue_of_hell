extends SceneTree
## Learning over days, first meetings, demons that only speak, the recap and daily revision.
## With "-- <folder> <tag>", takes pictures (run in a window).
var g: Node
var bad := 0
var shots := ""

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var tag := "_".join(args.slice(1))
	if args.size() == 2:
		shots = "%s/%s_" % [args[0], args[1]]
	Learner.save_path = "user://learn%s.json" % tag
	load("res://scripts/main.gd").settings_path = "user://learn%s.cfg" % tag
	DirAccess.remove_absolute(Learner.save_path)
	run()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func snap(name: String) -> void:
	if shots != "":
		await create_timer(.3).timeout
		root.get_texture().get_image().save_png(shots + name + ".png")

func button(text: String) -> Button:
	for b in g.menu_box.find_children("*", "Button", true, false):
		if b.text.begins_with(text):
			return b
	return null

func days() -> void:
	var l := Learner.new("ko")
	var w: String = l.words[0].word
	for i in 8:
		l.correct(w, false, 3)
	check(l.stage(w) == 2 and l.level(w) == 0 and l.by_heart() == 0, "one evening makes a word learnt, not known by heart")
	check(l.fading().is_empty(), "nothing fades the same day")
	var waits := []
	var passed := 0
	for n in 5:
		var wait := 0
		while not l.is_fading(w) and wait < 200:
			Learner.days_ahead += 1
			wait += 1
		waits.append(wait)
		passed += wait
		l.correct(w, false, 3)
		l.correct(w, false, 3)
		if n == 2:
			check(l.by_heart() == 1, "known by heart after three later days (day %d)" % passed)
	check(waits == [1, 3, 7, 16, 35], "it comes back after %s days" % [waits])
	Learner.days_ahead += 90
	check(l.fading().size() == 1 and l.pick([]).word != "", "and again much later")
	l.missed(w)
	var after: int = l.level(w)
	l.missed(w)
	check(after == 2 and l.level(w) == 2, "a slip costs half the way, once a day")
	check(not l.is_fading(w) and int(l.memory[w].next) == Learner.today() + 1, "and it returns tomorrow")
	# Coming back after a holiday: fading words are asked first, and new ones wait.
	l = Learner.new("ko")
	for i in 30:
		l.correct(l.words[i].word, false, 3)
	Learner.days_ahead += 7
	l.budget = 6
	check(l.fading().size() == 30, "thirty words fade in a week")
	var old := 0
	var fresh := 0
	for i in 15:
		var e := l.pick([])
		old += int(l.is_fading(e.word))
		fresh += int(not l.memory.has(e.word))
		l.correct(e.word, false, 3)
	check(old >= 8 and fresh == 0, "back from a holiday: %d of 15 were fading, %d new" % [old, fresh])
	# Picking from a list is weaker proof than spelling.
	l = Learner.new("ko")
	l.introduce(w)
	l.memory[w].level = 3
	l.memory[w].next = Learner.today()
	l.revised(w, true)
	check(l.level(w) == 3 and int(l.memory[w].next) == Learner.today() + 16, "revising repeats the wait")
	# Progress from before days were counted.
	var f := FileAccess.open(Learner.save_path, FileAccess.WRITE)
	var saved := {}
	for i in 40:
		saved[l.words[i].word] = {"stage": i % 3, "streak": 0, "due": 5}
	f.store_string(JSON.stringify({"ko": {"turn": 90, "memory": saved, "story": 4}}))
	f.close()
	l = Learner.new("ko")
	check(l.memory.size() == 40 and l.mastered() == 13 and l.by_heart() == 13 and l.story == 4, "older progress is kept")
	check(l.fading().size() < 32, "and does not all fade at once (%d of 40)" % l.fading().size())
	l.save()
	var again := Learner.new("ko")
	check(again.memory[l.words[5].word].next == l.memory[l.words[5].word].next, "days survive saving")
	DirAccess.remove_absolute(Learner.save_path)
	Learner.days_ahead = 0

func fight(code: String, kinds: Array) -> Array:
	g.play_chapter(code, 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	var foes := []
	for x in kinds.size():
		var d: Demon = g.horde.spawn(kinds[x], g.city.settle(g.player.position + Vector3(x * 2.4 - 1.2, 0, -13)))
		d.rising = 0
		foes.append(d)
	return foes

func run() -> void:
	seed(5)
	days()
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	# First meeting.
	var foes := fight("ja", ["bones"])
	g.begin_fight(foes)
	var d: Demon = foes[0]
	check(g.calm_left > 3 and g.prompts[d].badge.visible and d.entry.reading == g.prompts[d].reading.text, "a new word is marked and shown in full")
	check(g.speaker.playing or not g.to_say.is_empty(), "and spoken")
	var at := d.position
	await frames(60)
	var crept := d.position.distance_to(at)
	await snap("new")
	await frames(200)
	check(g.calm_left == 0 and not g.prompts[d].badge.visible, "then the world goes on")
	at = d.position
	await frames(60)
	check(crept < .4 * d.position.distance_to(at), "it hardly moved meanwhile (%.2f m against %.2f)" % [crept, d.position.distance_to(at)])
	g.calm_left = 0
	g.assign(d)
	var w: String = d.entry.word
	g.learner.introduce(w)
	g.calm_left = 0
	d.entry = {}
	d.queue = [g.learner.words.filter(func(x): return x.word == w)[0]]
	g.assign(d)
	check(d.entry.word == w and g.calm_left == 0 and not g.prompts[d].badge.visible, "a word met before gets no fuss")
	# A demon that only speaks.
	g.learner.memory[w].stage = 1
	d.by_ear = true
	check(g.can_listen(d), "a known word can be only spoken")
	g.show_card(d, 1, false)
	var p: Prompt = g.prompts[d]
	check(p.word.text == Learner.tiles("＿".repeat(w.length())) and p.gloss.text == "♪ ▶  " + d.entry.gloss and not p.reading.visible, "its card gives the meaning, not the writing")
	g.view.guides = g.guides()
	check(g.view.guides[0][1].size() == Learner.tiles(w).length(), "but its tiles are lit on the board")
	await snap("ear")
	g.to_say.clear()
	g.speaker.stop()
	g.growl_word(d)
	check(g.to_say.size() == 1, "tapping repeats it")
	d.word_age = 19
	g.fight(.01)
	check(d.hinted and p.word.text == w and not p.gloss.text.begins_with("♪"), "the hint shows everything")
	d.hinted = false
	g.show_card(d, 1, false)
	g.pause()
	g.toggle_voices(2)
	check(not d.by_ear and not p.gloss.text.begins_with("♪"), "with voices off it is written instead")
	g.toggle_voices(2)
	g.resume(2)
	var ears := 0
	g.learner.budget = 0
	for i in 40:
		g.learner.introduce(g.learner.words[i].word)
		g.learner.memory[g.learner.words[i].word].stage = 1
	for i in 200:
		g.assign(d)
		ears += int(d.by_ear)
	check(ears > 40 and ears < 100, "about one in three is by ear (%d of 200)" % ears)
	# The recap.
	g.learner.log.clear()
	g.learner.missed(g.learner.words[2].word)
	g.learner.introduce(g.learner.words[60].word)
	g.learner.introduce(g.learner.words[61].word)
	g.clear_foes()
	g.won = true
	g.mode = 5
	g.recap()
	check(button(g.learner.words[2].word) != null and button(g.learner.words[60].word) != null, "the recap lists new and tricky words")
	await snap("recap")
	button("Practise these").pressed.emit()
	var r: Revision = g.menu_inner.get_child(0)
	var three := [2, 60, 61].map(func(i): return g.learner.words[i].word)
	check(r.queue.size() == 5 and r.queue.all(func(q): return q[1].all(func(x): return x.word in three)), "and practises just those")
	button("Stop").pressed.emit()
	button("Continue").pressed.emit()
	check(g.menu_box.get_child(0).text.ends_with("COMPLETE"), "then the chapter ends as before")
	g.learner.log.clear()
	g.recap()
	check(g.menu_box.get_child(0).text.ends_with("COMPLETE"), "no recap without words")
	# Daily revision from the main menu.
	g.learner.save()
	Learner.days_ahead = 5
	g.show_menu()
	await snap("menu")
	check(g.menu_box.find_children("*", "Button", true, false).any(func(b): return "fading" in b.text), "the main menu tells of fading words")
	g.choose_mode("ja")
	await snap("mode")
	var was: int = g.gift
	button("Daily revision").pressed.emit()
	r = g.menu_inner.get_child(0)
	check(r.queue.all(func(q): return q[1].all(func(x): return g.learner.is_fading(x.word))), "daily revision asks fading words first")
	var word: Dictionary = r.queue[0][1][0]
	r.settle(word, true)
	check(g.gift > was and not g.learner.is_fading(word.word), "a right answer keeps the word and earns magic for the next game")
	button("Stop").pressed.emit()
	check(button("Daily revision") != null, "and back to the menu")
	var gift: int = g.gift
	g.play_chapter("ja", 0)
	check(g.mp == g.max_mp() + gift and not g.won, "the magic arrives")
	g.explore()
	g.pause()
	g.word_list(1)
	check(button("Fading") != null and not button("Fading").disabled, "the journal has a Fading tab")
	button("Fading").pressed.emit()
	await snap("fading")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
