extends SceneTree
## The phone layout: maps, journal, revision, a fight. Run in a window:
## godot --path . --resolution 540x1200 -s tests/phone_shots.gd -- <folder> <prefix>
var g: Node

func _initialize() -> void:
	Learner.save_path = "user://phone.json"
	load("res://scripts/main.gd").settings_path = "user://phone.cfg"
	DirAccess.remove_absolute(Learner.save_path)
	run()

func snap(name: String) -> void:
	await create_timer(.25).timeout
	await RenderingServer.frame_post_draw
	var a := OS.get_cmdline_user_args()
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], a[1], name])

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 12)
	await snap("1story")
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	for w in g.learner.words.slice(0, 14):
		g.learner.introduce(w.word)
	g.learner.missed(g.learner.words[2].word)
	g.learner.worn = ["radar"]
	var t: Tower = g.city.towers[Vector2i(-1, -2)] if g.city.towers.has(Vector2i(-1, -2)) else g.city.towers.values()[0]
	var o := t.global_position
	print("tower floors ", t.floors)
	g.add_stone(Vector3i(99, 1, 0), o + Tower.cell(1, 2, 1))
	g.add_stone(Vector3i(99, 1, 1), o + Tower.cell(6, 2, 1))
	g.add_pickup("chest", "", o + Tower.cell(1, 0, 6))
	g.add_pickup("key", "tape", o + Tower.cell(5, 1, 1))
	g.player.position = o + Vector3(-5, .2, -21)
	g.player.yaw = PI
	await create_timer(1.0).timeout
	g.say("Vale: \"Some stones are inside buildings. Stairs or lift, your choice. They use both too.\"", 9)
	await snap("2street")
	g.toggle_map()
	await snap("3map")
	g.toggle_map()
	g.player.position = o + Tower.cell(2, 1, 5) + Vector3.UP * .2
	await create_timer(.5).timeout
	await snap("4upstairs")
	g.toggle_map()
	await snap("5floors")
	g.toggle_map()
	g.mp = 8
	g.open_journal()
	await snap("6journal")
	g.word_list(1)
	await snap("7words")
	seed(4)
	g.revise(g.explore)
	await snap("8listen")
	var r: Revision = g.menu_inner.get_child(0)
	r.asked = 2
	r.next()
	await snap("9match")
	g.explore()
	g.player.position = g.city.settle(Vector3(0, 0, 4))
	var foes := []
	for x in 3:
		var d: Demon = g.horde.spawn(["knight", "imp", "brute+"][x], g.city.settle(g.player.position + Vector3((x - 1) * 2, 0, -18)))
		d.rising = 0
		foes.append(d)
	for d in foes:
		d.hunting = true
	g.player.yaw = 0
	g.player.pitch = 0
	await create_timer(1.0).timeout
	await snap("9standoff")
	g.toggle_board()
	await create_timer(1.2).timeout
	await snap("afight")
	DirAccess.remove_absolute(Learner.save_path)
	quit()
