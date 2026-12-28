"""Speaks every word to learn and checks each recording with a speech recogniser.
Japanese and Korean: Supertonic 3. Mandarin: Kokoro 82M. Checker: SenseVoice (not shipped).
Needs: pip install sherpa-onnx numpy pykakasi pypinyin opencc-python-reimplemented, ffmpeg, and the three
model folders from the sherpa-onnx releases. Finished words are skipped, so it can be stopped and resumed.
Run: python tools/make_voices.py <folder with the models> <ja|ko|zht> [part of parts, e.g. 0/3]"""
import sys, os, json, glob, re, subprocess, difflib, unicodedata, hashlib
import numpy as np, sherpa_onnx as so
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ROOT + "/tools")
import readings as R
M, LANG = sys.argv[1], sys.argv[2]
PART, PARTS = map(int, (sys.argv[3] if len(sys.argv) > 3 else "0/1").split("/"))
OUT = f"{ROOT}/assets/voice/{LANG}"; os.makedirs(OUT, exist_ok=True)
words = json.load(open(f"{ROOT}/data/words/{LANG}.json"))["words"]
d = lambda p: glob.glob(f"{M}/{p}*/")[0]
T = 2
# The usual spelling reads more naturally than bare kana.
WRITTEN = {}
for l in open(ROOT + "/data/vocabulary.txt"):
    if LANG == "ja" and l.count("|") == 3:
        w, _, k = l.split("|")[1].partition("="); WRITTEN[k or w] = WRITTEN.get(k or w, w)
gloss = {}
asr = so.OfflineRecognizer.from_sense_voice(model=d("sherpa-onnx-sense") + "model.int8.onnx", tokens=d("sherpa-onnx-sense") + "tokens.txt", num_threads=T, use_itn=False, language={"ja": "ja", "ko": "ko", "zht": "zh"}[LANG])
if LANG == "zht":
    k = d("kokoro")
    mc = so.OfflineTtsModelConfig(kokoro=so.OfflineTtsKokoroModelConfig(model=k + "model.onnx", voices=k + "voices.bin", tokens=k + "tokens.txt", data_dir=k + "espeak-ng-data", dict_dir=k + "dict", lexicon=k + "lexicon-us-en.txt," + k + "lexicon-zh.txt"), num_threads=T)
    voices, speeds = [49, 47, 48, 46], [.85, 1.0]
else:
    s = d("sherpa-onnx-supertonic")
    mc = so.OfflineTtsModelConfig(supertonic=so.OfflineTtsSupertonicModelConfig(s + "duration_predictor.int8.onnx", s + "text_encoder.int8.onnx", s + "vector_estimator.int8.onnx", s + "vocoder.int8.onnx", s + "tts.json", s + "unicode_indexer.bin", s + "voice.bin"), num_threads=T)
    voices, speeds = [0, 5, 1, 6], [.9, .8]
tts = so.OfflineTts(so.OfflineTtsConfig(model=mc))

def say(text, sid, speed):
    if LANG == "zht": a = tts.generate(text, sid=sid, speed=speed)
    else:
        g = so.GenerationConfig(); g.sid = sid; g.speed = speed; g.num_steps = 12; g.extra = {"lang": LANG}
        a = tts.generate(text, g)
    x = np.array(a.samples, dtype=np.float32); loud = np.where(np.abs(x) > .02 * np.abs(x).max())[0]
    r = a.sample_rate
    return x[max(0, loud[0] - r // 25): loud[-1] + r // 8], r
def hear(x, r):
    st = asr.create_stream(); pad = np.zeros(r // 2, dtype=np.float32); st.accept_waveform(r, np.concatenate([pad, x, pad])); asr.decode_stream(st)
    return re.sub(r"[\W_]", "", unicodedata.normalize("NFC", st.result.text))
if LANG == "zht":
    from opencc import OpenCC; from pypinyin import lazy_pinyin, Style
    simple = OpenCC("t2s").convert
    sound = lambda t: " ".join(lazy_pinyin(simple(t), style=Style.TONE3, neutral_tone_with_five=True))
elif LANG == "ja":
    import pykakasi; kks = pykakasi.kakasi()
    sound = lambda t: "".join(x["hira"] for x in kks.convert(t))
else: sound = R.korean
def alike(got, w):
    """1 when the recogniser heard the same sounds, whatever characters it chose."""
    if not got or (LANG == "ko" and not all("가" <= c <= "힣" for c in got)): return 0
    rights = {sound(w["word"]), sound(WRITTEN.get(w["word"], w["word"]))}
    if LANG == "ja": rights.add("".join(chr(ord(c) - 96) if "ァ" <= c <= "ヶ" else c for c in w["reading"].split("  ")[0]) if "  " in w["reading"] else sound(w["word"]))
    return max(difflib.SequenceMatcher(None, sound(got), r).ratio() for r in rights)

# RETRY=<file with one word per line>: say these again with every voice, more speeds and the kana spelling.
AGAIN = set(open(os.environ["RETRY"]).read().split()) if "RETRY" in os.environ else set()
if AGAIN:
    voices, speeds = voices + [v for v in ([45, 50, 51, 52] if LANG == "zht" else range(10)) if v not in voices], [.9, .75, 1.0]
def fold(t):
    """Digits as words, so 8 counts as the word for eight."""
    if LANG == "ja": t = re.sub(r"\d+", lambda m: {"1": "いち", "2": "に", "3": "さん", "4": "よん", "5": "ご", "6": "ろく", "7": "なな", "8": "はち", "9": "きゅう", "10": "じゅう"}.get(m[0], m[0]), t)
    if LANG == "ko": t = {"8": "여덟", "1시간": "한시간"}.get(t, t)
    return t
trad = lambda t: t
if LANG == "zht":                 # the recogniser writes simplified characters
    import opencc; trad = opencc.OpenCC("s2tw").convert
count = doubt = 0
for i, w in enumerate(words):
    path = f"{OUT}/{hashlib.md5(w['word'].encode()).hexdigest()[:12]}.ogg"
    if i % PARTS != PART or (w['word'] not in AGAIN if AGAIN else os.path.exists(path)): continue
    text = simple(w["word"]) if LANG == "zht" else WRITTEN.get(w["word"], w["word"]); best = None
    kana = w["reading"].split("  ")[0] if LANG == "ja" and "  " in w["reading"] else w["word"]
    if LANG == "ja" and len(w["word"]) == 1: text = kana    # a lone kanji could be read another way
    texts = [text] + ([kana] if AGAIN and LANG == "ja" and kana != text else [])
    for speed, text in [(a, b) for b in texts for a in speeds]:
        for v in voices:
            x, r = say(text + ("." if LANG == "ko" else "。"), v, speed); got = hear(x, r); score = alike(fold(got), w)
            if best is None or score > best[0]: best = (score, got, x, r, v)
            if score == 1: break
        if best[0] == 1: break
    score, got, x, r, v = best; x = x / np.abs(x).max() * .85
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(r), "-ac", "1", "-i", "-", "-af", "loudnorm=I=-17:TP=-1.5", "-ar", "24000", "-c:a", "libvorbis", "-q:a", "1", path], input=x.astype("<f4").tobytes(), check=True)
    count += 1; doubt += score < 1
    print(f"{LANG} {i:04d} {w['word']} heard {trad(got)} voice {v} {len(x) / r:.2f}s {'ok' if score == 1 else 'DOUBT %.2f' % score}", flush=True)
print("DONE", LANG, PART, count, "made,", doubt, "doubtful", flush=True)
