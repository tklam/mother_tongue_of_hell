"""data/vocabulary*.txt -> data/words/*.json, with readings.
Run: python tools/make_words.py   (needs pypinyin, opencc-python-reimplemented, ToJyutping)"""
import json, os, random, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, ROOT + "/tools")
import readings as R
SHORTEST, LONGEST = 1, 5                      # tiles; the board is 6 x 5
NAMES = {"ja": ("日本語", "Japanese"), "ko": ("한국어", "Korean"), "zht": ("正體中文", "Mandarin"), "yue": ("廣東話", "Cantonese")}
# Characters that are easily confused; the board mixes them in on purpose.
LOOK = {"ja": ["シツ", "ソン", "クワ", "ぬめ", "ねれわ", "はほ", "さきち", "るろ", "いり", "こに", "たに", "まよ", "あお", "カヌ", "テチ", "ノメ", "学字", "先光", "生主", "電雷", "車東", "時詩", "間問", "世甘", "界果", "天夫", "気汽", "病疲", "院完", "火人", "山出", "食良", "新親"], "ko": ["나너", "바파", "다타", "하허", "사시", "람랑", "고그", "우오", "머마", "리디", "아어", "이의", "노느", "구국", "과와", "방빵", "친진", "학한", "교고", "커거", "시사", "간강", "늘를", "내네", "제재", "족죽", "음은", "전정", "화하", "양영", "동통", "차자", "장잔", "실신", "비피", "행향", "선성", "생색", "도두", "서소", "관권", "지치", "철절"], "zht": ["未末", "天夫", "今令", "明朋", "友反", "老考", "師帥", "學覺", "生主", "蘋頻", "果界", "昨作", "中申", "國圖", "好奶", "謝射", "再冉", "見貝", "米來", "飯飲", "電雷", "話活", "腦惱", "校較", "醫酉", "氣汽", "時詩", "間問", "飛非", "機幾", "火人", "車東", "媽嗎", "爸爹", "西四", "喜嘉", "歡觀", "高亮", "興與", "漂票", "衣依", "服報", "牛午", "雞難", "蛋蛇", "院完", "世甘", "週過", "書晝", "館飽", "站占", "計討", "程稱", "沒設", "關開", "係系", "不下", "對封", "起趕", "腳卻", "踏蹈", "辦辨", "公分", "室空"], "yue": ["未末", "天夫", "今令", "明朋", "友反", "老考", "師帥", "學覺", "生主", "蘋頻", "果界", "昨作", "中申", "國圖", "好奶", "謝射", "再冉", "見貝", "米來", "飯飲", "電雷", "話活", "腦惱", "校較", "醫酉", "氣汽", "時詩", "間問", "飛非", "機幾", "火人", "車東", "媽嗎", "爸爹", "西四", "喜嘉", "歡觀", "高亮", "興與", "漂票", "衣依", "服報", "牛午", "雞難", "蛋蛇", "院完", "世甘", "週過", "書晝", "館飽", "站占", "計討", "程稱", "沒設", "關開", "係系", "不下", "對封", "起趕", "腳卻", "踏蹈", "辦辨", "公分", "室空", "哋地", "嘅既", "唔吾", "咗左", "嘢野", "係系", "喺係", "冇有", "啲的", "佢巨", "嗰個", "睇看", "瞓訓", "攞羅", "諗念", "搵溫", "嬲男", "冧林"]}

rows, level = [], 0
for l in open(ROOT + "/data/vocabulary.txt"):
    l = l.strip()
    if l.startswith("#"): level = int(l[1:]) if l[1:].isdigit() else level
    elif l: rows.append((level, *l.split("|")))
yue = " ".join(l for l in open(ROOT + "/data/vocabulary_yue.txt") if l[0] != "#").split()
assert len(yue) == len(rows), (len(yue), len(rows))

topic = {w: l.split(": ", 1)[0] for l in open(ROOT + "/data/topics.txt").read().splitlines() if l and l[0] != "#"
         for w in l.split(": ", 1)[1].split("|")}

GLOSS = {"佢": "he, she"}         # Cantonese has one word for both

def entries(code):
    seen = set()
    for (lv, en, ja, ko, zh), yu in zip(rows, yue):
        if code == "ja":
            written, _, kana = ja.partition("="); kana = kana or written
            # Beginners get kana; later words come in their usual spelling.
            options = [written, kana] if lv >= 3 else [kana, written]
            for w in options:
                if SHORTEST <= len(w) <= LONGEST and w not in seen: break
            else: continue
            r = R.romaji(kana, written)
            if w != kana: r = kana + "  " + r
        else:
            w = {"ko": ko, "zht": zh, "yue": yu}[code]
            if not SHORTEST <= len(w) <= LONGEST or w in seen: continue
            r = {"ko": R.korean, "zht": R.pinyin, "yue": R.jyutping}[code](w)
        seen.add(w); yield {"word": w, "reading": r, "gloss": GLOSS.get(w, en) if code == "yue" else en, "level": lv, "topic": topic[en]}

for code, (native, name) in NAMES.items():
    words = list(entries(code))
    # Mixed within each level, so nobody has to sit through all the numbers first.
    random.Random(7).shuffle(words); words.sort(key=lambda w: w["level"])
    json.dump({"code": code, "native": native, "name": name, "lookalikes": LOOK[code], "words": words}, open(f"{ROOT}/data/words/{code}.json", "w"), ensure_ascii=False, indent=0)
    print(code, len(words), "words,", len({c for w in words for c in w["word"]}), "characters", [w["word"] + " " + w["reading"] for w in words[::130]])
