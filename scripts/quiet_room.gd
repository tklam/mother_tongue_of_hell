class_name QuietRoom
extends Control
## Quiet practice: questions in the lower part of the screen, demons dancing above to one of a hundred
## pieces of music. No fights, no clock. Meanwhile the town is not drawn at all.

signal left

const LONG := 80.0                 # seconds a piece is played at least; always to the end of a round
const LOUD := -6.0

static var songs: Array = []

var game: Node
var quiz := Quiet.new()
var party := Party.new()
var sound := AudioStreamPlayer.new()
var order: Array = []              # pieces still to come
var song := {}
var time := 0.0                    # since the piece began, all rounds together
var rounds := 1
var panel := PanelContainer.new()
var inside := VBoxContainer.new()
var note := Label.new()
var top := HBoxContainer.new()
var stop_button := Button.new()
var song_button := Button.new()
var sound_button := Button.new()
var count := Label.new()

static func all_songs() -> Array:
	if songs.is_empty():
		songs = JSON.parse_string(FileAccess.get_file_as_string("res://data/dances.json"))
	return songs

func open(g: Node) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(.035, .015, .035)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	add_child(party)
	add_child(sound)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(.05, .02, .03, .96)
	box.border_color = Color(.8, .25, .08)
	box.border_width_top = 2
	box.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	inside.add_theme_constant_override("separation", 8)
	panel.add_child(inside)
	game.label(count, 18, Color(1, .75, .4))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inside.add_child(count)
	game.label(note, 24, Color(.7, 1, .7))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y = 36
	inside.add_child(note)
	quiz.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quiz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inside.add_child(quiz)
	top.add_theme_constant_override("separation", 10)
	add_child(top)
	for b in [[stop_button, "Stop", leave], [song_button, "", next_song], [sound_button, "", mute]]:
		var x: Button = b[0]
		x.text = b[1]
		x.focus_mode = Control.FOCUS_NONE
		x.add_theme_font_override("font", game.font)
		x.add_theme_font_size_override("font_size", 20)
		x.custom_minimum_size = Vector2(84, 48)
		x.pressed.connect(b[2])
		top.add_child(x)
	song_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	song_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	quiz.rested.connect(rest)
	next_song()
	arrange()
	quiz.open(game, note)

func leave() -> void:
	left.emit()

func mute() -> void:
	game.music_on = not game.music_on
	game.keep("audio", "music", game.music_on)

func next_song() -> void:
	if order.is_empty():
		order = range(all_songs().size())
		order.shuffle()
		if order.size() > 1 and not song.is_empty() and all_songs()[order[-1]].file == song.file:
			order.reverse()
	song = all_songs()[order.pop_back()]
	time = 0
	rounds = maxi(1, ceili(LONG / float(song.seconds)))
	sound.stop()
	sound.stream = load("res://assets/music/dance/%s.ogg" % song.file)
	sound.stream.loop = true
	sound.volume_db = LOUD
	song_button.text = "♪  %s   ▸" % song.title
	party.invite(song)

## After every block: what was missed, and whether to go on.
func rest() -> void:
	var good := quiz.right - quiz.block_right
	note.text = ""
	quiz.line("%d of %d right" % [good, Quiet.BLOCK], 36, Color(1, .92, .8), 60)
	if quiz.taught > 0:
		quiz.line("%d new word%s" % [quiz.taught, "" if quiz.taught == 1 else "s"], 22, Color(.55, .85, 1))
	if not quiz.missed_now.is_empty():
		var rows := quiz.missed_now.slice(0, 5).map(func(w): return "%s   %s   %s" % [w, quiz.learner.known[w].reading, quiz.learner.known[w].gloss])
		quiz.line("To look at again:\n" + "\n".join(rows), 21, Color(1, .85, .55))
	for b in [["Go on", quiz.go_on], ["Stop here", leave]]:
		var x := quiz.button(b[0], 26)
		x.custom_minimum_size.y = 70
		x.pressed.connect(b[1])
		quiz.add_child(x)
	game.play("chest", 1.1)

func arrange() -> void:
	var s := size
	var i: Vector4 = game.inset()
	if s.y > s.x:
		var split := s.y * .40
		party.position = Vector2.ZERO
		party.size = Vector2(s.x, split)
		panel.position = Vector2(0, split)
		panel.size = Vector2(s.x, s.y - split)
		top.position = Vector2(12 + i.x, 10 + i.y)
		top.size = Vector2(s.x - 24 - i.x - i.z, 48)
	else:
		var split := s.x * .46
		party.position = Vector2.ZERO
		party.size = Vector2(split, s.y)
		panel.position = Vector2(split, 0)
		panel.size = Vector2(s.x - split, s.y)
		top.position = Vector2(12 + i.x, 10 + i.y)
		top.size = Vector2(split - 24 - i.x, 48)
	var box: StyleBoxFlat = panel.get_theme_stylebox("panel")
	box.content_margin_bottom = 18 + i.w
	box.content_margin_right = 18 + i.z
	box.content_margin_left = 18 + (i.x if s.y > s.x else 0.0)

## How many beats have gone by: the players take their time, so the beats are not all of one length.
func beat_at(t: float) -> float:
	var taps: Array = song.beats
	var whole := float(song.seconds)
	var gone := floorf(t / whole)
	var now := t - gone * whole
	var n := taps.bsearch(now, false)          # beats up to now, in this round
	var last := float(taps[n - 1]) if n > 0 else float(taps[-1]) - whole
	var next := float(taps[n]) if n < taps.size() else float(taps[0]) + whole
	return gone * taps.size() + n + (now - last) / (next - last)

func _process(dt: float) -> void:
	arrange()
	count.text = "%d / %d" % [((quiz.asked - 1) % Quiet.BLOCK) + 1 if quiz.asked > 0 else 0, Quiet.BLOCK]
	sound_button.text = "♪ on" if game.music_on else "♪ off"
	time += dt
	var whole := float(song.seconds)
	if game.music_on and not sound.playing:
		sound.play(fposmod(time, whole))
	elif not game.music_on and sound.playing:
		sound.stop()
	if sound.playing and DisplayServer.get_name() != "headless":
		# The dancers follow what is heard, not the clock.
		var heard := sound.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		var off := fposmod(heard - time + whole / 2, whole) - whole / 2
		# Phones report the position unevenly: lean towards it, never back or in jumps, unless it is far out.
		time += off if absf(off) > .5 else clampf(off * dt * 3, -dt * .5, dt * .5)
	var over := whole * rounds - time
	var goal := LOUD - (7.0 if game.speaker.playing else 0.0) - (0.0 if over > 1.5 else 30.0 * (1 - over / 1.5))
	sound.volume_db = move_toward(sound.volume_db, goal, dt * 40)
	if over <= 0:
		next_song()
	party.step(beat_at(time), dt)
