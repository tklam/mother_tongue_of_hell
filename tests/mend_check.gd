extends SceneTree
## Things that lost their name: found, spelled, mended, and never in the way of anything else.
## Run: godot --headless --path . --fixed-fps 60 -s tests/mend_check.gd
const Bot := preload("res://tests/bot.gd")
var g: Node
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func _initialize() -> void:
	Learner.save_path = "user://mend.json"
	load("res://scripts/main.gd").settings_path = "user://mend.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	seed(4)
	run()
func frames(n: int) -> void:
	for i in n: await physics_frame
func clean() -> void:
	g.horde.clear()
	g.horde.crowd = -99
	for h in g.heroes: h.queue_free()
	g.heroes.clear()
	for c in g.broken.keys():
		if is_instance_valid(g.broken[c]): g.broken[c].free()
	g.broken.clear()
	g.runners.clear()
	g.beside = null
func spell() -> void:
	for i in 12:
		if g.foes.is_empty(): return
		Bot.fight(g)
		await frames(2)

## One of the wanted sort, a thing or a person.
func thing(c: Vector2i, at: Vector3, person := false) -> void:
	for i in 60:
		g.add_broken(c, at)
		if g.broken[c] is Petrified == person and g.broken[c].entry.gloss == g.broken[c].gloss: return
		g.broken[c].free()
		g.broken.erase(c)

func rescue(c: Vector2i) -> Petrified:
	clean()
	thing(c, g.city.settle(g.player.position + Vector3(0, 0, -3.5)), true)
	var p: Petrified = g.broken[c]
	await frames(3)
	g.toggle_board()
	await spell()
	await create_timer(1.6).timeout
	return p

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for code in ["ja", "ko", "zht", "yue"]:
		var l := Learner.new(code)
		var gone := (Broken.THINGS + Petrified.PEOPLE).filter(func(t): return l.words.all(func(w): return w.gloss != t[0])).map(func(t): return t[0])
		check(gone.is_empty(), "%s has a word for every thing %s" % [code, gone])
	g.play_chapter("ja", 2)
	g.explore()
	var some := 0
	var stuck := 0
	for hop in 5:
		some += g.broken.size()
		for b in g.broken.values():
			stuck += int(not g.city.touching(b.position, .4).is_empty())
		g.player.position = g.city.settle(g.player.position + Vector3(0, 0, -150))
		g.city.update_around(g.player.position, 1000)
	check(some > 15, "%d broken things in five places" % some)
	check(stuck <= some / 10, "standing free (%d touch something)" % stuck)
	clean()
	await frames(3)
	thing(Vector2i(70, 70), g.city.settle(g.player.position + Vector3(0, 0, -3.5)))
	var b: Broken = g.broken[Vector2i(70, 70)]
	await frames(3)
	check(g.beside == b and g.prompts.has(b) and g.sword_button.visible or g.beside == b and not g.in_reach().is_empty(), "coming near shows its word (%s: %s)" % [b.gloss, b.entry.word])
	check(b.entry.gloss == b.gloss, "a beginner gets its own name")
	g.player.position += Vector3(0, 0, 9)
	await frames(3)
	check(g.beside == null and g.prompts.is_empty(), "walking away hides it")
	g.player.position += Vector3(0, 0, -9)
	await frames(3)
	g.toggle_board()
	check(g.mode == 2 and g.foes == [b], "the board goes up")
	g.hp = 50
	await frames(60 * 20)
	check(g.hp == 50 and g.foes == [b] and b.position.distance_to(g.player.position) < 5, "it never strikes or moves")
	g.toggle_board()
	check(g.mode == 1 and g.horde.roamers.is_empty(), "the board can be lowered")
	await frames(3)
	g.toggle_board()
	g.mp = 30
	var word: String = b.entry.word
	await spell()
	check(b.dead and g.learner.memory.has(word) and g.hp > 50, "spelling it mends it and teaches the word")
	await frames(90)
	check(g.mode == 1 and is_instance_valid(b) and b.model.rotation.length() < .01, "it stands straight again and stays")
	check(g.kills == 0 and g.kills == 0, "and is no kill")
	# Townspeople.
	g.hp = 40
	var top: int = g.max_hp()
	var p: Petrified = await rescue(Vector2i(73, 70))
	check(p.dead and g.learner.rescued == [p.gloss], "a stone %s is freed" % p.gloss)
	check(g.max_hp() == top + 2 and g.learner.rescued.size() == Learner.new("ja").rescued.size(), "and makes the player stronger for good")
	check(g.mode == 5 and g.menu.visible, "the first one explains itself")
	g.explore()
	var from := p.position
	var gone := false
	for i in 60 * 18:
		await physics_frame
		if not is_instance_valid(p):
			gone = true
			break
		if i == 60 * 5:
			check(p.position.distance_to(from) > 6 and p.anim.current_animation == "run", "runs away home (%.1f m, %s)" % [p.position.distance_to(from), p.anim.current_animation])
	check(gone and g.runners.is_empty(), "and is gone")
	var gifts := {}
	for i in 4:
		g.mp = 25
		g.hp = 40
		g.covered = ""
		p = await rescue(Vector2i(74 + i, 70))
		gifts[p.row[3]] = true
		check(g.learner.rescued.size() == i + 2, "a new face each time: %s (%s: %d HP, %d MP, %s)" % [p.gloss, p.row[3], g.hp, g.mp, g.covered])
		if i == 3:
			check(g.menu.visible and g.menu_box.get_child(0).text == "A PRESENT FROM THE TOWN", "five bring a present")
		g.explore()
	g.pause()
	for page in 3: g.town_page(1, page)
	check(g.menu.visible, "the journal shows them")
	g.explore()
	# Hunters come first.
	clean()
	g.add_broken(Vector2i(71, 70), g.city.settle(g.player.position + Vector3(0, 0, -3.5)))
	var d: Demon = g.horde.spawn("imp", g.city.settle(g.player.position + Vector3(0, 0, 10)))
	d.rising = 0
	d.hunting = true
	await frames(5)
	check(g.beside == null, "not with a demon on your heels")
	clean()
	# Every fifth has something in it.
	g.clear_foes()
	g.explore()
	g.mended = 4
	thing(Vector2i(72, 70), g.city.settle(g.player.position + Vector3(0, 0, -3.5)))
	await frames(3)
	g.toggle_board()
	await spell()
	await create_timer(1.6).timeout
	check(g.menu.visible and g.menu_box.get_child(0).text == "SOMETHING INSIDE", "the fifth holds something")
	g.explore()
	# Well-known names give way to words that need practice.
	clean()
	for t in Broken.THINGS + Petrified.PEOPLE:
		for w in g.learner.words:
			if w.gloss == t[0]:
				g.learner.introduce(w.word)
				g.learner.memory[w.word]["next"] = Learner.today() + 30
	g.learner.missed(g.learner.words[30].word)
	var other := 0
	for i in 8:
		g.add_broken(Vector2i(80 + i, 70), g.city.settle(g.player.position + Vector3(0, 0, -30)))
	for c in g.broken.values(): other += int(c.entry.gloss != c.gloss)
	check(other > 0, "a known thing asks for a weak word instead (%d of 8)" % other)
	g.play_chapter("ja", 1)
	check(g.beside == null, "a new chapter starts clean")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
