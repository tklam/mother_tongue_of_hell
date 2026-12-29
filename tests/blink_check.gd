extends SceneTree
## Every student has eyelids that close, blinks now and then, and stops while the game is paused.
## Run: godot --headless --path . --fixed-fps 60 -s tests/blink_check.gd
var bad := 0
func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func _initialize() -> void:
	run()

func run() -> void:
	seed(2)
	for who in Wardrobe.HEROES:
		var m := Wardrobe.model(who)
		root.add_child(m)
		var b: Array = m.get_children().filter(func(c): return c is Blink)
		check(b.size() == 1 and b[0].lids.size() == 2, "%s has lids and lashes that close" % who)
		if b.is_empty():
			continue
		var times := 0
		var most := 0.0
		var closed := 0
		var was := 0.0
		for i in 60 * 60:
			b[0]._process(1 / 60.0)
			var now: float = b[0].lids[0][0].get_blend_shape_value(b[0].lids[0][1])
			times += int(was == 0 and now > 0)
			closed += int(now > .5)
			most = maxf(most, now)
			was = now
		check(times >= 8 and times <= 30 and most == 1.0, "%s blinks %d times a minute, fully" % [who, times])
		check(closed < 60 * 5, "with the eyes open nearly all the time (shut %.1f s)" % (closed / 60.0))
		b[0].wait = 0
		b[0].at = -1
		paused = true
		for i in 10:
			await process_frame
		check(b[0].at < 0, "and not while paused")
		paused = false
		m.free()
	quit(1 if bad else 0)
