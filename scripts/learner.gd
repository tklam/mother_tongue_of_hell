class_name Learner
extends RefCounted
## Word list for one language plus the player's memory of it (spaced repetition).
## Stage 0: full word shown. 1: some characters hidden. 2: English only.

static var save_path := "user://progress.json"
const LAST_STAGE := 2
const PROMOTE_AFTER := 2
const GAPS := [4, 10, 25]
const BLANK := "☆"                # fills the second tile of a one-character word

var code: String
var info: Dictionary
var words: Array = []
var pool: Array[String] = []
var look := {}
var memory := {}   # word -> {stage, streak, due, weak, level, next, lapse}
var log := {}                     # this session: word -> {new, bad}, for the recap
var turn := 0
var marks := {}                   # chapter title -> best score
var known := {}                   # every word in the list -> its entry
var _near: Array[String] = []     # characters at the learner's level, for filler tiles
var _near_for := -1
var best := 0
var gear: Array = []              # equipment found
var worn: Array = []              # equipment in use
var story := 0                    # next story stage
var lesson: Array = []            # the words of this chapter
var stamps := {}                  # lesson word -> [good answers in a row, turn of the last]
var carry: Array = []             # lesson words left behind: they open the next chapter
var medals := {}                  # chapter title -> "gold" or "bronze"
var checks: Array = []            # memory checks: [word, days since last seen, kind, 1 or 0, day]
var rescued: Array = []           # townspeople turned back from stone, by their English name
var friends: Array = []           # survivors who have told how they kept their words

func _init(lang: String) -> void:
	code = lang
	info = JSON.parse_string(FileAccess.get_file_as_string("res://data/words/%s.json" % lang))
	words = info.words
	for w in words:
		known[w.word] = w
		for c in w.word:
			if c not in pool:
				pool.append(c)
	for group in info.lookalikes:
		for c in group:
			if not look.has(c):
				look[c] = []
			for d in group:
				if d != c:
					look[c].append(d)
	var saved: Dictionary = _read_all().get(lang, {})
	turn = int(saved.get("turn", 0))
	best = int(saved.get("best", 0))
	story = int(saved.get("story", 0))
	memory = saved.get("memory", {})
	gear = saved.get("gear", [])
	worn = saved.get("worn", [])
	marks = saved.get("marks", {})
	friends = saved.get("friends", [])
	rescued = saved.get("rescued", [])
	carry = saved.get("carry", []).filter(func(w): return known.has(w))
	medals = saved.get("medals", {})
	checks = saved.get("checks", [])
	# Words written differently since the last visit keep what was learnt.
	var renamed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/renamed.json")).get(lang, {})
	for w in renamed:
		if memory.has(w) and not known.has(w) and not memory.has(renamed[w]):
			memory[renamed[w]] = memory[w]
	# Words that have left the list since the last visit.
	for w in memory.keys():
		if not known.has(w):
			memory.erase(w)
		elif not memory[w].has("next"):
			# Saved before days were counted: keep what was learnt, and spread the first reviews out.
			var s := int(memory[w].stage)
			memory[w]["level"] = [0, 1, 3][s]
			memory[w]["next"] = today() + absi(hash(w)) % [1, 3, 7][s]

static func _read_all() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	return d if d is Dictionary else {}

func save() -> void:
	var all := _read_all()
	all[code] = {"turn": turn, "best": best, "story": story, "memory": memory, "gear": gear, "worn": worn, "marks": marks, "friends": friends, "rescued": rescued, "carry": carry, "medals": medals, "checks": checks}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(all))

## Characters from words met so far and the next few, so beginners aren't shown the hard ones.
func near() -> Array[String]:
	if _near_for == memory.size() and not _near.is_empty():
		return _near
	_near_for = memory.size()
	_near.clear()
	var ahead := 14
	for w in words:
		if not memory.has(w.word):
			ahead -= 1
			if ahead < 0:
				break
		for c in w.word:
			if c not in _near:
				_near.append(c)
	return _near

func stage(word: String) -> int:
	return int(memory[word].stage) if memory.has(word) else 0

func mastered() -> int:
	return memory.values().filter(func(m): return int(m.stage) == LAST_STAGE).size()

## Words remembered over more than a week.
func by_heart() -> int:
	return memory.keys().filter(func(w): return level(w) >= HEART and stage(w) == LAST_STAGE).size()

# ---------------------------------------------------------------- days
# `due` above spaces words out within a session. These bring them back on later days, just before
# they would be forgotten: after 1, 3, 7, 16, 35 and 90 days, starting over (halfway) after a slip.

const DAYS := [1, 3, 7, 16, 35, 90]
const HEART := 3                  # good on this many later days: known by heart
const BACKLOG := 15               # with this many words fading, nothing new for now

static var days_ahead := 0        # for tests

## Days since 1970 by the clock on the wall; a new one starts at four in the morning.
static func today() -> int:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	return int((Time.get_unix_time_from_system() + bias * 60 - 4 * 3600) / 86400) + days_ahead

func level(word: String) -> int:
	return int(memory[word].get("level", 0)) if memory.has(word) else 0

func is_fading(word: String) -> bool:
	return memory.has(word) and int(memory[word].get("next", 0)) <= today()

## Words due for a review today, the most urgent first.
func fading() -> Array:
	var out := words.filter(func(w): return is_fading(w.word))
	var now := today()
	var need := {}
	for w in out:
		# Two days late matters more after one day than after a month.
		need[w.word] = float(now - int(memory[w.word].next) + 1) / DAYS[mini(level(w.word), DAYS.size() - 1)] + weakness(w.word) * .2
	out.sort_custom(func(a, b): return need[a.word] > need[b.word])
	return out

## A good answer on a day the word was due. Spelling it proves more than picking it from a list,
## which only repeats the same wait once a word is past its first steps.
func kept(word: String, spelled: bool) -> void:
	if not is_fading(word):
		return
	var m: Dictionary = memory[word]
	if spelled or level(word) < 2:
		m["level"] = mini(level(word) + 1, DAYS.size() - 1)
	m["next"] = today() + DAYS[level(word)]

## Forgotten, or needed a hint: back tomorrow. Costs ground only once a day.
func slipped(word: String) -> void:
	var m: Dictionary = memory[word]
	if int(m.get("lapse", 0)) != today():
		m["lapse"] = today()
		m["level"] = level(word) / 2
	m["next"] = today() + 1
	note(word, false)

# ---------------------------------------------------------------- is it still remembered?
# Only the first answer of a day counts, after at least a night away from the word, and only
# without help. "spell": from its meaning, letter by letter. The other kinds are picked from a few answers.

const SPANS := [[1, 4, "After a day or more"], [5, 13, "After a week"], [14, 29, "After two weeks"], [30, 99999, "After a month"]]
const ENOUGH := 10                # fewer words than this say too little for a percentage
const KEEP := 4000

## Days since the word was last seen, 0 if today or not known.
func away(word: String) -> int:
	return maxi(0, today() - int(memory[word].seen)) if memory.has(word) and memory[word].has("seen") else 0

## Seen anywhere, the journal too: no fair test any more today.
func saw(word: String) -> void:
	if memory.has(word):
		memory[word]["seen"] = today()

func can_test(word: String) -> bool:
	return away(word) > 0 and is_fading(word) and stage(word) > 0

## Writes down a check. Returns the days it bridged, 0 if it did not count.
func tested(word: String, kind: String, good: bool) -> int:
	var days := away(word)
	if days > 0:
		checks.append([word, days, kind, int(good), today()])
		if checks.size() > KEEP:
			checks = checks.slice(-KEEP)
	saw(word)
	return days

## [remembered, tested] words for a span of days: the latest check of each word.
func retention(from: int, to: int, spelled: bool) -> Array:
	var last := {}
	for c in checks:
		if int(c[1]) >= from and int(c[1]) <= to and (c[2] == "spell") == spelled:
			last[c[0]] = int(c[3])
	return [last.values().count(1), last.size()]

func note(word: String, is_new: bool) -> void:
	if not log.has(word):
		log[word] = {"new": false, "bad": 0}
	if is_new:
		log[word].new = true
	else:
		log[word].bad += 1

# ---------------------------------------------------------------- weak spots

const WEAK := .8                  # from here on a word counts as a weak spot
const CROWDED := 6                # with this many weak spots, no new words

const PER_CHAPTER := 6            # new words at a time, so nobody drowns

var focus := false                # training: weak words only
var budget := PER_CHAPTER         # new words still to come before the next chapter
var recent: Array = []            # the last few words asked, so weak ones don't come back to back

## How much trouble a word gives: up with every miss, hint and slow answer, down with clean ones.
func weakness(word: String) -> float:
	return float(memory[word].get("weak", 0.0)) if memory.has(word) else 0.0

func trouble(word: String, much: float) -> void:
	memory[word]["weak"] = minf(4.0, weakness(word) + much)

## Weak words, worst first.
func weakest(limit := 999) -> Array:
	var out := words.filter(func(w): return weakness(w.word) >= WEAK)
	out.sort_custom(func(a, b): return weakness(a.word) > weakness(b.word))
	return out.slice(0, limit)

## Next word to fight: every third or so a weak spot, else words fading since other days, due reviews, then something new
## (unless there is already plenty to work on), then the least overdue.
func pick(exclude: Array) -> Dictionary:
	var e := _pick(exclude)
	recent.append(e.word)
	if recent.size() > 3:
		recent.pop_front()
	return e

func _pick(exclude: Array) -> Dictionary:
	var weak := weakest().filter(func(w): return w.word not in exclude and w.word not in recent)
	if not weak.is_empty() and (focus or randf() < .35):
		# Mostly the worst, sometimes one of the others.
		return weak[int(pow(randf(), 2) * weak.size())]
	# Most of the rest are the words of this chapter: a few at a time, until each is learnt.
	var open := lesson.filter(func(w): return not is_sealed(w) and w not in exclude and w not in recent)
	if not open.is_empty() and not focus and randf() < .7:
		var met := open.filter(func(w): return memory.has(w))
		if met.size() < 3 and met.size() < open.size():
			met.append(open.filter(func(w): return not memory.has(w))[0])
		return known[met[randi() % met.size()]]
	var old := fading().filter(func(w): return w.word not in exclude and w.word not in recent) if not focus else []
	if not old.is_empty() and randf() < .6:
		return old[0]
	var fresh: Dictionary = {}
	var soonest: Dictionary = {}
	for w in words:
		if w.word in exclude:
			continue
		if not memory.has(w.word):
			if fresh.is_empty():
				fresh = w
			continue
		if soonest.is_empty() or memory[w.word].due < memory[soonest.word].due:
			soonest = w
	if soonest.is_empty():
		return fresh
	if memory[soonest.word].due <= turn or fresh.is_empty():
		return soonest
	if (focus or budget <= 0 or old.size() >= BACKLOG or weakest(CROWDED).size() >= CROWDED) and memory.size() > exclude.size() + 4:
		return soonest
	return fresh

func next_new(exclude: Array) -> Dictionary:
	for w in lesson:
		if not memory.has(w) and w not in exclude:
			return known[w]
	if budget <= 0 and memory.size() > exclude.size():
		# Enough new ones for now: go over one that has been met.
		var met := words.filter(func(w): return memory.has(w.word) and w.word not in exclude)
		if not met.is_empty():
			met.sort_custom(func(a, b): return memory[a.word].due - 8 * weakness(a.word) < memory[b.word].due - 8 * weakness(b.word))
			return met[randi() % mini(5, met.size())]
	for w in words:
		if not memory.has(w.word) and w.word not in exclude:
			return w
	return {}

# ---------------------------------------------------------------- the words of a chapter

const LESSON := 8
const GOOD := 2                   # good answers in a row that seal a word, not one right after the other

## What was left behind last time, then new words, then the weakest and the fading ones.
func set_lesson() -> void:
	lesson = carry.slice(0, LESSON)
	stamps.clear()
	var add := func(from: Array, most: int):
		for w in from:
			if most > 0 and lesson.size() < LESSON and w.word not in lesson:
				lesson.append(w.word)
				most -= 1
	var fresh := words.filter(func(w): return not memory.has(w.word))
	var tired := weakest().size() >= CROWDED or fading().size() >= BACKLOG
	add.call(weakest(), 2)
	add.call(fresh, 2 if tired else PER_CHAPTER)
	add.call(weakest() + fading(), LESSON)
	var met := words.filter(func(w): return memory.has(w.word))
	met.sort_custom(func(a, b): return stage(a.word) < stage(b.word))
	add.call(met + fresh, LESSON)
	budget = lesson.filter(func(w): return not memory.has(w)).size()

func is_sealed(word: String) -> bool:
	return stamps.has(word) and stamps[word][0] >= GOOD

func sealed_count() -> int:
	return lesson.filter(is_sealed).size()

func stamp(word: String, good: bool) -> void:
	if word not in lesson or is_sealed(word):
		return
	var was: Array = stamps.get(word, [0, -9])
	if not good:
		stamps[word] = [0, turn]
	elif was[0] == 0 or turn - was[1] >= 2:
		stamps[word] = [was[0] + 1, turn]

func introduce(word: String) -> void:
	if not memory.has(word) and known.has(word):
		budget -= 1
		memory[word] = {"stage": 0, "streak": 0, "due": turn, "level": 0, "next": today() + 1, "seen": today()}
		note(word, true)

## `seconds` is how long the answer took; slow ones count as a little trouble.
## `aided`: some of its letters were on show, which proves no more than picking it from a list.
func correct(word: String, hinted: bool, seconds := 0.0, aided := false) -> void:
	introduce(word)
	turn += 1
	if not memory.has(word):
		return
	var m: Dictionary = memory[word]
	if hinted:
		trouble(word, .7)
	elif seconds > 25 + 5 * word.length():
		trouble(word, .3)
	else:
		m["weak"] = weakness(word) * .55
	saw(word)
	stamp(word, not hinted)
	if hinted:
		slipped(word)
		m.stage = maxi(0, int(m.stage) - 1)
		m.streak = 0
		m.due = turn + 3
		return
	kept(word, not aided)
	m.streak = int(m.streak) + 1
	if m.streak >= PROMOTE_AFTER and m.stage < LAST_STAGE:
		m.stage = int(m.stage) + 1
		m.streak = 0
	m.due = turn + maxi(3, int(GAPS[int(m.stage)] * (1 + int(m.streak)) / (1 + weakness(word))))

func missed(word: String) -> void:
	introduce(word)
	if not memory.has(word):
		return
	trouble(word, 1.0)
	slipped(word)
	turn += 1
	saw(word)
	stamp(word, false)
	var m: Dictionary = memory[word]
	m.stage = maxi(0, int(m.stage) - 1)
	m.streak = 0
	m.due = turn + 2

## From the revision rounds. Picking an answer is easier than spelling, so it can uncover less.
func revised(word: String, good: bool, kind := "") -> void:
	if not memory.has(word):
		return
	if kind != "":
		tested(word, kind, good)
	saw(word)
	var m: Dictionary = memory[word]
	m["revised"] = Time.get_unix_time_from_system()
	turn += 1
	stamp(word, good)
	if not good:
		trouble(word, .6)
		slipped(word)
		m.due = turn + 2
		return
	kept(word, false)
	m["weak"] = weakness(word) * .6
	m.due = maxi(int(m.due), turn + GAPS[int(m.stage)])
	if int(m.stage) == 0:
		m.streak = int(m.streak) + 1
		if m.streak >= PROMOTE_AFTER:
			m.stage = 1
			m.streak = 0

## What the board spells: the word itself, or one character and the blank tile.
static func tiles(word: String) -> String:
	return word + BLANK if word.length() == 1 else word

static func mask(word: String, at_stage: int) -> String:
	if at_stage <= 0:
		return word
	var out := ""
	for i in word.length():
		out += word[i] if at_stage == 1 and i % 2 == 0 else "＿"
	return out
