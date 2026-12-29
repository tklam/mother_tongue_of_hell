extends RefCounted
## Plays the game for the automated tests, using only moves a player has.
const Solver := preload("res://tests/solver.gd")
var trail: Array = []
var think := 0
var still := 0
var last := Vector3.ZERO

## Solves the nearest demon's word with legal drags, straight on the board, then lets go.
static func fight(g) -> bool:
	if g.foes.is_empty():
		return true
	var word: String = g.wanted()[0]
	for step in 12:
		var d: Array = Solver.next_drag(g.board, word)
		if d.is_empty():
			break
		if d[0] == -1:
			printerr("FAIL  tile missing for ", word)
			return false
		for q in range(1, d.size()):
			g.board.swap(d[q - 1], d[q])
			g.spend()
	g.on_release()
	return true

## Answers a round of questions, one in five wrongly, and returns the magic it gave.
static func revise(g) -> int:
	var was: int = g.mp
	g.pause()
	g.revise(g.explore)
	answer_round(g, g.menu_inner.get_child(0))
	g.explore()
	return g.mp - was

static func answer_round(g, r: Revision) -> void:
	for i in r.queue.size() - r.asked + 1:         # and no more: the last next() ends the round
		if not is_instance_valid(r) or g.menu_inner.get_child(0) != r:
			return
		var q: Array = r.queue[r.asked - 1]
		for w in q[1]:
			r.settle(w, randf() > .2, .5 if q[0] == "match" else 1.0)
		r.next()

static func target(g) -> Vector3:
	if g.race and g.race.running():
		return g.race.target()
	if g.recipient:
		return g.recipient.position
	if g.sealed():
		for p in g.pickups:
			if p.kind == "key":
				return p.position
	var things: Array = []
	match g.this_chapter().goal:
		"deliver": things = g.heroes.filter(func(h): return not h.met)
		"race": return g.player.position
		"words": things = g.stones.values().map(func(s): return s.node)
		"rift", "reach": return g.rift.position if g.rift else g.player.position
		_: things = g.horde.roamers
	var best: Vector3 = g.player.position
	var gap := INF
	for t in things:
		if t.position.distance_to(g.player.position) < gap:
			gap = t.position.distance_to(g.player.position)
			best = t.position
	return best

## One frame of steering along the map, by stairs.
func steer(g) -> void:
	var me: Vector3 = g.player.position
	for t in g.city.towers.values():
		for id in g.city.ids[City.chunk_of(t.global_position)]:
			var p: Vector3 = g.city.map.get_point_position(id)
			if g.city.in_shaft(p) and not g.city.map.is_point_disabled(id):
				g.city.map.set_point_disabled(id)
	think -= 1
	if think <= 0:
		think = 90
		still = still + 1 if me.distance_to(last) < 1 else 0
		last = me
		var goal := target(g)
		trail = Array(g.city.route(me, goal))
		if trail.size() > 1:
			var a := Vector2(trail[0].x, trail[0].z)
			var b := Vector2(trail[1].x, trail[1].z)
			if Vector2(me.x, me.z).distance_to(b) < a.distance_to(b) + .3:
				trail.pop_front()
		trail.append(goal)
	while trail.size() > 1 and Vector2(trail[0].x - me.x, trail[0].z - me.z).length() < .7:
		trail.pop_front()
	if trail.is_empty():
		return
	var to: Vector3 = trail[0] - me
	g.player.yaw = atan2(-to.x, -to.z) + (sin(think * .07) * 1.3 if still > 0 else 0.0)
	g.player.stick = Vector2(0, -1) if Vector2(to.x, to.z).length() > .3 else Vector2.ZERO
