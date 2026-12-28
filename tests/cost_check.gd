extends SceneTree
## What a word costs in swaps: the least possible, and for a player who always builds it along the top row.
const Solver := preload("res://tests/solver.gd")
func _initialize() -> void:
	Learner.save_path = "user://cost.json"
	for code in ["ja", "ko", "zht", "yue"]:
		var l := Learner.new(code)
		for hard in [1, 3, 6]:
			var least := 0
			var plain := 0
			for i in 150:
				var three: Array = l.words.slice(i * 6, i * 6 + 3).map(func(w): return Learner.tiles(w.word))
				var b := BoardModel.new(l)
				b.new_puzzle(three, hard)
				least += b.effort(three[0])
				for t in 12:
					var d: Array = Solver.next_drag(b, three[0])
					if d.is_empty() or d[0] == -1:
						break
					for q in range(1, d.size()):
						b.swap(d[q - 1], d[q])
						plain += 1
			print("%s difficulty %d: least %.1f swaps a word, careless %.1f" % [code, hard, least / 150.0, plain / 150.0])
	DirAccess.remove_absolute(Learner.save_path)
	quit()
