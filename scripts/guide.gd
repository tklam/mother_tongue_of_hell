class_name Guide
extends RefCounted
## The guided path: walks the player to the next goal by streets and stairs, with short detours to
## whatever teaches something, and raises the board when there is a word to spell.
## One thumb is enough: it spells, looks around, and stops or starts the walk.

const DETOUR := 30.0               # metres; farther things are left alone
const LOOK := 5.0                  # how far along the path the eyes are
const READ := 2.0                  # seconds to look at the word on a stone
const SIGHT := 9.0                 # metres of the path checked for things in the way
const CELL := .5                   # metres between the steps tried when going around something
const CLIMB := 1.5                  # metres up or down per metre: steeper land is gone around, too
const TRIES := 900                 # steps tried at most
const SHARE := 25                  # of them in one frame, so that no frame takes long
const PACE := .8                   # of a free walk; full speed in a hurry

var game: Node
var walking := true
var trail: Array = []
var side_trip: Node3D              # what the detour is for
var passed := {}                   # things the player closed the board on, or that can't be reached
var replan := 0.0
var trip := 0.0                    # seconds spent on this detour
var bypass: Array = []             # the way around something, before the trail goes on
var quest := {}                    # the search for it, while it goes on
var peer := 0.0                    # seconds until the next look at the path ahead
var bound := Vector3.INF           # where the trail leads
var chosen: Node3D                 # the key, demon or stone being gone for, so as not to dither between two
var sign := ""                     # the kind of goal it was chosen for
var slow := 0.0                    # seconds of walking against something
var skirt := 0.0                   # seconds left of going around it
var side := 1.0
var bumps := 0                     # times in a row
var waited := 0.0                  # seconds held up by a demon that hunts but does not come
var refuge := Vector3.INF          # where to shake it off
var sight: Node3D                  # a word stone being read
var read := 0.0                    # seconds it has been in view
var stood := 0.0                   # seconds stopped for it
var facing := 0.0                  # seconds something to spell has been in front

func _init(g: Node) -> void:
	game = g

func reset() -> void:
	walking = true
	passed.clear()
	side_trip = null
	trail.clear()
	bypass.clear()
	quest = {}
	peer = 0
	replan = 0
	bound = Vector3.INF
	chosen = null
	slow = 0
	skirt = 0
	bumps = 0
	facing = 0
	sight = null
	waited = 0
	refuge = Vector3.INF

## A stone has just given its word: stop and look at it for a while. Not in a race.
func regard(stone: Node3D) -> void:
	if side_trip == stone:
		side_trip = null
	if chosen == stone:
		chosen = null
	trip = 0
	replan = 0
	bound = Vector3.INF
	sight = stone if game.race == null else null
	read = 0
	stood = 0

func pass_by(what: Node3D) -> void:
	if is_instance_valid(what):
		passed[what.get_instance_id()] = true
	side_trip = null
	bound = Vector3.INF
	replan = 0

## One frame while exploring. Afterwards player.lead is the way to go, or zero.
func step(dt: float) -> void:
	var me: Player = game.player
	me.lead = Vector3.ZERO
	var there: Array = game.in_reach().filter(func(d): return d.wary <= 0 and not passed.has(d.get_instance_id()))
	if not there.is_empty():
		# A moment to see what it is, then the board.
		facing += dt
		turn_to(there[0].position, dt)
		if facing > 1.1:
			facing = 0
			game.toggle_board()
		return
	facing = 0
	if not is_instance_valid(side_trip):
		if side_trip != null or trip > 0:
			replan = 0                # it was taken: on to the next at once
		side_trip = null
		trip = 0
	if not walking:
		sight = null
		return
	if sight != null:
		if is_instance_valid(sight):
			turn_to(sight.position, dt)
			var d := flat(sight.position - me.position)
			stood += dt
			# The two seconds count from when it is in front of the eyes.
			if absf(angle_difference(me.yaw, atan2(-d.x, -d.z))) < .3:
				read += dt
			if read < READ and stood < READ * 2:
				return
		sight = null
	replan -= dt
	if replan <= 0:
		plan()
	trip = trip + dt if side_trip != null else 0.0
	if trip > 25:
		pass_by(side_trip)
	while trail.size() > 1 and flat(trail[0] - me.position).length() < .8:
		trail.pop_front()
	if trail.is_empty():
		return
	look_ahead(dt)
	if trail.is_empty():
		return
	var next: Vector3 = trail[0] if bypass.is_empty() else bypass[0]
	var to := flat(next - me.position)
	if bypass.is_empty() and trail.size() == 1 and to.length() < (.3 if waited > 5 else near_enough()):
		turn_to(trail[0], dt)
		return
	var way := to.normalized()
	# Caught on something: around it, the other way if that fails.
	slow = slow + dt if skirt <= 0 and flat(me.velocity).length() < 1.2 else 0.0
	if slow > .5:
		slow = 0
		bumps += 1
		peer = 0
		if bumps > 1:                 # looking again was not enough: feel the way
			bypass.clear()
			skirt = .7 + .3 * mini(bumps, 4)
			side = -side
		if bumps > 6:
			bumps = 0
			bound = Vector3.INF       # a new plan
			if side_trip != null:
				pass_by(side_trip)
				return
	skirt -= dt
	if skirt > 0:
		way = way.rotated(Vector3.UP, side * (1.35 if bumps < 4 else 2.0))
	elif skirt < -5:
		bumps = 0
	var hurry: bool = game.race != null or game.clock_left != INF or game.horde.roamers.any(func(d): return d.hunting)
	me.lead = way * (1.0 if hurry else PACE)
	turn_to(ahead(), dt)

## Checks the next metres of the path, and finds a way around whatever stands on them.
func look_ahead(dt: float) -> void:
	var me: Vector3 = game.player.position
	while not bypass.is_empty() and flat(bypass[0] - me).length() < .35:
		bypass.pop_front()
	if not quest.is_empty():
		if search():
			if follow() and quest.i >= 0:
				trail = trail.slice(quest.i)
			quest = {}
			peer = .25
		return
	peer -= dt
	if peer > 0:
		return
	peer = .25
	if not bypass.is_empty():
		if free_way(me, bypass[0], .47):
			return
		bypass.clear()
	# Along the trail to the first thing in the way, and on to where it is free again.
	var from := me
	var gone := 0.0
	var blocked := false
	for i in trail.size():
		var to: Vector3 = trail[i]
		if game.city.tower_at(from) != null and absf(to.y - from.y) > 1:
			return                    # stairs are always free
		var gap := flat(to - from).length()
		for k in range(1, ceili(gap / CELL) + 1):
			var p := from.lerp(to, minf(1, k * CELL / gap))
			var free := room(p, .47 if not blocked else .6)
			if not free:
				blocked = true
			elif blocked:
				go_around(me, p, i)
				return
			elif gone + k * CELL > SIGHT:
				return
		gone += gap
		from = to
		if gone > SIGHT * 3:
			return
	# The end itself is taken: as near as one can get.
	if blocked and flat(trail[-1] - me).length() > maxf(near_enough(), 1.0):
		go_around(me, trail[-1], -1)

func on_ground(p: Vector3) -> Vector3:
	return p if game.city.tower_at(p) != null else game.city.settle(p)

func too_steep(a: Vector3, b: Vector3) -> bool:
	if game.city.hills <= 0:
		return false
	return absf(on_ground(a).y - on_ground(b).y) > CLIMB * flat(b - a).length()

func room(p: Vector3, width: float) -> bool:
	var q := on_ground(p)
	# Things half buried in a slope are too low for the first question, but not for the feet.
	if game.city.tower_at(q) == null and not game.city.touching(q, width).is_empty():
		return false
	return game.city.has_room(q, width, City.WALL | City.CLUTTER | City.SEAL)

func free_way(a: Vector3, b: Vector3, width: float) -> bool:
	var steps := ceili(flat(b - a).length() / .4)
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		if not room(p, width) or too_steep(a.lerp(b, float(i - 1) / steps), p):
			return false
	return true

## Starts looking for a way from a to b over free ground: A* on a grid that is only looked at where
## it is needed. `i` is the part of the trail that b lies on.
func go_around(a: Vector3, b: Vector3, i: int) -> void:
	var end := Vector2(b.x - a.x, b.z - a.z) / CELL
	quest = {"a": a, "end": end, "i": i, "cost": {Vector2i.ZERO: 0.0}, "back": {}, "open": {Vector2i.ZERO: end.length()}, "shut": {}, "free": {}, "best": Vector2i.ZERO}

## Some steps of the search. True when it is over.
func search() -> bool:
	var end: Vector2 = quest.end
	var cost: Dictionary = quest.cost
	var open: Dictionary = quest.open
	var shut: Dictionary = quest.shut
	var free: Dictionary = quest.free
	for turn in SHARE:
		if open.is_empty() or shut.size() >= TRIES:
			return true
		var c: Vector2i = open.keys()[0]
		for o in open:
			if open[o] < open[c]:
				c = o
		open.erase(c)
		shut[c] = true
		if Vector2(c).distance_to(end) < Vector2(quest.best).distance_to(end):
			quest.best = c
		if Vector2(quest.best).distance_to(end) < 1:
			return true
		for x in range(-1, 2):
			for z in range(-1, 2):
				var n := c + Vector2i(x, z)
				if shut.has(n):
					continue
				if not free.has(n):
					# Close to the start a tighter fit: the player may already be touching it.
					free[n] = room(at(quest.a, n), .55 if Vector2(n).length() > 2.5 else .46)
				if not free[n] or too_steep(at(quest.a, c), at(quest.a, n)):
					continue
				var far: float = cost[c] + Vector2(x, z).length()
				if far < cost.get(n, INF):
					cost[n] = far
					quest.back[n] = c
					open[n] = far + 1.1 * Vector2(n).distance_to(end)
	return false

## Turns what was found into `bypass`, straight where that is possible. If the end could not be
## reached it leads as near as possible, and the answer is false.
func follow() -> bool:
	var best: Vector2i = quest.best
	if best == Vector2i.ZERO:
		return false
	var steps: Array = [at(quest.a, best)]
	while quest.back.has(best) and quest.back[best] != Vector2i.ZERO:
		best = quest.back[best]
		steps.push_front(at(quest.a, best))
	var from: Vector3 = game.player.position
	while not steps.is_empty():
		var low := 0
		var high := steps.size()
		while high - low > 1:
			var i := (low + high) / 2
			if free_way(from, steps[i], .5):
				low = i
			else:
				high = i
		from = steps[low]
		bypass.append(from)
		steps = steps.slice(low + 1)
	return Vector2(quest.best).distance_to(quest.end) < 1

## Where a step of the grid is, on the floor of a building or on the land.
func at(a: Vector3, n: Vector2i) -> Vector3:
	return a + Vector3(n.x, 0, n.y) * CELL

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func near_enough() -> float:
	if side_trip is Broken:
		return 3.8
	return 2.8 if side_trip is Hero or (side_trip == null and game.compass.goal == "person") else .3

## A point some way along the path, so that the view turns early and gently at corners.
func ahead() -> Vector3:
	var from: Vector3 = game.player.position
	var left := LOOK
	for p in bypass + trail:
		var gap := flat(p - from).length()
		if gap > left:
			return from + flat(p - from) * left / gap
		left -= gap
		from = p
	return from

## The eyes follow, unless a finger is looking elsewhere.
func turn_to(p: Vector3, dt: float) -> void:
	var me: Player = game.player
	var d := flat(p - me.position)
	if d.length() < .3 or me.looked < 1.5:
		return
	me.yaw = lerp_angle(me.yaw, atan2(-d.x, -d.z), 1 - exp(-3.0 * dt))
	me.pitch = lerpf(me.pitch, 0, 1 - exp(-1.5 * dt))

func plan() -> void:
	replan = .5 if game.race != null else 1.0
	var me: Vector3 = game.player.position
	if side_trip == null or not worth(side_trip):
		side_trip = detour()
	var goal: Vector3 = side_trip.position if side_trip != null else main_goal()
	var way_out := unblock()
	if way_out != Vector3.INF:
		goal = way_out
	if goal == Vector3.INF:
		trail.clear()
		bound = Vector3.INF
		return
	# The plan stands while it leads there: planning anew on the stairs would turn back and forth.
	var moved := bound.distance_to(goal) if bound != Vector3.INF else INF
	if not trail.is_empty() and moved < (2.0 if trail.size() < 4 else 8.0):
		trail[-1] = goal
		return
	trail = path(me, goal)
	bypass.clear()
	quest = {}
	peer = 0
	bound = goal if not trail.is_empty() else Vector3.INF
	if side_trip != null and trail.is_empty():
		pass_by(side_trip)

## People don't talk while a demon hunts, and a demon that can't get here would hold everything up:
## go and face it, or if there is no way to it, far enough for it to give up.
func unblock() -> Vector3:
	var me: Vector3 = game.player.position
	var hunters: Array = game.horde.roamers.filter(func(d): return d.hunting)
	if hunters.is_empty() or game.race != null:
		waited = 0
		refuge = Vector3.INF
		return Vector3.INF
	var held_up: bool = flat(game.player.velocity).length() < .5 and game.player.lead == Vector3.ZERO
	if held_up or waited > 5:
		waited += replan
	else:
		waited = 0
	if waited <= 5:
		return Vector3.INF
	hunters.sort_custom(func(a, b): return a.position.distance_squared_to(me) < b.position.distance_squared_to(me))
	if waited < 25 and not path(me, hunters[0].position).is_empty():
		return hunters[0].position
	if refuge == Vector3.INF or me.distance_to(refuge) < 4:
		refuge = game.city.random_point(me, Demon.GIVE_UP + 8, Demon.GIVE_UP + 40)
	return refuge

## Where the compass points, but keeping to one key, demon or stone until it is dealt with.
## While staying on after the goal, any demon instead of the way out.
func main_goal() -> Vector3:
	if game.race != null:
		return game.compass.spot
	if is_instance_valid(chosen) and not chosen.is_queued_for_deletion() and sign == game.compass.goal and not (chosen is Demon and chosen.dead):
		return chosen.position
	chosen = null
	sign = game.compass.goal
	var spot: Vector3 = game.compass.spot
	if game.staying:
		spot = Vector3.INF
		for d in game.horde.roamers:
			if d.position.distance_to(game.player.position) < spot.distance_to(game.player.position):
				spot = d.position
	for n in game.pickups + game.horde.roamers + game.stones.values().map(func(s): return s.node):
		if is_instance_valid(n) and spot != Vector3.INF and n.position.distance_to(spot) < .5:
			chosen = n
	return spot

func path(from: Vector3, to: Vector3) -> Array:
	var way := Array(game.city.route(from, to, true))
	if way.is_empty():
		return [to] if from.distance_to(to) < 12 and game.city.tower_at(from) == game.city.tower_at(to) and game.city.level(from, to) and free_way(from, to, .47) else []
	# Not back to the map point just left behind.
	if way.size() > 1 and flat(from - way[1]).length() < flat(way[0] - way[1]).length() + .3 and game.city.level(from, way[0]) and free_way(from, way[1], .47):
		way.pop_front()
	way.append(to)
	return way

func worth(n: Node3D) -> bool:
	if passed.has(n.get_instance_id()) or n.is_queued_for_deletion():
		return false
	# Behind closed pink doors: get the keys first rather than pushing at the seal.
	var t: Tower = game.city.tower_at(n.position)
	if t != null and not t.bars.is_empty():
		return false
	if n is Broken:
		return not n.dead
	return not (n is Hero and n.met)

func detour() -> Node3D:
	if game.race != null or game.clock_left < 60:
		return null
	var me: Vector3 = game.player.position
	var best: Node3D = null
	var gap := DETOUR
	for n in game.heroes + game.broken.values() + game.pickups + game.stones.values().map(func(s): return s.node):
		if is_instance_valid(n) and worth(n) and me.distance_to(n.position) < gap and game.city.level(me, n.position):
			var way := path(me, n.position)
			var far := 0.0
			for i in way.size():
				far += way[i].distance_to(me if i == 0 else way[i - 1])
			if not way.is_empty() and far < DETOUR * 1.5:
				gap = me.distance_to(n.position)
				best = n
	return best
