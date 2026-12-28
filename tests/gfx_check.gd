extends SceneTree
## Fireballs and other lights: pictures, and what they cost the graphics chip. Run in a window:
## godot --path . --resolution 540x1200 -s tests/gfx_check.gd -- <folder> <tag>
var g: Node

func _initialize() -> void:
	Learner.save_path = "user://gfx.json"
	load("res://scripts/main.gd").settings_path = "user://gfx.cfg"
	DirAccess.remove_absolute("user://gfx.cfg")
	run()

## Average milliseconds of graphics work per frame, and things drawn.
func cost(name: String) -> void:
	var v := root.get_viewport_rid()
	var ms := 0.0
	var draws := 0
	for i in 12:
		await process_frame
	for i in 40:
		await process_frame
		ms += RenderingServer.viewport_get_measured_render_time_gpu(v)
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("%-34s %.2f ms, %d draws" % [name, ms / 40, draws / 40])

func snap(name: String) -> void:
	var a := OS.get_cmdline_user_args()
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], a[1], name])

func bolts(from: Demon, n: int) -> Array:
	var out := []
	for i in n:
		var b := Bolt.new()
		g.add_child(b)
		b.launch(from, g.player)
		b.set_physics_process(false)
		b.position = g.player.position + Vector3(i * 1.8 - 1.8, 1.7 + i * .25, -5 - i)
		out.append(b)
	return out

func run() -> void:
	seed(5)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	g.play_chapter("ja", 3)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.radio_in = 99
	var d: Demon = g.horde.spawn("imp", g.city.settle(g.player.position + Vector3(0, 0, -11)))
	d.rising = 0
	d.set_process(false)
	g.horde.set_physics_process(false)
	await create_timer(.5).timeout
	await cost("street, one demon")
	var three := bolts(d, 3)
	await cost("with three fireballs in the face")
	snap("fireballs")
	for b in three:
		b.position += b.way * .05
		b.set_physics_process(true)
	await create_timer(.25).timeout
	snap("flying")
	for b in three:
		if is_instance_valid(b):
			b.queue_free()
	Effects.blast(g, g.player.position + Vector3(0, 1.5, -5), 1.5)
	await create_timer(.08).timeout
	snap("blast")
	await create_timer(1).timeout
	g.horde.clear()
	g.player.position = g.city.settle(g.rift.position + Vector3(4, 0, 16))
	g.player.yaw = 0
	g.city.update_around(g.player.position, 1000)
	await create_timer(.4).timeout
	snap("anchor")
	await cost("the anchor")
	g.mode = 2
	g.view.dragging = true
	g.hands.next_seal(Color(1, .5, .15))
	await cost("the anchor, with hands")
	g.view.dragging = false
	g.mode = 1
	g.saver = true
	g.apply_graphics()
	await cost("the anchor, battery saver")
	snap("saver")
	quit()
