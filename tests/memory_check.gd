extends SceneTree
## Memory checks: only after a night, only the first try, only without help; and what the journal makes of them.
## Run: godot --headless --path . --fixed-fps 60 -s tests/memory_check.gd [-- <folder>]
var g: Node
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func frames(n: int) -> void:
	for i in n: await physics_frame
func snap(name: String) -> void:
	if not OS.get_cmdline_user_args().is_empty():
		await create_timer(.4).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")
## A demon ahead that wears this word, as a check or not.
func meet(w: String, trial: bool) -> Demon:
	g.explore()
	g.horde.clear()
	var d: Demon = g.horde.spawn("bones", g.city.settle(g.player.position + Vector3(0, 0, -7)))
	d.rising = 0
	d.cooldown = 999
	for i in 200:
		d.entry = {}
		d.queue = [g.learner.known[w]]
		g.foes = [d]
		g.assign(d)
		if d.trial == trial: break
	g.begin_fight([d])
	d.cooldown = 999
	await frames(3)
	return d
func _initialize() -> void:
	Learner.save_path = "user://memory.json"
	load("res://scripts/main.gd").settings_path = "user://memory.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	seed(4)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 0)
	g.explore()
	g.horde.crowd = -99
	var l: Learner = g.learner
	g.done = -99                      # these fights must not end the chapter
	var ws: Array = l.words.slice(0, 40).map(func(w): return w.word).filter(func(w): return w.length() > 1)
	for w in ws:
		l.introduce(w)
		l.memory[w].stage = 1
	check(not l.can_test(ws[0]) and l.tested(ws[0], "spell", true) == 0 and l.checks.is_empty(), "nothing to test on the day it was learnt")
	Learner.days_ahead = 8
	check(l.can_test(ws[0]) and l.away(ws[0]) == 8, "eight days later there is")
	var d: Demon = await meet(ws[0], true)
	var p: Prompt = g.prompts[d]
	check(d.trial and not d.by_ear and p.badge.visible and p.badge.text == "FROM MEMORY", "a card asks from memory")
	check(not p.word.text.contains(ws[0][0]) and p.gloss.text == d.entry.gloss and g.view.marks.is_empty(), "it shows the meaning, no letters, no lit tiles")
	await snap("trial")
	g.to_say.clear()
	g.growl_word(d)
	check(g.to_say.is_empty(), "and says nothing")
	g.take_damage(d)
	check(d.trial and l.checks.is_empty(), "a blow is not forgetting")
	preload("res://tests/bot.gd").fight(g)
	check(l.checks.size() == 1 and l.checks[0].slice(0, 4) == [ws[0], 8, "spell", 1], "spelled: remembered after 8 days")
	check(l.level(ws[0]) == 1, "and its reviews move further apart")
	check(not l.can_test(ws[0]), "once a day only")
	d = await meet(ws[1], true)
	g.tap_card(d)
	check(d.hinted and not d.trial and l.checks[-1][3] == 0, "a tap owns up to forgetting, and help comes")
	preload("res://tests/bot.gd").fight(g)
	check(l.checks.size() == 2, "counted once")
	d = await meet(ws[2], true)
	d.word_age = 31
	await frames(3)
	check(l.checks.size() == 3 and l.checks[-1][3] == 0 and d.hinted, "so does waiting too long")
	d = await meet(ws[3], true)
	g.word_row(l.known[ws[3]]).free()
	preload("res://tests/bot.gd").fight(g)
	check(l.checks.size() == 3, "looked up in the journal: does not count")
	# Listening hints fade.
	d = await meet(ws[4], false)
	d.by_ear = true
	var lit := []
	for s in [[1, 0], [2, 0], [2, 3]]:
		l.memory[ws[4]].stage = s[0]
		l.memory[ws[4]].level = s[1]
		lit.append(g.guides()[0][1].size())
	check(lit[0] == ws[4].length() and lit[1] < lit[0] and lit[1] > 0 and lit[2] == 0, "tiles of a spoken word: all, half, none %s" % [lit])
	# Help on show proves less.
	l.memory[ws[5]].level = 3
	l.memory[ws[5]].next = Learner.today()
	l.correct(ws[5], false, 0, true)
	check(l.level(ws[5]) == 3, "with letters on show a word gets no further")
	for i in range(6, 20):
		l.revised(ws[i], i % 4 > 0, "listen")
	check(l.retention(5, 13, true) == [1, 3] and l.retention(5, 13, false) == [11, 14], "the journal counts them apart: %s %s" % [l.retention(5, 13, true), l.retention(5, 13, false)])
	l.save()
	check(Learner.new("ja").retention(5, 13, false) == [11, 14], "and remembers them")
	g.explore()
	g.horde.clear()
	g.memory_page(1)
	await frames(3)
	await snap("page")
	Learner.days_ahead = 0
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
