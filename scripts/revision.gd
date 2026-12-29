class_name Revision
extends VBoxContainer
## A short round of questions about words already met. The world is paused.
## listen: hear it, pick the meaning. spot: hear it, pick how it is written. which: read the meaning,
## pick the right recording. match: pair four. recall: read the meaning, pick the word.
## Questions by ear always come with a hint, the meaning or the syllables: bare sounds are hard to tell apart.
## Right answers give health and magic back, less for a word gone over a moment ago.

signal finished

const ROUND := 5
const EARS := ["listen", "spot", "which"]
const FRESH := 240.0              # seconds until a word is worth its full reward again
const HP := 6
const MP := 9

var game: Node
var learner: Learner
var font: Font
var queue: Array = []             # [kind, words]
var asked := 0
var right := 0
var gained := Vector2i.ZERO       # health, magic
var open_word := ""              # match: the word tapped first
var left := {}                    # match: words still to pair
var slips := {}
var sure := true                  # no mistake yet in this question

static func ready_for(l: Learner) -> bool:
	return l.memory.size() >= 4

func begin(g: Node, only: Array = [], count := ROUND, ears := false) -> void:
	game = g
	learner = g.learner
	font = g.font
	add_theme_constant_override("separation", 10)
	var pool := learner.words.filter(func(w): return learner.memory.has(w.word) and (only.is_empty() or w.word in only))
	if pool.is_empty():
		pool = learner.words.filter(func(w): return learner.memory.has(w.word))
	# The weakest and the longest unseen first, with a little luck.
	var score := {}
	for w in pool:
		score[w.word] = learner.weakness(w.word) * 2 + rest(w.word) * 2 + randf() + (4.0 if learner.is_fading(w.word) else 0.0)
	pool.sort_custom(func(a, b): return score[a.word] > score[b.word])
	var by_ear := EARS.duplicate()
	by_ear.shuffle()
	var kinds := [by_ear[0], by_ear[1], "match", by_ear[2], "recall"]
	if ears:
		kinds = by_ear + by_ear
	elif count < ROUND:
		kinds = [by_ear[0], by_ear[1] if randf() < .4 else "recall"]
		kinds.shuffle()
	for k in kinds:
		if k == "match" and pool.size() >= 4:
			var four := []
			for w in pool:
				if four.size() < 4 and four.all(func(x): return x.gloss != w.gloss):
					four.append(w)
			queue.append([k, four])
			for w in four.slice(0, 2):
				pool.erase(w)
				pool.append(w)
			continue
		var w: Dictionary = pool.pop_front()
		pool.append(w)
		queue.append(["recall" if k in EARS and not hearable(w) else k if k != "match" else "recall", [w]])
	next()

func hearable(w: Dictionary) -> bool:
	return game.voices_on and game.voice_of(w.word) != null

## 0 just after revising a word, 1 when it has rested long enough.
func rest(word: String) -> float:
	var last := float(learner.memory[word].get("revised", 0))
	return clampf((Time.get_unix_time_from_system() - last) / FRESH, 0, 1)

func next() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	if asked >= queue.size():
		finished.emit()
		return
	var q: Array = queue[asked]
	asked += 1
	sure = true
	var dots := Label.new()
	game.label(dots, 20, Color(1, .75, .4))
	dots.text = "●".repeat(asked) + "○".repeat(queue.size() - asked)
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(dots)
	match q[0]:
		"listen": choice(q[1][0], true)
		"spot": choice(q[1][0], true, true)
		"which": which(q[1][0])
		"recall": choice(q[1][0], false)
		"match": pairs(q[1])

## Three wrong answers, met before if possible, never with the same meaning: of a similar length,
## or for the ear, of a similar sound. Words that sound the same are never set against each other.
func others(w: Dictionary, by_ear := false) -> Array:
	var met := learner.words.filter(func(x): return x.gloss != w.gloss and x.word != w.word and x.reading != w.reading and learner.memory.has(x.word))
	met.shuffle()
	met.sort_custom(func(a, b): return absi(a.word.length() - w.word.length()) < absi(b.word.length() - w.word.length()))
	if by_ear:
		met.sort_custom(func(a, b): return a.reading.similarity(w.reading) > b.reading.similarity(w.reading))
		met = met.slice(0, 4)
	met = met.slice(0, 8)
	met.shuffle()
	var out := []
	for x in met + learner.words:
		if out.size() < 3 and x.word != w.word and x.gloss != w.gloss and x.reading != w.reading and (not by_ear or hearable(x)) and out.all(func(o): return o.gloss != x.gloss and o.reading != x.reading and o.word != x.word):
			out.append(x)
	return out

func button(text: String, px: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", px)
	b.custom_minimum_size = Vector2(120, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b

func grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	return g

func choice(w: Dictionary, by_ear: bool, written := false) -> void:
	if by_ear:
		var ear := button("♪  ▶", 40)
		ear.custom_minimum_size.y = 96
		ear.pressed.connect(func(): game.speak(w.word))
		add_child(ear)
		hint(w.gloss if written else w.reading)
		game.speak(w.word)
	else:
		var l := Label.new()
		game.label(l, 32, Color(1, .92, .8))
		l.text = w.gloss
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.y = 80
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)
	var g := grid()
	add_child(g)
	var all := others(w, by_ear) + [w]
	all.shuffle()
	for x in all:
		var b := button(x.gloss if by_ear and not written else x.word, 24 if by_ear and not written else 32)
		b.set_meta("word", x.word)
		b.pressed.connect(func(): answer(g, b, w))
		g.add_child(b)

func hint(text: String) -> void:
	var l := Label.new()
	game.label(l, 26, Color(1, .85, .55))
	l.text = text
	l.set_meta("hint", true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)

## Three recordings, one meaning. Each can be played as often as wanted before choosing.
func which(w: Dictionary) -> void:
	var l := Label.new()
	game.label(l, 32, Color(1, .92, .8))
	l.text = w.gloss
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.y = 80
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(l)
	hint(w.reading)
	var g := grid()
	add_child(g)
	var all := others(w, true).slice(0, 2) + [w]
	all.shuffle()
	for x in all:
		var ear := button("♪  ▶", 32)
		ear.set_meta("sound", x.word)
		ear.pressed.connect(func():
			game.to_say.clear()
			game.speaker.stop()
			game.speak(x.word))
		g.add_child(ear)
		var b := button("This one", 24)
		b.set_meta("word", x.word)
		b.pressed.connect(func(): answer(g, b, w))
		g.add_child(b)

func answer(g: GridContainer, b: Button, w: Dictionary) -> void:
	var good: bool = b.get_meta("word") == w.word
	for x in g.get_children():
		x.disabled = true
		if x.has_meta("sound"):
			x.text = x.get_meta("sound")       # what each of them said
		elif x.get_meta("word") == w.word:
			paint(x, true)
	if not good:
		paint(b, false)
	settle(w, good)
	if good:
		right += 1
	tell(w)
	game.speak(w.word)
	await get_tree().create_timer(1.1 if good else 2.4).timeout
	next()

func tell(w: Dictionary) -> void:
	var l := Label.new()
	game.label(l, 22, Color(1, .85, .55))
	l.text = "%s   %s   %s" % [w.word, w.reading, w.gloss]
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)

## Right and wrong differ by sign as well as colour.
func paint(b: Button, good: bool) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(.12, .42, .2) if good else Color(.5, .1, .08)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	for state in ["normal", "disabled", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, s)
	b.add_theme_color_override("font_disabled_color", Color.WHITE)
	if not b.text.begins_with("✓") and not b.text.begins_with("×"):
		b.text = ("✓ " if good else "× ") + b.text

## What sort of answer this is, for the record of what is remembered. Pairing says too little.
func kind_now() -> String:
	var k: String = queue[asked - 1][0] if asked > 0 and asked <= queue.size() else ""
	return "" if k == "match" else k

func settle(w: Dictionary, good: bool, share := 1.0) -> void:
	game.play("pickup" if good else "wrong", 1.1 if good else .9)
	if good:
		var worth := maxf(.25, rest(w.word)) * share
		var got := Vector2i(roundi(HP * worth), roundi(MP * worth))
		gained += got
		game.heal(got.x)
		game.recharge(got.y)
	learner.revised(w.word, good, kind_now())

func pairs(four: Array) -> void:
	open_word = ""
	left.clear()
	slips.clear()
	var g := grid()
	add_child(g)
	var a := four.duplicate()
	var b := four.duplicate()
	a.shuffle()
	b.shuffle()
	for w in four:
		left[w.word] = w
	for i in four.size():
		var x := button(a[i].word, 30)
		x.toggle_mode = true
		x.set_meta("word", a[i].word)
		x.set_meta("side", 0)
		x.pressed.connect(func(): pick(g, x))
		g.add_child(x)
		var y := button(b[i].gloss, 22)
		y.set_meta("word", b[i].word)
		y.set_meta("side", 1)
		y.pressed.connect(func(): pick(g, y))
		g.add_child(y)

func pick(g: GridContainer, b: Button) -> void:
	var word: String = b.get_meta("word")
	if b.get_meta("side") == 0:
		open_word = word
		game.speak(word)
		for x in g.get_children():
			if x.get_meta("side") == 0 and not x.disabled:
				x.button_pressed = x == b
		return
	if open_word == "":
		return
	if word != open_word:
		sure = false
		slips[open_word] = true
		learner.revised(open_word, false)
		game.play("wrong", .9)
		return
	for x in g.get_children():
		if x.get_meta("word") == word:
			x.disabled = true
			paint(x, true)
	if slips.has(word):
		game.play("pickup", .9)
	else:
		settle(left[word], true, .5)
	left.erase(word)
	open_word = ""
	if left.is_empty():
		if sure:
			right += 1
		await get_tree().create_timer(.9).timeout
		next()
