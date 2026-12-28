extends SceneTree
## Films the opening and two seconds of the title. Record it with tools/make_gif.sh <folder> opening.
func _initialize() -> void:
	seed(4)
	change_scene_to_file("res://intro.tscn")
	await process_frame
	await process_frame
	var film = current_scene
	film.set_process_input(false)      # a stray click would skip the film
	var shot := 0
	var after := 0
	while after < 66:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [OS.get_cmdline_user_args()[0], shot], .92)
		shot += 1
		after += int(film.titled)
		await process_frame
	quit()
