class_name City
extends Node3D
## Endless street grid in any theme. Every chunk is generated from its own coordinates, so walking
## back finds the same place. Also owns the map demons use to find their way, floors included.

const S := 6.0           # metres per KayKit city unit
const T := 2.0 * S       # tile size
const N := 4             # tiles per chunk side; the first row and column are roads
const RADIUS := 2
const WALL := 1          # collision layers: blocks sight and movement / movement only
const CLUTTER := 4
const SEAL := 16         # force fields: only the player is stopped

var body_query: PhysicsShapeQueryParameters3D
var chunks := {}
var spots := {}          # chunk -> places a word stone may lie
var towers := {}         # chunk -> Tower
var world_seed := 1
var theme_name := "downtown"
var theme: Dictionary = Themes.ALL.downtown
var plan := {}           # chunk -> floors: towers a chapter needs
var map := AStar3D.new()
var ids := {}            # chunk -> ids of its map points
var next_id := 1
var hills := 0.0         # height of the terrain; paved places are flat
var wide := FastNoiseLite.new()
var rough := FastNoiseLite.new()
var pads := {}           # chunk -> height of its tower's floor, INF if it has none
var lakes := {}          # chunk -> centres of 8 m squares that are under water, for the map
var blight := .15        # share of blocks the demons have taken over
var rot := {}            # chunks that are always infected: around the chapter's goal
var runes: Array = []    # stolen characters for the rune circles
var font: Font
var met := {}            # chunks the player has been near, for the map

signal chunk_added(c: Vector2i)
signal chunk_removed(c: Vector2i)

var blocks := {}                    # chunk -> the solid things in it, for finding free space
var making: Array = []              # those of the chunk being built
var gone: Array = []                # objects out of sight during a fight

func _ready() -> void:
	hills = theme.get("hills", 0.0)
	wide.seed = world_seed
	wide.frequency = .008
	wide.fractal_octaves = 2
	rough.seed = world_seed + 1
	rough.frequency = .03
	rough.fractal_octaves = 2
	var under := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	under.add_child(c)
	under.position.y = -30.0 if hills > 0 else 0.0
	add_child(under)

# ---------------------------------------------------------------- infection

## Blocks the demons hold grow arches, spires and worse.
func infected(c: Vector2i) -> bool:
	return rot.has(c) or theme_name == "hell" or (c != Vector2i.ZERO and (absi(hash([c.x, world_seed, c.y, 3])) % 1000) / 1000.0 < blight)

func corrupt(c: Vector2i, rng: RandomNumberGenerator, root: Node3D, clutter: StaticBody3D) -> void:
	if hills == 0:
		# A stain over streets that can't be recoloured.
		var stain := MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = Vector2(N * T, N * T)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(.28, .02, .04, .45)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		p.material = mat
		stain.mesh = p
		stain.position = Vector3(1.5 * T, .03, 1.5 * T)
		root.add_child(stain)
	# One arch over one of the two streets.
	var across := rng.randf() < .5
	var at := low(root, Vector3(1.5 * T, 0, 0) if across else Vector3(0, 0, 1.5 * T), 5)
	var arch := piece("kits/gothic/arch", at, PI / 2 if across else 0.0, root, 1)
	for s in [-5.7, 5.7]:
		solid(clutter, at + (Vector3(0, 0, s) if across else Vector3(s, 0, 0)), Vector3(1.5, 6, 1.5), 0, arch)
	for k in [1, 3]:
		for along_z in [false, true]:
			var side := -1.0          # the kerb without the street lamp
			var foot := low(root, (Vector3(side * 5.2, 0, k * T + 3) if along_z else Vector3(k * T + 3, 0, side * 5.2)))
			if wet(foot):
				continue
			var it: String = ["gargoyle", "candelabra", "tendrils", "gibbet"][rng.randi() % 4]
			# Look at the street.
			var ornament := piece("kits/gothic/" + it, foot, PI / 2 if along_z else 0.0, root, 1)
			solid(clutter, foot, Vector3(1.3, 3, 1.3) if it != "gibbet" else Vector3(.5, 4, .5), 0, ornament)
	if not has_tower(c):
		var middle := low(root, Vector3(2 * T, 0, 2 * T), 1.3)
		if not wet(middle):
			solid(clutter, middle, Vector3(2.7, 8, 2.7), 0, piece("kits/gothic/spire", middle, 0, root, 1))
	var glow := OmniLight3D.new()
	glow.light_color = Color(1, .2, .08)
	glow.light_energy = 3
	glow.omni_range = 16
	glow.position = at + Vector3(0, 5, 0)
	root.add_child(glow)
	if font and not runes.is_empty() and c != Vector2i.ZERO:
		rune_circle(rng, root, low(root, Vector3.ZERO) + Vector3.UP * .14)

func rune_circle(rng: RandomNumberGenerator, root: Node3D, at: Vector3) -> void:
	for r in [2.3, 3.7]:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = r - .07
		t.outer_radius = r + .07
		t.rings = 40
		t.ring_segments = 4
		t.material = Rift.glow(Color(1, .15, .05), 3)
		ring.mesh = t
		ring.position = at
		root.add_child(ring)
	for i in 12:
		var l := Label3D.new()
		l.text = runes[rng.randi() % runes.size()]
		l.font = font
		l.font_size = 110
		l.pixel_size = .009
		l.outline_size = 0
		l.modulate = Color(1, .3, .1)
		var a := TAU * i / 12
		l.position = at + Vector3(sin(a) * 3, .05, cos(a) * 3)
		l.rotation = Vector3(-PI / 2, a, 0)
		root.add_child(l)

# ---------------------------------------------------------------- terrain

func has_tower(c: Vector2i) -> bool:
	return plan.has(c) or (c != Vector2i.ZERO and (absi(hash([c.y, c.x, world_seed, 7])) % 1000) / 1000.0 < theme.towers)

## Rolling hills, gentle along the roads and rough between them.
func raw(x: float, z: float) -> float:
	var side := T * N
	var off := minf(absf(x - side * roundf(x / side)), absf(z - side * roundf(z / side)))
	var wild := smoothstep(5.0, 15.0, off)
	var h := wide.get_noise_2d(x, z) * hills * 1.7 + rough.get_noise_2d(x, z) * hills * 1.3 * wild
	if theme.has("water"):
		h = maxf(h, lerpf(theme.water[0] + .6, theme.water[0] - 2.5, wild))
	return h

func pad(c: Vector2i) -> float:
	if not pads.has(c):
		var m := chunk_corner(c) + Vector3(2 * T, 0, 2 * T)
		pads[c] = maxf(raw(m.x, m.z), theme.water[0] + .6 if theme.has("water") else -99.0) if has_tower(c) else INF
	return pads[c]

func ground(x: float, z: float) -> float:
	if hills == 0:
		return 0.0
	var h := raw(x, z)
	# Level the land under towers.
	var here := chunk_of(Vector3(x, 0, z))
	for c in [here, here + Vector2i.LEFT, here + Vector2i.UP, here + Vector2i(-1, -1)]:
		var level := pad(c)
		if level != INF:
			var m := chunk_corner(c) + Vector3(2 * T, 0, 2 * T)
			var away := maxf(absf(x - m.x), absf(z - m.z))
			if away < 26:
				h = lerpf(level, h, smoothstep(18.0, 26.0, away))
	return h

## The same point, standing on the terrain unless it is inside a building.
func settle(p: Vector3) -> Vector3:
	return p if tower_at(p) else Vector3(p.x, ground(p.x, p.z), p.z)

## Can someone at a simply walk up to someone at b, floors considered?
func level(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) < 1.5 or (hills > 0 and tower_at(a) == null and tower_at(b) == null)

func wet(p: Vector3) -> bool:
	return theme.has("water") and p.y < theme.water[0] - .05

func shape_land(root: Node3D, walls: StaticBody3D, c: Vector2i) -> void:
	var o := root.position
	const STEP := 2.0
	const CELLS := 24
	var sick := infected(c) and theme_name != "hell"
	var h := PackedFloat32Array()
	for i in CELLS + 1:
		for j in CELLS + 1:
			h.append(ground(o.x - T / 2 + i * STEP, o.z - T / 2 + j * STEP))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tints := PackedColorArray()
	for i in CELLS:
		for j in CELLS:
			var p: Array = []
			for k in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				p.append(Vector3(-T / 2 + (i + k[0]) * STEP, h[(i + k[0]) * (CELLS + 1) + j + k[1]], -T / 2 + (j + k[1]) * STEP))
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = p[tri[0]]
				var b: Vector3 = p[tri[1]]
				var d: Vector3 = p[tri[2]]
				var n := (d - a).cross(b - a).normalized()
				var road := minf(absf((a.x + b.x + d.x) / 3), absf((a.z + b.z + d.z) / 3)) < T * .4
				var tint: Color = theme.road if road else theme.ground
				if sick:
					tint = tint.lerp(Color(.2, .04, .06), .5)
				if n.y < .86:
					tint = tint.lerp(theme.road.darkened(.35), .6)
				tint = tint.lightened((absi(hash([i, j, tri[1], c])) % 100) * .0007)
				tint.a = 0.0 if road else 1.0        # which of the two patterns
				for v in [a, b, d]:
					verts.append(v)
					norms.append(n)
					tints.append(tint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Surface.land(theme_name))
	var m := MeshInstance3D.new()
	m.mesh = mesh
	root.add_child(m)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(verts)
	var s := CollisionShape3D.new()
	s.shape = shape
	walls.add_child(s)
	lakes[c] = []
	if theme.has("water"):
		for i in range(2, CELLS, 4):
			for j in range(2, CELLS, 4):
				if h[i * (CELLS + 1) + j] < theme.water[0]:
					lakes[c].append(o + Vector3(-T / 2 + i * STEP, 0, -T / 2 + j * STEP))
		plane(root, Vector3(1.5 * T, theme.water[0], 1.5 * T), Vector2(N * T, N * T), theme.water[1], 1.8 if theme.has("lava") else 0.0)

static func chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + T / 2) / (T * N)), floori((p.z + T / 2) / (T * N)))

static func tile_centre(t: Vector2i) -> Vector3:
	return Vector3(t.x * T, 0, t.y * T)

static func chunk_corner(c: Vector2i) -> Vector3:
	return Vector3(c.x, 0, c.y) * T * N

func tower_at(p: Vector3) -> Tower:
	var t: Tower = towers.get(chunk_of(p))
	if t:
		var l := p - t.global_position
		if absf(l.x) < Tower.HALF and absf(l.z) < Tower.HALF:
			return t
	return null

# ---------------------------------------------------------------- finding the way

static func road_id(t: Vector2i) -> int:
	return (1 << 40) + ((t.x + 32768) << 16) + t.y + 32768

## Points to walk through to get from a to b. Empty if there is no way.
## The guided player uses stairs and cannot pass a sealed street door.
func route(a: Vector3, b: Vector3, by_stairs := false) -> PackedVector3Array:
	if map.get_point_count() == 0:
		return PackedVector3Array()
	var shut: Array = []
	if by_stairs:
		var start_tower := tower_at(a)
		var end_tower := tower_at(b)
		if start_tower != end_tower and ((start_tower and not start_tower.bars.is_empty()) or (end_tower and not end_tower.bars.is_empty())):
			return PackedVector3Array()
		for t in towers.values():
			var blocked: Array = t.shaft_spots.duplicate()
			if not t.bars.is_empty():
				blocked.append_array(t.gates)
			for i in blocked:
				if map.has_point(t.first_id + i) and not map.is_point_disabled(t.first_id + i):
					shut.append(t.first_id + i)
	for i in shut:
		map.set_point_disabled(i)
	var way := map.get_point_path(near(a, by_stairs), near(b, by_stairs))
	for i in shut:
		map.set_point_disabled(i, false)
	return way

## Closest map point, strongly preferring the same floor.
func near(p: Vector3, walking := false) -> int:
	var t := tower_at(p)
	if t:
		var step := t.flight_end(p - t.global_position)
		if step >= 0:
			return t.first_id + step
	var best := map.get_closest_point(p)
	# Just outside a wall, the closest point can be in the room on its other side.
	# Approach from the street so the route goes through a real entrance.
	if walking and not t and tower_at(map.get_point_position(best)):
		var side := T * N
		var gap := INF
		for tile in [Vector2i(roundi(p.x / side) * N, roundi(p.z / T)), Vector2i(roundi(p.x / T), roundi(p.z / side) * N)]:
			var id := road_id(tile)
			if map.has_point(id):
				var d := p.distance_squared_to(map.get_point_position(id))
				if d < gap:
					gap = d
					best = id
		if gap < INF:
			return best
	if absf(map.get_point_position(best).y - p.y) < 1.5:
		return best
	return map.get_closest_point(p - Vector3.UP * 1.5)

func neighbours_of(p: Vector3) -> Array:
	return Array(map.get_point_connections(near(p))).map(func(i): return map.get_point_position(i))

func random_point(around: Vector3, low: float, high: float) -> Vector3:
	var all := map.get_point_ids()
	for attempt in 40:
		var p := map.get_point_position(all[randi() % all.size()])
		var d := p.distance_to(around)
		if d > low and d < high and not in_shaft(p):
			return p
	return Vector3.INF

func in_shaft(p: Vector3) -> bool:
	var t := tower_at(p)
	return t != null and Vector2(p.x - t.lift.global_position.x, p.z - t.lift.global_position.z).length() < 1

func add_point(c: Vector2i, id: int, at: Vector3, weight := 1.0) -> void:
	map.add_point(id, at, weight)
	ids[c].append(id)

# ---------------------------------------------------------------- streaming

func update_around(p: Vector3, budget: int) -> void:
	var here := chunk_of(p)
	met[here] = true
	for c in chunks.keys():
		if maxi(absi(c.x - here.x), absi(c.y - here.y)) > RADIUS + 1:
			chunk_removed.emit(c)
			for id in ids[c]:
				map.remove_point(id)
			chunks[c].queue_free()
			for d in [chunks, spots, towers, ids, lakes, blocks]:
				d.erase(c)
	for ring in RADIUS + 1:
		for x in range(-ring, ring + 1):
			for z in range(-ring, ring + 1):
				var c := here + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == ring and not chunks.has(c):
					build(c)
					budget -= 1
					if budget <= 0:
						return

func piece(model: String, at: Vector3, angle: float, parent: Node3D, size := S) -> Node3D:
	var n := Themes.make(model)
	parent.add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size) * n.transform.basis, at)
	return n

## `what` is the object seen there, if it may vanish when it stands between fighters.
func solid(body: StaticBody3D, at: Vector3, size: Vector3, angle := 0.0, what: Node3D = null) -> void:
	making.append({"turn": Transform3D(Basis(Vector3.UP, angle), body.get_parent().position + at).affine_inverse(), "half": size / 2,
		"wall": body.collision_layer == WALL, "what": what})
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	body.add_child(c)
	c.transform = Transform3D(Basis(Vector3.UP, angle), at + Vector3.UP * size.y / 2)

# ---------------------------------------------------------------- free space

## The solid things less than `room` metres from someone standing at p, outside the towers.
func touching(p: Vector3, room := .55) -> Array:
	var found: Array = []
	for x in range(-1, 2):
		for z in range(-1, 2):
			for b in blocks.get(chunk_of(p) + Vector2i(x, z), []):
				var l: Vector3 = b.turn * p
				if absf(l.x) < b.half.x + room and absf(l.z) < b.half.z + room and l.y < b.half.y * 2 and l.y > -2.0:
					found.append(b)
	return found

## Do the walls (or whatever `mask` says) leave room for a body at p? Works indoors too.
func has_room(p: Vector3, radius := .4, mask := WALL) -> bool:
	if body_query == null:
		body_query = PhysicsShapeQueryParameters3D.new()
		body_query.shape = CylinderShape3D.new()
		body_query.shape.height = 1.0
	body_query.shape.radius = radius
	body_query.collision_mask = mask
	body_query.transform.origin = p + Vector3.UP * 1.2
	return get_world_3d().direct_space_state.intersect_shape(body_query, 1).is_empty()

## The nearest place to p where nothing is in the way.
func clear(p: Vector3, room := .55) -> Vector3:
	var t := tower_at(p)
	if t:
		# Between the pieces of furniture and walls, the middle of a room is always free.
		var best := p
		var gap := INF
		for i in t.spots.size():
			var s: Vector3 = t.global_position + t.spots[i]
			if i not in t.shaft_spots and absf(s.y - p.y) < 1.5 and s.distance_to(p) < gap:
				gap = s.distance_to(p)
				best = s
		return best
	if touching(p, room).is_empty():
		return p
	for ring in range(1, 21):
		var turn := randf() * TAU
		for i in 12:
			var q := settle(p + Vector3(ring * .5, 0, 0).rotated(Vector3.UP, turn + TAU * i / 12))
			if tower_at(q) == null and not wet(q) and touching(q, room).is_empty():
				return q
	return p

## Objects that would hide a fight vanish until it is over.
func open_view(a: Vector3, b: Vector3) -> void:
	close_view()
	for c in blocks:
		for k in blocks[c]:
			if not is_instance_valid(k.what):
				continue
			var at: Vector3 = k.turn.affine_inverse().origin
			var near_by := Geometry3D.get_closest_point_to_segment(at, a, b)
			if Vector2(at.x - near_by.x, at.z - near_by.z).length() < (6.0 if k.what.is_in_group("cars") else 3.4 + maxf(k.half.x, k.half.z)):
				k.what.visible = false
				gone.append(k.what)

func close_view() -> void:
	for n in gone:
		if is_instance_valid(n):
			n.visible = true
	gone.clear()

## Is something that can be seen standing where p is?
func in_sight_way(p: Vector3) -> bool:
	return touching(p, .2).any(func(b): return not b.wall and (b.what == null or b.what.visible))

func body(root: Node3D, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	root.add_child(b)
	return b

func plane(root: Node3D, at: Vector3, size: Vector2, colour: Color, glow := 0.0) -> void:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 1
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = colour
		mat.emission_energy_multiplier = glow
	p.material = mat
	m.mesh = p
	m.position = at
	root.add_child(m)

func build(c: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c.x, c.y, world_seed])
	var root := Node3D.new()
	add_child(root)
	root.position = chunk_corner(c)
	var walls := body(root, WALL)
	var clutter := body(root, CLUTTER)
	var paved: bool = theme.roads == "city"
	making = []
	blocks[c] = making
	ids[c] = []
	spots[c] = [settle(root.position + Vector3(2 * T, 0, 0))]
	if not paved:
		shape_land(root, walls, c)
	var towered := has_tower(c)
	for i in N:
		for j in N:
			var at := Vector3(i * T, 0, j * T)
			if i == 0 or j == 0:
				var tile := c * N + Vector2i(i, j)
				add_point(c, road_id(tile), settle(root.position + at))
				for side in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					if map.has_point(road_id(tile + side)):
						map.connect_points(road_id(tile), road_id(tile + side))
				if i == 0 and j == 0:
					if paved:
						piece("city/road_junction", at + Vector3(0, -.1 * S, 0), 0, root)
				else:
					street(rng, root, clutter, at, i == 0, i if j == 0 else j, paved)
			elif not towered:
				lot(rng, root, walls, clutter, at, i, j, paved)
			elif paved:
				piece("city/base", at + Vector3(0, -.1 * S, 0), 0, root)
	if theme.has("trees"):
		plant(c, root, clutter, towered)
	if infected(c):
		corrupt(c, rng, root, clutter)
	if towered:
		raise_tower(c, rng, root)
	chunks[c] = root
	chunk_added.emit(c)

func raise_tower(c: Vector2i, rng: RandomNumberGenerator, root: Node3D) -> void:
	var t := Tower.new()
	root.add_child(t)
	t.position = Vector3(2 * T, 0 if hills == 0 else pad(c), 2 * T)
	t.build(rng, plan.get(c, rng.randi_range(2, 4)), theme)
	towers[c] = t
	if infected(c):
		for x in [-1, 1]:
			for z in [-1, 1]:
				piece("kits/gothic/gargoyle", Vector3(x * 15.2, t.floors * Tower.H + 1.0, z * 15.2), atan2(x, z), t, 1.1)
		for s in [-6.0, 6.0]:
			piece("kits/dungeon/banner_red", Vector3(s, 4.6, -Tower.HALF - .25), PI, t, 1.5)
			piece("kits/dungeon/banner_red", Vector3(-Tower.HALF - .25, 4.6, s), -PI / 2, t, 1.5)
	var first := next_id
	next_id += t.spots.size()
	t.first_id = first
	for i in t.spots.size():
		add_point(c, first + i, root.position + t.position + t.spots[i], 3.0 if i in t.shaft_spots else 1.0)
	for l in t.links:
		map.connect_points(first + l[0], first + l[1])
	var north := road_id(c * N + Vector2i(2, 0))
	var west := road_id(c * N + Vector2i(0, 2))
	for g in 4:
		map.connect_points(north if g < 2 else west, first + t.gates[g])
	for n in 2:
		var s := rng.randi() % t.spots.size()
		if s not in t.shaft_spots:
			spots[c].append(root.position + t.position + t.spots[s])

func street(rng: RandomNumberGenerator, root: Node3D, clutter: StaticBody3D, at: Vector3, along_z: bool, k: int, paved: bool) -> void:
	var side := Vector3.RIGHT if along_z else Vector3.BACK
	var fwd := Vector3.BACK if along_z else Vector3.RIGHT
	var s := 1.0 if (k % 2) else -1.0
	if paved:
		var model := "city/road_straight_crossing" if k != 2 and rng.randf() < .3 else "city/road_straight"
		piece(model, at + Vector3(0, -.1 * S, 0), PI / 2 if along_z else 0.0, root)
		var pole := piece("city/streetlight", at + side * s * S * .88, atan2(-side.z * s, side.x * s), root)
		solid(clutter, at + side * s * S * .88, Vector3(.3, 5, .3), 0, pole)
	elif k != 2:
		var foot := low(root, at + side * s * S * .85)
		var pole := piece(theme.lamp[0], foot, atan2(-side.z * s, side.x * s) + PI / 2, root, theme.lamp[1])
		solid(clutter, foot, Vector3(.5, 4, .5), 0, pole)
	if k != 2 and rng.randf() < theme.cars:
		var cs := -1.0 if rng.randf() < .5 else 1.0
		var spin := (0.0 if along_z else PI / 2) + (rng.randf_range(-.7, .7) if rng.randf() < .5 else 0.0)
		var p := at + side * cs * S * .33 + fwd * rng.randf_range(-2, 2)
		var car := piece("city/" + Themes.CARS[rng.randi() % Themes.CARS.size()], p, spin, root)
		car.add_to_group("cars")
		solid(clutter, p, Vector3(.42 * S, 2, .94 * S), spin, car)

## A spot in the chunk dropped onto the land; with a radius, onto the lowest land around it.
## Trees along the roads and on open land. They have their own dice, so nothing else moves.
func plant(c: Vector2i, root: Node3D, clutter: StaticBody3D, towered: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([c.x, c.y, world_seed, "trees"])
	for i in N:
		for j in N:
			var at := Vector3(i * T, 0, j * T)
			if i == 0 and j == 0:
				continue
			if i == 0 or j == 0:
				# Across from the lamp, and never before the door of a tower.
				if towered or has_tower(c + (Vector2i.LEFT if i == 0 else Vector2i.UP)):
					continue
				var side := Vector3.RIGHT if i == 0 else Vector3.BACK
				var fwd := Vector3.BACK if i == 0 else Vector3.RIGHT
				var s := -1.0 if ((i if j == 0 else j) % 2) else 1.0
				for k in [-.55, .55]:
					if rng.randf() < theme.row:
						grow(rng, root, clutter, at + side * s * S * .88 + fwd * S * k, .8)
			elif not towered and open_land(root, at):
				for n in rng.randi_range(theme.grove[0], theme.grove[1]):
					grow(rng, root, clutter, at + Vector3(rng.randf_range(-5.2, 5.2), 0, rng.randf_range(-5.2, 5.2)), 1.0)

## No house on this lot.
func open_land(root: Node3D, at: Vector3) -> bool:
	var p := root.position + at
	return making.all(func(b): return not b.wall or absf((b.turn * p).x) > b.half.x + 1 or absf((b.turn * p).z) > b.half.z + 1)

func grow(rng: RandomNumberGenerator, root: Node3D, clutter: StaticBody3D, at: Vector3, most: float) -> void:
	var it: Array = theme.trees[rng.randi() % theme.trees.size()]
	var size: float = it[1] * rng.randf_range(.75, 1.15) * most
	var spin := rng.randf() * TAU
	var p := low(root, at, .4)
	var here := root.position + p
	for b in making:
		var q: Vector3 = b.turn * here
		if absf(q.x) < b.half.x + 1.1 and absf(q.z) < b.half.z + 1.1:
			return                    # leaves room to walk between them
	if wet(here):
		return
	solid(clutter, p, Vector3(.6, 3, .6), 0, piece(it[0], p, spin, root, size))

func low(root: Node3D, at: Vector3, radius := 0.0) -> Vector3:
	var y := ground(root.position.x + at.x, root.position.z + at.z)
	if radius > 0 and hills > 0:
		for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			y = minf(y, ground(root.position.x + at.x + d.x * radius, root.position.z + at.z + d.y * radius))
	return Vector3(at.x, y, at.z)

func lot(rng: RandomNumberGenerator, root: Node3D, walls: StaticBody3D, clutter: StaticBody3D, at: Vector3, i: int, j: int, paved: bool) -> void:
	if paved:
		piece("city/base", at + Vector3(0, -.1 * S, 0), 0, root)
	if (i == 2 and j == 2) or theme.lots.is_empty() or rng.randf() < theme.empty:
		var count: Array = theme.get("count", [3, 6])
		for n in rng.randi_range(count[0], count[1]):
			var it: Array = theme.props[rng.randi() % theme.props.size()]
			var p := at + Vector3(rng.randf_range(-4.8, 4.8), 0, rng.randf_range(-4.8, 4.8))
			var spin := rng.randf() * TAU
			var box := Themes.size_of(it[0])
			p = low(root, p, minf(box.size.x, box.size.z) * it[1] * .35)
			if wet(p):
				continue
			var thing := piece(it[0], p, spin, root, it[1])
			var size: Vector3 = box.size * it[1]
			if size.y > .7:
				# Trees are solid at the trunk, not the crown.
				var tree: bool = "tree" in it[0] or "pine" in it[0]
				solid(clutter, p, Vector3(.7, 3, .7) if tree else size, 0.0 if tree else spin, thing)
		return
	var facing := 0.0               # models face +Z
	if j == 1: facing = PI
	elif j == N - 1: facing = 0.0
	elif i == 1: facing = -PI / 2
	else: facing = PI / 2
	var it: Array = theme.lots[rng.randi() % theme.lots.size()]
	var box := Themes.size_of(it[0])
	var city_model: bool = String(it[0]).begins_with("city/")
	at = low(root, at, minf(box.size.x, box.size.z) * it[1] * .45)
	piece(it[0], at + Vector3(0, -.1 * S if city_model else 0.0, 0), facing, root, it[1])
	var middle: Vector3 = box.get_center() * it[1]
	middle.y = 0
	solid(walls, at + Basis(Vector3.UP, facing) * middle, Vector3(box.size.x * it[1], maxf(box.size.y * it[1], 3), box.size.z * it[1]), facing)
