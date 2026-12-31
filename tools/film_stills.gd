extends SceneTree
## The pictures of the film gallery, assets/films/NN.jpg: one moment of each film between chapters, without its title.
## Run: godot --path . --fixed-fps 30 --resolution 480x300 -s tools/film_stills.gd -- <first> <last>
## 0 is the opening.
const OPENING := 9.0
const AT := {1: 4.4, 2: 4.6, 3: 1.6, 4: 6.0, 5: 5.6, 6: 6.4, 7: 6.4, 8: 1.7, 9: 5.6, 10: 2.0, 11: 6.0, 12: 1.4, 13: 6.4, 14: 1.6, 15: 7.4, 16: 3.4, 17: 1.6, 18: 6.0, 19: 2.8, 20: 3.4, 21: 4.6, 22: 4.6, 23: 12.0}

func _initialize() -> void:
	Learner.save_path = "user://stills.json"
	load("res://scripts/main.gd").settings_path = "user://stills.cfg"
	run()

func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(4)
	if a[0] == "0":
		change_scene_to_file("res://intro.tscn")
		for i in int(30 * OPENING):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://assets/films/00.jpg", .82)
		quit()
		return
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	DirAccess.make_dir_recursive_absolute("res://assets/films")
	for n in range(int(a[0]), int(a[1]) + 1):
		g.learner = Learner.new("ja")
		g.font = load("res://assets/fonts/noto_ja.otf")
		g.show_film(n, func(): pass)
		var f: Film = g.film
		while f.clock < AT[n]:
			f.card.visible = false
			f.line.visible = false
			for b in f.bars:
				b.visible = false
			f.flash = 0
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://assets/films/%02d.jpg" % n, .82)
		f.finish()
		await process_frame
	quit()
