"""Readings: romaji, revised romanization of Korean, pinyin, Jyutping."""
import unicodedata
K = dict(zip("あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽぁぃぅぇぉゔ",
  "a i u e o ka ki ku ke ko sa shi su se so ta chi tsu te to na ni nu ne no ha hi fu he ho ma mi mu me mo ya yu yo ra ri ru re ro wa o n ga gi gu ge go za ji zu ze zo da ji zu de do ba bi bu be bo pa pi pu pe po a i u e o vu".split()))
MAC = dict(zip("aiueo", "āīūēō"))
def romaji(kana, written=""):
    h = "".join(chr(ord(c) - 96) if "ァ" <= c <= "ヶ" else c for c in kana); out = []; double = False
    for i, c in enumerate(h):
        if c == "っ": double = True; continue
        if c in "ゃゅょ" and out:
            v = {"ゃ": "a", "ゅ": "u", "ょ": "o"}[c]; p = out[-1][:-1]; out[-1] = p + v if p.endswith(("sh", "ch", "j")) else p + "y" + v; continue
        if c in "ぁぃぅぇぉ" and out:
            p = {"te": "t", "de": "d", "fu": "f", "ji": "j", "shi": "sh", "chi": "ch", "u": "w", "vu": "v"}.get(out[-1], out[-1][:-1]); out[-1] = p + K[c]; continue
        if c == "ー": out[-1] = out[-1][:-1] + MAC.get(out[-1][-1], out[-1][-1]); continue
        s = K[c]
        if double: s = ("t" if s.startswith("ch") else s[0]) + s; double = False
        verb = c == "う" and i == len(h) - 1 and written.endswith("う")
        if out and not verb and ((c == "う" and out[-1][-1] in "ou") or (c == "お" and out[-1][-1] == "o")): out[-1] = out[-1][:-1] + MAC[out[-1][-1]]; continue
        if out and out[-1] == "n" and s[0] in "aiueoy": s = "'" + s
        out.append(s)
    return "".join(out)
I = "g kk n d tt r m b pp s ss - j jj ch k t p h".split(); V = "a ae ya yae eo e yeo ye o wa wae oe yo u wo we wi yu eu ui i".split()
F = " g kk gs n nj nh d l lg lm lb ls lt lp lh m b bs s ss ng j ch k t p h".split(" ")
def korean(w):
    syl = [divmod(ord(c) - 0xAC00, 28) for c in w]; syl = [[a // 21, a % 21, f] for a, f in syl]; res = ""
    END = {"g": "k", "kk": "k", "k": "k", "gs": "k", "lg": "k", "d": "t", "s": "t", "ss": "t", "j": "t", "ch": "t", "t": "t", "h": "t", "b": "p", "p": "p", "bs": "p", "lp": "p", "nj": "n", "nh": "n", "lb": "l", "ls": "l", "lt": "l", "lh": "l", "lm": "m"}
    ini = [I[a] for a, _, _ in syl]; ini = ["" if x == "-" else x for x in ini]
    for n, (a, v, f) in enumerate(syl):
        fin = F[f]; nxt = ini[n + 1] if n + 1 < len(syl) else None; nv = V[syl[n + 1][1]] if nxt is not None else ""
        if nxt == "" and fin and fin != "ng":
            two = {"gs": ("k", "s"), "nj": ("n", "j"), "lg": ("l", "g"), "lm": ("l", "m"), "lb": ("l", "b"), "ls": ("l", "s"), "lt": ("l", "t"), "lp": ("l", "p"), "bs": ("p", "s"), "nh": ("", "n"), "lh": ("", "r"), "h": ("", "")}.get(fin)
            if two: fin, mv = two
            else: fin, mv = "", ("r" if fin == "l" else fin)
            if nv == "i" and mv == "t": mv = "ch"
            if nv == "i" and mv == "d": mv = "j"
            ini[n + 1] = mv
        elif nxt is not None and fin in ("h", "nh", "lh") and nxt in ("g", "d", "j", "s"):
            ini[n + 1] = {"g": "k", "d": "t", "j": "ch", "s": "ss"}[nxt]; fin = {"h": "", "nh": "n", "lh": "l"}[fin]
        elif nxt == "h" and fin in ("g", "d", "b", "j", "s", "lg", "nj", "lb"):
            # Nouns keep the h (Revised Romanization); verbs merge it.
            verb = w.endswith("다")
            if verb: ini[n + 1] = {"g": "k", "d": "t", "b": "p", "j": "ch", "s": "t", "lg": "k", "nj": "ch", "lb": "p"}[fin]; fin = {"lg": "l", "nj": "n", "lb": "l"}.get(fin, "")
            else: fin = END[fin]
        else:
            fin = END.get(fin, fin)
        if nxt is not None and nxt != "":
            m = ini[n + 1]
            if fin in ("k", "t", "p") and m in ("n", "m", "r"):
                fin = {"k": "ng", "t": "n", "p": "m"}[fin]
                if m == "r": ini[n + 1] = "n"
            elif fin in ("m", "ng") and m == "r": ini[n + 1] = "n"
            elif (fin, m) in (("n", "r"), ("l", "n"), ("l", "r")): fin = "l"; ini[n + 1] = "l"
        res += ini[n] + V[v] + fin
    return res
PIN = {"長": "cháng", "少": "shǎo", "重": "zhòng", "背": "bèi", "薄": "báo", "血": "xiě", "角": "jiǎo", "教": "jiāo", "給": "gěi", "乾": "gān", "好": "hǎo", "累": "lèi", "切": "qiē", "還": "hái", "朋友": "péngyou", "東西": "dōngxi", "漂亮": "piàoliang", "沒關係": "méi guānxi", "對不起": "duìbuqǐ", "很長": "hěn cháng", "拿著": "názhe", "太陽": "tàiyáng", "故事": "gùshi", "喜歡": "xǐhuān", "衣服": "yīfú"}
def pinyin(w):
    from opencc import OpenCC; from pypinyin import lazy_pinyin, pinyin as p
    if w in PIN: return PIN[w]
    s = OpenCC("t2s").convert(w); syl = [x[0] for x in p(s)]; bare = lazy_pinyin(s)
    for i in range(1, len(w)):
        if w[i] in "們的了著麼" or (w[i] == w[i - 1] and w[i] in "爺奶哥姐弟妹叔爸媽星謝") or (w[i] == "子" and w not in ("種子", "孫子", "獅子")): syl[i] = bare[i]
    return "".join(syl)
JYUT = {"坐": "co5", "近": "kan5", "被": "pei5", "着": "zoek3", "聲": "seng1", "匿": "nei1", "碟": "dip2", "盒": "hap2"}
def jyutping(w):
    if w in JYUT: return JYUT[w]
    import ToJyutping; return " ".join(j for _, j in ToJyutping.get_jyutping_list(w) if j)
