extends SceneTree
## Players' own models: good ones are used, bad ones are refused, and the original always comes back.
## With "-- <folder>", also takes every model in that folder.
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

## A plain box as a .glb, without any motion.
func box(height: float) -> PackedByteArray:
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = Vector3(height / 3, height, height / 3)
	m.position.y = height / 2
	n.add_child(m)
	for c in n.get_children():
		c.owner = n
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	doc.append_from_scene(n, state)
	n.free()
	return doc.generate_buffer(state)

func save(name: String, data: PackedByteArray) -> String:
	var path := "user://%s" % name
	FileAccess.open(path, FileAccess.WRITE).store_buffer(data)
	return path

func tall(who: String) -> float:
	var n := Wardrobe.model(who)
	var h := Wardrobe.reach(n).end.y
	n.free()
	return h

func _initialize() -> void:
	Learner.save_path = "user://models.json"
	load("res://scripts/main.gd").settings_path = "user://models.cfg"
	Wardrobe.folder = "user://models_test"
	run()

func run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		for who in Wardrobe.HEROES + Wardrobe.DEMONS:
			var path: String = args[0] + "/" + Wardrobe.file_of(who)
			if FileAccess.file_exists(path):
				var p := Wardrobe.read(path, who)
				var n: Node3D = p.instantiate() if p else Node3D.new()
				var o := Wardrobe.original(who)
				var gap := absf(Wardrobe.reach(n).end.y - Wardrobe.reach(o).end.y)
				var moves := n.find_children("*", "AnimationPlayer", true, false)
				var was := o.find_children("*", "AnimationPlayer", true, false)
				var same: bool = moves.is_empty() == was.is_empty() and (was.is_empty() or Array(was[0].get_animation_list()).all(func(a): return a == "RESET" or (moves[0].has_animation(a) and absf(moves[0].get_animation(a).length - was[0].get_animation(a).length) < .1)))
				check(p != null and gap < .1 and same, "%s made the trip from Blender (%.2f m off)" % [who, gap])
				n.free()
				o.free()
		quit(mini(bad, 1))
		return
	for who in Wardrobe.HEROES + Wardrobe.DEMONS:
		if Wardrobe.own(who):
			Wardrobe.drop(who)
	var normal := tall("Mage")
	check(normal > 1.4 and normal < 2.0, "Odile stands %.2f m" % normal)
	check(not Wardrobe.put(save("junk.glb", "not a model at all, sorry".to_utf8_buffer()), "Mage") and not Wardrobe.own("Mage"), "junk is refused")
	var cut := box(1.7)
	check(not Wardrobe.put(save("cut.glb", cut.slice(0, cut.size() / 2)), "Mage"), "half a file is refused")
	check(Wardrobe.put(save("box.glb", box(1.5)), "Mage") and absf(tall("Mage") - 1.5) < .05, "a box of 1.5 m stays 1.5 m")
	check(Wardrobe.put(save("big.glb", box(150)), "Mage") and absf(tall("Mage") - normal) < .05, "one of 150 m is brought down to size")
	for who in ["rogue", "brute", "Rogue"]:
		Wardrobe.put("user://box.glb", who)
	check(Wardrobe.path_of("Rogue").to_lower() != Wardrobe.path_of("rogue").to_lower(), "Yuna and the dead rogue keep separate files")
	# Motions under another program's kind of names.
	var rig := Node3D.new()
	var p := AnimationPlayer.new()
	var book := AnimationLibrary.new()
	for n in [["Armature|Idle_Loop", 3.0], ["Walk Cycle", 2.0]]:
		var a := Animation.new()
		a.length = n[1]
		book.add_animation(n[0], a)
	p.add_animation_library("", book)
	rig.add_child(p)
	Wardrobe.fill_moves(rig, Wardrobe.MOVES.demons, false)
	check(p.get_animation("walk").length == 2 and p.get_animation("idle").length == 3 and p.get_animation("death").length == 3, "motions are found by likely names, gaps filled with idle")
	rig.free()
	# In the game itself.
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.models_menu()
	check(g.menu_box.find_children("*", "Button", true, false).filter(func(b): return "★" in b.text).size() == 4, "the menu shows the four")
	g.play_chapter("ja", 3)
	g.explore()
	g.horde.clear()
	g.horde.crowd = -99
	var h := Hero.new()
	h.setup(g.teachings.heroes.filter(func(x): return x.id == "Mage")[0], g.teachings.lessons.ja[0], g.font)
	g.add_child(h)
	check(h.anim.is_playing() and h.anim.has_animation("talk"), "a hero without motions still stands")
	for k in ["rogue", "titan", "necromancer"]:
		var d := Demon.new()
		d.setup(k)
		g.add_child(d)
		d.lunge = 1
		for i in 20:
			await process_frame
		d.words_left = 1
		check(d.hurt(), k + " walks, strikes and falls")
	Wardrobe.drop("Mage")
	check(absf(tall("Mage") - normal) < .01, "and the original comes back")
	quit(mini(bad, 1))
