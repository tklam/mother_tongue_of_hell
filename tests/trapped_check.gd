extends SceneTree
## Nobody, and nothing worth finding, is stuck inside a car, a wall or any other object.
## Asks the physics engine, not the game's own bookkeeping. Optional: -- <chapter> ...
const MAX_FIGHTS := 6
var g: Node
var bad := 0
var tally := {}

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func inside(p: Vector3, mask := City.WALL | City.CLUTTER, body: Node = null) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = .3
	s.height = 1.0
	q.shape = s
	q.transform.origin = p + Vector3.UP * 1.2
	q.collision_mask = mask
	if body is CollisionObject3D:
		q.exclude = [body.get_rid()]
	return not g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func note(what: String, trapped: bool) -> void:
	if not tally.has(what):
		tally[what] = [0, 0]
	tally[what][0] += int(trapped)
	tally[what][1] += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	Learner.save_path = "user://trapped.json"
	load("res://scripts/main.gd").settings_path = "user://trapped.cfg"
	run()

func run() -> void:
	seed(5)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var which := Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	for n in which if not which.is_empty() else [1, 3, 6, 8, 11, 12, 16, 19]:
		g.play_chapter("ja", n - 1)
		g.explore()
		g.hp = 100000
		for hop in 3:
			g.horde.clear()
			g.player.position = g.city.settle(g.player.position + Vector3(0, 0, -100 if hop else 0))
			g.city.update_around(g.player.position, 1000)
			g.explore()
			# People and chests, at every place the game may choose.
			var spots: Array = []
			for c in g.city.chunks:
				spots.append(g.city.settle(City.chunk_corner(c) + Vector3(City.T, 0, 2.6)))
				spots.append(g.city.settle(City.chunk_corner(c) + Vector3(2.6, 0, City.T)))
			for i in 30:
				spots.append(g.city.settle(g.open_spot(22, 90) + Vector3(1.3, 0, 1.3)))
			var people: Array = []
			var things: Array = []
			for p in spots:
				g.add_hero(p)
				people.append(g.heroes[-1].position)
				g.add_pickup("chest", "", p)
				things.append(g.pickups[-1].position)
				g.pickups.pop_back().queue_free()
			await frames(3)
			for p in people:
				note("people", inside(p))
			# A minute of strolling, for the four who are about.
			var began: Array = g.heroes.map(func(h): return h.position)
			var went := 0.0
			for k in 600:
				for h in g.heroes:
					h.stroll(.1, Vector3(9999, 0, 0), g.city)
				if k % 20 == 0:
					await physics_frame
					for h in g.heroes:
						note("people out for a walk", inside(h.position))
						went = maxf(went, h.position.distance_to(began[g.heroes.find(h)]))
			note("people who never move", went < 1)
			for p in things:
				note("chests", inside(p))
			# Monsters: where they come up, and after walking about for a while.
			g.horde.crowd = 30
			g.horde.populate(g.player.position, 20)
			await frames(2)
			for d in g.horde.roamers:
				note("monsters, new", inside(d.position, City.WALL | City.CLUTTER, d))
			g.horde.crowd = -99
			await frames(240)
			for d in g.horde.roamers:
				note("monsters, walking", inside(d.position, City.WALL | City.CLUTTER, d))
			# Fights in random places, then walking away from them.
			for i in MAX_FIGHTS / 3:
				g.explore()
				g.horde.clear()
				var at: Vector3 = g.open_spot(10, 90)
				g.player.position = at + Vector3.UP * .05
				await frames(3)
				var foes: Array = []
				for k in ["imp", "bones"]:
					var spot: Vector3 = at + Vector3([1, -1][randi() % 2] * 8, 0, 0).rotated(Vector3.UP, PI / 2 * (randi() % 2)) + Vector3(randf(), 0, randf())
					spot = g.city.settle(spot)
					if g.city.level(spot, at) and g.city.has_room(spot) and g.horde.sees(spot, at):
						foes.append(g.horde.spawn(k, spot))
				if foes.is_empty():
					continue
				g.begin_fight(foes, (foes[0].position - at).normalized())
				for k in ["bones", "knight"]:
					if g.foes.size() < 4:
						g.call_up(k)
						await physics_frame
						note("monsters called up", inside(g.foes[-1].position, City.WALL, g.foes[-1]))
				for k in 300:
					await physics_frame
					for d in g.foes:
						d.cooldown = 5
				for d in g.foes:
					note("monsters in a fight, in walls", inside(d.position, City.WALL, d))
					if g.city.has_method("in_sight_way"):
						note("monsters in a fight, in visible objects", g.city.in_sight_way(d.position))
					else:
						note("monsters in a fight, in objects", inside(d.position, City.CLUTTER, d))
				g.explore()
				await frames(2)
				for d in g.horde.roamers:
					note("monsters after a fight", inside(d.position, City.WALL | City.CLUTTER, d))
	for what in tally:
		check(tally[what][0] == 0, "%s: %d of %d trapped" % [what, tally[what][0], tally[what][1]])
	quit(mini(bad, 1))
