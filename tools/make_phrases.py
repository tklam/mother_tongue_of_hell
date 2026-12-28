"""data/phrases.txt -> data/phrases.json, with readings. Run after make_words.py, with the same Python packages."""
import json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, ROOT + "/tools")
import readings as R
LANGS = ("ja", "ko", "zht", "yue")
words = {l: json.load(open(f"{ROOT}/data/words/{l}.json"))["words"] for l in ("ja",)}
kana = {w["word"]: w["reading"].split("  ")[0] for w in words["ja"] if "  " in w["reading"]}
met = {l: {w["gloss"]: w["word"] for w in json.load(open(f"{ROOT}/data/words/{l}.json"))["words"]} for l in LANGS}
glosses = {l.split("|")[0] for l in open(ROOT + "/data/vocabulary.txt") if l[0] != "#"}

def pieces(s):
    out = []
    for t in s.split(" "):
        stick = t[0] == "+"; t = t.lstrip("+")
        which = int(t[0]) if t[0] in "12" else 0
        text, _, own = (t[1:] if which else t).partition("="); own = own.replace("_", " ")
        out.append([text, which, stick, own])
    return out

def reading(code, ps):
    if code in ("zht", "yue"):
        # Read as a whole, so that each character gets the sound it has in this phrase.
        make = R.pinyin if code == "zht" else R.jyutping
        return " ".join(own or make(text) for text, _, _, own in ps)
    chunks = []                      # [text, its reading if given]
    for text, _, stick, own in ps:
        if code == "ko" and stick: chunks[-1][0] += text
        else: chunks.append([text, own])
    # Only in verbs does a last う stay apart: kau, but gakkō.
    return " ".join(own or (R.romaji(text, text if text in VERBS else "") if code == "ja" else R.korean(text)) for text, own in chunks)

VERBS = ("かう", "あらう", "うたう", "ならう")

out = {l: [] for l in LANGS}
for line in open(ROOT + "/data/phrases.txt"):
    if line[0] == "#" or not line.strip(): continue
    keys, en, *rest = line.strip().split("|"); keys = keys.split("+")
    assert len(keys) == 2 and len(rest) == 4, line
    for k in keys: assert k in glosses, (k, line)
    # English pieces run until the next number.
    english = [[t.strip(), int(n)] for n, t in re.findall(r"([12])([^12]+)", en)]
    assert sorted(n for _, n in english) == [1, 2], line
    for l, s in zip(LANGS, rest):
        if s == "-" or any(k not in met[l] for k in keys): continue
        ps = pieces(s)
        if l == "ja":
            # Words learnt in kanji appear in kanji here too.
            for p in ps:
                w = p[1] and met[l][keys[p[1] - 1]]
                if w and p[0] == kana.get(w): p[0], p[3] = w, p[0]
        assert {p[1] for p in ps} >= {1, 2}, (l, line)
        gap = "" if l in ("zht", "yue") else " "
        shown = [[("" if stick or not i else gap) + text, which] for i, (text, which, stick, _) in enumerate(ps)]
        out[l].append({"words": [met[l][k] for k in keys], "text": "".join(t for t, _ in shown), "parts": shown, "reading": reading(l, ps), "english": english})
json.dump(out, open(ROOT + "/data/phrases.json", "w"), ensure_ascii=False, indent=0)
for l in LANGS: print(l, len(out[l]))
if "-v" in sys.argv:
    for l in LANGS: print("\n" + l + ": " + "; ".join(p["text"] + " " + p["reading"] for p in out[l]))
    # A coloured piece should be recognisable as the word that was learnt.
    for l in LANGS:
        odd = [f'{t.strip()} ({p["words"][n - 1]})' for p in out[l] for t, n in p["parts"] if n and not set(t) & set(p["words"][n - 1])]
        print("\n" + l + " unlike the word learnt:", "; ".join(dict.fromkeys(odd)))
