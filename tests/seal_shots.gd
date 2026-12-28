extends SceneTree
## Photographs every hand seal on one sheet. Run: godot --path . --resolution 1500x640 -s tests/seal_shots.gd -- <file.png>
func _initialize() -> void:
	run()
func run() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(.2, .2, .25)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(.6, .6, .7)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-.8, .5, 0)
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	await process_frame
	var size := root.get_visible_rect().size
	var i := 0
	for n in Hands.SEALS.keys() + ["throw", "open"]:
		var h := Hands.new()
		root.add_child(h)
		if n == "throw":
			h.cast()
		elif n == "open":
			h.take("prayer")
			h.to = [Hands.THROW, Hands.THROW]
			h.spin_to = Quaternion.IDENTITY
		else:
			h.take(n)
		h.left_up = 99
		h.throwing = 0
		for k in 60:
			h.step(.05, cam, Vector2((i % 6 + .5) * size.x / 6, (i / 6 + .72) * size.y / 2), size.y * .3)
			h.left_up = 99
		h.light.visible = false
		var l := Label.new()
		l.text = n
		l.position = Vector2((i % 6 + .1) * size.x / 6, (i / 6) * size.y / 2 + 4)
		root.add_child(l)
		i += 1
	for k in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
