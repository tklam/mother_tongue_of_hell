extends SceneTree
## Photographs every theme, a tower and all creatures.
## Run: godot --path . --resolution 960x540 -s tests/gallery.gd -- <output folder>
var g
var out := ""

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	Learner.save_path = "user://gallery.json"
	run()

func shot(n: String, at: Vector3, look: Vector3) -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 70
	cam.look_at_from_position(at, look)
	cam.current = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/g_%s.png" % [out, n])
	cam.free()

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var firsts := {}
	for i in g.tale.chapters.size():
		if not firsts.has(g.tale.chapters[i].theme):
			firsts[g.tale.chapters[i].theme] = i
	for theme in firsts:
		g.play_chapter("ja", firsts[theme])
		g.menu.visible = false
		g.mode = 0
		for i in 60:
			await physics_frame
		await shot(theme, g.city.settle(Vector3(-2, 0, 9)) + Vector3.UP * 2.2, g.city.settle(Vector3(6, 0, -20)) + Vector3.UP * 2.5)
		var ill: Vector2i = Vector2i(0, -1)
		for c in g.city.chunks:
			if g.city.infected(c) and not g.city.has_tower(c):
				ill = c
		var o0: Vector3 = City.chunk_corner(ill)
		await shot(theme + "_ill", g.city.settle(o0 + Vector3(-1, 0, -3)) + Vector3.UP * 5, g.city.settle(o0 + Vector3(14, 0, 14)) + Vector3.UP * 3)
	g.play_chapter("ja", 12)
	g.menu.visible = false
	g.mode = 0
	var t: Tower = g.city.towers[Vector2i(-1, -2)]
	var o := t.global_position
	await shot("tower_out", o + Vector3(-34, 12, -34), o + Vector3(0, 7, 0))
	await shot("tower_in", o + Tower.cell(3, 0, 0) + Vector3(0, 1.7, -1), o + Tower.cell(4, 0, 4) + Vector3.UP)
	await shot("tower_stairs", o + Tower.cell(3, 0, 1) + Vector3(0, 1.8, 0), o + Tower.cell(3, 1, 4))
	await shot("tower_lift", o + Tower.cell(4, 1, 6) + Vector3(-1, 1.7, 0), o + Tower.cell(6, 1, 6) + Vector3(0, 1.4, 0))
	await shot("tower_roof", o + Tower.cell(7, 4, 7) + Vector3(0, 3, 0), o + Tower.cell(1, 4, 1))
	g.horde.clear()
	g.horde.crowd = -99
	var i := 0
	for k in Demon.KINDS:
		var d: Demon = g.horde.spawn(k, Vector3((i - 4.5) * 2.1 if not Demon.KINDS[k].has("size") else (6.0 if k == "boss" else -6.0), 0, -1.5 if not Demon.KINDS[k].has("size") else -9.0))
		d.rising = 0
		d.rotation.y = 0
		i += 1
	for h in 4:
		var p := Hero.new()
		g.add_child(p)
		p.setup(g.teachings.heroes[h], ["", "", []], g.font)
		p.position = Vector3(h * 1.8 - 2.7, 0, 2.6)
	await create_timer(1.2).timeout
	await shot("cast", Vector3(0, 2.6, 9), Vector3(0, 1.6, 0))
	DirAccess.remove_absolute(Learner.save_path)
	quit()
