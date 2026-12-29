extends SceneTree
## The words of a chapter: chosen, sealed, carried over; staying at the goal or going on, both freely.
## Run: godot --headless --path . --fixed-fps 60 -s tests/seal_check.gd [-- <picture>]
const Bot := preload("res://tests/bot.gd")
var g: Node
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func frames(n: int) -> void:
	for i in n: await physics_frame
func title() -> String:
	return g.menu_box.get_child(0).text if g.menu.visible else ""
func press(text: String) -> bool:
	for b in g.menu_box.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false
func quiet() -> void:
	g.explore()
	g.horde.clear(); g.horde.crowd = -99
	for h in g.heroes: h.queue_free()
	g.heroes.clear()
## From the goal reached to the chapter's last page.
func to_end() -> void:
	for i in 900:
		await physics_frame
		if title().ends_with("COMPLETE"): return
		if g.mode == 5 and g.menu_inner.get_child_count() > 0 and g.menu_inner.get_child(0) is Revision: press("Skip")
		elif g.mode == 5: press("Continue")
func _initialize() -> void:
	Learner.save_path = "user://seal.json"
	load("res://scripts/main.gd").settings_path = "user://seal.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	seed(3)
	var l := Learner.new("ja")
	l.set_lesson()
	check(l.lesson.size() == 8, "eight words")
	l.introduce(l.lesson[0])
	l.correct(l.lesson[0], false)
	l.correct(l.lesson[0], false)
	check(not l.is_sealed(l.lesson[0]), "twice in one breath does not seal a word")
	l.correct(l.lesson[1], false)
	l.correct(l.lesson[0], false)
	check(l.is_sealed(l.lesson[0]), "twice with another between does")
	l.missed(l.lesson[1])
	l.correct(l.lesson[1], false)
	check(not l.is_sealed(l.lesson[1]), "a miss starts it over")
	var count := 0
	for i in 60:
		var w: String = l.pick([]).word
		count += int(w in l.lesson)
		l.correct(w, false)
	check(l.sealed_count() == 8, "60 words later all are sealed (%d; %d asked were of the chapter)" % [l.sealed_count(), count])

	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 0)
	quiet()
	await frames(3)
	var first: Array = g.learner.lesson.duplicate()
	g.done = 99
	await frames(3)
	check(title() == "THE WAY IS OPEN", "at the goal the player is asked")
	if not OS.get_cmdline_user_args().is_empty():
		await create_timer(.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	press("Stay")
	await frames(120)
	check(g.mode == 1 and g.staying and not g.won, "staying: the world goes on")
	g.pause()
	check(press("Go on"), "the pause menu lets them go")
	await to_end()
	check(title().ends_with("COMPLETE") and g.learner.medals.values() == ["bronze"], "going on early: bronze")
	check(g.learner.story == 1, "and the next chapter is open")
	g.play_chapter("ja", 1)
	quiet()
	check(g.learner.lesson == first, "the open words come first in the next")
	# Practising at the goal.
	g.done = 99
	await frames(3)
	var rounds := 0
	while title() == "THE WAY IS OPEN" and rounds < 12:
		rounds += 1
		press("Practise")
		var r: Revision = g.menu_inner.get_child(0)
		for i in r.queue.size() - r.asked + 1:
			for w in r.queue[r.asked - 1][1]: r.settle(w, true)
			r.next()
		await frames(2)
		press("Done")
		await frames(2)
	check(g.won and g.learner.sealed_count() == 8, "practising there seals them all (%d rounds)" % rounds)
	for i in 900:
		await physics_frame
		if title().begins_with("GOLD"): break
		press("Skip") or press("Continue")
	check(title().begins_with("GOLD"), "gold brings a present")
	await to_end()
	check(title().ends_with("COMPLETE") and g.learner.medals["Blue Stones"] == "gold" and g.learner.carry.is_empty(), "and nothing is carried on")
	# A place to walk to: staying, then walking back.
	g.play_chapter("ja", 16)
	quiet()
	g.player.position = g.rift.position + Vector3(0, .1, 0)
	await frames(3)
	check(title() == "THE WAY IS OPEN", "a way out asks too")
	press("Stay")
	await frames(30)
	check(g.mode == 1, "and does not ask again on the spot")
	check(g.clock_left == INF, "the clock has stopped")
	g.player.position += Vector3(20, 0, 0)
	await frames(3)
	g.player.position = g.rift.position + Vector3(0, .1, 0)
	await frames(3)
	check(title() == "THE WAY IS OPEN", "walking back in asks once more")
	press("Go on")
	await frames(3)
	check(g.won, "and lets them go")
	for w in g.learner.lesson: g.learner.stamps[w] = [2, 0]
	g.play_chapter("ja", 0)
	quiet()
	for w in g.learner.lesson: g.learner.stamps[w] = [2, 0]
	g.done = 99
	await frames(3)
	check(g.won, "with every word sealed nobody is asked")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
