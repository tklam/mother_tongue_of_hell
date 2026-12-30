extends SceneTree
## Practice comes to the player: after every third fight, at a chest, from a friend, after a chapter.
## Run: godot --headless --path . --fixed-fps 60 -s tests/practice_check.gd
var g: Node
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func _initialize() -> void:
	Learner.save_path = "user://practice.json"
	load("res://scripts/main.gd").settings_path = "user://practice.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://practice.cfg")
	seed(3)
	run()
func frames(n: int) -> void:
	for i in n: await process_frame
func round_of() -> Revision:
	var c: Array = g.menu_inner.get_children().filter(func(x): return x is Revision and not x.is_queued_for_deletion()) if g.menu.visible else []
	return c[0] if not c.is_empty() else null
func title() -> String:
	return g.menu_box.get_child(0).text
func press(text: String) -> void:
	for b in g.menu_box.find_children("*", "Button", true, false):
		if b.text == text:
			b.pressed.emit()
			return
	check(false, "a button " + text)
## Answers everything correctly; returns how many questions there were.
func solve() -> int:
	var r := round_of()
	var n := r.queue.size()
	for t in 900:
		if not is_instance_valid(r) or round_of() != r or r.asked > n:
			break
		var q: Array = r.queue[r.asked - 1]
		for w in q[1]:
			for side in 2:
				for b in r.find_children("*", "Button", true, false):
					if is_instance_valid(b) and b.has_meta("word") and not b.disabled and b.get_meta("word") == w.word and (q[0] != "match" or b.get_meta("side") == side):
						b.pressed.emit()
						if q[0] != "match": break
		await frames(5)
	return n
func fight() -> void:
	g.horde.clear()
	var d: Demon = g.horde.spawn("imp", g.city.settle(g.player.position + Vector3(0, 0, -9)))
	d.rising = 0
	g.begin_fight([d])
	g.strike(d, 1)
	g.end_fight()
	await frames(75)

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 5)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	for h in g.heroes: h.position = Vector3(500, 0, 500)
	for w in g.learner.words.slice(0, 12): g.learner.introduce(w.word)
	g.learner.missed(g.learner.words[7].word)
	var weak: String = g.learner.words[7].word
	g.hp = 40
	g.mp = 10
	await fight()
	await fight()
	check(g.mode == 1, "two fights, and on you go")
	await fight()
	check(round_of() != null and title() == "AN ECHO", "after the third, an echo asks")
	check(round_of() != null and round_of().queue.any(func(q): return q[1][0].word == weak), "about the weakest word")
	var hp: int = g.hp
	var mp: int = g.mp
	check(await solve() == 2, "two questions")
	check(g.mode == 1 and not g.menu.visible and g.hp > hp and g.mp > mp, "then back to the city, stronger (+%d HP, +%d MP)" % [g.hp - hp, g.mp - mp])
	check(g.toast.text.begins_with("★★"), "and told so")
	# A chest.
	g.add_pickup("chest", "", g.player.position)
	g.take_pickups()
	check(round_of() != null and title() == "A LOCKED CHEST" and g.learner.gear.is_empty(), "a chest asks first")
	await solve()
	check(g.learner.gear.size() == 1 and title() == "A CHEST", "and then opens")
	press("Continue")
	g.add_pickup("chest", "", g.player.position)
	g.take_pickups()
	press("Skip")
	check(g.learner.gear.size() == 2, "skipping opens it too")
	press("Continue")
	# A friend.
	g.add_hero(g.player.position + Vector3(1, 0, 0))
	var h: Hero = g.heroes[-1]
	h.position = g.player.position + Vector3(1, 0, 0)
	h.lesson = ["", "", [g.learner.words[20].word, g.learner.words[21].word]]
	g.meet_heroes(0)
	for i in 6:
		if round_of() == null: press("Continue")
	check(round_of() != null and title() == h.who.name, "%s asks after the lesson" % h.who.name)
	var taught: Array = h.lesson[2].filter(func(w): return g.learner.memory.has(w))
	check(taught.size() == 2 and round_of().queue.all(func(q): return q[1][0].word in taught), "about the words just taught %s" % [taught])
	await solve()
	check(round_of() == null, "and lets go")
	g.explore()
	# In a hurry nothing interrupts.
	g.fights_since = 5
	g.clock_left = 60
	g.echo()
	check(g.mode == 1, "no echo against the clock")
	g.clock_left = INF
	# The end of a chapter.
	g.finish_chapter(true)
	await frames(130)
	for i in 6:
		if round_of() == null: press("Continue")
	check(round_of() != null and title() == "BEFORE YOU GO" and round_of().queue.size() == 5, "a chapter ends with five questions")
	await solve()
	check(title() == "YOUR WORDS", "then the list of words")
	check(g.gift > 0, "and the magic waits for the next chapter (%d)" % g.gift)
	# Switched off.
	g.play_chapter("ja", 5)
	g.explore()
	g.practice_on = false
	g.add_pickup("chest", "", g.player.position)
	g.take_pickups()
	check(round_of() == null and title() == "A CHEST", "switched off, nobody asks")
	press("Continue")
	g.set_guided(true)
	g.practice_on = true
	g.learner.gear = Gear.ITEMS.keys()
	var score_before: int = g.score
	g.add_pickup("chest", "", g.player.position)
	g.take_pickups()
	var locked := round_of()
	press("Skip")
	check(g.mode == 1 and g.player.active and not g.menu.visible, "skipping with all gear resumes guided exploration")
	if locked != null:
		press("Skip")
		locked.finished.emit()
	check(g.score == score_before + 500, "repeat Skip and late quiz completion cannot claim the chest twice")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
