class_name Prompt
extends PanelContainer
## The floating word card over a demon: foreign word large, reading, then English meaning.

var word := Label.new()
var reading := Label.new()
var gloss := Label.new()
var life := Label.new()          # one block per word it takes, filled while still to do
var after := Label.new()         # the words it will wear next

signal tapped

var badge := Label.new()          # a word never met before
var box := StyleBoxFlat.new()
var lit := 0.0
var fresh := 0.0                  # seconds left of a first meeting: larger and golden
var edge := Color(.75, .2, .06)   # the colour its tiles have too, when tile hints are on

func _init(font: Font) -> void:
	mouse_filter = MOUSE_FILTER_STOP
	gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			tapped.emit())
	box.bg_color = Color(.04, .02, .03, .82)
	box.border_color = Color(.75, .2, .06)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 2
	box.content_margin_bottom = 6
	add_theme_stylebox_override("panel", box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(v)
	badge.text = "★ NEW ★"
	badge.visible = false
	for d in [[badge, 17, Color(1, .85, .3)], [life, 18, Color(1, .4, .25)], [word, 38, Color(1, .93, .8)], [reading, 17, Color(.7, .75, .85)], [gloss, 22, Color(1, .75, .3)], [after, 18, Color(.72, .66, .62)]]:
		var l: Label = d[0]
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", d[1])
		l.add_theme_color_override("font_color", d[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(l)

## The card of the demon that is speaking glows with its voice.
func glow(talking: bool, loud: float, dt: float) -> void:
	if fresh > 0:
		fresh -= dt
		if fresh <= 0:
			badge.visible = false
			reset_size()
	lit = move_toward(lit, .55 + .45 * loud if talking or fresh > 0 else 0.0, dt * 6)
	box.border_color = edge.lerp(Color(1, .85, .3), lit)
	box.bg_color = Color(.04, .02, .03, .82).lerp(Color(.32, .13, .02, .95), lit)
	box.shadow_color = Color(1, .6, .1, .6 * lit)
	box.shadow_size = int(18 * lit)

func show_entry(e: Dictionary, stage: int, hinted: bool, left := 1, all := 1, next: Array = [], by_ear := false, trial := false) -> void:
	var full := (stage == 0 or hinted) and not by_ear
	word.text = Learner.tiles(e.word if full else Learner.mask(e.word, stage))
	word.add_theme_color_override("font_color", Color(.55, .8, 1) if hinted else Color(1, .93, .8))
	if by_ear:
		word.text = Learner.tiles(Learner.mask(e.word, 2))
	reading.text = "forgot? tap here" if trial else e.reading
	reading.visible = full or trial
	gloss.text = "♪ ▶  " + e.gloss if by_ear else e.gloss    # sounds alone are too hard to tell apart
	life.visible = all > 1
	life.text = "■".repeat(left) + "□".repeat(maxi(0, all - left))
	after.visible = not next.is_empty()
	after.text = "→ " + "   ".join(next)
	badge.text = "FROM MEMORY" if trial else "★ NEW ★"
	badge.visible = fresh > 0 or trial
	reset_size()
