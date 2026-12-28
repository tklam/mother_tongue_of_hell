class_name Compass
extends Control
## Where to go next: an arrow that turns with the player, a sign for what is there, how far it is,
## floors up or down, and one pair of horns for each demon on the hunt. No words, so it stays a clue.

const TALL := 62.0

var font: Font
var goal := ""                    # which sign, or "" when there is nowhere to go
var spot := Vector3.INF           # where it is; the map makes this place shimmer
var bearing := 0.0                # radians clockwise from straight ahead
var turned := 0.0                 # the arrow on its way there
var far := 0
var floors := 0
var hunters := 0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func aim(from: Vector3, yaw: float, to: Vector3) -> void:
	var gap := Basis(Vector3.UP, -yaw) * (to - from)
	bearing = atan2(gap.x, -gap.z)
	far = int(from.distance_to(to))
	spot = to

func step(dt: float) -> void:
	turned = lerp_angle(turned, bearing, 1 - exp(-14 * dt))
	queue_redraw()

func _draw() -> void:
	if font == null or (goal == "" and hunters == 0):
		return
	var y := size.y - TALL / 2
	var number := "%d m" % far
	var up := "%d" % absi(floors)
	var wide := 0.0
	if goal != "":
		wide = 100 + text_width(number) + (30 + text_width(up) if floors != 0 else 0.0)
	var many := mini(hunters, 5)
	var danger := many * 25.0 + (14 if many > 0 and goal != "" else 0)
	var x := (size.x - wide - danger) / 2
	var box := StyleBoxFlat.new()
	box.bg_color = Color(.05, .02, .03, .62)
	box.set_corner_radius_all(int(TALL / 2))
	draw_style_box(box, Rect2(x - 8, y - TALL / 2, wide + danger + 20, TALL))
	if goal != "":
		var c := Vector2(x + 24, y)
		draw_arc(c, 24, 0, TAU, 40, Color(1, .8, .5, .35), 2, true)
		var way := Transform2D(turned, c)
		var arrow := PackedVector2Array([way * Vector2(0, -21), way * Vector2(13, 13), way * Vector2(0, 6), way * Vector2(-13, 13)])
		draw_colored_polygon(arrow, Color(1, .82, .45))
		sign_at(Vector2(x + 72, y))
		x += 94
		write(x, y, number, Color(1, .92, .8))
		x += text_width(number) + 6
		if floors != 0:
			var d := -1.0 if floors > 0 else 1.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 14, y + 9 * d), Vector2(x + 23, y - 7 * d), Vector2(x + 5, y - 7 * d)]), Color(.55, .85, 1))
			write(x + 28, y, up, Color(.55, .85, 1))
			x += 30 + text_width(up)
		x += 14 if many > 0 else 0
	var beat := .6 + .4 * sin(Time.get_ticks_msec() / 140.0)
	for i in many:
		horns(Vector2(x + 13 + i * 25, y), 9, Color(1, .15, .1, beat))

func text_width(t: String) -> float:
	return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x

func write(x: float, y: float, t: String, colour: Color) -> void:
	draw_string(font, Vector2(x, y + 10), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, colour)

func horns(at: Vector2, r: float, colour: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-1, -1.1), Vector2(-.55, -.45), Vector2(.55, -.45), Vector2(1, -1.1), Vector2(.8, .3), Vector2(0, 1), Vector2(-.8, .3)].map(func(p): return at + p * r)), colour)

## The signs the goal row and the map use, and a few of its own.
func sign_at(at: Vector2) -> void:
	match goal:
		"person":
			draw_circle(at + Vector2(0, -8), 6.5, Color(.45, 1, .55))
			draw_colored_polygon(PackedVector2Array([at + Vector2(-11, 14), at + Vector2(-7, 1), at + Vector2(7, 1), at + Vector2(11, 14)]), Color(.45, 1, .55))
		"gate":
			draw_arc(at + Vector2(0, -2), 11, PI, TAU, 20, Color(.75, .55, 1), 4, true)
			draw_line(at + Vector2(-11, -2), at + Vector2(-11, 14), Color(.75, .55, 1), 4)
			draw_line(at + Vector2(11, -2), at + Vector2(11, 14), Color(.75, .55, 1), 4)
		"anchor":                     # the shaft of light over its ring
			draw_arc(at + Vector2(0, 9), 10, 0, TAU, 24, Color(1, .4, .2), 3, true)
			draw_line(at + Vector2(0, 9), at + Vector2(0, -15), Color(1, .6, .3), 6)
		"light":
			draw_arc(at + Vector2(0, 9), 10, 0, TAU, 24, Color(.4, 1, .5), 3, true)
			draw_line(at + Vector2(0, 9), at + Vector2(0, -15), Color(.6, 1, .65), 6)
		_:
			load("res://scripts/main.gd").icon(self, goal, at, 13, true)
