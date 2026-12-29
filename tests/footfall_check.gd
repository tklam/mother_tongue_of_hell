extends SceneTree
## Steps are heard for those who walk, not for those who stand, float or are far away.
## Run: godot --headless --path . --fixed-fps 60 -s tests/footfall_check.gd
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func _initialize() -> void:
	Learner.save_path = "user://foot.json"
	load("res://scripts/main.gd").settings_path = "user://foot.cfg"
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 0)
	g.explore()
	g.horde.clear(); g.horde.crowd = -99
	for h in g.heroes: h.queue_free()
	g.heroes.clear()
	var f: Footfall = Footfall.new()
	root.add_child(f)
	for row in [["imp", 1.5, 3.0, true], ["brute", 1.0, 3.0, true], ["hound", 5.0, 3.0, true], ["wraith", 2.0, 3.0, false], ["titan", 2.0, 3.0, false], ["imp", 0.0, 3.0, false], ["imp", 1.5, 60.0, false]]:
		var d: Demon = g.horde.spawn(row[0], Vector3.ZERO)
		d.set_process(false); d.set_physics_process(false); d.rising = 0
		f.steps = 0
		for i in 300:
			d.position = Vector3(i * row[1] / 60.0 - row[1] * 2.5, 0, row[2])
			f.listen([d], 1 / 60.0, Vector3.ZERO, false)
			await physics_frame
		check((f.steps > 3 and f.steps < 30) == row[3] and (row[3] or f.steps == 0), "%s at %.1f m/s, %d m away: %d steps in 5 s" % [row[0], row[1], row[2], f.steps])
		g.horde.clear()
		f.listen([], .1, Vector3.ZERO, false)
	g.footfall.steps = 0
	g.heroes.clear()
	g.add_hero(g.city.settle(g.player.position + Vector3(0, 0, -14)))
	var h: Hero = g.heroes[0]
	h.idle_for = 0
	for i in 60 * 12: await physics_frame
	check(g.footfall.steps > 2, "a survivor strolling is heard: %d steps" % g.footfall.steps)
	quit(1 if bad else 0)
