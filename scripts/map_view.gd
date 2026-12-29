class_name MapView
extends Control
## The map: a small one in the corner, or the whole screen. Shows streets you have been near and,
## inside a building, one floor at a time. Every kind of marker has its own shape as well as colour.
## Things on another floor are faded, with an arrow and how many floors up or down they are.

signal tapped

const TINT := {"goal": Color(.3, 1, .5), "danger": Color(1, .45, .15), "stone": Color(.4, .75, 1), "hero": Color(.6, 1, .6),
	"chest": Color(1, .8, .3), "key": Color(1, .55, .95), "demon": Color(1, .3, .2), "exit": Color(1, 1, 1), "broken": Color(.75, .55, 1), "person": Color(.8, .8, .85),
	"stairs": Color(.6, .75, 1), "lift": Color(.95, .8, .35), "flag": Color(1, .9, .4), "rival": Color(1, .4, .2)}
const LEGEND := [["you", "you"], ["goal", "goal"], ["stone", "word stone"], ["hero", "survivor"], ["chest", "chest"], ["key", "key item"],
	["person", "turned to stone"], ["broken", "lost its name"], ["exit", "way out"], ["stairs", "stairs"], ["lift", "lift"], ["demon", "demon"]]
const MINI := [.45, .7, 1.0, 1.5, 2.2]

var game: Node
var full := false
var glide := Vector2.ZERO        # full map dragged by the finger, metres
var zoom := 1.0
var near := 2                    # step of MINI
var shelf := -1                  # floor being looked at on the full map, -1 = the player's
var fingers := {}                # touch index -> position
var buttons := {}                # name -> Rect2, drawn on the full map

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP

func open() -> void:
	full = true
	glide = Vector2.ZERO
	zoom = 1
	shelf = -1
	fingers.clear()

func scale_by(k: float) -> void:
	if full:
		zoom = clampf(zoom * k, .3, 5)
	else:
		near = clampi(near + (1 if k > 1 else -1), 0, MINI.size() - 1)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			fingers[e.index] = e.position
		else:
			fingers.erase(e.index)
	elif e is InputEventScreenDrag and fingers.has(e.index):
		if full and fingers.size() == 2:
			var other: Vector2 = fingers[fingers.keys().filter(func(i): return i != e.index)[0]]
			var was: float = other.distance_to(fingers[e.index])
			if was > 10:
				scale_by(other.distance_to(e.position) / was)
		fingers[e.index] = e.position
	elif e is InputEventMagnifyGesture:
		scale_by(e.factor)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			scale_by(1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scale_by(1 / 1.15)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if not full:
				tapped.emit()
				return
			for b in buttons:
				if buttons[b].has_point(e.position):
					press(b)
	elif e is InputEventMouseMotion and full and fingers.size() < 2 and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		glide -= e.relative / pixels()

func press(b: String) -> void:
	match b:
		"+": scale_by(1.35)
		"−": scale_by(1 / 1.35)
		_: shelf = int(b)

func pixels() -> float:
	var inside: bool = game.city.tower_at(game.player.position) != null
	if full:
		return 4.0 * zoom * (2.2 if inside else 1.0)
	return minf(size.x, size.y) / 110.0 * MINI[near] * (2.4 if inside else 1.0)

func middle() -> Vector3:
	var m: Vector3 = game.player.position
	return m + Vector3(glide.x, 0, glide.y) if full else m

func at(p: Vector3) -> Vector2:
	var m := middle()
	return size / 2 + Vector2(p.x - m.x, p.z - m.z) * pixels()

func block(corner: Vector3, side: float, colour: Color) -> void:
	draw_rect(Rect2(at(corner), Vector2.ONE * side * pixels()), colour)

## The building shown room by room: the player's, or on the full map the one in the middle.
func opened() -> Tower:
	var mine: Tower = game.city.tower_at(game.player.position)
	if full and glide.length() > 14:
		var t: Tower = game.city.tower_at(middle())
		return t if t else null
	return mine

func level_of(t: Tower) -> int:
	if full and shelf >= 0:
		return mini(shelf, t.floors)
	return t.floor_of(game.player.position.y + .5) if t == game.city.tower_at(game.player.position) else 0

static func level_name(t: Tower, f: int) -> String:
	return "RF" if f == t.floors else "%dF" % (f + 1)

func _draw() -> void:
	if size.x < 60 or size.y < 60:
		return                        # not laid out yet
	var city: City = game.city
	var me: Vector3 = game.player.position
	var k := pixels()
	draw_rect(Rect2(Vector2.ZERO, size), Color(.04, .03, .05, .94 if full else .72))
	var known := {}
	for c in city.met:
		for x in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				known[c + Vector2i(x, z)] = true
	var land: Color = Color(.3, .27, .33) if city.hills == 0 else city.theme.ground.lerp(Color(.35, .35, .35), .45)
	for c in known:
		var o := City.chunk_corner(c)
		if not Rect2(Vector2.ZERO, size).grow(50 * k).has_point(at(o)):
			continue
		block(o - Vector3(6, 0, 6), 48.2, Color(.5, .46, .44))
		block(o + Vector3(6, 0, 6), 36, land.darkened(.35))
		for w in city.lakes.get(c, []):
			block(w - Vector3(4, 0, 4), 8.2, city.theme.water[1].darkened(.2))
		if city.infected(c):
			# Hatched as well as red.
			var r := Rect2(at(o - Vector3(6, 0, 6)), Vector2.ONE * 48.2 * k)
			draw_rect(r, Color(.8, .05, .05, .22))
			for i in range(1, 12):
				var s := r.size.x * i / 6.0
				draw_line(r.position + Vector2(minf(s, r.size.x), maxf(0, s - r.size.x)), r.position + Vector2(maxf(0, s - r.size.x), minf(s, r.size.x)), Color(.9, .2, .15, .35), 1.5)
		if city.has_tower(c):
			block(o + Vector3(8, 0, 8), 32, Color(.62, .56, .42))
	var here := opened()
	var level := level_of(here) if here else 0
	if here:
		plan(here, level, k)
	# What lies inside other buildings is summed up in one badge each.
	var held := {}
	for it in things():
		if not it[2] and not known.has(City.chunk_of(it[1])):
			continue
		var t: Tower = city.tower_at(it[1])
		if t and t != here:
			if not held.has(t):
				held[t] = {}
			var tag := [it[0], t.floor_of(it[1].y + .3)]
			held[t][tag] = held[t].get(tag, 0) + 1
			if is_next(it[1]):
				shimmer(at(t.global_position), TINT.get(it[0], Color.WHITE), 1.7)
			if it[2]:
				edge(it, t, 0)
		elif t:
			mark(it[0], it[1], it[2], t.floor_of(it[1].y + .3) - level)
		else:
			mark(it[0], it[1], it[2], 0)
	for t in held:
		badge(t, held[t])
	for t in city.towers.values():
		if t != here and k > .9 and known.has(City.chunk_of(t.global_position)):
			for d in doors(t):
				mark("exit", d, false, 0)
	if here:
		ways(here, level)
	# The player: an arrow pointing where they look, faded when another floor is shown.
	var turn := Transform2D(-game.player.yaw, at(me))
	var same: bool = here == null or here != city.tower_at(me) or level == here.floor_of(me.y + .5)
	draw_colored_polygon(turn * PackedVector2Array([Vector2(0, -12), Vector2(8, 9), Vector2(0, 4), Vector2(-8, 9)]), Color(0, 0, 0, .8 if same else .3))
	draw_colored_polygon(turn * PackedVector2Array([Vector2(0, -9), Vector2(6, 7), Vector2(0, 3), Vector2(-6, 7)]), Color(1, 1, 1, 1 if same else .4))
	if here and not full:
		text(Vector2(8, 22), level_name(here, level), 18)
	buttons.clear()
	if full:
		controls(here, level)
		legend()
	draw_rect(Rect2(Vector2.ZERO, size), Color(.8, .25, .08), false, 3)

## Everything worth marking: [kind, place, matters enough to stick to the map's edge].
func things() -> Array:
	var out := []
	for s in game.stones.values():
		out.append(["stone", s.node.position, false])
	for b in game.broken.values():
		if is_instance_valid(b) and not b.dead:
			out.append(["person" if b is Petrified else "broken", b.position, false])
	for h in game.heroes:
		out.append(["hero", h.position, false])
	for p in game.pickups:
		out.append([p.kind, p.position, p.kind == "key"])
	if game.wears("radar"):
		for d in game.horde.roamers:
			out.append(["demon", d.position, false])
	if game.recipient:
		out.append(["goal", game.recipient.position, true])
	if game.race and game.race.running():
		if game.race.home:
			out.append(["goal", game.race.home.position, true])
		if is_instance_valid(game.race.runner):
			out.append(["rival", game.race.runner.position, true])
		out.append(["flag", game.race.target(), true])
	if game.rift:
		out.append(["danger" if game.this_chapter().goal == "rift" else "goal", game.rift.position, true])
	return out

static func doors(t: Tower) -> Array:
	return [t.global_position + Vector3(0, 0, -Tower.HALF), t.global_position + Vector3(-Tower.HALF, 0, 0)]

## Where the flight up from floor f starts, and where it arrives on the floor above.
static func flight(f: int) -> Array:
	return [Tower.cell(3, f, 2), Tower.cell(3, f + 1, 5)] if f % 2 == 0 else [Tower.cell(4, f, 5), Tower.cell(4, f + 1, 2)]

## How to leave this floor: the street doors on the ground floor, otherwise the stairs down and the lift.
func ways(t: Tower, f: int) -> void:
	var o := t.global_position
	if f == 0:
		var d := doors(t)
		d.sort_custom(func(a, b): return at(a).distance_to(size / 2) < at(b).distance_to(size / 2))
		mark("exit", d[0], true, 0)
		mark("exit", d[1], false, 0)
	else:
		var down: Vector3 = o + flight(f - 1)[1]
		mark("stairs", down, true, 0, "▼")
	if f < t.floors:
		mark("stairs", o + flight(f)[0], false, 0, "▲")
	mark("lift", o + Tower.cell(Tower.SHAFT.x, f, Tower.SHAFT.y), false, 0)

func radius() -> float:
	return 11.0 if full else 7.5

## A marker. `floors` is how far above (or below) the floor being shown it is.
func mark(kind: String, p: Vector3, important: bool, floors: int, note := "") -> void:
	var q := at(p)
	var room := Rect2(Vector2.ZERO, size).grow(-radius() - 4)
	if full:
		room.size.y -= legend_height()
	if not room.has_point(q):
		if not important:
			return
		q = q.clamp(room.position, room.end)
	if is_next(p):
		shimmer(q, TINT.get(kind, Color.WHITE))
		shape(self, kind, q, radius() * (1.2 + .15 * sin(clock() * 5)), 1.0)
		glint(q, radius() * 1.2)
	else:
		shape(self, kind, q, radius(), .45 if floors != 0 else 1.0)
	if floors != 0:
		note = "%s%d" % ["▲" if floors > 0 else "▼", absi(floors)]
	if note != "":
		if kind == "stairs":
			text(q + Vector2(-radius() * .7, -radius() * 1.15), note, 17 if full else 14)
			return
		text(q + Vector2(radius() * .9 if q.x < size.x - 40 else -radius() * .9 - 24, 6), note, 17 if full else 14)

## The place to go next, which the compass points to as well.
func is_next(p: Vector3) -> bool:
	return game.compass.spot.is_finite() and p.distance_squared_to(game.compass.spot) < .3

static func clock() -> float:
	return Time.get_ticks_msec() / 1000.0

## Rings of light spreading from it, over a soft glow.
func shimmer(q: Vector2, tint: Color, wide := 1.0) -> void:
	var r := radius() * wide
	for i in 4:
		draw_circle(q, r * (2.1 - i * .3), Color(tint, .10 + .04 * sin(clock() * 5)))
	for i in 2:
		var t := fmod(clock() * .7 + i * .5, 1.0)
		draw_arc(q, r * (1.0 + 2.0 * t), 0, TAU, 28, Color(tint.lightened(.3), (1 - t) * .9), 2.5 if full else 2.0, true)

## A sparkle that runs round its points.
func glint(q: Vector2, r: float) -> void:
	var t := clock()
	var p := q + Vector2.UP.rotated(TAU / 5 * int(t * 2.5)) * r
	var s := r * .75 * sin(PI * fmod(t * 2.5, 1.0))
	for way in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(p - way * s, p + way * s, Color(1, 1, 1, .95), 2, true)

func edge(it: Array, _t: Tower, _f: int) -> void:
	if not Rect2(Vector2.ZERO, size).grow(-radius() - 4).has_point(at(it[1])):
		mark(it[0], it[1], true, 0)

## On a building seen from outside: what is in it, how many, and on which floor.
func badge(t: Tower, sums: Dictionary) -> void:
	var q := at(t.global_position)
	var line := 24.0 if full else 17.0
	if not Rect2(Vector2.ZERO, size).grow(20).has_point(q) or 32 * pixels() < 26:
		return
	var rows := sums.keys()
	rows.sort_custom(func(a, b): return a[1] > b[1])
	rows = rows.slice(0, clampi(int(32 * pixels() / line), 1, 6))
	var y := q.y - line * (rows.size() - 1) / 2
	for r in rows:
		shape(self, r[0], Vector2(q.x - line * .85, y), radius() * .85, 1)
		var n: int = sums[r]
		text(Vector2(q.x - line * .3, y + line * .3), ("×%d " % n if n > 1 else "") + level_name(t, r[1]), 18 if full else 13)
		y += line

func text(p: Vector2, s: String, px: int) -> void:
	draw_string_outline(game.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, .9))
	draw_string(game.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, .95, .88))

## One shape per kind, so the map can be read without telling colours apart.
static func shape(on: Control, kind: String, q: Vector2, r: float, strength: float) -> void:
	var tint: Color = Color(TINT.get(kind, Color.WHITE), strength)
	var dark := Color(0, 0, 0, .85 * strength)
	var pts := PackedVector2Array()
	match kind:
		"goal", "danger":
			for i in 10:
				pts.append(Vector2.UP.rotated(TAU * i / 10) * (1.25 if i % 2 == 0 else .55))
			if kind == "danger":
				# A burst with more points than the goal's star.
				pts.clear()
				for i in 16:
					pts.append(Vector2.UP.rotated(TAU * i / 16) * (1.25 if i % 2 == 0 else .75))
		"stone": pts = [Vector2(0, -1.1), Vector2(.75, 0), Vector2(0, 1.1), Vector2(-.75, 0)]
		"person": pts = [Vector2(-.35, -1.15), Vector2(.35, -1.15), Vector2(.35, -.5), Vector2(.8, -.35), Vector2(.8, 1.1), Vector2(-.8, 1.1), Vector2(-.8, -.35), Vector2(-.35, -.5)]
		"broken": pts = [Vector2(-.9, -.9), Vector2(.1, -.9), Vector2(-.25, -.1), Vector2(.35, -.3), Vector2(.9, -.8), Vector2(.9, .9), Vector2(-.9, .9)]
		"key": pts = [Vector2(0, -1.05), Vector2(1, .8), Vector2(-1, .8)]
		"chest": pts = [Vector2(-1, -.75), Vector2(1, -.75), Vector2(1, .8), Vector2(-1, .8)]
		"hero": pts = [Vector2(-.35, -1), Vector2(.35, -1), Vector2(.35, -.35), Vector2(1, -.35), Vector2(1, .35), Vector2(.35, .35), Vector2(.35, 1), Vector2(-.35, 1), Vector2(-.35, .35), Vector2(-1, .35), Vector2(-1, -.35), Vector2(-.35, -.35)]
		"demon", "rival": pts = [Vector2(-1, -1.1), Vector2(-.5, -.45), Vector2(.5, -.45), Vector2(1, -1.1), Vector2(.85, .3), Vector2(0, 1), Vector2(-.85, .3)]
		"exit":
			pts = [Vector2(-.8, 1)]
			for i in 7:
				pts.append(Vector2(0, -.2) + Vector2.LEFT.rotated(PI * i / 6) * .8)
			pts.append(Vector2(.8, 1))
		"stairs": pts = [Vector2(-1, 1), Vector2(-1, .35), Vector2(-.33, .35), Vector2(-.33, -.3), Vector2(.33, -.3), Vector2(.33, -.95), Vector2(1, -.95), Vector2(1, 1)]
		"lift": pts = [Vector2(0, -1.2), Vector2(.8, -.15), Vector2(-.8, -.15)]
		"flag": pts = [Vector2(-.7, -1.1), Vector2(1, -.5), Vector2(-.45, .1), Vector2(-.45, 1.1), Vector2(-.7, 1.1)]
		"you": pts = [Vector2(0, -1.1), Vector2(.75, .9), Vector2(0, .4), Vector2(-.75, .9)]
	for i in pts.size():
		pts[i] = q + pts[i] * r
	var loops := [pts]
	if kind == "lift":
		loops.append(PackedVector2Array([q + Vector2(0, 1.2) * r, q + Vector2(.8, .15) * r, q + Vector2(-.8, .15) * r]))
	for l in loops:
		on.draw_colored_polygon(l, tint)
		l.append(l[0])
		on.draw_polyline(l, dark, maxf(1.5, r * .18), true)
	if kind == "chest":
		on.draw_line(q + Vector2(-1, -.05) * r, q + Vector2(1, -.05) * r, dark, maxf(1.5, r * .2))
	elif kind == "exit":
		on.draw_circle(q + Vector2(.35, .35) * r, r * .16, dark)
	elif kind == "rival":
		on.draw_arc(q, r * 1.6, 0, TAU, 20, tint, 2)

func plan(t: Tower, f: int, k: float) -> void:
	var o := t.global_position
	for n in 4 if f < t.floors else 0:          # the colours of the walls in there
		block(o + Vector3(-16 if n % 2 == 0 else 0, 0, -16 if n < 2 else 0), 16, Tower.WINGS[n][1].darkened(.5))
	if f >= t.floors:
		block(o - Vector3(16, 0, 16), 32, Color(.16, .15, .18))
	block(o + Tower.cell(3, 0, 3) - Vector3(2, 0, 2), 8, Color(.42, .42, .44))
	block(o + Tower.cell(Tower.SHAFT.x, 0, Tower.SHAFT.y) - Vector3(2, 0, 2), 4, Color(.3, .28, .3))
	for w in t.plans.get(f, []):
		var a := at(o + Vector3(w[0].x, 0, w[0].y))
		var b := at(o + Vector3(w[1].x, 0, w[1].y))
		if w[2] in ["door", "gate"]:
			draw_line(a, a.lerp(b, .25), Color(.9, .85, .8), maxf(1.5, k * .3))
			draw_line(a.lerp(b, .75), b, Color(.9, .85, .8), maxf(1.5, k * .3))
		else:
			draw_line(a, b, Color(.9, .85, .8), maxf(1.5, k * .3))

## Buttons on the full map: zoom, and a tab for each floor of the building shown.
func controls(here: Tower, level: int) -> void:
	var y := 14.0
	for b in ["+", "−"]:
		button(b, Rect2(14, y, 56, 52), false)
		y += 60
	if here:
		y += 14
		var tall := minf(52, (size.y - legend_height() - y - 10) / (here.floors + 1) - 6)
		for f in range(here.floors, -1, -1):
			button(str(f), Rect2(14, y, 56, tall), f == level, level_name(here, f))
			y += tall + 6

func button(id: String, r: Rect2, on: bool, caption := "") -> void:
	buttons[id] = r
	draw_rect(r, Color(.75, .3, .08) if on else Color(.14, .1, .13, .95))
	draw_rect(r, Color(1, .8, .5) if on else Color(.6, .3, .15), false, 3 if on else 2)
	var s := caption if caption != "" else id
	var px := 22 if caption != "" else 30
	draw_string(game.font, Vector2(r.position.x, r.get_center().y + px * .36), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, Color(1, .95, .88))

func legend_rows() -> Array:
	var rows := [[]]
	var x := 12.0
	for it in LEGEND:
		if it[0] == "demon" and not game.wears("radar"):
			continue
		var w: float = 42 + game.font.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if x + w > size.x - 8:
			rows.append([])
			x = 12
		rows[-1].append([it[0], it[1], x])
		x += w
	return rows

func legend_height() -> float:
	return legend_rows().size() * 28 + 10

func legend() -> void:
	var rows := legend_rows()
	var top := size.y - rows.size() * 28 - 10
	draw_rect(Rect2(0, top, size.x, size.y - top), Color(.04, .03, .05, .92))
	for i in rows.size():
		for it in rows[i]:
			shape(self, it[0], Vector2(it[2] + 10, top + 20 + i * 28), 9, 1)
			draw_string(game.font, Vector2(it[2] + 25, top + 26 + i * 28), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, .92, .85))
