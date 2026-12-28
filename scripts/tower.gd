class_name Tower
extends Node3D
## A building you can walk into: rooms on every floor, a stairwell, an elevator and an open roof.
## 8 x 8 cells of 4 m. The stairwell is cells x 3-4, z 3-4; each flight turns back on the last.

const N := 8
const C := 4.0
const H := 4.4
const HALF := N * C / 2
const SHAFT := Vector2i(6, 6)

var floors := 3
var first_id := 0                    # of its points on the city map
var lift := Elevator.new()
var spots: Array[Vector3] = []       # walkable points, local
var links: Array = []                # [a, b] into spots
var gates: Array = []                # spots just inside the street doors: [north a, north b, west a, west b]
var shaft_spots: Array[int] = []
var index := {}                      # Vector3i(cell x, floor, cell z) -> spot
var solid := PackedVector3Array()
var verts := PackedVector3Array()
var norms := PackedVector3Array()
var tints := PackedColorArray()
var plans := {}                      # floor -> [[from, to, kind]] in local x, z, for the map
var bars: Array[StaticBody3D] = []   # force fields over the street doors while locked
var lit := {"v": PackedVector3Array(), "n": PackedVector3Array()}

static func cell(x: int, f: int, z: int) -> Vector3:
	return Vector3(-HALF + C * (x + .5), f * H, -HALF + C * (z + .5))

## For someone on the stairs (local position): the nearer end of their flight, else -1.
## Without this the closest point is often a room behind the stairwell wall.
func flight_end(l: Vector3) -> int:
	if absf(l.x) > C or absf(l.z) > C:
		return -1
	var col := 3 if l.x < 0 else 4
	for f in floors:
		if (f % 2 == 0) != (col == 3):
			continue
		var climbed := (l.z + C) / (2 * C) if col == 3 else (C - l.z) / (2 * C)
		if absf(f * H + climbed * H - l.y) < 1.4:
			var from := 2 if col == 3 else 5
			return index[Vector3i(col, f, from)] if climbed < .5 else index[Vector3i(col, f + 1, 7 - from)]
	return -1

static func in_core(x: int, z: int) -> bool:
	return x in [3, 4] and z in [3, 4]

func floor_of(y: float) -> int:
	return clampi(roundi((y - global_position.y) / H), 0, floors)

## Box from corner a to corner b.
func box(a: Vector3, b: Vector3, colour: Color, hard := true, glow := false) -> void:
	var p := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
		Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
	for q in [[4, 5, 6, 7, Vector3.UP], [3, 2, 1, 0, Vector3.DOWN], [0, 1, 5, 4, Vector3.FORWARD], [2, 3, 7, 6, Vector3.BACK], [3, 0, 4, 7, Vector3.LEFT], [1, 2, 6, 5, Vector3.RIGHT]]:
		for i in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = p[q[i]]
			if glow:
				lit.v.append(v)
				lit.n.append(q[4])
			else:
				verts.append(v)
				norms.append(q[4])
				tints.append(colour)
			if hard:
				solid.append(v)

## A wall on the low-x side (along_z) or low-z side of a cell. kind: wall, door, window, gate, rail
func wall(x: int, f: int, z: int, along_z: bool, kind: String, colour: Color) -> void:
	var o := Vector3(-HALF + C * x, f * H, -HALF + C * z)
	var w := .12
	var top := H - .3
	if not plans.has(f):
		plans[f] = []
	plans[f].append([Vector2(o.x, o.z), Vector2(o.x, o.z) + (Vector2(0, C) if along_z else Vector2(C, 0)), kind])
	var put := func(from: float, to: float, low: float, high: float, hard := true, glow := false):
		if along_z:
			box(o + Vector3(-w, low, from), o + Vector3(w, high, to), colour, hard, glow)
		else:
			box(o + Vector3(from, low, -w), o + Vector3(to, high, w), colour, hard, glow)
	match kind:
		"wall":
			put.call(0, C, 0, top)
		"rail":
			put.call(0, C, 0, 1.1)
		"door":
			put.call(0, 1.0, 0, top)
			put.call(3.0, C, 0, top)
			put.call(1.0, 3.0, 2.7, top)
		"gate":
			put.call(0, C, 3.3, top)
		"window":
			put.call(0, C, 0, 1.0)
			put.call(0, C, 2.9, top)
			put.call(0, .5, 1.0, 2.9)
			put.call(3.5, C, 1.0, 2.9)
			w = .04
			put.call(.5, 3.5, 1.0, 2.9, true, true)

func build(rng: RandomNumberGenerator, count: int, style: Dictionary) -> void:
	floors = count
	var paint: Color = style.wall
	var inner := paint.lerp(Color(.85, .78, .68), .6)
	for f in floors + 1:
		var roof := f == floors
		if f > 0:
			slab(f, paint.darkened(.35))
		else:
			box(Vector3(-HALF, -.02, -HALF), Vector3(HALF, .03, HALF), paint.darkened(.45), false)
		# Outside walls.
		for i in N:
			for side in 4:
				var x: int = [i, i, 0, N][side]
				var z: int = [0, N, i, i][side]
				var gate: bool = f == 0 and side in [0, 2] and i in [3, 4]
				wall(x, f, z, side >= 2, "rail" if roof else ("gate" if gate else "window"), paint)
		core(f, inner.darkened(.2), roof)
		if not roof:
			rooms(rng, f, inner)
			for x in range(0, N, 2):
				for z in range(0, N, 2):
					if not in_core(x, z) and Vector2i(x, z) != SHAFT:
						var c := cell(x, f, z) + Vector3(0, H - .36, 0)
						box(c - Vector3(.6, .04, .15), c + Vector3(.6, 0, .15), Color.WHITE, false, true)
		else:
			for x in N:
				for z in N:
					point(x, f, z)
			for x in N:
				for z in N:
					if x < N - 1: link(Vector3i(x, f, z), Vector3i(x + 1, f, z))
					if z < N - 1: link(Vector3i(x, f, z), Vector3i(x, f, z + 1))
		if f < floors:
			stairs(f, inner.lightened(.15))
	# Stairs join the cell before the flight to the cell after it, one floor up.
	for f in floors:
		var col := 3 if f % 2 == 0 else 4
		var from := 2 if f % 2 == 0 else 5
		link(Vector3i(col, f, from), Vector3i(col, f + 1, 7 - from))
	for f in floors + 1:
		var s := spots.size()
		spots.append(cell(SHAFT.x, f, SHAFT.y))
		shaft_spots.append(s)
		links.append([s, index[Vector3i(SHAFT.x - 1, f, SHAFT.y)]])
		if f > 0:
			links.append([shaft_spots[f - 1], s])
	gates = [index[Vector3i(3, 0, 0)], index[Vector3i(4, 0, 0)], index[Vector3i(0, 0, 3)], index[Vector3i(0, 0, 4)]]
	finish(style)
	lift.position = cell(SHAFT.x, 0, SHAFT.y)
	add_child(lift)
	lift.setup(floors + 1, H)

## Seals the street doors against the player. Demons don't care.
var sockets: Array[MeshInstance3D] = []

func lock(count := 1) -> void:
	for side in 2:
		var b := StaticBody3D.new()
		b.collision_layer = City.SEAL
		var size := Vector3(8, 3.3, .25) if side == 0 else Vector3(.25, 3.3, 8)
		var m := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		var mat := Rift.glow(Pickup.KEY, 1.2)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = .45
		mesh.material = mat
		m.mesh = mesh
		b.add_child(m)
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = size
		c.shape = s
		b.add_child(c)
		add_child(b)
		b.position = Vector3(0, 1.65, -HALF) if side == 0 else Vector3(-HALF, 1.65, 0)
		bars.append(b)
		for i in count:
			var gem := MeshInstance3D.new()
			var p := PrismMesh.new()
			p.size = Vector3(.8, 1.1, .3)
			p.material = Rift.glow(Color(.06, .04, .07), .1)
			gem.mesh = p
			b.add_child(gem)
			var off := (i - (count - 1) / 2.0) * 1.6
			gem.position = Vector3(off, .2, -.2) if side == 0 else Vector3(-.2, .2, off)
			gem.rotation.y = 0.0 if side == 0 else PI / 2
			gem.set_meta("n", i)
			sockets.append(gem)

## Lights the sockets of items already found.
func fill(found: int) -> void:
	for g in sockets:
		if is_instance_valid(g) and g.get_meta("n") < found:
			g.mesh.material = Rift.glow(Pickup.KEY, 5)

func unlock() -> void:
	for b in bars:
		b.collision_layer = 0
		var t := b.create_tween()
		t.tween_property(b, "scale:y", .01, .5)
		t.tween_callback(b.queue_free)
	bars.clear()
	sockets.clear()

func point(x: int, f: int, z: int) -> void:
	if in_core(x, z) or Vector2i(x, z) == SHAFT:
		return
	index[Vector3i(x, f, z)] = spots.size()
	spots.append(cell(x, f, z))

func link(a: Vector3i, b: Vector3i) -> void:
	if index.has(a) and index.has(b):
		links.append([index[a], index[b]])

func slab(f: int, colour: Color) -> void:
	var hole := 3 if (f - 1) % 2 == 0 else 4
	for x in N:
		for z in N:
			if (x == hole and z in [3, 4]) or Vector2i(x, z) == SHAFT:
				continue
			var o := Vector3(-HALF + C * x, f * H, -HALF + C * z)
			box(o - Vector3(0, .3, 0), o + Vector3(C, 0, C), colour if (x + z) % 2 else colour.lightened(.06))

## Walls round the stairwell and the lift shaft, open only where a flight starts or ends.
func core(f: int, colour: Color, roof: bool) -> void:
	for z in [3, 4]:
		for x in [3, 4, 5]:
			wall(x, f, z, true, "wall", colour)
	for col in [3, 4]:
		var open := -1
		var up := 3 if f % 2 == 0 else 4
		if (not roof and col == up) or (f > 0 and col != up):
			open = 3 if f % 2 == 0 else 5
		for z in [3, 5]:
			if z != open:
				wall(col, f, z, false, "wall", colour)
	wall(SHAFT.x + 1, f, SHAFT.y, true, "wall", colour)
	wall(SHAFT.x, f, SHAFT.y, false, "wall", colour)
	wall(SHAFT.x, f, SHAFT.y + 1, false, "wall", colour)

func stairs(f: int, colour: Color) -> void:
	var even := f % 2 == 0
	var x0 := -HALF + C * (3 if even else 4) + .12
	var x1 := x0 + C - .24
	var z0 := -C if even else C          # low end
	var way := 1.0 if even else -1.0
	var steps := 16
	for s in steps:
		var a := z0 + way * 2 * C * s / steps
		var b := z0 + way * 2 * C * (s + 1) / steps
		var y := f * H + H * (s + 1) / steps
		box(Vector3(x0, y - H / steps - .15, minf(a, b)), Vector3(x1, y, maxf(a, b)), colour if s % 2 else colour.darkened(.12), false)
	# Feet use a smooth ramp.
	var l0 := Vector3(x0, f * H, z0)
	var l1 := Vector3(x1, f * H, z0)
	var h0 := Vector3(x0, f * H + H, -z0)
	var h1 := Vector3(x1, f * H + H, -z0)
	solid.append_array([l0, l1, h1, l0, h1, h0])

## Random rooms: a spanning tree keeps every cell reachable, extra openings make loops.
func rooms(rng: RandomNumberGenerator, f: int, colour: Color) -> void:
	for x in N:
		for z in N:
			point(x, f, z)
	var edges: Array = []
	for x in N:
		for z in N:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var a := Vector3i(x, f, z)
				var b := Vector3i(x + d.x, f, z + d.y)
				if index.has(a) and index.has(b):
					edges.append([a, b, d.x == 1])
	for i in range(edges.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = edges[i]
		edges[i] = edges[j]
		edges[j] = t
	var group := {}
	for e in edges:
		for c in [e[0], e[1]]:
			if not group.has(c):
				group[c] = c
	var root := func(c):
		while group[c] != c:
			c = group[c]
		return c
	for e in edges:
		var a = root.call(e[0])
		var b = root.call(e[1])
		var roll := rng.randf()
		var kind := "open"
		if a != b:
			group[a] = b
			kind = "door" if roll < .4 else "open"
		elif roll < .6:
			kind = "wall"
		elif roll < .75:
			kind = "door"
		if kind != "wall":
			link(e[0], e[1])
		if kind != "open":
			wall(e[1].x, f, e[1].z, e[2], kind, colour)
	# Furniture stays in corners so the middle of every cell is free to walk.
	for s in range(spots.size()):
		if absf(spots[s].y - f * H) < .1 and rng.randf() < .28:
			var it: Array = Themes.FURNITURE[rng.randi() % Themes.FURNITURE.size()]
			var m := Themes.make(it[0])
			add_child(m)
			m.scale = Vector3.ONE * it[1]
			m.position = spots[s] + Vector3(1.25 * (1 if rng.randf() < .5 else -1), .03, 1.25 * (1 if rng.randf() < .5 else -1))
			m.rotation.y = rng.randi_range(0, 3) * PI / 2

func finish(style: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = tints
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Surface.tower())
	arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = lit.v
	arrays[Mesh.ARRAY_NORMAL] = lit.n
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(1, Rift.glow(style.window, .9))
	var m := MeshInstance3D.new()
	m.mesh = mesh
	add_child(m)
	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(solid)
	c.shape = shape
	body.add_child(c)
	add_child(body)
	verts.clear()
	norms.clear()
	tints.clear()
	solid.clear()
	lit.clear()
