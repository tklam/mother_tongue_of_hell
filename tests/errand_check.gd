extends SceneTree
## Deliveries from start to finish, many times over: no two people about ever share a name.
var g: Node
var bad := 0
var doubles := 0
var looked := 0
var most := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	Learner.save_path = "user://errand.json"
	load("res://scripts/main.gd").settings_path = "user://errand.cfg"
	run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		look()

## Everyone standing in the world, whatever list they are or aren't in.
func look() -> void:
	var names: Array = g.find_children("*", "Hero", true, false).filter(func(h): return not h.is_queued_for_deletion()).map(func(h): return h.who.name)
	looked += 1
	most = maxi(most, names.size())
	doubles += int(names.any(func(n): return names.count(n) > 1))

func run() -> void:
	seed(11)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var delivered := 0
	var refused := 0
	var same := 0
	for code in ["ja", "ko", "zht", "yue"]:
		for round in 4:
			g.play_chapter(code, 9)
			g.explore()
			g.horde.clear()
			g.horde.crowd = -99
			for trip in 6:
				if g.won:
					break
				await frames(4)
				var giver = null
				for h in g.heroes:
					if not h.met:
						giver = h
				if giver == null:
					g.add_hero(g.player.position + Vector3(12, 0, 0))
					giver = g.heroes[-1]
				# Others wander in too.
				if trip % 2:
					g.add_hero(g.player.position + Vector3(30, 0, 9))
				look()
				if not is_instance_valid(giver) or giver.is_queued_for_deletion():
					continue
				giver.met = true
				g.offer_errand(giver)
				var rows: Array = g.menu_box.find_children("*", "Button", true, false)
				var take: Array = rows.filter(func(b): return b.text == "Take them")
				if take.is_empty():
					g.explore()
					continue
				look()
				if trip == 0 and round % 2:
					rows.filter(func(b): return b.text == "Not now")[0].pressed.emit()
					refused += 1
					await frames(3)
					continue
				take[0].pressed.emit()
				look()
				same += int(g.recipient.who.name == giver.who.name)
				g.add_hero(g.player.position + Vector3(-30, 0, 9))      # someone turns up on the way
				await frames(4)
				g.answer(g.errand.ask)
				delivered += 1
				look()
				if g.mode != 1 and not g.won:
					g.explore()
	check(delivered >= 40 and refused >= 5, "%d deliveries, %d refused" % [delivered, refused])
	check(same == 0, "the friend is never the giver")
	check(doubles == 0, "no shared names in %d looks (%d), up to %d people about" % [looked, doubles, most])
	check(most >= 3, "a crowd was looked at")
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
