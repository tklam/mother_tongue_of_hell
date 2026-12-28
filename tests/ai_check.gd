extends SceneTree
## Demons must wander, use stairs and lifts, stay out of walls, find a hiding player, and keep
## the world full. Run: godot --headless --path . --fixed-fps 60 -s tests/ai_check.gd
var bad := 0
var g

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("ok    " if ok else "FAIL  ", what)

func fresh(floors := 0) -> Tower:
	g.start("ko")
	g.mode = 0
	if floors > 0:
		# A world with a known tower beside the start.
		g.city.free()
		g.city = City.new()
		g.city.world_seed = randi()
		g.city.plan[Vector2i(0, 0)] = floors
		g.add_child(g.city)
		g.horde.city = g.city
		g.city.update_around(Vector3.ZERO, 1000)
	g.horde.clear()
	return g.city.towers.get(Vector2i(0, 0))

func _initialize() -> void:
	Learner.save_path = "user://ai_progress.json"
	run()

func hunt(from: Vector3, to: Vector3, kind: String, seconds: int) -> float:
	g.horde.crowd = -99
	g.player.global_position = to
	g.player.velocity = Vector3.ZERO
	var d: Demon = g.horde.spawn(kind, from)
	d.hunting = true
	g.mode = 1
	for f in 60 * seconds:
		await physics_frame
		g.hp = 100
		if is_instance_valid(d):
			d.unseen = minf(d.unseen, 5)
		if g.mode == 2 or not g.foes.is_empty():
			return f / 60.0
	if is_instance_valid(d):
		print("   lost %s at %s, lost %.1f, way %s" % [kind, d.position, d.lost, d.way.slice(0, 2)])
	return -1.0

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	fresh()
	await physics_frame
	g.horde.crowd = 11
	g.horde.populate(Vector3.ZERO)
	check(g.horde.roamers.size() >= 11, "streets populated (%d)" % g.horde.roamers.size())
	var from := {}
	for d in g.horde.roamers:
		from[d] = d.position
	for f in 600:
		for d in from:
			d.seen = false
			d.roam(1 / 60.0, Vector3(9999, 0, 0), 0)
		await physics_frame
	var moved := from.keys().filter(func(d): return from[d].distance_to(d.position) > 3).size()
	check(moved >= from.size() * .7, "%d of %d wandered off" % [moved, from.size()])
	# Round a corner.
	fresh()
	await physics_frame
	var t: float = await hunt(g.city.settle(Vector3(0, 0, -24)), g.city.settle(Vector3(24, 0, 0)), "bones", 20)
	check(t > 0, "hunter came round a corner (%.1f s)" % t)
	# Up through a building, several random layouts.
	var arrived := 0
	for n in 5:
		var tower := fresh(3)
		await physics_frame
		await physics_frame
		var up := tower.global_position + Tower.cell(1, 3, 6)
		t = await hunt(Vector3(24, .1, 0), up + Vector3.UP * .1, ["imp", "knight", "hound", "gazer", "rogue"][n], 70)
		arrived += int(t > 0)
		print("   roof reached in %.1f s" % t)
	check(arrived >= 4, "hunters climbed from the street to the roof: %d of 5" % arrived)
	# The lift, on its own.
	var tower := fresh(3)
	await physics_frame
	g.horde.crowd = -99
	g.player.global_position = tower.lift.global_position + Vector3.UP * .1
	g.mode = 1
	for f in 120:
		await physics_frame
	check(g.player.lift != null, "player is in the lift")
	for k in 3:
		g.ride(1)
		for f in 150:
			await physics_frame
	check(absf(g.player.position.y - 3 * Tower.H) < .3, "rode to the roof (%.2f m)" % g.player.position.y)
	# Walk the stairs. Menu mode, so that a chance meeting can't interrupt.
	g.mode = 0
	g.player.global_position = tower.global_position + Tower.cell(3, 0, 2) + Vector3.UP * .1
	g.player.stick = Vector2(0, -1)
	g.player.active = true
	for leg in 3:
		var goal := tower.global_position + Tower.cell(3 if leg % 2 == 0 else 4, leg + 1, 5 if leg % 2 == 0 else 2)
		var next := goal + Vector3(4 if leg % 2 == 0 else -4, 0, 0)
		for stop in [goal, next]:
			for f in 300:
				var to: Vector3 = stop - g.player.position
				if Vector2(to.x, to.z).length() < .4:
					break
				g.player.yaw = atan2(-to.x, -to.z)
				await physics_frame
	check(absf(g.player.position.y - 3 * Tower.H) < .3, "climbed the stairs to the roof (%.2f m)" % g.player.position.y)
	g.player.stick = Vector2.ZERO
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
