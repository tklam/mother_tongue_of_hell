"""Speaks the Cantonese words with a Hong Kong voice and checks them with a speech recogniser.
Model: jmtl/hk-cantonese-cc0-qwen3-tts merged into Qwen3-TTS-12Hz-1.7B-Base (see its README). Needs an NVIDIA card.
Needs: pip install qwen-tts sherpa-onnx ToJyutping opencc numpy, ffmpeg. Finished words are skipped.
RETRY=<file with one word per line>: try these again, keeping a new clip only if it is understood better than the old one.
Run: python tools/make_voices_yue.py <merged model folder> <SenseVoice folder> [minutes]"""
import os; os.environ.setdefault("PYTORCH_CUDA_ALLOC_CONF", "expandable_segments:True")
import sys, json, re, subprocess, hashlib, difflib, unicodedata, time
import numpy as np, torch, sherpa_onnx as so, ToJyutping, opencc
from qwen_tts import Qwen3TTSModel
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODEL, ASR = sys.argv[1], sys.argv[2]; END = time.time() + 60 * float(sys.argv[3] if len(sys.argv) > 3 else 999)
OUT = ROOT + "/assets/voice/yue"; os.makedirs(OUT, exist_ok=True)
words = json.load(open(ROOT + "/data/words/yue.json"))["words"]
path = lambda w: f"{OUT}/{hashlib.md5(w.encode()).hexdigest()[:12]}.ogg"
asr = so.OfflineRecognizer.from_sense_voice(model=ASR + "/model.int8.onnx", tokens=ASR + "/tokens.txt", num_threads=4, use_itn=False, language="yue")
tts = Qwen3TTSModel.from_pretrained(MODEL, dtype=torch.bfloat16, device_map=os.environ.get("DEVICE", "cuda"), attn_implementation="sdpa")
# Tone 1-6 and all: the recogniser may pick other characters with the same sound.
sound = lambda t: " ".join(j for _, j in ToJyutping.get_jyutping_list(t) if j)

# The recogniser writes simplified characters, which can be read differently: judge both spellings.
trad = opencc.OpenCC("s2hk").convert
def judge(got, w, seconds):
    score = max(1.0 if t == w else difflib.SequenceMatcher(None, sound(t), sound(w)).ratio() for t in (got, trad(got)))
    # A word drawn out or with a tail is worse than its transcript.
    return score * .8 if seconds > .45 * len(w) + .7 else score

def tidy(x, r):
    loud = np.where(np.abs(x) > .03 * np.abs(x).max())[0]
    return x[max(0, loud[0] - r // 25): loud[-1] + r // 8]
def hear(x, r):
    st = asr.create_stream(); pad = np.zeros(r // 2, dtype=np.float32); st.accept_waveform(r, np.concatenate([pad, x, pad])); asr.decode_stream(st)
    return re.sub(r"[\W_a-zA-Z]", "", unicodedata.normalize("NFC", st.result.text))

todo = [w["word"] for w in words if not os.path.exists(path(w["word"]))]; best = {}; done = doubt = 0
def keep(w):
    global done, doubt
    score, got, x, r = best.pop(w)
    if r == 0: print("yue", w, "old clip kept, heard", trad(got), "DOUBT %.2f" % score, flush=True); doubt += 1; return
    x = x / np.abs(x).max() * .85
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(r), "-ac", "1", "-i", "-", "-af", "loudnorm=I=-17:TP=-1.5", "-ar", "24000", "-c:a", "libvorbis", "-q:a", "1", path(w)], input=x.astype("<f4").tobytes(), check=True)
    done += 1; doubt += score < 1
    print("yue", w, "heard", trad(got), f"{len(x) / r:.2f}s", "ok" if score == 1 else "DOUBT %.2f" % score, flush=True)
if "RETRY" in os.environ:
    todo = []
    for w in open(os.environ["RETRY"]).read().split():
        x = np.frombuffer(subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path(w), "-f", "f32le", "-ar", "24000", "-ac", "1", "-"], capture_output=True, check=True).stdout, dtype="<f4")
        got = hear(x, 24000); score = judge(got, w, len(x) / 24000)
        if score == 1: print("yue", w, "old clip is fine, heard", trad(got), flush=True)
        else: best[w] = (score, got, None, 0); todo.append(w)
TRIES = 14 if "RETRY" in os.environ else 6
tries = {w: 0 for w in todo}; size = 8
while todo and time.time() < END:
    batch = todo[:size]
    try: wavs, r = tts.generate_custom_voice(text=[w + "。" for w in batch], speaker=["hk_voice_343"] * len(batch), language=["chinese"] * len(batch), max_new_tokens=60)
    except torch.OutOfMemoryError:
        # Something else is using the card: make do with less, or leave it alone.
        torch.cuda.empty_cache()
        if size == 1: print("STOPPED: the graphics card is too full", flush=True); break
        size //= 2; print("graphics card is tight, batches of", size, flush=True); continue
    if torch.cuda.is_available(): torch.cuda.empty_cache()
    for w, x in zip(batch, wavs):
        x = tidy(np.asarray(x, dtype=np.float32), r); got = hear(x, r); tries[w] += 1
        score = judge(got, w, len(x) / r)
        if w not in best or score > best[w][0]: best[w] = (score, got, x, r)
        if best[w][0] == 1 or tries[w] >= TRIES: keep(w); todo.remove(w)
        else: todo.remove(w); todo.append(w)
for w in list(best): keep(w) if tries[w] >= TRIES else None
print("DONE yue", done, "made,", doubt, "doubtful,", len(todo), "left", flush=True)
