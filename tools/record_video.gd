extends "res://tools/record_gif.gd"
## Plays the opening, a fight in each language and the journal for a video with sound.
## Record it with tools/make_video.sh.
var filming := false
var cuts := []                       # the first and last frame of each scene, to cut the sound the same way
var folder := ""

func _initialize() -> void:
	Learner.save_path = "user://video.json"
	load("res://scripts/main.gd").settings_path = "user://video.cfg"
	DirAccess.remove_absolute("user://video.cfg")
	var a := OS.get_cmdline_user_args()
	folder = a[0]
	var c := SubViewport.new()          # any size, whatever the desktop allows
	c.size = Vector2i(int(a[1]), int(a[2]))
	c.size_2d_override = Vector2i(Vector2(c.size) * 720.0 / minf(c.size.x, c.size.y))
	c.size_2d_override_stretch = true
	c.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	c.msaa_3d = Viewport.MSAA_4X
	c.audio_listener_enable_3d = true
	root.add_child(c)
	screen = c
	RenderingServer.frame_post_draw.connect(func():
		if filming:
			c.get_texture().get_image().save_jpg("%s/%05d.jpg" % [folder, shot], .95)
			shot += 1)
	run()

func film(on: bool) -> void:
	filming = on
	if on:
		cuts.append([Engine.get_process_frames(), 0])
	else:
		cuts[-1][1] = Engine.get_process_frames()

func start(code: String, chapter: int) -> void:
	if g:
		g.queue_free()
		await wait(.1)
	DirAccess.remove_absolute(Learner.save_path)
	g = load("res://main.tscn").instantiate()
	screen.add_child(g)
	await process_frame
	finger = Control.new()
	finger.draw.connect(func():
		if down:
			finger.draw_circle(at, 40, Color(1, 1, 1, .35))
			finger.draw_arc(at, 40, 0, TAU, 40, Color(1, 1, 1, .8), 3, true))
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finger.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.ui.add_child(finger)
	process_frame.connect(finger.queue_redraw)
	g.play_chapter(code, chapter)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	g.radio_in = 999
	g.scares_on = false
	g.kills = 16
	for w in g.learner.words.slice(0, 40):
		g.learner.introduce(w.word)
	for h in g.heroes:
		h.queue_free()
	g.heroes.clear()
	g.toast.modulate.a = 0
	g.player.position = g.city.settle(Vector3(0, 0, 40))
	g.player.yaw = 0
	g.city.update_around(g.player.position, 1000)
	at = Vector2(170, screen.get_visible_rect().size.y - 130)
	await wait(1.2)

func fight(code: String, chapter: int, kind: String, word: String, off: Vector3) -> void:
	await start(code, chapter)
	var d := foe(kind, word, off)
	film(true)
	await wait(.7)
	await tap(g.sword_button)
	await wait(.8)
	await spell(d.entry.word)
	await wait(1.8)
	film(false)

func run() -> void:
	seed(4)
	var o = load("res://intro.tscn").instantiate()
	screen.add_child(o)
	await process_frame
	o.set_process_input(false)
	film(true)
	while not o.titled:
		await process_frame
	await wait(2.4)
	film(false)
	o.queue_free()
	seed(8)
	await start("ja", 3)
	var a := foe("imp", "ひつじ", Vector3(-1.6, 0, -21))
	var b := foe("bones", "き", Vector3(1.8, 0, -23))
	film(true)
	press(true)
	await move_to(at + Vector2(6, -80), 500)
	await wait(.7)
	press(false)
	await wait(.8)
	await tap(g.sword_button)
	await wait(.7)
	await spell(a.entry.word)
	await wait(.9)
	if is_instance_valid(b) and not b.dead:
		await spell(b.entry.word)
	await wait(1.7)
	await tap(g.book_button)
	await wait(2.3)
	film(false)
	await fight("ko", 0, "hound", "나무", Vector3(0, 0, -14))
	await fight("zht", 0, "witch", "朋友", Vector3(0, 0, -14))
	await fight("yue", 0, "titan", "未來", Vector3(0, 0, -18.5))
	DirAccess.remove_absolute(Learner.save_path)
	var f := FileAccess.open(folder + "/cuts.txt", FileAccess.WRITE)
	for c in cuts:
		f.store_line("%d %d" % c)
	f.close()
	quit()
