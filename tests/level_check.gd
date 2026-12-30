extends SceneTree
## Easy, normal and hard: chosen in the menus, remembered, and felt.
## Run: godot --headless --path . --fixed-fps 60 -s tests/level_check.gd
var g
var bad := 0

func _initialize() -> void:
	Learner.save_path = "user://level_check.json"
	DirAccess.remove_absolute(Learner.save_path)
	load("res://scripts/main.gd").settings_path = "user://level_check.cfg"
	DirAccess.remove_absolute("user://level_check.cfg")
	run()

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func button(text: String) -> Button:
	for b in g.menu_box.find_children("*", "Button", true, false):
		if b.text.begins_with(text):
			return b
	return null

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	check(g.rule("name") == "normal", "normal to begin with")
	var harm := []
	var crowd := []
	var clock := []
	var mix := []
	for i in 3:
		g.level = i
		g.play_chapter("ja", 7)
		g.explore()
		crowd.append(g.horde.crowd)
		clock.append(roundi(g.clock_left))
		mix.append(g.difficulty())
		g.covered = ""
		var was: int = g.hp
		g.hit_player(10)
		harm.append(was - g.hp)
		g.kills = 99
		mix.append(g.difficulty())
	check(harm == [5, 10, 15], "blows %s" % [harm])
	check(crowd[1] == 9 and crowd[0] < 9 and crowd[2] > 9, "crowds %s" % [crowd])
	check(clock == [336, 240, 192], "clocks %s" % [clock])
	check(mix == [1, 5, 1, 6, 3, 8], "scrambling %s" % [mix])
	g.level = 1
	g.choose_mode("ja")
	button("Difficulty: normal").pressed.emit()
	await process_frame
	check(button("Difficulty: hard") != null, "changed on the language menu")
	g.play_chapter("ja", 0)
	g.explore()
	g.pause()
	button("Difficulty: hard").pressed.emit()
	await process_frame
	check(button("Difficulty: easy") != null and g.mode == 4, "and while paused")
	g.queue_free()
	await process_frame
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	check(g.rule("name") == "easy", "and remembered")
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://level_check.cfg")
	quit(1 if bad else 0)
