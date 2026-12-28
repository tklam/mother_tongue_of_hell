extends SceneTree
## The compass. With "-- <folder> <tag>", takes pictures (run in a window).
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	var tag := "_".join(OS.get_cmdline_user_args().slice(1))
	Learner.save_path = "user://compass%s.json" % tag
	load("res://scripts/main.gd").settings_path = "user://compass%s.cfg" % tag
	run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func snap(name: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() == 2:
		await create_timer(.5).timeout
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], a[1], name])

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var c: Compass = g.compass
	g.play_chapter("zht", 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.toast.modulate.a = 0
	var here: Vector3 = g.player.position
	for row in [["ahead", Vector3(0, 0, -40), 0.0], ["right", Vector3(40, 0, 0), PI / 2], ["left", Vector3(-40, 0, 0), -PI / 2], ["ahead and right", Vector3(30, 0, -30), PI / 4]]:
		c.aim(here, 0, here + row[1])
		check(absf(angle_difference(c.bearing, row[2])) < .01, "points %s" % row[0])
	c.aim(here, PI / 2, here + Vector3(-40, 0, 0))
	check(absf(c.bearing) < .01 and c.far == 40, "turns with the player, and knows the distance")
	c.bearing = PI - .1
	c.turned = -PI + .1
	c.step(.02)
	check(absf(angle_difference(c.turned, PI)) < .11, "takes the short way round")
	# What it leads to, in every chapter.
	var signs := {}
	for n in 23:
		g.play_chapter("zht", n)
		g.explore()
		await frames(4)
		if g.mode == 1 and c.goal != "":
			signs[c.goal] = signs.get(c.goal, []) + [n + 1]
			check(c.bearing == c.bearing and c.far < 2000, "chapter %d: %s, %d m" % [n + 1, c.goal, c.far])
	check(signs.keys().size() >= 5 and signs.keys().all(func(s): return s in ["hunt", "words", "key", "book", "person", "gate", "anchor", "light"]), "signs used: %s" % [signs])
	# The map makes the same place shimmer, and only that one.
	for n in [2, 3, 7, 9]:
		g.play_chapter("zht", n)
		g.explore()
		await frames(4)
		var next: Array = g.map.things().filter(func(it): return g.map.is_next(it[1]))
		check(next.size() == 1 and c.spot.is_finite(), "chapter %d: the %s shimmers" % [n + 1, next.map(func(it): return it[0])])
		g.toast.modulate.a = 0
		if n == 7:
			await snap("star1")
			await snap("star2")
			g.toggle_map()
			await snap("star3")
			g.toggle_map()
	# With every key item found, the way out takes over.
	g.play_chapter("zht", 2)
	g.explore()
	await frames(4)
	g.held = int(g.this_chapter().needs.n)
	for p in g.pickups.filter(func(p): return p.kind == "key"):
		g.pickups.erase(p)
		p.queue_free()
	await frames(4)
	check(g.rift != null and g.map.is_next(g.rift.position), "then the star does")
	# Demons on the hunt.
	g.play_chapter("zht", 2)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	for i in 2:
		var d: Demon = g.horde.spawn("bones", g.city.settle(g.player.position + Vector3(24 + 3 * i, 0, 24)))
		d.rising = 0
		d.hunting = true
	await frames(3)
	check(c.hunters == 2, "one pair of horns for each hunter")
	g.toast.modulate.a = 0
	await snap("words")
	for row in [["person", 1], ["gate", 0], ["anchor", -2], ["key", 0], ["hunt", 0]]:
		g.set_process(false)
		g.set_physics_process(false)
		c.goal = row[0]
		c.floors = row[1]
		c.bearing += .8
		c.turned = c.bearing
		c.queue_redraw()
		await snap(row[0])
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
