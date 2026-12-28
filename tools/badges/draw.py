"""Draws the school badges: python3 tools/badges/draw.py (needs rsvg-convert). Our own designs."""
import math, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); FONT = "Noto Serif CJK JP, Noto Sans CJK JP"

def smooth(p, closed=True):
    """A soft line through points."""
    n = len(p); d = f"M{p[0][0]:.1f},{p[0][1]:.1f}"
    for i in range(n if closed else n - 1):
        g = (lambda k: p[k % n]) if closed else (lambda k: p[max(0, min(n - 1, k))])
        a, b, c, e = g(i - 1), g(i), g(i + 1), g(i + 2)
        d += "C%.1f,%.1f %.1f,%.1f %.1f,%.1f" % (b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6, c[0] - (e[0] - b[0]) / 6, c[1] - (e[1] - b[1]) / 6, c[0], c[1])
    return d + ("Z" if closed else "")

def limb(points, widths):
    """A tapering shape along a line."""
    L, R = [], []; n = len(points)
    for i, (x, y) in enumerate(points):
        a, b = points[max(0, i - 1)], points[min(n - 1, i + 1)]; dx, dy = b[0] - a[0], b[1] - a[1]; s = math.hypot(dx, dy) or 1
        w = widths[i] / 2; L.append((x - dy / s * w, y + dx / s * w)); R.append((x + dy / s * w, y - dx / s * w))
    return f'<path d="{smooth(L + R[::-1])}"/>'

def claws(x, y, turn, size=5):
    return "".join(limb([(x, y), (x + math.cos(turn + k) * size, y + math.sin(turn + k) * size), (x + math.cos(turn + k * 1.1 + .25) * size * 1.7, y + math.sin(turn + k * 1.1 + .25) * size * 1.7)], [3.6, 2.6, .4]) for k in (-.65, 0, .65))

def lion(line):
    """Rampant, facing right, in a box of 100 by 130."""
    s = limb([(30, 98), (12, 96), (4, 80), (12, 62), (8, 46), (14, 36)], [6, 5, 5, 4.5, 4, 3])                         # tail
    s += limb([(14, 38), (6, 28), (12, 16), (22, 26), (16, 38)], [4, 9, 8, 7, 2])
    s += limb([(36, 100), (44, 84), (50, 66), (54, 48)], [24, 25, 29, 30])                                              # body
    s += limb([(38, 96), (52, 104), (48, 114), (44, 124), (56, 125)], [22, 15, 9, 8, 6]) + claws(55, 125, 0)           # hind legs
    s += limb([(34, 96), (28, 108), (20, 114), (16, 123), (27, 125)], [20, 14, 9, 8, 6]) + claws(26, 125, 0)
    s += limb([(58, 62), (74, 66), (84, 56), (92, 58)], [15, 10, 8, 6]) + claws(91, 58, .1)                             # fore legs
    s += limb([(58, 50), (74, 46), (82, 34), (91, 32)], [15, 10, 8, 6]) + claws(90, 32, -.2)
    mane = []
    for k in range(22):
        a = math.tau * k / 22; r = 23 if k % 2 else 17; mane.append((54 + math.cos(a) * r, 30 + math.sin(a) * r * 1.12))
    s += f'<path d="{smooth(mane)}"/>'
    head = f'<path d="{smooth([(48, 18), (56, 14), (64, 18), (70, 24), (80, 26), (82, 31), (76, 34), (70, 36), (77, 39), (72, 44), (62, 43), (54, 40), (48, 30)])}"/>'
    s += f'<g stroke="{line}" stroke-width="1.8">{head}</g><circle cx="65" cy="24.5" r="2" fill="{line}"/>'
    s += f'<path d="M50,14 l3,-8 l6,7Z"/><g fill="none" stroke="{line}" stroke-width="1.6"><path d="M46,72 q8,8 16,4"/><path d="M34,92 q6,-10 16,-8"/></g>'
    return s

def dragon(line):
    """Of the East: a long body with scales, horns and whiskers, facing left, in a box of 100 by 130."""
    spine = [(46, 34), (60, 34), (72, 44), (66, 60), (48, 68), (36, 80), (44, 96), (64, 100), (80, 108), (88, 122)]
    fat = [15, 17, 18, 18, 18, 17, 15, 12, 8, 1.5]; fins = ""
    for i in range(1, len(spine) - 1):                                                                                  # a crest of flames down the back
        for f in (0, .5):
            a, b = spine[i], spine[i + 1]; x, y = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f; dx, dy = b[0] - a[0], b[1] - a[1]; s = math.hypot(dx, dy); w = fat[i] / 2
            nx, ny = dy / s, -dx / s
            fins += f'<path d="M{x - dx / s * 4:.1f},{y - dy / s * 4:.1f} L{x + nx * (w + 6) + dx / s * 4:.1f},{y + ny * (w + 6) + dy / s * 4:.1f} L{x + dx / s * 4:.1f},{y + dy / s * 4:.1f}Z"/>'
    s = fins + limb(spine, fat)
    s += limb([(62, 62), (76, 70), (72, 80), (82, 84)], [11, 8, 6, 5]) + claws(81, 84, .3, 4.5)
    s += limb([(56, 46), (40, 52), (30, 48), (20, 54)], [11, 8, 6, 5]) + claws(21, 54, 2.9, 4.5)
    s += limb([(44, 90), (28, 96), (24, 108), (13, 111)], [11, 8, 6, 5]) + claws(14, 111, 2.9, 4.5)
    s += limb([(66, 100), (60, 112), (50, 115), (44, 123)], [9, 7, 5, 4]) + claws(45, 122, 2.4, 4)
    s += limb([(88, 122), (95, 116), (91, 108)], [3, 5, .5]) + limb([(86, 120), (97, 126), (100, 120)], [3, 5, .5])
    s += limb([(44, 18), (54, 9), (66, 8), (72, 2)], [5, 4, 3, .6]) + limb([(48, 23), (60, 17), (72, 19), (80, 13)], [5, 4, 3, .6])      # horns
    for y in (28, 35, 42): s += limb([(46, y), (58, y + 1), (66, y - 3)], [8, 5, .5])                                    # mane
    head = f'<path d="{smooth([(50, 20), (42, 14), (34, 18), (26, 18), (18, 15), (12, 19), (14, 25), (24, 27), (30, 29), (20, 31), (16, 36), (24, 40), (36, 40), (48, 40), (54, 30)])}"/>'
    s += f'<g stroke="{line}" stroke-width="1.8">{head}</g><circle cx="36" cy="22" r="2.2" fill="{line}"/>'
    s += limb([(16, 22), (6, 24), (4, 34), (10, 42)], [2.4, 2.2, 1.8, .5]) + limb([(24, 40), (22, 47), (26, 52)], [5, 4, .5])
    s += f'<g fill="none" stroke="{line}" stroke-width="1.5">'
    for i in range(1, 8):
        a, b = spine[i], spine[i + 1]
        for f in (.1, .43, .76):
            x, y = a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f; t = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])); w = fat[i] * .3
            s += f'<path transform="translate({x:.1f},{y:.1f}) rotate({t:.0f})" d="M-2,{-w:.1f} Q4,0 -2,{w:.1f}"/>'
    return s + "</g>"

def pair(field):
    """The lion of the West and the dragon of the East."""
    return f'<g transform="translate(40,96) scale(1.25,1.34)">{lion(field)}</g><g transform="translate(157,96) scale(1.22,1.34)">{dragon(field)}</g>'

def swirl(field, gold="#e2b23a"):
    """The samtaegeuk of Korea, three colours turning as one, in a ring of lotus petals."""
    s = '<g transform="translate(160,188)">'
    for k in range(12):
        s += f'<g transform="rotate({k * 30})"><path fill="{gold}" d="M-22,-60 C-30,-84 -12,-92 0,-103 C12,-92 30,-84 22,-60Z"/><path fill="{field}" d="M-10,-64 C-14,-80 -5,-84 0,-90 C5,-84 14,-80 10,-64Z"/></g>'
    s += f'<circle r="70" fill="{gold}"/><circle r="63" fill="#f3f1ea"/>'
    R = 58; q = R * math.sin(math.radians(60)); h = R / 2                    # three drops, each a third of a turn on
    for k, colour in enumerate(("#c8202f", "#1c4fa0", "#f0b429")):
        s += f'<path transform="rotate({k * 120})" fill="{colour}" d="M0,0 A{h},{h} 0 0 1 0,{-R} A{R},{R} 0 0 1 {q:.2f},{h} A{h},{h} 0 0 0 0,0Z"/>'
    return s + "</g>"

def shield(field, words, art, book=322, gold="#e2b23a"):
    edge = "M6,6 H314 V170 C314,280 250,345 160,380 C70,345 6,280 6,170Z"
    pages = f'<g transform="translate(160,{book}) scale({1 if book < 320 else .72})"><path fill="#f3f1ea" stroke="{field}" stroke-width="3" d="M0,-16 Q-20,-30 -46,-20 V16 Q-20,8 0,22 Q20,8 46,16 V-20 Q20,-30 0,-16Z"/><path fill="none" stroke="{field}" stroke-width="3" d="M0,-16 V22 M-36,-10 Q-20,-15 -9,-7 M-36,1 Q-20,-4 -9,4 M36,-10 Q20,-15 9,-7 M36,1 Q20,-4 9,4"/></g>'
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 384"><rect width="320" height="384" fill="{gold}"/>
<path transform="translate(160,190) scale(.925) translate(-160,-190)" d="{edge}" fill="{field}"/>
<path d="M20,20 H300 V74 H20Z" fill="#f3f1ea"/><path d="M20,74 H300 V82 H20Z" fill="{gold}"/>
<text x="167" y="64" text-anchor="middle" font-family="{FONT}" font-weight="900" font-size="46" letter-spacing="14" fill="{field}">{words}</text>
<g fill="{gold}">{art}</g>{pages}</svg>'''

def disc(ink, rim, inside, letter, font=FONT, middle="#e8bd4a", size=80):
    """A round badge with one character in the middle."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-160 -160 320 320"><rect x="-160" y="-160" width="320" height="320" fill="{rim}"/><circle r="142" fill="{ink}"/>{inside}
<circle r="58" fill="{ink}"/><circle r="51" fill="{middle}"/><text y="{size * .36:.0f}" text-anchor="middle" font-family="{font}" font-weight="900" font-size="{size}" fill="{ink}">{letter}</text></svg>'''

def cherry(ink):
    """A cherry blossom: five petals, each with its notch."""
    s = "".join(f'<g transform="rotate({k * 72})"><path fill="#f6c3cf" stroke="{ink}" stroke-width="5" d="M0,-20 C-34,-44 -66,-84 -44,-118 C-34,-131 -16,-134 -9,-131 L0,-112 L9,-131 C16,-134 34,-131 44,-118 C66,-84 34,-44 0,-20Z"/><path stroke="#c9506e" stroke-width="4" d="M0,-60 V-92 M-13,-62 L-20,-86 M13,-62 L20,-86"/></g>' for k in range(5))
    return disc(ink, "#e8bd4a", s, "學", size=76)

def sharon(ink):
    """The rose of Sharon of Korea: five broad petals, dark red at the heart."""
    petal = "M0,0 C-30,-22 -84,-62 -66,-108 C-52,-138 -20,-128 0,-134 C20,-128 52,-138 66,-108 C84,-62 30,-22 0,0Z"
    s = "".join(f'<path transform="rotate({k * 72 + 36})" fill="#f2d5ea" stroke="{ink}" stroke-width="5" d="{petal}"/>' for k in range(5))
    s += "".join(f'<path transform="rotate({k * 72 + 36 + t})" fill="#b01846" d="M-15,-50 L{-3 if t else -5},-{88 if t else 100} L{3 if t else 5},-{88 if t else 100} L15,-50Z"/>' for k in range(5) for t in (-17, 0, 17))
    return disc(ink, "#e8bd4a", s, "글", "Noto Sans CJK KR", size=70)

def flower(ink, petal="#e8bd4a"):
    """A chrysanthemum of twelve petals. Sixteen would be the Imperial Seal of Japan."""
    s = ""
    for k in range(12): s += f'<path transform="rotate({k * 30})" d="M0,0 L-27,-118 C-36,-172 36,-172 27,-118Z" fill="{petal}" stroke="{ink}" stroke-width="7"/>'
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-160 -160 320 320"><rect x="-160" y="-160" width="320" height="320" fill="{petal}"/><circle r="152" fill="{ink}"/>{s}
<circle r="66" fill="{ink}"/><circle r="58" fill="{petal}"/><text y="33" text-anchor="middle" font-family="{FONT}" font-weight="900" font-size="90" fill="{ink}">文</text></svg>'''

for name, art, w, h in (("lion_dragon", shield("#7a1022", "明言", pair("#7a1022"), 312), 320, 384), ("samtaegeuk", shield("#123a7a", "말글", swirl("#123a7a"), 322), 320, 384),
                        ("chrysanthemum", flower("#141a33"), 256, 256), ("cherry", cherry("#1c2148"), 256, 256), ("sharon", sharon("#16305c"), 256, 256)):
    subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h), "-o", os.path.join(HERE, name + ".png")], input=art.encode(), check=True)
