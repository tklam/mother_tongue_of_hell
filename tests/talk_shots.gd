extends SceneTree
## Every kind of demon silent and speaking. Run: godot --path . -s tests/talk_shots.gd -- <folder>
func _initialize() -> void:
	Learner.save_path = "user://talk.json"
	load("res://scripts/main.gd").settings_path = "user://talk.cfg"
	run()

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")

func run() -> void:
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.play_chapter("ko", 0)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	for trio in [["gazer", "bones", "imp"], ["hound", "knight", "boss"], ["rogue", "witch", "wraith"]]:
		var foes: Array = []
		for i in 3:
			var d: Demon = g.horde.spawn(trio[i], g.player.position + Basis(Vector3.UP, g.player.yaw) * Vector3((i - 1) * 2.6, 0, -6))
			d.rising = 0
			foes.append(d)
		g.begin_fight(foes)
		var said := {}
		var peak := {}
		var both := 0
		var snapped := {}
		for f in 420:
			await process_frame
			g.hp = 100
			var talking: Array = g.foes.filter(func(d): return d.talk > .15)
			var glowing: Array = g.foes.filter(func(d): return g.prompts[d].lit > .5)
			if glowing.size() > 1:
				both += 1
			if g.talker != null:
				said[g.talker.kind] = true
				peak[g.talker.kind] = maxf(peak.get(g.talker.kind, 0), g.talker.talk)
				if g.talker.talk > .45 and not snapped.has(g.talker.kind):
					snapped[g.talker.kind] = true
					await snap("talk_" + g.talker.kind)
		print(trio, " spoke ", said.keys(), " loudest ", peak, " frames with two glowing ", both, " stuck ", g.speaker.playing)
		g.clear_foes()
		g.explore()
		g.horde.clear()
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute(load("res://scripts/main.gd").settings_path)
	quit()
