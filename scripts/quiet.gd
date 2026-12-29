class_name Quiet
extends Revision
## The questions of the quiet practice: they go on until the player stops, teach new words a few at a
## time, bring back what was missed, and now and then ask for a word to be spelled on a small board.
## No health or magic to win. What is learnt here counts like everything else, but seals no chapter words.

signal rested                      # a block of questions is done

const BLOCK := 20
const FRESH_WORDS := 5             # new ones in a block at most
const APART := 3                   # questions between two new ones

var note: Label                    # above the question: what the answer was
var again: Array = []              # [word, the question it comes back at]
var lately: Array = []             # the last few words asked
var taught := 0                    # new words in this block
var taught_at := -9
var block_right := 0
var missed_now: Array = []         # words missed in this block
var last_kind := ""
var rested_at := 0
var board_view: BoardView          # while spelling

func open(g: Node, label: Label) -> void:
	game = g
	learner = g.learner
	font = g.font
	note = label
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 10)
	next()

func go_on() -> void:
	taught = 0
	block_right = right
	missed_now.clear()
	next()

func next() -> void:
	board_view = null
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if asked > 0 and asked % BLOCK == 0 and rested_at != asked:
		rested_at = asked
		learner.save()
		rested.emit()
		return
	note.text = ""
	var fresh := newcomer()
	if not fresh.is_empty():
		teach(fresh)
		return
	if asked % 5 == 0:
		learner.save()
	var w := choose()
	var kind := kind_for(w)
	last_kind = kind
	sure = true
	asked += 1
	lately.append(w.word)
	if lately.size() > 4:
		lately.pop_front()
	var four: Array = four_with(w) if kind == "match" else [w]
	queue.append([kind, four])
	match kind:
		"listen": choice(w, true)
		"spot": choice(w, true, true)
		"which": which(w)
		"recall": choice(w, false)
		"match": pairs(four)
		"spell": spell(w)
	# Upright there is room for buttons a thumb cannot miss.
	var s := get_viewport_rect().size
	if kind != "spell" and s.y > s.x:
		for b in find_children("*", "Button", true, false):
			b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 84)

# ---------------------------------------------------------------- which word

## A new word when it is time for one. With many words to go over, none.
func newcomer() -> Dictionary:
	var few := learner.memory.size() < 4
	if not few and (taught >= FRESH_WORDS or asked - taught_at < APART or learner.fading().size() >= Learner.BACKLOG or again.size() >= 4):
		return {}
	for w in learner.words:
		if not learner.memory.has(w.word):
			return w
	return {}

func choose() -> Dictionary:
	for a in again:
		if a[1] <= asked and a[0] not in lately.slice(-1):
			again.erase(a)
			return learner.known[a[0]]
	var pool := learner.words.filter(func(w): return learner.memory.has(w.word) and w.word not in lately)
	if pool.is_empty():
		pool = learner.words.filter(func(w): return learner.memory.has(w.word))
	var score := {}
	for w in pool:
		score[w.word] = learner.weakness(w.word) * 2 + rest(w.word) * 2 + randf() + (4.0 if learner.is_fading(w.word) else 0.0)
	return pool.reduce(func(a, b): return b if score[b.word] > score[a.word] else a)

func kind_for(w: Dictionary) -> String:
	var kinds := ["listen", "spot", "recall", "match", "spell"] if learner.stage(w.word) == 0 else ["recall", "spell", "spell", "which", "listen", "match"]
	kinds = kinds.filter(func(k): return k != last_kind and (k not in EARS or hearable(w)) and (k != "match" or learner.memory.size() >= 4) and (k != "spell" or Learner.tiles(w.word).length() <= BoardModel.COLS))
	return kinds[randi() % kinds.size()] if not kinds.is_empty() else "recall"

func four_with(w: Dictionary) -> Array:
	var four := [w]
	var pool := learner.words.filter(func(x): return learner.memory.has(x.word))
	pool.shuffle()
	for x in pool:
		if four.size() < 4 and four.all(func(y): return y.gloss != x.gloss and y.word != x.word):
			four.append(x)
	return four

# ---------------------------------------------------------------- asking

## Says what the last answer was, where nothing below has to move for it.
func tell(w: Dictionary) -> void:
	note.text = "%s   %s   %s" % [w.word, w.reading, w.gloss]

func line(text: String, px: int, colour: Color, tall := 0.0) -> Label:
	var l := Label.new()
	game.label(l, px, colour)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size.y = tall
	add_child(l)
	return l

## A new word is shown before it is ever asked for.
func teach(w: Dictionary) -> void:
	taught += 1
	taught_at = asked
	learner.introduce(w.word)
	again.append([w.word, asked + (1 if learner.memory.size() < 4 else 2)])
	line("NEW WORD", 20, Color(.55, .85, 1))
	line(w.word, 64, Color(1, .95, .85), 90)
	line(w.reading, 28, Color(1, .85, .55))
	line(w.gloss, 30, Color(1, .92, .8), 50)
	if hearable(w):
		var ear := button("♪  ▶", 32)
		ear.pressed.connect(func(): game.speak(w.word))
		add_child(ear)
	var on := button("Got it", 28)
	on.custom_minimum_size.y = 78
	on.pressed.connect(next)
	add_child(on)
	game.speak(w.word)

## A word on the board, without a demon and free of charge. How much of it is shown depends on how
## well it is known; "Show me" gives it all, and then it comes back soon.
func spell(w: Dictionary) -> void:
	var known := learner.stage(w.word)
	var goal := Learner.tiles(w.word)
	var began := Time.get_ticks_msec()
	var helped := [false]
	line(w.gloss, 30, Color(1, .92, .8))
	var clue := line(Learner.mask(w.word, known) + "    " + w.reading if known < 2 else "＿".repeat(w.word.length()), 28, Color(1, .85, .55))
	var model := BoardModel.new(learner)
	model.new_puzzle([goal], 2 + known)
	var v := BoardView.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size.y = 300
	add_child(v)
	v.reset(model, font)
	v.wanted = [goal]
	v.teach = learner.memory.size() < 8
	board_view = v
	var light := func(all: bool):
		var seen := goal if all else Learner.tiles(Learner.mask(w.word, known))
		v.guides = [[goal, range(seen.length()).filter(func(i): return seen[i] != "＿"), 0]] if (game.tile_hints or all) and (known < 2 or all) else []
	light.call(false)
	var show := button("Show me", 22)
	show.custom_minimum_size.y = 50
	show.visible = known > 0
	show.pressed.connect(func():
		helped[0] = true
		show.disabled = true
		clue.text = w.word + "    " + w.reading
		light.call(true)
		game.speak(w.word))
	add_child(show)
	if known < 2:
		game.speak(w.word)
	v.stepped.connect(func(): game.play("tick", 1 + minf(v.moves, 12) * .05))
	v.released.connect(func():
		var found := model.find_line(goal)
		if found.is_empty() or v.has_meta("done"):
			return
		v.set_meta("done", true)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.teach = false
		show.disabled = true
		v.drop(model.clear(found, []))
		v.guides = []
		spelled(w, helped[0], known, (Time.get_ticks_msec() - began) / 1000.0))

func spelled(w: Dictionary, helped: bool, known: int, seconds: float) -> void:
	if known == 2:
		learner.tested(w.word, "spell", not helped)
	learner.correct(w.word, helped, minf(seconds, 20), known < 2)
	game.play("ding", 1.2)
	if helped:
		miss(w.word)
	else:
		right += 1
	tell(w)
	game.speak(w.word)
	await get_tree().create_timer(1.4).timeout
	next()

func settle(w: Dictionary, good: bool, _share := 1.0) -> void:
	game.play("pickup" if good else "wrong", 1.1 if good else .9)
	learner.revised(w.word, good, kind_now())
	if not good:
		miss(w.word)

func miss(word: String) -> void:
	if word not in missed_now:
		missed_now.append(word)
	if not again.any(func(a): return a[0] == word):
		again.append([word, asked + 3])
