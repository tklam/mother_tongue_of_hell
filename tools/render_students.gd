extends SceneTree
## Renders the README portraits of the five students and of the demons, with the surfaces they have in the game:
## godot --path . --resolution 768x768 -s tools/render_students.gd
## The undead's portraits come from tools/render_roster.py.
func _initialize() -> void:
	run()

func lamp(turn: Vector3, energy: float, colour: Color) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = turn
	l.light_energy = energy
	l.light_color = colour
	root.add_child(l)

func run() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	var w := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(.235, .235, .24)        # as behind the demons
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(.86, .9, 1)
	e.ambient_light_energy = .5
	w.environment = e
	root.add_child(w)
	lamp(Vector3(-38, -32, 0), .85, Color(1, .95, .88))
	lamp(Vector3(-25, 150, 0), .5, Color(.75, .85, 1))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	cam.current = true
	for who in ["Player", "Mage", "Rogue", "Barbarian", "Knight"]:
		var m: Node3D = Wardrobe.model(who)
		root.add_child(m)
		var a: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		a.play("idle")
		await process_frame                # its bones are ready only now
		a.seek(0, true)
		a.pause()
		for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var i := x.find_blend_shape_by_name("blink")
			if i >= 0:
				x.set_blend_shape_value(i, 0)
		Face.of(m).set_process(false)
		Face.fix(m, {"Player": "smile", "Mage": "", "Rogue": "wink_l", "Barbarian": "smile", "Knight": ""}[who], .8)
		Gaze.follow(m, cam)
		await process_frame                # until the bones have moved
		await process_frame
		var s: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		var head := s.global_transform * s.get_bone_global_pose(s.find_bone("head")).origin
		var middle := Vector3(head.x * .5, head.y - .14, 0)            # the face and the school badge together
		cam.size = .86
		cam.look_at_from_position(middle + Vector3(.23, .08, 1).normalized() * 4, middle)
		for i in 20:                       # and the hair has settled
			await process_frame
		await RenderingServer.frame_post_draw
		var p := root.get_texture().get_image()
		p.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		p.save_png("res://docs/roster/%s.png" % who.to_lower())
		m.free()
	for who in ["imp", "hound", "gazer", "wraith", "brute", "titan", "boss"]:
		var d := Demon.new()
		d.setup(who)
		root.add_child(d)
		d.set_physics_process(false)
		for i in 30:
			await process_frame
		var box := Wardrobe.reach(d.model)
		var middle := box.get_center() + d.model.position
		cam.far = 400
		cam.size = maxf(box.size.y, box.size.x * .92) * 1.1
		cam.look_at_from_position(middle + Vector3(.46, .18, 1).normalized() * box.size.y * 3, middle)
		await process_frame
		await RenderingServer.frame_post_draw
		var p := root.get_texture().get_image()
		p.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		p.save_png("res://docs/roster/%s.png" % who)
		d.free()
	quit()
