extends SceneTree
## The guided walk goes around cars, trees and whatever else stands in its way, without rubbing along it.
## Cars are parked across the path on purpose. Run: godot --headless --path . --fixed-fps 60 -s tests/obstacle_check.gd [-- <chapter> ...]
const WALKS := 4
var g: Node
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func empty_town() -> void:
	g.clock_left = INF                # a chapter that ends would stop the walk
	g.race = null
	g.horde.clear()
	g.horde.crowd = -99
	for h in g.heroes: h.queue_free()
	g.heroes.clear()
	for s in g.stones.values(): s.node.queue_free()
	g.stones.clear()
	for p in g.pickups: p.position.y = -500
	for b in g.broken.values(): g.guide.passed[b.get_instance_id()] = true

## A car across the way, `far` metres along it.
func park(far: float, goal: Vector3) -> bool:
	var from: Vector3 = g.player.position
	for p in g.guide.trail:
		var gap := Vector2(p.x - from.x, p.z - from.z).length()
		if gap > far:
			var at: Vector3 = g.city.settle(from.lerp(p, far / gap))
			var c := City.chunk_of(at)
			if g.city.tower_at(at) or not g.city.chunks.has(c) or absf(p.y - from.y) > 3 or at.distance_to(goal) < 5:
				return false
			var r: Node3D = g.city.chunks[c]
			var body: StaticBody3D = g.city.body(r, City.CLUTTER)
			g.city.making = g.city.blocks[c]
			g.city.solid(body, at - r.position, Vector3(2.5, 2, 5.6), atan2(p.x - from.x, p.z - from.z) + PI / 2 + randf_range(-.5, .5))
			return true
		far -= gap
		from = p
	return false

func _initialize() -> void:
	Learner.save_path = "user://obstacle.json"
	load("res://scripts/main.gd").settings_path = "user://obstacle.cfg"
	run()

func run() -> void:
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 3)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var which := Array(OS.get_cmdline_user_args()).map(func(a): return int(a))
	for n in which if not which.is_empty() else [1, 3, 6, 11]:
		g.play_chapter("ja", n - 1)
		g.set_guided(true)
		g.explore()
		var arrived := 0
		var walks := 0
		var rubbing := 0
		var frames := 0
		var worst := 0
		var cars := 0
		var slowest := 0
		for w in WALKS:
			g.explore()
			empty_town()
			var goal: Vector3 = g.city.random_point(g.player.position, 45, 90)
			if goal == Vector3.INF:
				continue
			var flag := Node3D.new()
			g.add_child(flag)
			flag.position = goal
			g.guide.reset()
			empty_town()
			g.guide.side_trip = flag
			walks += 1
			var stuck := 0
			var there := false
			for i in 60 * 60:
				await physics_frame
				if g.mode != 1:
					g.explore()
				empty_town()
				g.hp = 1000
				if not is_instance_valid(flag) or g.guide.side_trip != flag:
					break
				g.guide.trip = 0
				if i == 5:
					for far in [9.0, 24.0, 40.0]:
						cars += int(park(far, goal))
				var v: Vector3 = g.player.velocity
				frames += 1
				stuck = stuck + 1 if g.player.lead != Vector3.ZERO and Vector2(v.x, v.z).length() < 1.5 and i > 15 else 0
				rubbing += int(stuck > 0)
				worst = maxi(worst, stuck)
				var to: Vector3 = goal - g.player.position
				if Vector2(to.x, to.z).length() < 1 and absf(to.y) < 2:
					there = true
					break
				slowest = maxi(slowest, i / 60)
			arrived += int(there)
			if not there:
				print("      not there: mode %d met %s lead %s me %s goal %s trail %s" % [g.mode, g.menu_box.get_child(0).get("text") if g.menu_box.get_child_count() else "", g.player.lead, g.player.position, goal, g.guide.trail.slice(0, 3)])
			flag.free()
		check(arrived == walks and rubbing < frames * .02 and worst < 45, "chapter %d: %d of %d walks arrived past %d cars, longest %d s, held up %.1f%% of the time, at most %.1f s" % [n, arrived, walks, cars, slowest, 100.0 * rubbing / maxi(1, frames), worst / 60.0])
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)
