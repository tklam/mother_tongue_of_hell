extends SceneTree
## Nothing may move or change while paused, and all must go on afterwards.
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	Learner.save_path = "user://pause.json"
	load("res://scripts/main.gd").settings_path = "user://pause.cfg"
	run()

func state() -> Array:
	var out := [g.clock_left, g.hp, g.score, g.done, g.player.position, g.race.mine if g.race else 0]
	for d in g.horde.get_children():
		if d is Node3D:
			out.append([d.name, d.position])
	for d in g.foes:
		out.append([d.cooldown, d.word_age])
	for c in g.city.find_children("*", "Elevator", true, false):
		out.append(c.car.position)
	return out

func still(what: String) -> void:
	for i in 3:
		await physics_frame
		await process_frame
	var before := state()
	for i in 240:
		await physics_frame
	check(before == state(), what)

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ko", 4)
	g.explore()
	for i in 200:
		await physics_frame
	g.horde.clear()
	g.horde.crowd = -99
	var d: Demon = g.horde.spawn("imp", g.player.position + Vector3(0, 0, -14))
	d.rising = 0
	d.hunting = true
	g.throw_bolt(d)
	await physics_frame
	var bolts := func(): return g.horde.get_children().filter(func(n): return n is Bolt)
	check(bolts.call().size() == 1, "a fireball is in the air")
	g.pause()
	check(g.mode == 4, "paused")
	await still("walking about: nothing moves")
	check(bolts.call().size() == 1, "the fireball hangs in the air")
	var hp: float = g.hp
	g.resume(1)
	var moved := state()
	for i in 150:
		await physics_frame
	check(moved != state(), "and it all goes on")
	check(g.hp < hp, "pausing does not dodge the fireball")
	g.hp = 100
	g.explore()
	d = g.horde.spawn("imp", g.player.position + Vector3(0, 0, -5))
	d.rising = 0
	g.begin_fight([d])
	for i in 30:
		await physics_frame
	g.pause()
	check(not g.speaker.playing and g.to_say.is_empty(), "the demon stops talking")
	await still("in a fight: nothing moves")
	g.resume(2)
	check(g.mode == 2, "the fight goes on")
	g.clear_foes()
	g.explore()
	g.toggle_map()
	await still("on the map: nothing moves")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
