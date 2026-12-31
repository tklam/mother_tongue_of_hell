"""Cuts the words that Legion eats in the opening (scripts/feast.gd) out of the Noto fonts, one small file per script.
Re-run after changing WORDS there. Needs: pip install fonttools, and the Noto fonts in SRC"""
import os, re
from fontTools import subset
from fontTools.ttLib import TTFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); SRC = "/usr/share/fonts/noto/NotoSans%s-Bold.ttf"
OUT = ROOT + "/assets/fonts/world"; os.makedirs(OUT, exist_ok=True)
block = open(ROOT + "/scripts/feast.gd", encoding="utf8").read().split("const WORDS := {")[1].split("\n}")[0]
for name, words in re.findall(r'"(\w+)": "([^"]*)"', block):
    if name in ("ja", "ko", "zht", "yue"):
        f = TTFont(f"{ROOT}/assets/fonts/noto_{name}.otf"); miss = {c for c in words if c != " " and ord(c) not in f.getBestCmap()}
        print(name, "missing:", miss); continue
    f = TTFont(SRC % ("" if name == "latin" else name.capitalize())); want = {ord(c) for c in words}
    miss = [chr(c) for c in want if c not in f.getBestCmap()]
    o = subset.Options(); o.name_IDs = ["*"]; o.layout_features = ["*"]; s = subset.Subsetter(o); s.populate(unicodes=want); s.subset(f)
    p = f"{OUT}/{name}.ttf"; f.save(p); print(name, os.path.getsize(p) // 1024, "KB missing:", miss)
