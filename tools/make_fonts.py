"""Cuts Noto Sans CJK down to the characters the game uses. Re-run after changing words. Needs: pip install fonttools"""
import json, os, glob
from fontTools import subset
from fontTools.ttLib import TTFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = "/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc"
every = "".join(open(f, encoding="utf8").read() for f in glob.glob(ROOT + "/data/**/*.json", recursive=True))
common = "".join(map(chr, range(32, 127))) + "āáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜüŌ＿·×–—…→←↑↓▲▼♥★☆●○■□✓♪▶◀ㄱㄴㄷㄹㅁㅂㅅㅇㅈㅊㅋㅌㅍㅎあかさたなはまやらわ日本語한국어中文エレベーター"
for code, idx in (("ja", 0), ("ko", 1), ("zht", 3), ("yue", 4)):
    f = TTFont(SRC, fontNumber=idx)
    want = {ord(c) for c in every + common if ord(c) >= 32}
    miss = [chr(c) for c in want if c not in f.getBestCmap()]
    o = subset.Options(); o.layout_features = ["kern", "ccmp", "mark", "locl"]; o.name_IDs = ["*"]
    s = subset.Subsetter(o); s.populate(unicodes=want); s.subset(f)
    p = f"{ROOT}/assets/fonts/noto_{code}.otf"; f.save(p)
    print(code, f["name"].getDebugName(4), os.path.getsize(p) // 1024, "KB missing:", miss)
