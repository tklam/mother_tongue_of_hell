class_name Horde
extends Node3D
## Keeps the world populated. The gate never stops generating, so demons keep climbing out of the
## ground out of sight, wander about, and hunt the player when they notice them.

const NEAR := 100.0              # demons further away than this are forgotten
const LADDER := ["imp", "hound", "bones", "imp", "gazer", "rogue", "witch", "wraith", "necromancer", "knight", "brute"]

signal fired(who: Demon)
signal trod(who: Demon)

var roamers: Array[Demon] = []
var city: City
var kinds: Array = []            # what this chapter sends; empty = by danger
var danger := 0.0
var crowd := 11
var wait := 0.0

func clear() -> void:
	for d in roamers:
		d.queue_free()
	roamers.clear()

## Nastier kinds unlock as danger grows.
func pick_kind() -> String:
	var pool: Array = LADDER.slice(0, clampi(int(2 + danger * 1.6), 2, LADDER.size())) if kinds.is_empty() else kinds
	# One necromancer at a time is plenty.
	if roamers.any(func(d): return d.kind == "necromancer"):
		pool = pool.filter(func(k): return k != "necromancer")
	return pool[randi() % pool.size()]

func spawn(kind: String, at: Vector3) -> Demon:
	var d := Demon.new()
	d.setup(kind)
	d.city = city
	add_child(d)
	d.position = at
	d.rotation.y = randf() * TAU
	d.rise()
	d.fired.connect(func(who): fired.emit(who))
	d.trod.connect(func(who): trod.emit(who))
	roamers.append(d)
	return d

func populate(player: Vector3, closest := 34.0) -> void:
	for d in roamers.duplicate():
		if d.quest == Vector3.INF and not d.sworn and (d.global_position.distance_to(player) > NEAR or d.lost > 6):
			roamers.erase(d)
			d.queue_free()
		elif d.sworn and d.lost > 6:
			# Guards are never forgotten: one that got stuck starts again near the player.
			var back := city.random_point(player, 10, 30)
			if back != Vector3.INF:
				d.position = city.settle(back) + Vector3.UP * .05
				d.velocity = Vector3.ZERO
				d.way.clear()
				d.lost = 0
	var limit := crowd + mini(int(danger), 4)
	if OS.has_feature("mobile"):
		limit = ceili(limit * .7)
	for attempt in 30:
		if roamers.size() >= limit:
			return
		var at := city.random_point(player, closest, 80)
		if at != Vector3.INF:
			var kind := pick_kind()
			# Now and then a bigger one that takes more words.
			if danger > 1 and randf() < minf(.04 + danger * .015, .18):
				kind += "+"
			# In the endless city a giant walks the streets sometimes, one at a time.
			if kinds.is_empty() and danger > 3 and randf() < .05 and city.tower_at(at) == null and not roamers.any(func(d): return d.giant()):
				kind = "titan"
			var place := city.settle(at + Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4)))
			spawn(kind, (place if city.tower_at(place) else city.clear(place)) + Vector3.UP * .05)

func sees(from: Vector3, player: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.7, player + Vector3.UP * 1.6, City.WALL)
	q.hit_from_inside = true      # nobody sees out of a wall
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Moves everyone. Returns the hunters that are close, on the same level and in plain sight.
func step(dt: float, player: Vector3, hold: float) -> Array:
	wait -= dt
	if wait <= 0:
		wait = .7
		populate(player)
	var close: Array = []
	for d in roamers:
		d.look_in -= dt
		var away := d.position.distance_to(player)
		if d.look_in <= 0:
			d.look_in = randf_range(.15, .3)
			d.seen = away < 48 and sees(d.position, player)
		d.roam(dt, player, hold)
		if d.quest != Vector3.INF:
			# Runners only fight when caught.
			if d.seen and away < 7 and hold == 0 and city.level(d.position, player):
				close.append(d)
		elif d.hunting and d.seen and away < 21 and city.level(d.position, player):
			close.append(d)
	close.sort_custom(func(a, b): return a.position.distance_squared_to(player) < b.position.distance_squared_to(player))
	return close
