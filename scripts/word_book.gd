class_name WordBook
## Sorts the journal's words into groups.

const VOWEL_ROWS := {"ja": "あかさたなはまやらわ", "ko": "ㄱㄴㄷㄹㅁㅂㅅㅇㅈㅊㅋㅌㅍㅎ"}
## Initials of Mandarin (pinyin) and Cantonese (jyutping), in the order they are taught.
const INITIALS := {
	"zht": [["b p m f", ["b", "p", "m", "f"]], ["d t n l", ["d", "t", "n", "l"]], ["g k h", ["g", "k", "h"]], ["j q x", ["j", "q", "x"]], ["zh ch sh r", ["zh", "ch", "sh", "r"]], ["z c s", ["z", "c", "s"]], ["y w, vowels", []]],
	"yue": [["b p m f", ["b", "p", "m", "f"]], ["d t n l", ["d", "t", "n", "l"]], ["g k ng h", ["g", "k", "ng", "h"]], ["gw kw w", ["gw", "kw", "w"]], ["z", ["z"]], ["c", ["c"]], ["s", ["s"]], ["j, vowels", []]]}
const ROMAN := {"a": 0, "i": 0, "u": 0, "e": 0, "o": 0, "k": 1, "g": 1, "s": 2, "z": 2, "j": 2, "t": 3, "d": 3, "c": 3, "n": 4, "h": 5, "f": 5, "b": 5, "p": 5, "m": 6, "y": 7, "r": 8, "w": 9}
## The 19 Korean first consonants, doubled ones filed with the plain.
const HANGUL := [0, 0, 1, 2, 2, 3, 4, 5, 5, 6, 6, 7, 8, 8, 9, 10, 11, 12, 13]

static var _phrases := {}

## Phrases whose words have both been met.
static func phrases(l: Learner) -> Array:
	if _phrases.is_empty():
		_phrases = JSON.parse_string(FileAccess.get_file_as_string("res://data/phrases.json"))
	return _phrases[l.code].filter(func(p): return p.words.all(func(w): return l.memory.has(w)))

static func phrase_count(l: Learner) -> int:
	phrases(l)
	return _phrases[l.code].size()

static func sound_of(w: Dictionary, code: String) -> String:
	if code == "ko":
		var c: int = w.word.unicode_at(0) - 0xAC00
		return VOWEL_ROWS.ko[HANGUL[c / 588]] if c >= 0 and c < 11172 else "ㅇ"
	if code == "ja":
		# "kana  romaji" for kanji words, plain romaji otherwise.
		return VOWEL_ROWS.ja[ROMAN.get(plain(w.reading.get_slice("  ", w.reading.get_slice_count("  ") - 1))[0], 0)]
	var r := plain(w.reading)
	var best := ""
	var home: String = INITIALS[code][-1][0]
	for g in INITIALS[code]:
		for i in g[1]:
			if r.begins_with(i) and i.length() > best.length():
				best = i
				home = g[0]
	return home

## Without tone marks or capitals.
static func plain(s: String) -> String:
	var out := ""
	for c in s.to_lower().strip_edges():
		var at := "āáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜü".find(c)
		out += c if at < 0 else "aeiouvv"[at / 4]
	return out

static func group_of(w: Dictionary, code: String, by: String) -> String:
	return w.get("topic", "Other") if by == "topic" else sound_of(w, code)

## [name, words, words met] for each group, in a fixed order.
static func groups(l: Learner, by: String) -> Array:
	var all := {}
	var known := {}
	for w in l.words:
		var g := group_of(w, l.code, by)
		all[g] = all.get(g, 0) + 1
		known[g] = known.get(g, 0) + (1 if l.memory.has(w.word) else 0)
	var names := all.keys()
	if by == "topic":
		names.sort()
	else:
		var order: Array = Array(VOWEL_ROWS[l.code].split("")) if VOWEL_ROWS.has(l.code) else INITIALS[l.code].map(func(g): return g[0])
		names.sort_custom(func(a, b): return order.find(a) < order.find(b))
	return names.map(func(n): return [n, all[n], known[n]])

## The words met in one group: by sound in reading order, otherwise the shakiest first.
static func met(l: Learner, by: String, group: String) -> Array:
	var out := l.words.filter(func(w): return l.memory.has(w.word) and (by == "weak" or (by == "fading" and l.is_fading(w.word)) or by != "fading" and group_of(w, l.code, by) == group))
	var key := {}
	for w in out:
		key[w.word] = plain(w.reading) if by == "sound" else -l.weakness(w.word)
	out.sort_custom(func(a, b): return key[a.word] < key[b.word] if key[a.word] != key[b.word] else a.word < b.word)
	return out
