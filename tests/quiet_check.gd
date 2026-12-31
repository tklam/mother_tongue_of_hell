extends SceneTree
## Quiet practice: teaches, asks, brings back what was missed, spells on a board, rests every 20, and leaves cleanly.
## Run: godot --headless --path . --fixed-fps 60 -s tests/quiet_check.gd -- <language> [folder for pictures]
const Solver := preload("res://tests/solver.gd")
var g: Node
var bad := 0
var kinds := {}
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)
func frames(n: int) -> void:
	for i in n: await process_frame
func snap(name: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		await create_timer(.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(a[1] + "/" + name + ".png")
func press(text: String) -> bool:
	for b in g.ui.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false
func fits(q: Quiet) -> bool:
	var r: QuietRoom = g.quiet_room
	return r.panel.size.y <= r.size.y - r.panel.position.y + 1 and r.panel.position.x + r.panel.size.x <= r.size.x + 1 and q.get_combined_minimum_size().y <= q.size.y + 1
## Answers what is on the screen; wrongly if told to. Returns the kind, or "new", or "rest".
func answer(q: Quiet, well := true) -> String:
	if press("Got it"): return "new"
	if q.rested_at == q.asked and q.asked > 0 and q.get_children().any(func(c): return c is Button and c.text == "Go on"): return "rest"
	var now: Array = q.queue[-1]
	var word: String = now[1][0].word
	if now[0] == "spell":
		if not well: press("Show me")
		for i in 12:
			var d: Array = Solver.next_drag(q.board_view.model, Learner.tiles(word))
			if d.is_empty(): break
			for k in range(1, d.size()): q.board_view.model.swap(d[k - 1], d[k])
		q.board_view.released.emit()
	elif now[0] == "match":
		var grid: GridContainer = q.find_children("*", "GridContainer", true, false)[0]
		for w in now[1]:
			for side in 2:
				for b in grid.get_children():
					if b.get_meta("side") == side and b.get_meta("word") == w.word and not b.disabled: b.pressed.emit()
	else:
		for b in q.find_children("*", "Button", true, false):
			if b.has_meta("word") and (b.get_meta("word") == word) == well:
				b.pressed.emit()
				break
	return now[0]
func _initialize() -> void:
	var code: String = OS.get_cmdline_user_args()[0]
	Learner.save_path = "user://quiet_%s.json" % code
	load("res://scripts/main.gd").settings_path = "user://quiet_%s.cfg" % code
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://quiet_%s.cfg" % code)
	seed(5)
	var songs := QuietRoom.all_songs()
	check(songs.size() == 100 and songs.all(func(s): return ResourceLoader.exists("res://assets/music/dance/%s.ogg" % s.file) and s.style in Party.LIGHTS), "a hundred pieces of music")
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.choose_mode(code)
	check(press("Quiet practice"), "it is in the menu")
	await frames(3)
	var room: QuietRoom = g.quiet_room
	var q := room.quiz
	check(g.mode == g.Mode.QUIET and root.disable_3d and g.song() == "", "the town is not drawn, its music stops")
	check(room.party.dancers.size() == 7 and room.party.dancers[0].kind == "Player" and room.party.dancers.all(func(d): return not d.joints.is_empty()) and q.asked == 0 and q.taught == 1, "the player, two friends and four demons dance, and a beginner is taught a word first")
	await snap("new")
	var even := true
	for i in 100:
		room.song = songs[i]
		var was_at := room.beat_at(0)
		for k in 400:
			var b := room.beat_at(k * float(songs[i].seconds) * 2.0 / 400)
			even = even and b >= was_at and b - was_at < 3
			was_at = b
		even = even and absf(room.beat_at(songs[i].beats[5]) - 6) < .01
	room.song = songs[int(room.sound.stream.resource_path.get_file())]
	check(even, "the beats of every piece run on, also from one round to the next")
	var hp: int = g.hp
	var mp: int = g.mp
	var rests := 0
	var new_words := 0
	var tight := []
	var missed := ""
	var came_back := -1
	var missed_at := 0
	for turn in 160:
		var before: Array = [q.asked, q.taught, q.get_child(0) if q.get_child_count() > 0 else null]
		var kind_shown: String = q.queue[-1][0] if q.asked > 0 and not q.queue.is_empty() else ""
		await frames(2)
		if not fits(q): tight.append([kind_shown, q.get_combined_minimum_size().y, q.size.y])
		if missed != "" and came_back < 0 and q.asked > missed_at and q.queue[-1][1][0].word == missed: came_back = q.asked - missed_at
		var wrong := missed == "" and q.asked == 9 and kind_shown != "match"
		if wrong:
			missed = q.queue[-1][1][0].word
			missed_at = q.asked
		var first: bool = not kinds.has(kind_shown)
		if first and kind_shown != "": await snap("q_" + kind_shown)
		var k := await answer(q, not wrong)
		kinds[k] = kinds.get(k, 0) + 1
		if k == "new": new_words += 1
		if k == "rest":
			rests += 1
			await snap("rest%d" % rests)
			if rests == 3: break
			press("Go on")
			continue
		for i in 400:
			await process_frame
			if [q.asked, q.taught, q.get_child(0) if q.get_child_count() > 0 else null] != before: break
	check(rests == 3 and q.asked == 60, "sixty questions, a rest after every twenty (%d, %d)" % [rests, q.asked])
	check(["listen", "spot", "recall", "match", "spell"].all(func(k): return kinds.has(k)), "every kind of question: %s" % kinds)
	check(new_words >= 8 and new_words <= 3 * Quiet.FRESH_WORDS + 3, "new words come a few at a time (%d)" % new_words)
	check(missed == "" or (came_back > 0 and came_back <= 8), "a missed word comes back soon (after %d)" % came_back)
	check(tight.is_empty(), "everything fits on the screen %s" % [tight.slice(0, 3)])
	check(g.hp == hp and g.mp == mp and g.learner.stamps.is_empty(), "nothing to win, no seals")
	var was: String = room.song.file
	room.song_button.pressed.emit()
	check(room.song.file != was, "another piece at a touch")
	room.time = float(room.song.seconds) * room.rounds + .1
	was = room.song.file
	await frames(2)
	check(room.song.file != was, "and at the end of one the next")
	g.pause()
	check(g.mode == g.Mode.QUIET, "nothing to pause")
	press("♪ on")
	await frames(3)
	check(not g.music_on and not room.sound.playing and room.time > 0, "the music can be turned off")
	var known: int = g.learner.memory.size()
	press("Stop")
	await frames(3)
	check(g.mode == g.Mode.MENU and not root.disable_3d and g.quiet_room == null and g.menu.visible, "and back to the menu")
	check(Learner.new(code).memory.size() == known and known > 5, "what was learnt is kept (%d words)" % known)
	DirAccess.remove_absolute(Learner.save_path)
	DirAccess.remove_absolute("user://quiet_%s.cfg" % code)
	quit(1 if bad else 0)
