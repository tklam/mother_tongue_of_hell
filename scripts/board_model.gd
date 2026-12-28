class_name BoardModel
extends RefCounted
## The tile grid, free of any drawing so it can be tested headless.

const COLS := 6
const ROWS := 5

var cells: Array[String] = []
var learner: Learner
var solution: Array = []          # where new_puzzle wrote each word before scrambling
var rng := RandomNumberGenerator.new()

func _init(l: Learner) -> void:
	learner = l
	rng.randomize()
	cells.resize(COLS * ROWS)
	cells.fill("")

## The tiles directly above, below, left and right. Tiles never swap diagonally.
static func neighbours(i: int) -> Array[int]:
	var out: Array[int] = []
	var x := i % COLS
	var y := i / COLS
	if y > 0: out.append(i - COLS)
	if y < ROWS - 1: out.append(i + COLS)
	if x > 0: out.append(i - 1)
	if x < COLS - 1: out.append(i + 1)
	return out

func swap(a: int, b: int) -> void:
	var c := cells[a]
	cells[a] = cells[b]
	cells[b] = c

## The next drag towards spelling a word along the best line, as cells, or [] if it is spelled.
func next_drag(word: String) -> Array:
	var best: Array = []
	var cost := 999
	for l in lines(word.length()):
		var fixed: Array = []
		var first: Array = []
		var total := 0
		var trial := cells.duplicate()
		for k in word.length():
			if trial[l[k]] != word[k]:
				var way := path_to(trial, word[k], l[k], fixed)
				if way.is_empty():
					total = 999
					break
				for q in range(1, way.size()):
					var held = trial[way[q - 1]]
					trial[way[q - 1]] = trial[way[q]]
					trial[way[q]] = held
				total += way.size()
				if first.is_empty():
					first = way
			fixed.append(l[k])
		if total == 0:
			return []
		if total < cost:
			cost = total
			best = first
	return best

## Shortest way to bring a tile with this character to a cell without crossing `fixed`.
func path_to(board: Array, letter: String, goal: int, fixed: Array) -> Array:
	var prev := {goal: -1}
	var queue := [goal]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		if board[i] == letter:
			var way: Array = []
			while i != -1:
				way.append(i)
				i = prev[i]
			return way
		for n in neighbours(i):
			if n not in fixed and not prev.has(n):
				prev[n] = i
				queue.append(n)
	return []

## All straight runs of tiles of this length: left to right, then top to bottom.
static func lines(length: int) -> Array:
	var out := []
	for step in [1, COLS]:
		for y in ROWS:
			for x in COLS:
				if (x + length <= COLS) if step == 1 else (y + length <= ROWS):
					var l := []
					for k in length:
						l.append(y * COLS + x + k * step)
					out.append(l)
	return out

func find_line(word: String, blocked: Array = []) -> Array:
	for l in lines(word.length()):
		var ok := true
		for k in l.size():
			if cells[l[k]] != word[k] or l[k] in blocked:
				ok = false
				break
		if ok:
			return l
	return []

## A filler tile: often a lookalike of a needed character, to make the player read carefully.
func decoy(wanted: Array) -> String:
	var shaky: Array = wanted.filter(func(w): return learner.weakness(w.trim_suffix(Learner.BLANK)) >= Learner.WEAK)
	# More lookalikes for words the player mixes up.
	if not wanted.is_empty() and rng.randf() < (.35 if shaky.is_empty() else .55):
		var from := wanted if shaky.is_empty() else shaky
		var w: String = from[rng.randi() % from.size()]
		var c := w[rng.randi() % w.length()]
		if learner.look.has(c):
			return learner.look[c][rng.randi() % learner.look[c].size()]
	var usual := learner.near()
	return usual[rng.randi() % usual.size()]

## A fresh puzzle: write every word out in full, then scramble with random neighbour swaps.
## Undoing the swaps solves it, so `swaps` per word is both the difficulty and the guarantee.
## Returns the swaps made, as [cell, cell] pairs.
func new_puzzle(wanted: Array, swaps: int) -> Array:
	var spots: Array = []
	for attempt in 200:
		spots = []
		var used: Array = []
		for w in wanted:
			var l := free_line(w.length(), used)
			if l.is_empty():
				break
			spots.append(l)
			used.append_array(l)
		if spots.size() == wanted.size():
			break
	for i in cells.size():
		cells[i] = decoy(wanted)
	for n in wanted.size():
		write(wanted[n], spots[n])
	solution = spots
	return scramble(spots, wanted, swaps)

## After a hit: keep the player's arrangement, and write in and scramble only the fresh words
## (plus any older word that has lost a tile).
func add_words(wanted: Array, fresh: Array, swaps: int) -> Array:
	var used: Array = []
	var absent: Array = []
	for w in wanted:
		var tiles: Array = [] if w in fresh else tiles_for(w, used)
		if tiles.is_empty():
			absent.append(w)
		else:
			used.append_array(tiles)
	var spots: Array = []
	for w in absent:
		var l := free_line(w.length(), used)
		if l.is_empty():
			# Crowded board: move the tiles other words need out of the way.
			var options := lines(w.length())
			l = options[rng.randi() % options.size()]
			for i in l:
				if i in used:
					var spare := range(cells.size()).filter(func(c): return c not in used and c not in l)
					var to: int = spare[rng.randi() % spare.size()]
					swap(i, to)
					used.erase(i)
					used.append(to)
		write(w, l)
		used.append_array(l)
		spots.append(l)
	return scramble(spots, wanted, swaps)

func write(word: String, line: Array) -> void:
	for k in line.size():
		cells[line[k]] = word[k]

func free_line(length: int, used: Array) -> Array:
	var free := lines(length).filter(func(l): return l.all(func(i): return i not in used))
	return free[rng.randi() % free.size()] if not free.is_empty() else []

## Cells holding every tile of a word, or [] if one is missing.
func tiles_for(word: String, used: Array) -> Array:
	var out: Array = []
	for c in word:
		for i in cells.size():
			if cells[i] == c and i not in used and i not in out:
				out.append(i)
				break
	return out if out.size() == word.length() else []

## Words the board can't spell with tiles of their own, no tile shared between two of them.
func missing(words: Array) -> Array:
	var used: Array = []
	var out: Array = []
	for w in words:
		var tiles := tiles_for(w, used)
		if tiles.is_empty():
			out.append(w)
		used.append_array(tiles)
	return out

## The tiles a word is quickest spelled with, letter by letter, leaving out those in `used`.
func guide(word: String, used: Array) -> Array:
	var best: Array = []
	var least := INF
	for l in _lines_cached(word.length()):
		var mine: Array = []
		var sum := 0.0
		for k in l.size():
			var near := -1
			var steps := 99
			for i in cells.size():
				if cells[i] == word[k] and i not in used and i not in mine:
					var n: int = absi(i % COLS - l[k] % COLS) + absi(i / COLS - l[k] / COLS)
					if n < steps:
						steps = n
						near = i
			if near < 0:
				return []
			mine.append(near)
			sum += steps
		if sum < least:
			least = sum
			best = mine
	return best

## Scrambles each word with `swaps` neighbour swaps, remembering where its tiles have been.
func scramble(spots: Array, wanted: Array, swaps: int) -> Array:
	var made: Array = []
	var tiles: Array = spots.map(func(l): return l.duplicate())   # where each word's tiles are now
	var text: Array = spots.map(func(l): return "".join(l.map(func(i): return cells[i])))
	var seen: Array = tiles.map(func(t): return {str(t): true})
	for n in swaps:
		for w in tiles.size():
			_mix(text[w], tiles[w], seen[w], tiles, made)
	# No word may start out spelled, so keep swapping while one is.
	for attempt in 200:
		var clean := true
		for w in wanted:
			var l := find_line(w)
			if not l.is_empty():
				clean = false
				_mix(w, l, {str(l): true}, tiles, made)
		if clean:
			break
	return made

## One swap of one of the word's tiles. Never returns to an earlier arrangement, and prefers
## swaps that leave the word further from being spelled.
func _mix(word: String, mine: Array, seen: Dictionary, everyone: Array, made: Array) -> void:
	var now := effort(word)
	var harder: Array = []
	var other: Array = []
	for a in mine:
		for b in neighbours(a):
			if cells[a] == cells[b]:
				continue
			if seen.has(str(_moved(mine, a, b))):
				continue
			swap(a, b)
			(harder if effort(word) > now else other).append([a, b])
			swap(a, b)
	var options := harder if not harder.is_empty() else other
	if options.is_empty():
		return
	var pick: Array = options[rng.randi() % options.size()]
	swap(pick[0], pick[1])
	made.append(pick)
	seen[str(_moved(mine, pick[0], pick[1]))] = true
	for n in everyone.size():
		if not is_same(everyone[n], mine):
			everyone[n].assign(_moved(everyone[n], pick[0], pick[1]))
	mine.assign(_moved(mine, pick[0], pick[1]))

static func _moved(tiles: Array, a: int, b: int) -> Array:
	return tiles.map(func(i): return b if i == a else (a if i == b else i))

## Roughly how many swaps the word is from being spelled: the fewest steps its tiles must
## travel to fill any line, using whichever copy of each tile is nearest. 0 = spelled.
func effort(word: String) -> int:
	var steps: Array = []
	for c in word:
		var row: Array = []
		row.resize(cells.size())
		row.fill(99)
		for i in cells.size():
			if cells[i] == c:
				for to in cells.size():
					row[to] = mini(row[to], absi(i % COLS - to % COLS) + absi(i / COLS - to / COLS))
		steps.append(row)
	var best := 999
	for l in _lines_cached(word.length()):
		var sum := 0
		for k in l.size():
			sum += steps[k][l[k]]
		best = mini(best, sum)
	return best

static var _line_cache := {}
static func _lines_cached(length: int) -> Array:
	if not _line_cache.has(length):
		_line_cache[length] = lines(length)
	return _line_cache[length]

## Removes tiles, drops the ones above. Returns how many rows each cell fell.
func clear(path: Array, wanted: Array) -> Array[int]:
	var fell: Array[int] = []
	fell.resize(cells.size())
	fell.fill(0)
	for x in COLS:
		var keep: Array = []
		for y in range(ROWS - 1, -1, -1):
			if y * COLS + x not in path:
				keep.append([cells[y * COLS + x], y])
		for k in ROWS:
			var y := ROWS - 1 - k
			var i := y * COLS + x
			if k < keep.size():
				cells[i] = keep[k][0]
				fell[i] = y - keep[k][1]
			else:
				cells[i] = decoy(wanted)
				fell[i] = ROWS - keep.size()
	return fell
