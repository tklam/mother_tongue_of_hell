class_name Wardrobe
## Players' own models. A .glb in the game's "models" folder, named after a character, replaces
## that character. Made with mods/to_game.py or any other program (see mods/README.md).

const HEROES := ["Player", "Mage", "Rogue", "Barbarian", "Knight"]
const DEMONS := ["imp", "hound", "bones", "rogue", "wraith", "gazer", "witch", "knight", "brute", "titan", "boss"]
const LABELS := {"Player": "Akane (you)", "Mage": "Odile", "Rogue": "Yuna", "Barbarian": "Bram", "Knight": "Tomas",
	"bones": "Skeleton", "rogue": "Dead rogue", "knight": "Dead knight", "witch": "Witch, necromancer", "brute": "Brute", "titan": "Titan", "boss": "Legion"}
const MOVES := {"heroes": ["idle", "cheer", "talk", "walk"], "demons": ["idle", "walk", "run", "attack", "hit", "death"]}
const BIGGEST := 64 * 1024 * 1024  # bytes

static var folder := "user://models"
static var _made := {}             # name -> PackedScene, or null for a file that can't be used

static var _strides := {}          # name -> metres a second its walk and its run are made for
static var _strolls := {}          # name -> metres a second a student walks
static var _soles := {}            # mesh -> the lowest points of a leg

static func kind_of(who: String) -> String:
	return "heroes" if who in HEROES else "demons"

static func path_of(who: String) -> String:
	return folder + "/" + file_of(who)

## The two rogues and knights differ only by a capital, which Windows ignores.
static func file_of(who: String) -> String:
	return ("dead_%s.glb" if who in ["rogue", "knight"] else "%s.glb") % who

static func own(who: String) -> bool:
	return FileAccess.file_exists(path_of(who))

static func original(who: String) -> Node3D:
	return load("res://assets/%s/%s.glb" % [kind_of(who), who]).instantiate()

## The player's model if there is a good one, or else the game's.
static func model(who: String) -> Node3D:
	if not _made.has(who):
		_made[who] = read(path_of(who), who) if own(who) else null
	var made: Node3D = _made[who].instantiate() if _made[who] else original(who)
	if not _made[who]:
		if who in HEROES:
			Complexion.give(made)
		else:
			Surface.skins(who, made)
	Blink.teach(made)
	Face.teach(made)
	Gaze.teach(made)
	if not _made[who]:
		Sway.teach(made, who)
	return made

static func citizen(who: String) -> Node3D:
	var made: Node3D = load("res://assets/town/%s.glb" % who).instantiate()
	Complexion.give(made)
	Blink.teach(made)
	Face.teach(made)
	Gaze.teach(made)
	Sway.teach(made, who)
	return made

## How many metres a second a student's walk is made for (tools/gait.py): slower or faster, the feet would slide.
static func stroll(who: String) -> float:
	if _strolls.is_empty():
		_strolls = JSON.parse_string(FileAccess.get_file_as_string("res://data/walks.json"))
	return _strolls.get(who, 1.0)

static func forget(who: String) -> void:
	_made.erase(who)
	_strides.erase(who)

static func read(path: String, who: String) -> PackedScene:
	return build(FileAccess.get_file_as_bytes(path), who)

## Nothing in a .glb is ever run: it holds only shapes, pictures and motions.
static func build(data: PackedByteArray, who: String) -> PackedScene:
	if data.size() < 20 or data.size() > BIGGEST or data.slice(0, 4).get_string_from_ascii() != "glTF":
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(data, "", state) != OK:
		return null
	var made := doc.generate_scene(state)
	if made == null:
		return null
	if not made is Node3D or made.find_children("*", "MeshInstance3D", true, false).is_empty():
		made.free()
		return null
	for n in made.find_children("*", "Camera3D", true, false) + made.find_children("*", "Light3D", true, false):
		n.get_parent().remove_child(n)
		n.free()
	fill_moves(made, MOVES[kind_of(who)], who in HEROES)
	var top := Node3D.new()
	top.add_child(made)
	fit(made, who)
	for n in top.find_children("*", "", true, false):
		n.owner = top
	var p := PackedScene.new()
	var ok := p.pack(top) == OK
	top.free()
	return p if ok else null

## Finds each motion by its name or a likely one ("Armature|Walk"), and puts a calm one in a gap.
static func fill_moves(made: Node, wanted: Array, must: bool) -> void:
	var found := made.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		if not must:
			return            # the game moves such a demon as one piece
		var fresh := AnimationPlayer.new()
		fresh.add_animation_library("", AnimationLibrary.new())
		made.add_child(fresh)
		found = [fresh]
	var player: AnimationPlayer = found[0]
	var names := Array(player.get_animation_list()).filter(func(n): return n != "RESET")
	var book := player.get_animation_library("")
	var lent: Array = []               # motions it does not really have
	for w in wanted:
		if book.has_animation(w):
			continue
		var like := names.filter(func(n): return w in String(n).to_lower())
		if like.is_empty():
			lent.append(w)
			like = names.filter(func(n): return "idle" in String(n).to_lower())
		var a: Animation = player.get_animation(like[0]).duplicate() if not like.is_empty() else Animation.new()
		book.add_animation(w, a)
	player.set_meta("lent", lent)

## How high the model stands, at rest.
static func reach(n: Node3D) -> AABB:
	var all := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var from: Node = m
		var s := m.get_node_or_null(m.skeleton) as Skeleton3D
		if m.skin and s and m.skin.get_bind_count() > 0:
			var b: int = m.skin.get_bind_bone(0)
			if b < 0:
				b = s.find_bone(m.skin.get_bind_name(0))
			if b >= 0:
				t = s.get_bone_global_rest(b) * m.skin.get_bind_pose(0)
				from = s
		while from != n and from is Node3D:
			t = from.transform * t
			from = from.get_parent()
		var box: AABB = n.transform * t * m.mesh.get_aabb()
		all = box if first else all.merge(box)
		first = false
	return all

## A model far too big or small gets the size of the one it replaces.
static func fit(made: Node3D, who: String) -> void:
	var o := original(who)
	var want := reach(o).end.y
	o.free()
	var has := reach(made).end.y
	if has > .0001 and (has < want * .5 or has > want * 1.6):
		made.transform = made.transform.scaled(Vector3.ONE * (want / has))

## Copies a file in, if it is any good.
static func put(path: String, who: String) -> bool:
	var data := FileAccess.get_file_as_bytes(path)
	var made := build(data, who)
	if made == null:
		return false
	DirAccess.make_dir_recursive_absolute(folder)
	var f := FileAccess.open(path_of(who), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	_made[who] = made
	_strides.erase(who)
	return true

static func drop(who: String) -> void:
	DirAccess.remove_absolute(path_of(who))
	forget(who)

## The heel, toe and sides of a leg that is one stiff piece: its lowest points, seen from the hip.
static func sole(mesh: Mesh) -> Array:
	if not _soles.has(mesh):
		var all := mesh.get_faces()
		var low := INF
		for p in all:
			low = minf(low, p.y)
		var tall := mesh.get_aabb().size.y
		var ends := {}
		for p in all:
			if p.y < low + tall * .12:
				for d in 8:
					var way := Vector3(0, -cos((d - 3.5) * .2), sin((d - 3.5) * .2))
					if not ends.has(d) or p.dot(way) > ends[d].dot(way):
						ends[d] = p
		_soles[mesh] = [Vector3(0, low, 0)] + ends.values()
	return _soles[mesh]

## How fast the ground must pass under this model's walk and run, for its feet not to slide.
## Read from the feet themselves, so players' own models step right too.
static func strides(who: String, d: Demon) -> Array:
	if _strides.has(who):
		return _strides[who]
	var made := [1.25, 6.5]
	var bones := d.model.find_children("*", "Skeleton3D", true, false)
	if not bones.is_empty():
		var s: Skeleton3D = bones[0]
		var feet := Array(range(s.get_bone_count())).filter(func(b):
			var n := s.get_bone_name(b).to_lower()
			return "foot" in n and not "ik" in n)
		var lent: Array = d.anim.get_meta("lent", [])
		var now := d.anim.current_animation
		var at := d.anim.current_animation_position if now != "" else 0.0
		for i in 2:
			var clip: String = ["walk", "run"][i]
			var long: float = d.anim.get_animation(clip).length
			if clip in lent or long <= 0:
				continue
			d.anim.play(clip, 0)
			var path := feet.map(func(_b): return [])
			for t in 41:
				d.anim.seek(long * t / 40, true)
				s.force_update_all_bone_transforms()
				for f in feet.size():
					path[f].append(d.global_transform.affine_inverse() * s.global_transform * s.get_bone_global_pose(feet[f]).origin / d.big)
			var speeds := []
			for p in path:
				var low := INF
				var high := -INF
				for q in p:
					low = minf(low, q.y)
					high = maxf(high, q.y)
				for t in 40:
					if p[t].y < low + (high - low) * .2 and p[t + 1].z < p[t].z:
						speeds.append((p[t].z - p[t + 1].z) * 40 / long)
			speeds.sort()
			if not speeds.is_empty() and speeds[speeds.size() / 2] > .2:
				made[i] = speeds[speeds.size() / 2]
		if now != "":
			d.anim.play(now, 0)
			d.anim.seek(at, true)
		else:
			d.anim.stop()
	_strides[who] = made
	return made
