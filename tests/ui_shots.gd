extends SceneTree
## Photographs the interface: exploring, a fight, binoculars, map, gear, a delivery.
## Run: godot --path . --resolution 1280x720 -s tests/ui_shots.gd -- <output folder>
var g
var out := ""

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	Learner.save_path = "user://ui_shots.json"
	run()

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ja", 12)
	await create_timer(.3).timeout
	await ui("ui_story")
	var o: Vector3 = g.city.towers[Vector2i(-1, -2)].global_position
	g.explore()
	# The interface: exploring, binoculars, map, map indoors.
	g.player.yaw = .9
	g.learner.gear = Gear.ITEMS.keys()
	g.learner.worn = ["binoculars", "radar"]
	g.horde.crowd = 10
	g.horde.populate(g.player.position)
	g.explore()
	await create_timer(.4).timeout
	await ui("ui_explore")
	g.mode = 1
	g.toggle_zoom()
	await create_timer(1.2).timeout
	await ui("ui_scope")
	g.toggle_zoom()
	g.toggle_map()
	await create_timer(.3).timeout
	await ui("ui_map")
	g.toggle_map()
	g.player.position = o + Tower.cell(2, 1, 5) + Vector3.UP * .2
	g.mode = 0
	g.map.full = true
	await create_timer(1.0).timeout
	g.mode = 6
	await ui("ui_map_in")
	g.toggle_map()
	g.pause()
	g.gear_menu(1)
	await ui("ui_gear")
	g.explore()
	g.play_chapter("ja", 9)
	g.explore()
	g.offer_errand(g.heroes[0])
	await create_timer(.2).timeout
	await ui("ui_offer")
	g.menu_box.find_children("*", "Button", true, false)[0].pressed.emit()
	g.hand_over()
	await create_timer(.2).timeout
	await ui("ui_ask")
	g.explore()
	g.horde.clear()
	for k in [["brute", 0], ["witch", 2], ["hound", -2]]:
		var d: Demon = g.horde.spawn(k[0], g.city.settle(g.player.position + Vector3(k[1], 0, -9)))
		d.rising = 0
	g.player.yaw = 0
	g.begin_fight(g.horde.roamers.duplicate())
	g.throw_bolt(g.foes.filter(func(d): return d.kind == "witch")[0])
	await create_timer(.7).timeout
	await ui("ui_fight")
	g.strike(g.foes[0], 1)
	await create_timer(.15).timeout
	await ui("ui_hit")
	g.play_chapter("ja", 4)
	g.explore()
	g.race.pause = 0
	await create_timer(.6).timeout
	var to: Vector3 = g.race.target() - g.player.position
	g.player.yaw = atan2(-to.x, -to.z)
	await create_timer(.3).timeout
	await ui("ui_race1")
	g.race.runner.position = g.race.flag.position
	g.player.position = g.city.settle(g.race.flag.position + Vector3(0, 0, 13)) + Vector3.UP * .1
	g.player.yaw = 0
	await create_timer(.5).timeout
	await ui("ui_race2")
	# A first fight, with the ghost hand; then a locked door, the menus and Cantonese.
	DirAccess.remove_absolute(Learner.save_path)
	g.play_chapter("yue", 2)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	var one: Demon = g.horde.spawn("imp", g.player.position + Vector3(0, 0, -8))
	one.rising = 0
	g.begin_fight([one])
	await create_timer(1.6).timeout
	await ui("ui_ghost")
	g.clear_foes()
	g.explore()
	g.player.position = g.city.towers[Vector2i(1, -2)].global_position + Vector3(-3, .1, -23)
	g.player.yaw = PI
	g.player.pitch = .1
	await create_timer(.6).timeout
	await ui("ui_lock")
	g.pause()
	await ui("ui_pause")
	for w in g.learner.words.slice(20, 26):
		g.learner.missed(w.word)
	g.weak_words(1)
	await ui("ui_weak")
	g.learner.story = 3
	g.learner.marks = {"First Word": 2350, "Blue Stones": 1800, "The Schoolhouse": 4100}
	g.learner.save()
	g.choose_chapter("yue")
	await ui("ui_chapters")
	g.show_menu()
	await ui("ui_title")
	DirAccess.remove_absolute(Learner.save_path)
	quit()

func ui(n: String) -> void:
	g.player.camera.current = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/g_%s.png" % [out, n])
