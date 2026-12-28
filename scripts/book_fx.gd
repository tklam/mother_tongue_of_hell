class_name BookFx
extends Control
## The journal as a real book: the cover swings open, pages flip past, and it fades into the menu.
## The menu is already there underneath, so nothing waits for this; a tap skips it.
## `turn` sweeps a single page across the menu.

const OPEN := .4                  # seconds for the cover
const FLIPS := 5
const EACH := .32                 # one page
const GAP := .09                  # between pages
const FADE := .24
const TURN := .3
const STRIPS := 10                # a page bends, so it is drawn in strips
const PAPER := Color(.93, .87, .74)
const LEATHER := Color(.05, .045, .05)
const COVER := preload("res://assets/book/cover.png")      # black and gold, drawn by tools/badges/cover.py

signal rustle                     # a page goes over

var menu: Control
var font: Font
var words: Array = []             # written on the open pages
var at := -1.0                    # seconds since the book appeared, -1 when idle
var turning := -1.0
var way := 1
var heard := 0

func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

static func length() -> float:
	return OPEN + GAP * (FLIPS - 1) + EACH + FADE

func busy() -> bool:
	return at >= 0

func open(m: Control, f: Font, some: Array) -> void:
	menu = m
	font = f
	words = some
	at = 0
	heard = 0
	turning = -1
	mouse_filter = MOUSE_FILTER_STOP
	menu.modulate.a = 0

func turn(m: Control, forward: bool) -> void:
	if busy():
		return
	menu = m
	turning = 0
	way = 1 if forward else -1

func done() -> void:
	at = -1
	mouse_filter = MOUSE_FILTER_IGNORE
	if menu:
		menu.modulate.a = 1
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if busy() and e is InputEventMouseButton and e.pressed:
		accept_event()
		done()

func _process(dt: float) -> void:
	if at < 0 and turning < 0:
		return
	if not menu.visible:
		turning = -1
		done()                    # closed with a key meanwhile
		return
	# A slow first frame must not swallow the animation.
	dt = minf(dt, .05)
	if turning >= 0:
		turning += dt
		if turning > TURN:
			turning = -1
	if at >= 0:
		at += dt
		while heard < FLIPS and at > OPEN + heard * GAP:
			heard += 1
			if heard % 2 == 1:
				rustle.emit()
		menu.modulate.a = smoothstep(length() - FADE, length(), at)
		if at >= length():
			done()
	queue_redraw()

func _draw() -> void:
	if at >= 0:
		draw_book()
	elif turning >= 0:
		var r := menu.get_rect().grow(-6)
		var k := smoothstep(0, 1, turning / TURN)
		var fade := .85 * (1 - smoothstep(.6, 1, k))
		leaf(Vector2(r.position.x, r.get_center().y), Vector2(r.size.x, r.size.y), PI * (k if way > 0 else 1 - k) * .5, PAPER, fade, true)

func draw_book() -> void:
	var h := minf(size.y * .56, size.x * .84 / 2 * 1.36)
	var grow := 1 + .25 * smoothstep(length() - FADE, length(), at)
	var page := Vector2(h / 1.36, h) * grow
	var fade := smoothstep(0, .1, at) * (1 - smoothstep(length() - FADE, length(), at))
	var swing := smoothstep(0, 1, at / OPEN)
	# Shut, the book sits in the middle; open, its spine does.
	var spine := size / 2 - Vector2(page.x / 2 * (1 - swing), 0)
	var edge := page * Vector2(1.04, 1.05)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .55 * fade))
	leaf(spine, edge, 0, LEATHER, fade, false)
	block(spine, page, 1, fade)
	writing(spine + Vector2(page.x * .5, 0), page, 0, fade)
	var over := range(FLIPS).map(func(i): return clampf((at - OPEN - i * GAP) / EACH, 0, 1))
	if swing > .5:
		leaf(spine, edge, PI * swing, LEATHER.darkened(.3), fade, false)
	if over[0] >= .5 and over[-1] < 1:
		block(spine, page, -1, fade)
	# Pages still on the right: the last lies lowest. On the left the first does.
	for i in range(FLIPS - 1, -1, -1):
		if over[i] < .5:
			leaf(spine, page, PI * smoothstep(0, 1, over[i]), PAPER, fade, true)
	for i in FLIPS:
		if over[i] >= .5 and over[-1] < 1:
			leaf(spine, page, PI * smoothstep(0, 1, over[i]), PAPER, fade, true)
	if over[-1] >= 1:
		block(spine, page, -1, fade)
		writing(spine - Vector2(page.x * .5, 0), page, 4, fade)
	if swing <= .5:
		cover(spine, edge, PI * swing, fade)

## A leaf hinged at the spine: 0 lies on the right, PI on the left. Bends as it goes over.
## Returns nothing for one seen exactly edge on.
func leaf(spine: Vector2, s: Vector2, angle: float, tint: Color, fade: float, lines: bool) -> void:
	var pts := bend(s, angle, .9 if lines else 0.0)
	var lit := tint.darkened(.38 * sin(angle))
	for k in STRIPS:
		var a: Vector2 = pts[k]           # x from the spine, half the height there
		var b: Vector2 = pts[k + 1]
		var c := lit.darkened(.22 * (1 - float(k) / STRIPS) * (1.0 if tint == PAPER else .3))
		c.a = fade
		# A plain quad: unlike a polygon it may be as thin as it likes.
		draw_primitive([spine + Vector2(a.x, -a.y), spine + Vector2(b.x, -b.y), spine + Vector2(b.x, b.y), spine + Vector2(a.x, a.y)], [c, c, c, c], [])
		if lines and k > 0 and k < STRIPS - 1:
			for n in 9:
				var v := -.72 + n * .18
				draw_line(spine + Vector2(a.x, a.y * v), spine + Vector2(b.x, b.y * v), Color(.35, .22, .15, .45 * fade), 2)
	var tip: Vector2 = pts[STRIPS]
	draw_line(spine + Vector2(tip.x, -tip.y), spine + tip, Color(.2, .1, .05, .6 * fade), 2)

func bend(s: Vector2, angle: float, much: float) -> Array:
	var out: Array = [Vector2(0, s.y / 2)]
	var x := 0.0
	var up := 0.0
	for k in STRIPS:
		# The free edge trails behind the spine.
		var here := angle - much * sin(angle) * (k / float(STRIPS) - .3)
		x += cos(here) * s.x / STRIPS
		up += sin(here) * s.x / STRIPS
		out.append(Vector2(x, s.y / 2 * (1 + .2 * up / s.x)))
	return out

## The pages lying on one side, with a few edges showing.
func block(spine: Vector2, s: Vector2, side: int, fade: float) -> void:
	for n in range(3, -1, -1):
		var c := PAPER.darkened(.08 * n)
		c.a = fade
		var w := s.x + n * 3
		draw_rect(Rect2(spine.x if side > 0 else spine.x - w, spine.y - s.y / 2 + n * 2, w, s.y), c)

func writing(middle: Vector2, s: Vector2, from: int, fade: float) -> void:
	for n in mini(4, words.size() - from):
		var px := int(s.y * .1)
		var w := font.get_string_size(words[from + n], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if w > s.x * .85:
			px = int(px * s.x * .85 / w)
			w = s.x * .85
		if px > 0:
			draw_string(font, middle + Vector2(-w / 2, s.y * (-.27 + n * .2)), words[from + n], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(.25, .1, .08, .85 * fade))

## The front cover, turning at the spine.
func cover(spine: Vector2, s: Vector2, angle: float, fade: float) -> void:
	var pts := bend(s, angle, 0)
	var lit := Color.WHITE.darkened(.38 * sin(angle))
	lit.a = fade
	for k in STRIPS:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var u := float(k) / STRIPS
		var v := float(k + 1) / STRIPS
		draw_primitive([spine + Vector2(a.x, -a.y), spine + Vector2(b.x, -b.y), spine + b, spine + a], [lit, lit, lit, lit], [Vector2(u, 0), Vector2(v, 0), Vector2(v, 1), Vector2(u, 1)], COVER)
	var tip: Vector2 = pts[STRIPS]
	draw_line(spine + Vector2(tip.x, -tip.y), spine + tip, Color(.6, .45, .18, .8 * fade), 2)
