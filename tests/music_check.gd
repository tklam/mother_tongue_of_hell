extends SceneTree
## One piece of music at a time, the right one: by place when walking, in turn when fighting, its own for giants.
## Run: godot --headless --path . --fixed-fps 60 -s tests/music_check.gd
var g: Node
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func heard() -> Array:
	return g.music.keys().filter(func(s): return g.music[s].playing and g.music[s].volume_db > -40)
func seconds(n: float) -> void:
	for i in int(n * 60): await physics_frame
func meet(kind: String) -> void:
	var d: Demon = g.horde.spawn(kind, g.city.settle(g.player.position + Vector3(0, 0, -12)))
	d.rising = 0
	g.begin_fight([d])
func part() -> void:
	g.explore()
	g.clear_foes()
	g.horde.clear()
func _initialize() -> void:
	Learner.save_path = "user://music.json"
	load("res://scripts/main.gd").settings_path = "user://music.cfg"
	DirAccess.remove_absolute("user://music.cfg")     # an earlier run left the music off
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await seconds(1)
	check(heard() == ["explore"], "the menu has its own")
	check(g.music.values().all(func(p): return p.stream.loop and p.stream.get_length() > 30), "every piece loops")
	var places := {}
	for n in 23:
		if places.size() == 9: break
		g.play_chapter("ja", n)
		g.explore()
		g.horde.crowd = -99
		g.horde.clear()
		if places.has(g.city.theme_name): continue
		await seconds(3)
		places[g.city.theme_name] = heard()
	check(places.size() == 9 and places.keys().all(func(t): return places[t] == [g.WALKS.get(t, "explore")]), "every place has its music: %s" % places)
	var songs := []
	for i in 4:
		meet("bones")
		await seconds(2)
		songs += heard()
		part()
		await seconds(3)
	check(songs.size() == 4 and songs[0] != songs[1] and songs[1] != songs[2] and songs[0] != songs[2] and songs[3] == songs[0], "fights take turns: %s" % [songs])
	var giant := ""
	for k in Demon.KINDS:
		if Demon.KINDS[k].has("size"): giant = k
	meet(giant)
	await seconds(2)
	check(heard() == ["titan"], "a giant (%s) has its own" % giant)
	g.toggle_music(0)
	await seconds(3)
	check(heard().is_empty(), "off means off")
	quit(1 if bad else 0)
