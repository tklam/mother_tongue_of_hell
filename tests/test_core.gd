extends SceneTree
## Run: godot --headless --path . -s tests/test_core.gd
const Solver := preload("res://tests/solver.gd")
var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("FAIL ", what)

## With the scramble undone, every word stands complete on its own separate tiles.
func solved(b: BoardModel, want: Array) -> void:
	var seen: Array = []
	for n in want.size():
		var l: Array = b.solution[n]
		check(l in BoardModel.lines(want[n].length()), "word is in a straight line")
		for k in l.size():
			check(b.cells[l[k]] == want[n][k], "undoing the swaps spells " + want[n])
			check(l[k] not in seen, "words don't share tiles")
			seen.append(l[k])

func _init() -> void:
	Learner.save_path = "user://test_progress.json"
	DirAccess.remove_absolute(Learner.save_path)
	for code in ["ja", "ko", "zht", "yue"]:
		var l := Learner.new(code)
		check(l.words.size() >= 1000, code + " word count")
		var b := BoardModel.new(l)
		for game in 120:
			var three: Array = []
			while three.size() < 3:
				var w: String = Learner.tiles(l.words[randi() % l.words.size()].word)
				if w not in three:
					three.append(w)
			var undo := b.new_puzzle(three, 1 + game % 6)
			for w in three:
				check(b.find_line(w).is_empty(), "scrambled board has no finished word")
				check(b.effort(w) > 0, "effort agrees that the word is unfinished")
			undo.reverse()
			for m in undo:
				b.swap(m[0], m[1])
			solved(b, three)
		var spelled := 0
		var drags := 0
		var extra := 0
		for game in 40:
			var want: Array = []
			while want.size() < 3:
				var w: String = Learner.tiles(l.words[randi() % l.words.size()].word)
				if w not in want:
					want.append(w)
			var level := 1 + game % 6
			var made := b.new_puzzle(want, level)
			extra += made.size() - 3 * level
			var before := b.cells.duplicate()
			made.reverse()
			for m in made:
				check(m[1] in BoardModel.neighbours(m[0]), "scrambled by neighbour swaps")
				b.swap(m[0], m[1])
			solved(b, want)
			b.cells = before
			for turn in 10:
				for w in want:
					check(b.find_line(w).is_empty(), "no word arrives already spelled")
				var hit: String = want[turn % 3]
				for step in 12:
					var d: Array = Solver.next_drag(b, hit)
					if d.is_empty() or d[0] == -1:
						check(d.is_empty(), "tile missing for " + hit)
						break
					for q in range(1, d.size()):
						check(absi(d[q] - d[q - 1]) in [1, BoardModel.COLS], "straight swaps only")
						b.swap(d[q - 1], d[q])
					drags += 1
				var line := b.find_line(hit)
				check(line.size() == hit.length(), "can be spelled by dragging: " + hit)
				if line.is_empty():
					continue
				spelled += 1
				var fresh: String = Learner.tiles(l.words[randi() % l.words.size()].word)
				var added: Array = []
				if fresh not in want:
					want[turn % 3] = fresh
					added = [fresh]
				b.clear(line, want)
				var swaps := b.add_words(want, added, level)
				check(added.is_empty() or swaps.size() >= level, "new word is scrambled")
				var held: Array = []
				for w in want:
					var tiles := b.tiles_for(w, held)
					check(not tiles.is_empty(), "board holds every word's tiles at once")
					held.append_array(tiles)
				check(b.cells.all(func(c): return c.length() == 1), "every cell filled")
		print("%s: %d of 400 words spelled by dragging, %.1f drags each; %.2f extra scramble swaps per puzzle" % [code, spelled, float(drags) / spelled, extra / 40.0])
		var first: String = l.pick([]).word
		check(l.stage(first) == 0, "new word starts shown")
		for i in 2: l.correct(first, false)
		check(l.stage(first) == 1, "promoted after two")
		check(l.pick([]).word != first, "not repeated at once")
		for i in 2: l.correct(first, false)
		check(l.stage(first) == 2 and l.mastered() == 1, "mastered")
		l.missed(first)
		check(l.stage(first) == 1, "miss demotes")
		l.correct("x", false)
		l.turn += 2
		check(l.pick(["x"]).word == first, "missed word returns")
		l.correct(first, true)
		check(l.stage(first) == 0, "hint demotes")
		l.save()
		check(Learner.new(code).memory.has(first), "progress survives reload")
	# A player who keeps failing five words must be given more of them, until they improve.
	DirAccess.remove_absolute(Learner.save_path)
	var p := Learner.new("ko")
	for i in 30:
		p.correct(p.words[i].word, false, 3)
	var hard: Array = p.words.slice(3, 8).map(func(w): return w.word)
	for w in hard:
		p.missed(w)
	check(p.weakest().size() == 5 and p.weakest().all(func(w): return w.word in hard), "weak words found")
	var asked := 0
	for i in 200:
		var w: String = p.pick([]).word
		if w in hard:
			asked += 1
			p.missed(w)
		else:
			p.correct(w, false, 3)
	check(asked > 60, "weak words are trained more (%d of 200)" % asked)
	print("five weak words among %d known were asked %d times out of 200" % [p.memory.size(), asked])
	var again := 0
	while not p.weakest().is_empty() and again < 300:
		p.correct(p.pick([]).word, false, 3)
		again += 1
	check(p.weakest().is_empty(), "and stop being weak once learned")
	p.missed(hard[0])
	p.missed(hard[1])
	p.missed(hard[2])
	p.missed(hard[3])
	p.missed(hard[4])
	p.focus = true
	var only := 0
	for i in 50:
		only += int(p.pick([]).word in hard)
	check(only == 50, "training uses weak words only (%d of 50)" % only)
	p.correct(hard[0], false, 60)
	check(p.weakness(hard[0]) > 1, "a very slow answer is not a clean one")
	# Finger jumping from every tile to every other: the tile must arrive by straight swaps alone.
	var l2 := Learner.new("ja")
	var v := BoardView.new()
	v.size = Vector2(600, 556)
	v.reset(BoardModel.new(l2), null)
	for from in 30:
		for to in 30:
			for i in 30:
				v.model.cells[i] = str(i)
			v.held = from
			v.moves = 0
			var seen := [from]
			var note := func(): seen.append(v.held)
			v.stepped.connect(note)
			v.touch(v.centre(to))
			v.stepped.disconnect(note)
			var steps := absi(from % 6 - to % 6) + absi(from / 6 - to / 6)
			check(v.held == to and v.model.cells[to] == str(from) and v.moves == steps, "tile follows finger")
			for q in range(1, seen.size()):
				check(seen[q] in BoardModel.neighbours(seen[q - 1]), "each swap is with a straight neighbour")
	v.free()
	check(Learner.mask("ねこ", 1) == "ね＿" and Learner.mask("ねこ", 2) == "＿＿", "mask")
	DirAccess.remove_absolute(Learner.save_path)
	print("FAILED %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)
