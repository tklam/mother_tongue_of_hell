extends SceneTree
## The fights at the big gates: the giant stands in plain view, and only beating it ends the chapter.
## Run: godot --headless --path . --fixed-fps 60 -s tests/gate_check.gd [-- <folder for pictures>]
const Bot := preload("res://tests/bot.gd")
var g
var bad := 0

func _initialize() -> void:
	Learner.save_path = "user://gate_check.json"
	DirAccess.remove_absolute(Learner.save_path)
	load("res://scripts/main.gd").settings_path = "user://gate_check.cfg"
	run()

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func pass_time(s: float) -> void:
	for i in int(s * 60):
		await physics_frame
		g.hp = g.max_hp()

func snap(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/gate_%s.png" % [a[0], n])

func giant() -> Demon:
	for d in g.foes + g.horde.roamers:
		if is_instance_valid(d) and d.giant() and not d.dead:
			return d
	return null

## Does the disc of the gate stand between the player's eyes and the demon?
func hidden(d: Demon) -> bool:
	if not g.rift.hole.visible:
		return false
	var a: Vector3 = g.player.position - g.rift.position
	var b: Vector3 = d.position - g.rift.position
	if a.z * b.z >= 0:
		return false
	return absf(lerpf(a.x, b.x, a.z / (a.z - b.z))) < g.rift.reach

func enter(n: int, from: Vector3) -> void:
	if g.film:
		g.film.finish()               # the ending, after a last chapter won here
	g.play_chapter("zht", n)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.radio_in = 999
	if g.this_chapter().has("needs"):
		g.held = int(g.this_chapter().needs.n)
	g.player.position = g.city.settle(g.rift.position + from)
	g.city.update_around(g.player.position, 1000)

func run() -> void:
	seed(4)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	# Walking up to the gate from either side, or already standing next to it.
	for from: Vector3 in [Vector3(0, 0, 30), Vector3(0, 0, -30), Vector3(0, 0, 6), Vector3(0, 0, -9)]:
		enter(22, from)
		for i in 600:
			await physics_frame
			if g.mode != 1:
				break
			var to: Vector3 = g.rift.position - g.player.position
			g.player.yaw = atan2(-to.x, -to.z)
			g.player.stick = Vector2(0, -1)
		g.player.stick = Vector2.ZERO
		await pass_time(.2)
		var d := giant()
		check(g.guarding and d != null, "from %s: Legion comes" % from)
		if d == null:
			continue
		var out := 0
		for i in 20:
			await pass_time(1)
			out += int(hidden(d))
			if i == 3 or i == 19:
				await snap("%d_%d" % [from.z, i])
		check(out == 0, "in plain view for 20 seconds (hidden for %d), %.0f m away" % [out, d.position.distance_to(g.player.position)])
	# Board down, a stray imp, board up: the imp alone does not end the game.
	var boss := giant()
	g.toggle_board()
	check(g.mode == 1, "the board can be lowered")
	var words: int = boss.words_left
	var away: Vector3 = (g.player.position - boss.position).normalized()
	var imp: Demon = g.horde.spawn("imp", g.city.settle(g.player.position + away * 6))
	imp.rising = 0
	imp.hunting = true
	imp.seen = true
	g.begin_fight([imp])
	for i in 8:
		await pass_time(.5)
		if is_instance_valid(imp) and not imp.dead:
			Bot.fight(g)
	await pass_time(3)
	check(not g.won and boss == giant() and boss.words_left == words, "beating a stray imp does not beat Legion")
	enter(22, Vector3(0, 0, 21))
	await pass_time(3)
	boss = giant()
	words = boss.words_left
	g.toggle_board()
	# Walking round the gate, so that it stands in between: it must not hide Legion.
	if g.mode == 1 and boss == giant():
		var side := signf(boss.position.z - g.rift.position.z)
		g.player.position = g.city.settle(g.rift.position + Vector3(0, 0, -side * 6))
		await pass_time(1)
		if g.mode == 1:
			g.toggle_board()
		await pass_time(1)
		check(g.mode == 2 and boss in g.foes, "Legion can be fought from the other side")
		print("      Legion %.0f m away, gate %.0f m" % [boss.position.distance_to(g.player.position), g.rift.position.distance_to(g.player.position)])
		check(not g.rift.hole.visible, "and seen through the ring")
		await snap("round")
	var spelled := 0
	while not g.won and spelled < 80:
		if g.mode == 1:
			g.toggle_board()
		await pass_time(1.5)
		Bot.fight(g)
		spelled += 1
	check(g.won and spelled >= words, "won after %d words, Legion wore %d" % [spelled, words])
	await pass_time(3)
	# The same at the gate of chapter 18, where a titan comes last.
	enter(17, Vector3(0, 0, 20))
	await pass_time(1)
	for i in 60:
		if giant() != null or g.won:
			break
		await pass_time(1)
		Bot.fight(g)
	var t := giant()
	check(t != null, "the titan comes")
	if t:
		await pass_time(12)
		check(not hidden(t), "and is in plain view")
		await snap("titan")
	await others()
	DirAccess.remove_absolute(Learner.save_path)
	quit(1 if bad else 0)

## Lowering the board never gets rid of a demon's words, whoever wears them.
func others() -> void:
	for n in [3, 8, 14]:
		enter(n, Vector3(0, .1, 8))
		await pass_time(3)
		check(g.mode == 2 and g.guarding, "chapter %d: the guards come" % (n + 1))
		g.toggle_board()
		var left: int = g.guards().size() + g.reserves.size()
		var imp: Demon = g.horde.spawn("imp", g.player.position + g.heading * -3)
		imp.rising = 0
		imp.hunting = true
		imp.seen = true
		g.reserves.clear()                # only the stray in this fight
		g.begin_fight([imp])
		var standing: int = g.guards().size()
		while is_instance_valid(imp) and not imp.dead and g.mode == 2:
			await pass_time(.5)
			Bot.fight(g)
		await pass_time(.5)
		check(left > 0 and g.guarding and not g.won and g.menu_box.get_child(0).text != "THE WAY IS OPEN" and g.guards().size() == standing, "beating a stray leaves all %d guards to beat" % standing)
	# An ordinary demon with several words, in a hunt.
	g.play_chapter("zht", 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.player.position = g.city.settle(Vector3(0, 0, 24))
	await pass_time(.3)
	var d: Demon = g.horde.spawn("knight", g.city.settle(g.player.position + Vector3(0, 0, -10)))
	d.rising = 0
	d.hunting = true
	await pass_time(.6)
	g.toggle_board()
	await pass_time(.5)
	Bot.fight(g)
	var word: String = d.entry.word
	for i in 4:
		g.toggle_board()
		await pass_time(.4)
	check(d.words_left == 2 and d.entry.word == word and g.done == 0, "a knight keeps its word and the two it has left")
	if g.mode == 2:
		g.toggle_board()
	g.player.position = g.city.settle(Vector3(0, 0, 24 + 96))
	g.city.update_around(g.player.position, 1000)
	await pass_time(1)
	check(g.foes.is_empty() and g.done == 0 and g.kills == 0, "running from it does not count as beating it")
