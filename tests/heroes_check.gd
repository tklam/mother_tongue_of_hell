extends SceneTree
## Nobody is in two places at once, and the lessons only teach words in the lists.
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	Learner.save_path = "user://heroes.json"
	load("res://scripts/main.gd").settings_path = "user://heroes.cfg"
	run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func twice() -> bool:
	var ids: Array = g.heroes.map(func(h): return h.who.id)
	if g.recipient:
		ids.append(g.recipient.who.id)
	return ids.any(func(i): return ids.count(i) > 1)

func run() -> void:
	seed(3)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for code in ["ja", "ko", "zht", "yue"]:
		var l := Learner.new(code)
		check(g.teachings.lessons[code].all(func(x): return x[2].all(func(w): return l.known.has(w))), code + ": lessons teach words in the list")
	var doubles := 0
	for n in 23 if OS.get_cmdline_user_args().is_empty() else 0:
		g.play_chapter("yue", n)
		g.explore()
		g.horde.clear()
		g.horde.crowd = -99
		for i in 12:                  # wander far, so that new blocks bring new people
			g.player.position = g.city.settle(g.player.position + Vector3(0, 0, -45))
			g.city.update_around(g.player.position, 1000)
			doubles += int(twice())
	check(doubles == 0, "no doubles in 23 chapters (%d)" % doubles)
	# A crowd: more arrivals than there are people.
	g.play_chapter("yue", 0)
	g.explore()
	var came: Array = []
	for i in 9:
		g.add_hero(g.player.position + Vector3(40 + i * 5, 0, 0))
		came.append(g.heroes[-1].who.name)
		doubles += int(twice())
	check(doubles == 0 and g.heroes.size() <= 4, "nor when everyone is about: %s" % [came])
	check(range(1, came.size()).all(func(i): return came[i] != came[i - 1]), "they take turns")
	# Each tells how they kept their words, once.
	var told: Array = []
	for round in 2:
		for h in g.heroes.duplicate():
			g.explore()
			h.met = false
			g.player.position = h.position
			g.meet_heroes(0)
			await process_frame
			var said: String = h.who.past.format({"lang": "Cantonese"})
			told.append(g.menu_box.find_children("*", "Label", true, false).any(func(l): return said in l.text))
	check(told.slice(0, 4) == [true, true, true, true] and not true in told.slice(4), "each tells their past once: %s" % [told])
	check(Learner.new("yue").friends.size() == 4, "and that is remembered")
	# After a greeting they stand quietly; they used to go on dancing.
	for h in g.heroes:
		h.greet()
	await frames(5)
	check(g.heroes.all(func(h): return h.anim.current_animation == "talk"), "they talk with their hands")
	await frames(360)
	var hands: Array = g.heroes.map(func(h):
		var k: Skeleton3D = h.find_children("*", "Skeleton3D", true, false)[0]
		return [k, k.find_bone("hand_l"), h, AABB()])
	for f in 150:
		await process_frame
		for x in hands:
			var at: Vector3 = x[0].get_bone_global_pose(x[1]).origin
			x[3] = AABB(at, Vector3.ZERO) if f == 0 else x[3].expand(at)
	var most: float = hands.filter(func(x): return x[2].anim.current_animation == "idle").map(func(x): return x[3].size.length()).max()
	check(g.heroes.all(func(h): return h.anim.current_animation in ["idle", "walk"]) and most < .08, "then stand quietly: hands move %.0f cm" % (most * 100))
	g.explore()
	# An errand to a friend while all four are about.
	var giver: Hero = g.heroes[0]
	var goods: Array = g.learner.words.slice(0, 3)
	var friend: Dictionary = g.next_hero(giver.who.id)
	g.take_errand(friend, goods)
	check(friend.id != giver.who.id and giver in g.heroes and not twice(), "the friend is someone else, and in one place")
	# Lift signs. With "-- <folder> <tag>", takes a picture (run in a window).
	for code in ["yue", "zht", "ko", "ja"]:
		g.play_chapter(code, 2)
		g.explore()
		g.horde.clear()
		g.horde.crowd = -99
		g.city.update_around(g.player.position, 1000)
		var t: Tower = g.city.towers.values()[0]
		var said: Array = t.lift.find_children("*", "Label3D", true, false).map(func(l): return l.text)
		var word: String = {"yue": "升降機", "zht": "電梯", "ko": "승강기", "ja": "エレベーター"}[code]
		check(said.count(word) == 4 * t.lift.floors and said.count("LIFT") == 2 * t.lift.floors, "%s: LIFT and %s on every floor" % [code, word])
		check(Array(word.split("")).all(func(c): return g.font.has_char(c.unicode_at(0))), "the font can write it")
		if code == "yue":
			var e: Elevator = t.lift
			await frames(5)
			check(e.shown == "1F" and e.shows.size() == e.floors + 2 and e.shows.all(func(l): return l.text == "1F"), "waiting: every display says 1F")
			e.calm = 9
			e.request(e.floors - 1)
			var seen: Array = [e.shown]
			for i in 1500:
				await physics_frame
				if e.shown != seen[-1]:
					seen.append(e.shown)
				if e.at_floor(e.floors - 1):
					break
			await frames(3)
			check(seen.has("▲ 1F") and seen.has("▲ 2F") and e.shown == "RF", "going up: %s" % [seen + [e.shown]])
			e.calm = 9
			e.request(0)
			await frames(30)
			check(e.shown.begins_with("▼") and e.shows.all(func(l): return l.text == e.shown), "and down: " + e.shown)
		var args := OS.get_cmdline_user_args()
		if args.size() == 2:
			g.toast.modulate.a = 0
			for spot in [["door", Vector2i(4, 6), -PI / 2], ["side", Vector2i(6, 4), PI], ["ride", Vector2i(6, 6), PI / 2]]:
				g.player.position = t.global_position + Tower.cell(spot[1].x, 1, spot[1].y) + Vector3.UP * .1
				g.player.yaw = spot[2]
				t.lift.car.position.y = t.lift.gap
				t.lift.target = 1
				if spot[0] == "ride":
					g.player.pitch = .25
					t.lift.target = 2
				g.horde.clear()
				await create_timer(.6).timeout
				root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [args[0], args[1], code, spot[0]])
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
