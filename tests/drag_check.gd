extends SceneTree
## The board's friction: small nudges do nothing, slow and very fast swipes both land exactly.
## Run: godot --headless --path . --fixed-fps 60 -s tests/drag_check.gd
var bad := 0
var v: BoardView

func check(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

func button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	v._gui_input(e)

func move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	v._gui_input(e)

func swipe(path: Array, frames_each: int, pieces: int) -> void:
	button(v.centre(path[0]), true)
	for k in range(1, path.size()):
		for p in range(1, pieces + 1):
			move(v.centre(path[k - 1]).lerp(v.centre(path[k]), float(p) / pieces))
			for f in frames_each:
				await process_frame
	button(v.centre(path[-1]), false)

func _initialize() -> void:
	run()

func run() -> void:
	Learner.save_path = "user://drag_check.json"
	v = BoardView.new()
	root.add_child(v)
	v.size = Vector2(576, 634)
	var m := BoardModel.new(Learner.new("ja"))
	v.reset(m, load("res://assets/fonts/noto_ja.otf"))
	for i in m.cells.size():
		m.cells[i] = str(i)
	await process_frame
	var s := v.cell_size()
	button(v.centre(8), true)
	move(v.centre(8) + Vector2(s * .15, 0))
	await process_frame
	check(v.trail.is_empty() and v.held == 8, "a nudge doesn't move a tile")
	move(v.centre(8) + Vector2(s * .5, 0))
	for i in 20:
		await process_frame
	check(v.held == 8, "half way is not far enough")
	button(v.centre(8) + Vector2(s * .5, 0), false)
	check(m.cells[8] == "8", "and nothing was swapped")
	for how in [["slow", 3, 6], ["quick", 1, 2], ["instant", 0, 1]]:
		for i in m.cells.size():
			m.cells[i] = str(i)
		await swipe([0, 1, 2, 8, 14, 13], how[1], how[2])
		check([m.cells[0], m.cells[1], m.cells[2], m.cells[8], m.cells[14], m.cells[13]] == ["1", "2", "8", "14", "13", "0"], how[0] + " swipe follows the finger exactly")
	button(v.centre(0), true)
	move(v.centre(5))
	await process_frame
	var lag: float = v.pointer.distance_to(v.centre(5)) / s
	check(lag > 1, "the tile trails a fast finger (%.1f cells after a frame)" % lag)
	for i in 30:
		await process_frame
	check(v.held == 5, "and catches up within half a second")
	quit(1 if bad else 0)
