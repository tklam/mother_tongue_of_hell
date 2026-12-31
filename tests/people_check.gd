extends SceneTree
## The students and townspeople keep what Mazat gives them: expressions, eyes that move, and springs for hair and skirts.
## Run: godot --headless --path . --fixed-fps 60 -s tests/people_check.gd
const ALL := ["blink", "wink_l", "wink_r", "joy", "smile", "angry", "sad", "startled", "aa", "ih", "ou", "ee", "oh"]
const SKIRTS := ["Player", "Mage", "Rogue", "granny", "mother"]
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	run()

func run() -> void:
	seed(3)
	var mark := Node3D.new()
	root.add_child(mark)
	for who in Wardrobe.HEROES + Film.TOWN:
		var m: Node3D = Wardrobe.model(who) if who in Wardrobe.HEROES else Wardrobe.citizen(who)
		root.add_child(m)
		var has := {}
		for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			for s in ALL:
				if x.find_blend_shape_by_name(s) >= 0:
					has[s] = true
		var body: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		var sway := Sway.of(m)
		var roots: Array = range(sway.setting_count).map(func(i): return sway.get_root_bone_name(i)) if sway else []
		var hair := roots.filter(func(b): return "Hair" in b)
		var skirt := roots.filter(func(b): return "Skirt" in b)
		check(has.size() == ALL.size() and Gaze.of(m) != null and hair.size() > 0 and (skirt.size() == 6 if who in SKIRTS else true), "%s: %d expressions, moving eyes, %d springs in the hair, %d in the skirt" % [who, has.size(), hair.size(), skirt.size()])
		if who not in ["Rogue", "granny"]:
			m.free()
			continue
		var a: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		a.play("idle")
		var eye := body.find_bone("eye_l")
		# The springs and the eyes change the pose only while the skeleton is drawn, so that is when to look.
		var drawn := {}
		body.skeleton_updated.connect(func():
			drawn.eye = (body.get_bone_global_pose(body.find_bone("head")).basis.inverse() * body.get_bone_global_pose(eye).basis).get_euler()
			for b in hair:
				drawn[b] = body.get_bone_pose_rotation(body.find_bone(b)))
		var seen := []
		for x in [-3.0, 3.0]:
			mark.position = Vector3(x, 1.5, 3)
			Gaze.follow(m, mark)
			for i in 40:
				await process_frame
			seen.append(drawn.eye)
		check(rad_to_deg((seen[0] - seen[1]).length()) > 8, "%s's eyes follow something from right to left" % who)
		Face.show(m, "joy", 1, .5)
		for i in 20:
			await process_frame
		var glad: float = Face.of(m).now.joy
		for i in 60:
			await process_frame
		check(glad > .95 and Face.of(m).now.joy == 0, "is glad for a moment, and then calm again")
		Face.speak(m, 1.0)
		var most := 0.0
		for i in 90:
			await process_frame
			most = maxf(most, Face.of(m).now.aa)
		check(most > .3 and Face.of(m).now.aa < .05, "and opens the mouth only while speaking")
		var lock: String = hair[1]
		var still: Quaternion = drawn[lock]
		var swung := 0.0
		for i in 60:
			m.position.x += .05
			await process_frame
			swung = maxf(swung, rad_to_deg(drawn[lock].angle_to(still)))
		m.position += Vector3(80, 0, 40)            # as at the start of a chapter
		var flung := 0.0
		for i in 10:
			await process_frame
			flung = maxf(flung, rad_to_deg(drawn[lock].angle_to(still)))
		check(swung > .5 and swung < 60 and flung < 60, "the hair swings when walking (%.1f degrees) and is not flung about by a jump elsewhere (%.1f)" % [swung, flung])
		m.free()
	quit(1 if bad else 0)
