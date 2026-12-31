extends SceneTree
## The guided path: asked once, walks by itself, stops for words, and one button or finger is enough.
## Run: godot --headless --path . --fixed-fps 60 -s tests/guide_check.gd [-- <folder>]
var g: Node
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func frames(n: int) -> void:
	for i in n: await physics_frame
func snap(name: String) -> void:
	if not OS.get_cmdline_user_args().is_empty():
		await create_timer(.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")
func press(text: String) -> bool:
	for b in g.menu_box.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false
func quiet() -> void:
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	for h in g.heroes: h.queue_free()
	g.heroes.clear()
	for b in g.broken.values(): b.queue_free()
	g.broken.clear()
	g.guide.reset()
func finger(at: Vector2, down: bool, id := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = at
	e.pressed = down
	g.player._unhandled_input(e)
func _initialize() -> void:
	Learner.save_path = "user://guide.json"
	load("res://scripts/main.gd").settings_path = "user://guide.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://guide.cfg")
	seed(6)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.choose_mode("ja")
	press("Begin")
	check(g.menu_box.get_child(0).text == "HOW WILL YOU GO?", "the first time the player is asked")
	await snap("ask")
	press("Guided")
	check(g.guided and g.player.guided and g.in_story, "and the choice starts the chapter")
	var cfg := ConfigFile.new()
	cfg.load("user://guide.cfg")
	check(cfg.get_value("play", "guided", false), "it is remembered")
	g.play_chapter("ja", 7)
	quiet()
	await frames(5)
	var from: Vector3 = g.player.position
	var gap := from.distance_to(g.rift.position)
	await frames(240)
	check(g.player.position.distance_to(from) > 12, "it walks by itself (%.0f m in 4 s)" % g.player.position.distance_to(from))
	await snap("walk")
	check(g.walk_button.visible and not g.sword_button.visible, "with a button to stop")
	g.walk_button.pressed.emit()
	await frames(40)
	from = g.player.position
	await frames(60)
	check(g.player.position.distance_to(from) < .1, "which stops it")
	g.walk_button.pressed.emit()
	finger(Vector2(50, 500), true)
	check(g.player.stick_id < 0 and g.player.look_id == 0, "a finger on the left looks around, too")
	var yaw: float = g.player.yaw
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.relative = Vector2(200, 0)
	g.player._unhandled_input(e)
	from = g.player.position
	await frames(30)
	check(absf(angle_difference(g.player.yaw, yaw)) > .8 and g.player.position.distance_to(from) > 1, "looking aside does not change the way")
	finger(Vector2(50, 500), false)
	await frames(300)
	var way: Vector3 = g.player.velocity
	check(absf(angle_difference(g.player.yaw, atan2(-way.x, -way.z))) < 1, "and the eyes come back to the path")
	# A word stone: time to read it.
	quiet()
	await frames(60)
	for c in g.stones: g.stones[c].node.queue_free()
	g.stones.clear()
	g.add_stone(Vector3i(99, 99, 0), g.city.clear(g.player.position + g.player.velocity.normalized() * 8))
	var stone: Node3D = g.stones[Vector3i(99, 99, 0)].node
	for i in 600:
		await physics_frame
		if not g.being_read.is_empty(): break
	check(not g.being_read.is_empty() and g.being_read[0][0] == stone, "a word stone nearby is gone to")
	await frames(60)
	await snap("stone")
	var still := 0
	var seen := 0
	from = g.player.position
	for i in 400:
		await physics_frame
		if not is_instance_valid(stone) or g.player.position.distance_to(from) > .6: break
		still += 1
		if g.player.camera.is_position_in_frustum(stone.position + Vector3.UP * 2.35): seen += 1
	check(still >= 50 and still < 200 and seen >= 50, "the walk stops there with the word in view (%d and %d more frames after the first second)" % [still, seen])
	from = g.player.position
	await frames(180)
	check(not is_instance_valid(stone) and g.player.position.distance_to(from) > 3, "then the stone is gone and the walk goes on")
	# Something to spell.
	g.add_broken(Vector2i(99, 99), g.city.clear(g.player.position + g.player.velocity.normalized() * 9))
	var b: Broken = g.broken.values()[-1]
	for i in 600:
		await physics_frame
		if g.mode == 2: break
	check(g.mode == 2 and g.foes == [b], "a broken thing nearby: the board comes up by itself")
	g.toggle_board()
	for i in 300:
		await physics_frame
		if g.mode == 2: break
	check(g.mode == 1 and g.player.position.distance_to(b.position) > 6, "closing the board passes it by")
	var d: Demon = g.horde.spawn("bones", g.city.clear(g.city.settle(g.player.position + g.player.velocity.normalized() * 14)))
	d.rising = 0
	d.hunting = true
	d.sworn = true
	for i in 600:
		await physics_frame
		if g.mode == 2: break
	check(g.mode == 2 and d in g.foes, "a demon: the board comes up by itself")
	g.explore()
	g.foes.clear()
	g.horde.clear()
	# Pink doors: nothing behind them lures the walk; go for the cards, and go in once they open them.
	g.play_chapter("ja", 20)
	quiet()
	await frames(3)
	var pink: Tower = g.city.towers[Vector2i(1, -2)]
	var north_door: Vector3 = pink.global_position + Vector3(0, 0, -Tower.HALF)
	var outside: Vector3 = pink.global_position + Vector3(0, 0, -Tower.HALF - 2.0)
	var inside: Vector3 = pink.global_position + Vector3(-2, 0, -Tower.HALF + 5)
	check(g.sealed() and pink.bars.size() == 2, "pink doors: the library starts sealed")
	var lure: Node3D = g.stones.values()[0].node
	lure.position = inside
	g.guide.reset()
	check(not g.guide.worth(lure) and g.guide.path(outside, lure.position).is_empty(), "nothing inside the pink doors draws the walk")
	check(g.city.route(outside, inside, true).is_empty() and g.city.route(inside, outside, true).is_empty(), "no guided route through a sealed door")
	check(not g.city.route(outside, inside).is_empty() and not g.city.route(inside, outside).is_empty(), "demons and races still route through a sealed tower")
	g.player.position = outside
	g.player.velocity = Vector3.ZERO
	g.player.yaw = 0
	g.set_guided(true)
	g.guide.reset()
	var touched_seal := false
	var inside_locked := false
	for i in 360:
		await physics_frame
		if g.mode == 2 and not g.view.dragging:
			g.toggle_board()
		if not pink.bars.is_empty() and g.player.position.z >= north_door.z - .8:
			touched_seal = true
		if g.city.tower_at(g.player.position) != null:
			inside_locked = true
	check(not touched_seal and not inside_locked and g.player.position.distance_to(outside) > 10, "walk leaves the pink door for the cards (%.0f m away)" % g.player.position.distance_to(outside))
	for p in g.pickups.duplicate():
		if p.kind == "key":
			g.player.position = p.position
			await frames(4)
	check(not g.sealed() and pink.bars.is_empty(), "both cards found: the pink doors open")
	check(g.guide.worth(lure) and not g.guide.path(outside, g.rift.position).is_empty(), "once open, the things inside and the way to the rift are walked to")
	# Someone to talk to, and a demon that hunts but cannot come: no standing about for ever.
	quiet()
	var far: Demon = g.horde.spawn("bones", g.city.settle(g.open_spot(22, 30)))
	far.rising = 0
	far.sworn = true                  # never gives up by itself
	far.hunting = true
	far.stats = far.stats.duplicate()
	far.stats.run = 0.0
	var fixed := far.position
	g.add_hero(g.player.position + Vector3(1, 0, 1))
	var h: Hero = g.heroes[-1]
	h.position = g.player.position + Vector3(1, 0, 1)
	var began: Vector3 = g.player.position
	var away := 0.0
	var talked := false
	for i in 60 * 40:
		await physics_frame
		if g.mode != 1: break
		far.hunting = true
		far.position = fixed
		talked = talked or h.met
		away = maxf(away, g.player.position.distance_to(began))
	check(not talked and (away > 8 or g.mode == 2), "a demon that does not come holds nothing up (went %.0f m, mode %d)" % [away, g.mode])
	g.explore()
	quiet()
	g.pause()
	await frames(2)
	press("Walking")
	press("Continue")
	await frames(40)
	from = g.player.position
	await frames(60)
	check(not g.guided and g.player.position.distance_to(from) < .1 and not g.walk_button.visible, "the pause menu gives the feet back")
	# The same walk in both modes: speed, steps and the movement of the head.
	var walks: Array = []
	for led in [false, true]:
		g.explore()
		g.set_process(false)          # nobody else gives directions
		g.set_physics_process(false)
		var me: Player = g.player
		me.guided = led
		me.position = g.city.clear(g.city.settle(Vector3(0, 0, 6)))
		me.velocity = Vector3.ZERO
		me.yaw = 0
		me.pitch = 0
		me.bob = 0
		me.tread = 0
		me.kick = 0
		me.shake = 0
		me.stick = Vector2.ZERO if led else Vector2(0, -1)
		me.lead = Vector3(0, 0, -1) if led else Vector3.ZERO
		var felt: Array = []
		for i in 90:
			await physics_frame
			me.apply_camera(0, 0)
			felt.append([Vector2(me.velocity.x, me.velocity.z).length(), me.bob, me.camera.position, me.camera.rotation])
		walks.append(felt)
		me.stop()
		g.set_process(true)
		g.set_physics_process(true)
	g.player.guided = g.guided
	check(walks[0][-1][0] > 4 and range(90).all(func(i): return absf(walks[0][i][0] - walks[1][i][0]) < .01 and absf(walks[0][i][1] - walks[1][i][1]) < .01 and walks[0][i][2].distance_to(walks[1][i][2]) < .001 and walks[0][i][3].distance_to(walks[1][i][3]) < .001), "led or free, the walk is the same (%.2f and %.2f m/s, %.1f and %.1f steps)" % [walks[0][-1][0], walks[1][-1][0], walks[0][-1][1] / PI, walks[1][-1][1] / PI])
	# It feels like walking: up and down once a step, and from one foot to the other.
	var late: Array = walks[1].slice(30)
	var ups := late.map(func(f): return f[2].y)
	var sides := late.map(func(f): return f[2].x)
	var turns := range(1, ups.size() - 1).filter(func(i): return ups[i] < ups[i - 1] and ups[i] <= ups[i + 1]).size()
	var steps: float = (late[-1][1] - late[0][1]) / PI
	check(ups.max() - ups.min() > .05 and sides.max() > .03 and sides.min() < -.03 and absf(turns - steps) <= 1, "the view swings with the steps (%.1f cm up and down, %.1f cm side to side, %d dips in %.1f steps)" % [(ups.max() - ups.min()) * 100, (sides.max() - sides.min()) * 100, turns, steps])
	for i in 60:
		await physics_frame
		g.player.apply_camera(0, 0)
	check(absf(g.player.camera.position.y - Player.EYE) < .003 and absf(g.player.camera.position.x) < .003, "and it comes to rest when standing")
	g.choose_mode("ja")
	press("Begin")
	check(g.menu_box.get_child(0).text != "HOW WILL YOU GO?", "and nobody is asked twice")
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://guide.cfg")
	quit(1 if bad else 0)
