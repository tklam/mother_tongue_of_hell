extends SceneTree
## Demons walk on the ground: the foot that carries them stays where it was put, and it touches
## the floor. godot --headless --path . --fixed-fps 60 -s tests/steps_check.gd
var bad := 0

func check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		bad += 1

## Where the soles are now: one point for each foot.
func soles(d: Demon) -> Array:
	var all := []
	if d.anim:
		var s: Skeleton3D = d.model.find_children("*", "Skeleton3D", true, false)[0]
		s.force_update_all_bone_transforms()
		for b in ["foot_l", "foot_r"]:
			all.append(s.global_transform * s.get_bone_global_pose(s.find_bone(b)).origin)
		return all
	for l in ["LegL", "LegR"] + (["ArmL", "ArmR"] if d.kind == "hound" else []):
		var n: MeshInstance3D = d.parts[l]
		var low := Vector3.INF
		for v in n.mesh.get_faces():
			var p: Vector3 = n.global_transform * v
			if p.y < low.y:
				low = p
		var box: AABB = n.mesh.get_aabb()
		var mid: Vector3 = n.global_transform * Vector3(box.get_center().x, box.position.y, box.get_center().z)
		all.append(Vector3(mid.x, low.y, mid.z))
	return all

func _initialize() -> void:
	for k in ["imp", "hound", "brute", "titan", "bones", "rogue", "witch", "knight", "necromancer"]:
		for v in [.4, .8, 1.8, float(Demon.KINDS[k].run)]:
			var d := Demon.new()
			root.add_child(d)
			d.setup(k)
			d.gait = 1.0 if v < 2 else 2.0
			await process_frame
			var rest := INF
			for p in soles(d):
				rest = minf(rest, p.y)
			if not d.anim:
				rest = 0
			var was := []
			var slip := 0.0
			var gap := 0.0
			var n := 0
			var on := 0
			for f in 600 if d.giant() and v < 1 else 150:      # whole strides: a giant's takes seconds
				d.position.z += v / 60.0
				await process_frame
				if f < 60:
					continue
				var now := soles(d)
				if not was.is_empty():
					var low := 0
					for i in now.size():
						if now[i].y < now[low].y:
							low = i
					if now[low].y - rest < .05 * d.height():      # nothing slides in mid-air
						slip += absf(now[low].z - was[low].z) * 60
						on += 1
					gap += absf(now[low].y - rest)
					n += 1
				was = now
			slip /= maxi(1, on) * v
			gap /= n * d.height()
			check(on > 0 and slip < .5 and gap < (.1 if d.anim and v > 2.6 else .02), "%s at %.1f m/s: slips %d%%, soles %.1f%% of its height off the ground" % [k, v, slip * 100, gap * 100])
			d.free()
	print("%d bad" % bad)
	quit(1 if bad else 0)
