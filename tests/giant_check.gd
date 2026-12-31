extends SceneTree
## The fifteen-metre demons: size, many words, pieces breaking off, stomping, and never indoors.
## Run: godot --headless --path . --fixed-fps 60 -s tests/giant_check.gd [-- <folder for pictures>]
const Bot := preload("res://tests/bot.gd")
var g

func _initialize() -> void:
	Learner.save_path = "user://giant_check.json"
	DirAccess.remove_absolute(Learner.save_path)
	load("res://scripts/main.gd").settings_path = "user://giant_check.cfg"
	run()

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func snap(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/giant_%s.png" % [a[0], n])

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for k in ["titan", "boss"]:
		g.play_chapter("zht", 0 if k == "titan" else 22)
		g.explore()
		g.horde.clear()
		g.horde.crowd = -99
		g.radio_in = 999
		g.player.position = g.city.settle(Vector3(0, 0, 40))
		g.city.update_around(g.player.position, 1000)
		await frames(5)
		var steps := [0]
		var shots := [0]
		g.horde.fired.connect(func(w): shots[0] += int(w.giant()))
		g.horde.trod.connect(func(_d): steps[0] += 1)
		g.begin_fight([], Vector3(0, 0, -1))
		g.call_up(k)
		g.board.add_words(g.wanted(), g.wanted(), 1)
		g.view.wanted = g.wanted()
		g.measure()
		var d: Demon = g.foes[0]
		var words := d.words_all
		check(absf(d.height() - 15.3) < .8, "%s is %.1f m tall" % [k, d.height()])
		check(d.position.distance_to(g.player.position) > 12, "%s starts %.0f m away" % [k, d.position.distance_to(g.player.position)])
		await frames(240)
		await snap(k + "_far")
		# Left alone, it walks up throwing fire.
		for i in 1500:
			await physics_frame
			g.hp = g.max_hp()
			if shots[0] > 1:
				break
		await frames(40)
		await snap(k + "_fire")
		d.position = g.city.settle(g.player.position + Vector3(0, 0, -(d.stats.stand + .2)))
		var blows := 0
		var was: float = d.cooldown
		for i in 600:
			await physics_frame
			blows += int(d.cooldown > was + 3)
			was = d.cooldown
			if blows == 1 and i % 2 == 0 and d.lunge < .5 and d.lunge > .4:
				await snap(k + "_slam")
			if i == 100:
				await snap(k + "_near")
			g.hp = g.max_hp()
		check(shots[0] > 0, "%s threw %d fireballs on its way" % [k, shots[0]])
		check(blows > 0, "%s struck %d times close up" % [k, blows])
		check(k == "boss" or steps[0] > 1, "%s: %d footsteps" % [k, steps[0]])
		var hits := 0
		var lost := 0
		var low := 999
		while is_instance_valid(d) and not d.dead and hits < 60:
			await frames(210)
			lost += g.max_hp() - g.hp
			g.hp = g.max_hp()
			# Small ones that join are the bot's business too.
			Bot.fight(g)
			hits += 1
			low = mini(low, g.mp)
		check(not is_instance_valid(d) or d.dead, "%s fell after %d words spelled (%d of its own), %d health lost, lowest MP %d" % [k, hits, words, lost, low])
		await frames(150)
	# Indoors is safe from a giant, though not from the others.
	g.play_chapter("zht", 2)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.radio_in = 999
	var t: Tower = g.city.towers.values()[0]
	var o := t.global_position
	g.player.position = o + Tower.cell(3, 0, 1)
	var out: Vector3 = g.city.settle(o + Vector3(0, 0, -Tower.HALF - 5))
	var big: Demon = g.horde.spawn("titan", out)
	big.rising = 0
	big.hunting = true
	var entered := false
	for i in 900:
		await physics_frame
		entered = entered or g.city.tower_at(big.position) != null
	check(not entered, "a titan stays out of buildings")
	check(not big.hunting, "and loses interest")
	DirAccess.remove_absolute(Learner.save_path)
	quit()
