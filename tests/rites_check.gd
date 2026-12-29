extends SceneTree
## A necromancer calls a fallen demon back with its old word, unless a word hits it first.
## Run: godot --headless --path . --fixed-fps 60 -s tests/rites_check.gd [-- <folder for pictures>]
const Bot := preload("res://tests/bot.gd")
var g

func _initialize() -> void:
	Learner.save_path = "user://rites_check.json"
	DirAccess.remove_absolute(Learner.save_path)
	load("res://scripts/main.gd").settings_path = "user://rites_check.cfg"
	run()

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		g.hp = g.max_hp()
		g.mp = 60

## Waits for something to happen, at most 20 s: a demon's new word slows time for a while.
func until(what: Callable) -> void:
	for i in 1200:
		if what.call():
			return
		await frames(1)

func snap(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/rites_%s.png" % [a[0], n])

func spell(d: Demon) -> void:
	for step in 12:
		var way: Array = Bot.Solver.next_drag(g.board, Learner.tiles(d.entry.word))
		if way.is_empty() or way[0] == -1:
			break
		for q in range(1, way.size()):
			g.board.swap(way[q - 1], way[q])
	g.on_release()

func start() -> Array:
	g.play_chapter("ja", 6)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.radio_in = 999
	g.player.position = g.city.settle(Vector3(0, 0, 40))
	g.city.update_around(g.player.position, 1000)
	await frames(5)
	g.begin_fight([], Vector3(0, 0, -1))
	g.call_up("necromancer")
	g.call_up("bones")
	g.board.add_words(g.wanted(), g.wanted(), 1)
	g.view.wanted = g.wanted()
	g.measure()
	await frames(300)
	return g.foes.duplicate()

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var two: Array = await start()
	var word: String = two[1].entry.word
	await snap("pair")
	spell(two[1])
	check(g.foes.size() == 1 and g.rites.graves.size() == 1, "the other demon falls")
	await until(func(): return not g.rites.now.is_empty())
	check(not g.rites.now.is_empty() and g.rites.now.entry.word == word, "the necromancer calls it back")
	await snap("rite")
	await until(func(): return g.foes.size() == 2)
	check(g.foes.size() == 2 and g.foes[1].entry.word == word and g.foes[1].raised, "it stands again with the same word")
	check(g.board.missing(g.wanted()).is_empty(), "and its tiles are on the board")
	await snap("back")
	spell(g.foes[1])
	await frames(900)
	check(g.foes.size() == 1 and g.rites.graves.is_empty(), "nobody comes back twice")
	# Broken off.
	two = await start()
	spell(two[1])
	await until(func(): return not g.rites.now.is_empty())
	check(not g.rites.now.is_empty(), "a second rite")
	spell(two[0])
	check(g.rites.now.is_empty() and g.foes.size() == 1, "a word breaks it")
	spell(two[0])
	check(g.foes.is_empty(), "and the next one ends the necromancer")
	await frames(300)
	check(g.foes.is_empty() and g.mode == 1, "no more risings without it")
	DirAccess.remove_absolute(Learner.save_path)
	quit()
