"""Draws the cover of the journal, black and gold: python3 tools/badges/cover.py (needs rsvg-convert)."""
import math, os, subprocess
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "book", "cover.png")
G = "url(#gold)"; eye = "M96,382 Q256,232 416,382 Q256,532 96,382Z"
rays = "".join(f'<path d="M{256 + math.cos(a) * 172:.1f},{382 + math.sin(a) * 130:.1f} L{256 + math.cos(a) * (204 if k % 2 else 190):.1f},{382 + math.sin(a) * (164 if k % 2 else 148):.1f}"/>'
               for k in range(24) for a in [math.tau * (k + .5) / 24] if abs(math.sin(a)) > .3)
corner = '<path d="M34,96 Q36,36 96,34 M34,122 Q60,60 122,34 M52,52 q16,2 20,20 q-18,-4 -20,-20Z"/>'
corners = "".join(f'<g transform="translate({x},{y}) scale({sx},{sy})">{corner}</g>' for x, y, sx, sy in ((0, 0, 1, 1), (512, 0, -1, 1), (0, 704, 1, -1), (512, 704, -1, -1)))
words = (("ことば", "Noto Serif CJK JP", 142), ("말", "Noto Serif CJK KR", 228), ("語言", "Noto Serif CJK TC", 296), ("說話", "Noto Serif CJK TC", 384))
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 704"><defs>
<linearGradient id="gold" x1="0" y1="0" x2="1" y2="1" gradientUnits="objectBoundingBox"><stop offset="0" stop-color="#f7dc8a"/><stop offset=".5" stop-color="#d9a437"/><stop offset="1" stop-color="#f3cf6c"/></linearGradient>
<radialGradient id="hide" cx=".45" cy=".4" r=".8"><stop offset="0" stop-color="#1d1b1c"/><stop offset="1" stop-color="#0a090a"/></radialGradient></defs>
<rect width="512" height="704" fill="url(#hide)"/>
<g fill="none" stroke="#dfae45" stroke-width="5" stroke-linecap="round"><rect x="20" y="20" width="472" height="664" rx="8"/><rect x="34" y="34" width="444" height="636" rx="4" stroke-width="2"/><g stroke-width="3">{corners}</g>
<path d="{eye}" stroke-width="8"/><circle cx="256" cy="382" r="66" stroke-width="6"/><g stroke-width="4">{rays}</g></g>
<path d="M256,320 Q286,382 256,444 Q226,382 256,320Z" fill="#dfae45"/>
<g fill="{G}" text-anchor="middle" font-weight="900" font-family="Noto Serif CJK JP"><text x="256" y="122" font-size="58" letter-spacing="3">MOTHER</text><text x="256" y="184" font-size="58" letter-spacing="3">TONGUE</text>
{"".join(f'<text x="{x}" y="610" font-size="40" font-family="{f}">{t}</text>' for t, f, x in words)}</g></svg>'''
subprocess.run(["rsvg-convert", "-w", "512", "-h", "704", "-o", OUT], input=svg.encode(), check=True)
