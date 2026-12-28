extends RefCounted
## Finds the drags that spell a word along the top row, using only moves a player can make.

static func route(from: int, to: int, fixed: Array) -> Array:
	var prev := {from: -1}
	var queue := [from]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		if i == to:
			var path := []
			while i != -1:
				path.push_front(i)
				i = prev[i]
			return path
		for n in BoardModel.neighbours(i):
			if n not in fixed and not prev.has(n):
				prev[n] = i
				queue.append(n)
	return []

## The next drag towards spelling the word, or [] if it is already spelled on the top row.
static func next_drag(b: BoardModel, word: String) -> Array:
	var fixed := []
	for k in word.length():
		if b.cells[k] != word[k]:
			for i in b.cells.size():
				if b.cells[i] == word[k] and i not in fixed:
					return route(i, k, fixed)
			return [-1]
		fixed.append(k)
	return []
