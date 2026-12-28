class_name BoardView
extends Control
## Draws the board. The held tile follows the finger and swaps with every tile it passes.

## Friction. A tile resists until the finger has moved STICK cells, then follows the finger's exact
## path a little behind it, clinging to each cell on the way.
const STICK := .2
const PULL := 9.0                 # cells per second, plus PULL times the distance it lags behind
const REACH := .37                # how close to a cell's middle it must come to swap

signal released
signal stepped
signal swapped                    # one for every swap: each costs magic

var model: BoardModel
var font: Font
var held := -1                    # cell of the tile under the finger
var moves := 0
var dragging := false
var wanted: Array = []            # words that would hit if spelled now
var slide: Array[Vector2] = []    # how far each tile still is from its cell, in cells
var pointer := Vector2.ZERO       # where the dragged tile really is
var trail: Array[Vector2] = []    # where the finger has been since
var pressed_at := Vector2.ZERO
var loose := false                # pulled free of its first cell
var shown := Vector2.ZERO         # where it is drawn
var teach := false                # a ghost shows a useful drag until the player lands a word
var ghost: Array = []
var ghost_at := 0.0
var guides: Array = []            # tile hints: [word, which letters may be shown, hue]
var marks := {}                   # cell -> hue
var marked := 0                   # what the marks were worked out for

## Colours shared by a demon's card and the tiles of its word. Not green (spelled) or orange (held).
const HUES := [Color(.25, .6, 1), Color(1, .4, .75), Color(1, .84, .1)]

func reset(m: BoardModel, f: Font) -> void:
	model = m
	font = f
	cancel()
	slide.resize(m.cells.size())
	slide.fill(Vector2(0, -BoardModel.ROWS))

func cell_size() -> float:
	return minf(size.x / BoardModel.COLS, (size.y - 56.0) / BoardModel.ROWS)

func origin() -> Vector2:
	var s := cell_size()
	return Vector2((size.x - s * BoardModel.COLS) / 2, 56 + (size.y - 56 - s * BoardModel.ROWS) / 2)

func centre(i: int) -> Vector2:
	return origin() + (Vector2(i % BoardModel.COLS, i / BoardModel.COLS) + Vector2(.5, .5)) * cell_size()

## Tiles catch the finger only near their middle, so diagonal drags don't clip corners.
func cell_at(p: Vector2, reach: float) -> int:
	for i in model.cells.size():
		if p.distance_to(centre(i)) < cell_size() * reach:
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if model == null:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var i := cell_at(e.position, .6)
			if i >= 0:
				dragging = true
				held = i
				moves = 0
				pointer = centre(i)
				shown = pointer
				pressed_at = e.position
				trail.clear()
				loose = false
				stepped.emit()
		elif dragging:
			finish()
		accept_event()
	elif e is InputEventMouseMotion and dragging:
		if not loose and e.position.distance_to(pressed_at) > cell_size() * STICK:
			loose = true
		if loose:
			trail.append(e.position)
		accept_event()

## Moves the tile along the finger's path, sampling so that fast swipes don't skip cells.
func follow(room: float) -> void:
	while room > 0 and not trail.is_empty():
		var hop := minf(minf(room, cell_size() * .15), pointer.distance_to(trail[0]))
		touch(pointer.move_toward(trail[0], hop))
		room -= maxf(hop, .01)
		if pointer.distance_to(trail[0]) < .5:
			trail.pop_front()

func touch(p: Vector2) -> void:
	pointer = p
	var target := cell_at(p, REACH)
	while target >= 0 and held != target:
		# Walk there one straight step at a time, so a cut corner becomes two swaps.
		var c := BoardModel.COLS
		var dx := target % c - held % c
		var dy := target / c - held / c
		var gap := (p - centre(held)).abs()
		var sideways := dy == 0 or (dx != 0 and gap.x >= gap.y)
		var next := held + (signi(dx) if sideways else c * signi(dy))
		model.swap(held, next)
		var a: int = marks.get(held, -1)
		var b: int = marks.get(next, -1)
		marks.erase(held)
		marks.erase(next)
		if a >= 0:
			marks[next] = a
		if b >= 0:
			marks[held] = b
		slide[held] = Vector2(next % c - held % c, next / c - held / c)
		slide[next] = Vector2.ZERO
		held = next
		moves += 1
		swapped.emit()
		stepped.emit()
		Input.vibrate_handheld(12, .35)

func finish() -> void:
	# Letting go never loses the rest of a quick swipe.
	follow(INF)
	var moved := moves > 0
	cancel()
	if moved:
		released.emit()

func cancel() -> void:
	dragging = false
	held = -1
	trail.clear()

func drop(fell: Array[int]) -> void:
	for i in fell.size():
		slide[i] = Vector2(0, -fell[i])

## Picks the tiles to colour. During a drag the colours stay on their tiles (see touch).
func mark() -> void:
	if dragging:
		return
	var now := hash([guides, model.cells])
	if now == marked:
		return
	marked = now
	marks.clear()
	var used: Array = []
	for g in guides:
		var tiles := model.guide(g[0], used)
		used.append_array(tiles)
		for k in tiles.size():
			if k in g[1]:
				marks[tiles[k]] = g[2]

func _process(dt: float) -> void:
	if not visible or model == null:
		return
	mark()
	if dragging:
		var s := cell_size()
		var behind := 0.0
		var from := pointer
		for t in trail:
			behind += from.distance_to(t)
			from = t
		follow((s * PULL + behind * PULL) * dt)
		# Drawn closer to its cell than it is, so it seems to cling and then give way.
		var off := pointer - centre(held)
		var free := clampf(off.length() / (s * .6), 0, 1)
		shown = shown.lerp(centre(held) + off * lerpf(.35, 1.0, free), minf(1, dt * 24))
	for i in slide.size():
		slide[i] = slide[i].move_toward(Vector2.ZERO, dt * (7 + slide[i].length() * 6))
	if teach and not dragging and not wanted.is_empty():
		ghost_at += dt * 2.2
		if ghost.is_empty() or ghost_at > ghost.size() + 1.0:
			ghost_at = 0
			ghost = model.next_drag(wanted[0])
	else:
		ghost = []
	queue_redraw()

func _draw() -> void:
	if model == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(.05, .03, .04, .94))
	draw_rect(Rect2(0, 0, size.x, 3), Color(.8, .25, .08))
	var s := cell_size()
	var ready: Array = []
	var spelled: Array = []
	if dragging:
		for w in wanted:
			var l := model.find_line(w, ready)
			if not l.is_empty():
				ready.append_array(l)
				spelled.append(w)
	for i in model.cells.size():
		if i == held:
			var r := s * .45
			draw_rect(Rect2(centre(i) - Vector2(r, r), Vector2(r, r) * 2), Color(1, .5, .15, .25))
			continue
		var c := centre(i) + slide[i] * s
		if c.y >= origin().y - 4:
			draw_tile(c, model.cells[i], s, i in ready, false, marks.get(i, -1))
	if held >= 0:
		draw_tile(shown + Vector2(0, -s * .08), model.cells[held], s * 1.18, held in ready, true, marks.get(held, -1))
	if ghost.size() > 1:
		var k := clampf(ghost_at, 0, ghost.size() - 1.001)
		var a := centre(ghost[int(k)])
		var b := centre(ghost[int(k) + 1])
		for i in range(1, int(k) + 1):
			draw_line(centre(ghost[i - 1]), centre(ghost[i]), Color(1, .6, .2, .5), s * .12)
		var hand := a.lerp(b, smoothstep(.15, .85, k - int(k)))
		draw_line(a, hand, Color(1, .6, .2, .5), s * .12)
		draw_circle(hand, s * .27, Color(1, .6, .2, .55))
		draw_arc(hand, s * (.33 + .05 * sin(ghost_at * 5)), 0, TAU, 28, Color(1, .9, .7, .9), 3)
	var line := "  +  ".join(spelled) if not spelled.is_empty() else ""
	var px := 32
	while px > 14 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 16:
		px -= 2
	draw_string(font, Vector2(0, 42), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, Color(.5, 1, .5))

func draw_tile(c: Vector2, letter: String, s: float, good: bool, lifted: bool, hue := -1) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(s * .16))
	box.border_width_bottom = int(s * .07)
	box.bg_color = Color(.86, .8, .7)
	box.border_color = Color(.5, .43, .36)
	if letter == Learner.BLANK:
		box.bg_color = Color(.34, .29, .31)
		box.border_color = Color(.18, .14, .16)
	if good:
		box.bg_color = Color(.45, .85, .4)
		box.border_color = Color(.15, .45, .15)
	elif lifted:
		box.bg_color = Color(.96, .55, .2)
		box.border_color = Color(.55, .2, .03)
	if hue >= 0 and not good:
		if not lifted:
			box.bg_color = (Color(.34, .29, .31) if letter == Learner.BLANK else Color(.95, .9, .82)).lerp(HUES[hue], .38)
		box.border_color = HUES[hue]
		box.set_border_width_all(int(s * .065))
		box.border_width_bottom = int(s * .1)
	if lifted:
		box.shadow_color = Color(0, 0, 0, .5)
		box.shadow_size = int(s * .12)
	var r := s * .455
	draw_style_box(box, Rect2(c - Vector2(r, r), Vector2(r, r) * 2))
	var fs := int(s * .5)
	if fs < 1:
		return                        # not laid out yet
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := (font.get_ascent(fs) - font.get_descent(fs)) / 2
	draw_string(font, c + Vector2(-w / 2, base - s * .03), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, .85, .5) if letter == Learner.BLANK and not good and not lifted else Color(.1, .06, .05))
