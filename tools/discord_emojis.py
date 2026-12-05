"""Goonberg goblin emojis for Discord.

Writes dist/discord-emojis/: each emoji as an SVG (512x512 artboard) and emojis.html,
a preview on Discord's dark and light backgrounds at 128/48/22 px with a
`window.exportPNG(name, size)` helper that returns a PNG data URL (render in a browser).

The goblin: olive skin, long swept-back ears, magenta eyes, long hooked nose,
pointed chin, a flat toothy grin; a white shirt and a buckled dark vest.

    python tools/discord_emojis.py
"""
import json
import math
import os

OUT = "#16210a"           # outline
SKIN = ("#c2e85a", "#4d7c19")
RAGE = ("#ff8a5c", "#b3200f")
GHOST = ("#e6fbff", "#69b4e8")
EAR_IN = "#3d6614"
NOSE_HI = "#d8f37a"
SCLERA = "#fff3c4"
IRIS, IRIS_D = "#e0279a", "#6e0a47"
GOLD_L, GOLD, GOLD_D = "#fff0a0", "#f5b301", "#a86a00"
MOUTH = "#3a0d12"
TOOTH = "#f6efd2"
TONGUE = "#d9506a"
UP, UP_D = "#35d04a", "#1b8a2a"
DOWN, DOWN_D = "#ff4b4b", "#a51616"
SHIRT, VEST, VEST_D, BUCKLE = "#efeadf", "#45425c", "#24222f", "#cfc8ae"
FONT = "Arial Black, Impact, Arial, sans-serif"
SW = 10  # outline width


def defs(skin):
    def radial(id_, a, b):
        return (f'<radialGradient id="{id_}" cx="40%" cy="26%" r="82%">'
                f'<stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></radialGradient>')

    def linear(id_, a, b, x2=0, y2=1):
        return (f'<linearGradient id="{id_}" x1="0" y1="0" x2="{x2}" y2="{y2}">'
                f'<stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>')

    return ("<defs>" + radial("skin", *skin) + radial("ghost", *GHOST)
            + f'<radialGradient id="gold" cx="35%" cy="30%" r="75%"><stop offset="0" stop-color="{GOLD_L}"/>'
              f'<stop offset="0.55" stop-color="{GOLD}"/><stop offset="1" stop-color="{GOLD_D}"/></radialGradient>'
            + '<radialGradient id="glow"><stop offset="0" stop-color="#fff6b0" stop-opacity="0.95"/>'
              '<stop offset="0.6" stop-color="#ffcf40" stop-opacity="0.35"/><stop offset="1" stop-color="#ffb300" stop-opacity="0"/></radialGradient>'
            + linear("up", "#6dff7a", UP_D) + linear("down", "#ff8080", DOWN_D)
            + linear("sack", "#d9a066", "#7a4a1f", 1, 1) + linear("hat", "#4a4a58", "#121218", 1, 0)
            + linear("wood", "#b8773a", "#6b3a14") + linear("vest", "#5a5676", VEST_D)
            + linear("mana", "#7fd0ff", "#1d4fd6") + linear("hp", "#ff7a7a", "#b0101e")
            + "</defs>")


def coin(cx, cy, r, letter=True):
    s = f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#gold)" stroke="{OUT}" stroke-width="{max(5, r * 0.16):.1f}"/>'
    s += f'<circle cx="{cx}" cy="{cy}" r="{r * 0.7:.1f}" fill="none" stroke="{GOLD_D}" stroke-width="{max(2, r * 0.1):.1f}"/>'
    if letter:
        s += (f'<text x="{cx}" y="{cy + r * 0.36:.1f}" text-anchor="middle" font-family="{FONT}" '
              f'font-size="{r * 1.05:.1f}" fill="{GOLD_D}">G</text>')
    return s


def sparkle(cx, cy, r, color="#fff7c2"):
    k = r * 0.28
    return (f'<path d="M{cx},{cy - r} Q{cx + k},{cy - k} {cx + r},{cy} Q{cx + k},{cy + k} {cx},{cy + r} '
            f'Q{cx - k},{cy + k} {cx - r},{cy} Q{cx - k},{cy - k} {cx},{cy - r} Z" fill="{color}" '
            f'stroke="{OUT}" stroke-width="{max(3, r * 0.12):.1f}" stroke-linejoin="round"/>')


def drop(cx, cy, r, color="#7fd4ff", angle=0):
    return (f'<g transform="rotate({angle} {cx} {cy})"><path d="M{cx},{cy - r * 1.7} C{cx + r * 0.9},{cy - r * 0.4} '
            f'{cx + r},{cy + r} {cx},{cy + r} C{cx - r},{cy + r} {cx - r * 0.9},{cy - r * 0.4} {cx},{cy - r * 1.7} Z" '
            f'fill="{color}" stroke="{OUT}" stroke-width="6"/>'
            f'<ellipse cx="{cx - r * 0.35:.1f}" cy="{cy:.1f}" rx="{r * 0.2:.1f}" ry="{r * 0.35:.1f}" fill="#ffffff" opacity="0.8"/></g>')


def label(x, y, text, size, fill, stroke=OUT, sw=None, anchor="middle", extra=""):
    sw = sw or max(6, size * 0.1)
    return (f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="{FONT}" font-size="{size}" fill="{fill}" '
            f'stroke="{stroke}" stroke-width="{sw:.0f}" stroke-linejoin="round" paint-order="stroke" {extra}>{text}</text>')


# ---------------------------------------------------------------------------
# The head
# ---------------------------------------------------------------------------
EAR = "M150,212 C104,186 54,150 4,110 C26,172 78,252 152,294 Z"
EAR_INNER = "M142,232 C108,212 74,186 42,160 C64,202 100,246 144,272 Z"
HEAD = ("M256,108 C342,108 382,160 384,232 C386,300 354,362 312,410 C292,434 272,452 256,456 "
        "C240,452 220,434 200,410 C158,362 126,300 128,232 C130,160 170,108 256,108 Z")
NOSE = "M248,238 C242,280 226,312 242,336 C252,348 274,346 280,330 C286,300 270,268 264,238 Z"
L, R, Y = 206, 306, 244


def almond(cx, cy, left, w=38, h=30, sclera=SCLERA):
    a, b = (cy - 6, cy + 6) if left else (cy + 6, cy - 6)
    return (f'<path d="M{cx - w},{a} Q{cx},{cy - h - 8} {cx + w},{b} Q{cx},{cy + h} {cx - w},{a} Z" '
            f'fill="{sclera}" stroke="{OUT}" stroke-width="8" stroke-linejoin="round"/>')


def iris(cx, cy, r=13, color=IRIS, dark=IRIS_D, shine=True):
    s = (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{color}" stroke="{dark}" stroke-width="3"/>'
         f'<circle cx="{cx}" cy="{cy}" r="{r * 0.42:.1f}" fill="{OUT}"/>')
    if shine:
        s += f'<circle cx="{cx + r * 0.38:.1f}" cy="{cy - r * 0.4:.1f}" r="{r * 0.28:.1f}" fill="#ffffff"/>'
    return s


def eyes(kind):
    out = []
    if kind in ("normal", "side", "wide"):
        h, r, dx = (40, 11, 2) if kind == "wide" else (30, 13, 11 if kind == "side" else 2)
        for x, left in ((L, True), (R, False)):
            out.append(almond(x, Y, left, h=h))
            out.append(iris(x + dx, Y - 2, r))
    elif kind == "happy":
        for x in (L, R):
            out.append(f'<path d="M{x - 32},{Y + 8} Q{x},{Y - 28} {x + 32},{Y + 8}" fill="none" stroke="{OUT}" stroke-width="13" stroke-linecap="round"/>')
    elif kind == "closed":
        for x in (L, R):
            out.append(f'<path d="M{x - 32},{Y} Q{x},{Y + 20} {x + 32},{Y}" fill="none" stroke="{OUT}" stroke-width="11" stroke-linecap="round"/>')
    elif kind == "plead":
        for x in (L, R):
            out.append(f'<ellipse cx="{x}" cy="{Y + 2}" rx="38" ry="35" fill="{SCLERA}" stroke="{OUT}" stroke-width="8"/>')
            out.append(iris(x, Y + 8, 27, shine=False))
            out.append(f'<circle cx="{x + 10}" cy="{Y - 2}" r="9" fill="#ffffff"/><circle cx="{x - 9}" cy="{Y + 20}" r="4" fill="#ffffff"/>')
            out.append(f'<path d="M{x - 30},{Y + 26} Q{x},{Y + 42} {x + 30},{Y + 26}" fill="none" stroke="#9fe0ff" stroke-width="6" stroke-linecap="round"/>')
    elif kind == "coin":
        for x in (L, R):
            out.append(coin(x, Y, 36))
            out.append(sparkle(x + 24, Y - 26, 11, "#ffffff"))
    elif kind == "glasses":
        g = "#0b0b0f"
        out.append(f'<rect x="138" y="218" width="236" height="16" fill="{g}"/>')
        for x0 in (154, 272):
            out.append(f'<path d="M{x0},218 h86 v34 h-10 v10 h-10 v10 h-34 v-10 h-10 v-10 h-12 v-10 h-10 Z" fill="{g}"/>')
            out.append(f'<rect x="{x0 + 14}" y="228" width="12" height="8" fill="#ffffff"/>')
            out.append(f'<rect x="{x0 + 28}" y="238" width="8" height="8" fill="#ffffff"/>')
    elif kind == "monocle":
        out.append(almond(L, Y + 2, True, h=18))
        out.append(iris(L + 3, Y + 2, 10))
        out.append(almond(R, Y, False))
        out.append(iris(R + 2, Y - 2, 13))
        out.append(f'<circle cx="{R}" cy="{Y}" r="44" fill="#cfefff" fill-opacity="0.22" stroke="{GOLD}" stroke-width="10"/>')
        out.append(f'<circle cx="{R}" cy="{Y}" r="44" fill="none" stroke="{OUT}" stroke-width="3"/>')
        out.append(f'<path d="M{R + 30},{Y + 32} C{R + 60},{Y + 90} {R + 40},{Y + 140} {R + 70},{Y + 190}" fill="none" stroke="{GOLD}" stroke-width="5" stroke-dasharray="9 6"/>')
    elif kind == "rage":
        for x, left, d in ((L, True, 5), (R, False, -5)):
            out.append(almond(x, Y + 4, left, h=24, sclera="#fff6c8"))
            out.append(iris(x + d, Y + 4, 8, "#ff2020", "#600", shine=False))
    elif kind == "ninja":
        out.append(f'<path d="M132,222 Q256,196 380,222 L382,272 Q256,250 130,272 Z" fill="#1b1b22" stroke="{OUT}" stroke-width="6"/>')
        for x, left in ((L, True), (R, False)):
            out.append(almond(x, Y + 2, left, h=16))
            out.append(iris(x + 8, Y + 1, 9))
    return "".join(out)


def brows(kind):
    p = {
        "normal": ("M160,224 Q200,198 248,220", "M264,220 Q312,198 352,224"),
        "angry": ("M162,204 L248,236", "M264,236 L350,204"),
        "worried": ("M164,234 L246,204", "M266,204 L348,234"),
        "raised": ("M160,226 Q200,206 248,226", "M264,206 Q308,174 352,194"),
        "high": ("M162,204 Q204,178 248,198", "M264,198 Q308,178 350,204"),
        "none": None,
    }[kind]
    if not p:
        return ""
    return "".join(f'<path d="{d}" fill="none" stroke="{OUT}" stroke-width="17" stroke-linecap="round"/>' for d in p)


def teeth(x0, x1, y, n, h=18, gold=None, down=True):
    w = (x1 - x0) / n
    s = ""
    for i in range(n):
        a = x0 + i * w
        fill = "url(#gold)" if gold == i else TOOTH
        yy = y if down else y - h
        s += (f'<rect x="{a + 1.5:.1f}" y="{yy}" width="{w - 3:.1f}" height="{h}" rx="4" fill="{fill}" '
              f'stroke="{OUT}" stroke-width="3"/>')
    return s


def mouth(kind):
    if kind == "grin":
        return (f'<path d="M186,346 Q256,366 326,346 Q314,406 256,412 Q198,406 186,346 Z" fill="{MOUTH}" stroke="{OUT}" stroke-width="9" stroke-linejoin="round"/>'
                + teeth(198, 314, 354, 6, 20, gold=3) + teeth(214, 298, 404, 4, 13, down=False))
    if kind == "laugh":
        return (f'<path d="M180,338 Q256,360 332,338 Q324,428 256,436 Q188,428 180,338 Z" fill="{MOUTH}" stroke="{OUT}" stroke-width="9" stroke-linejoin="round"/>'
                f'<ellipse cx="256" cy="414" rx="40" ry="16" fill="{TONGUE}"/>'
                + teeth(192, 320, 348, 7, 22, gold=4))
    if kind == "smirk":
        return (f'<path d="M196,372 Q262,390 326,340 Q322,392 272,402 Q224,402 196,372 Z" fill="{MOUTH}" stroke="{OUT}" stroke-width="9" stroke-linejoin="round"/>'
                f'<path d="M238,384 Q282,382 316,352 L318,370 Q286,394 244,396 Z" fill="{TOOTH}" stroke="{OUT}" stroke-width="3"/>'
                + "".join(f'<line x1="{x}" y1="{y}" x2="{x + 2}" y2="{y + 14}" stroke="{OUT}" stroke-width="3"/>' for x, y in ((258, 382), (278, 378), (298, 368))))
    if kind == "sad":
        return f'<path d="M204,402 Q256,358 308,402" fill="none" stroke="{OUT}" stroke-width="13" stroke-linecap="round"/>'
    if kind == "wobble":
        return f'<path d="M210,384 q11,-11 23,0 q11,11 23,0 q11,-11 23,0 q11,11 23,0" fill="none" stroke="{OUT}" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"/>'
    if kind == "small":
        return f'<ellipse cx="256" cy="386" rx="15" ry="11" fill="{MOUTH}" stroke="{OUT}" stroke-width="7"/>'
    if kind == "gritted":
        s = f'<rect x="192" y="350" width="128" height="48" rx="16" fill="{TOOTH}" stroke="{OUT}" stroke-width="9"/>'
        s += f'<line x1="196" y1="374" x2="316" y2="374" stroke="{OUT}" stroke-width="5"/>'
        for x in (218, 240, 262, 284, 304):
            s += f'<line x1="{x}" y1="354" x2="{x}" y2="394" stroke="{OUT}" stroke-width="4"/>'
        return s
    if kind == "bite":
        return (f'<path d="M190,348 Q256,368 322,348 Q312,410 256,414 Q200,410 190,348 Z" fill="{MOUTH}" stroke="{OUT}" stroke-width="9" stroke-linejoin="round"/>'
                + coin(256, 388, 48) + teeth(204, 308, 346, 5, 22))
    return ""


def head(eye="normal", brow="normal", mouth_kind="grin", skin_grad="skin", earring=True, extra=""):
    ears = (f'<path d="{EAR}" fill="url(#{skin_grad})" stroke="{OUT}" stroke-width="{SW}" stroke-linejoin="round"/>'
            f'<path d="{EAR_INNER}" fill="{EAR_IN}" opacity="0.5"/>')
    ring = (f'<circle cx="470" cy="194" r="14" fill="none" stroke="{GOLD}" stroke-width="7"/>'
            f'<circle cx="470" cy="194" r="14" fill="none" stroke="{OUT}" stroke-width="2"/>') if earring else ""
    return (f'<g>{ears}<g transform="translate(512,0) scale(-1,1)">{ears}</g>{ring}'
            f'<path d="{HEAD}" fill="url(#{skin_grad})" stroke="{OUT}" stroke-width="{SW}"/>'
            f'<ellipse cx="216" cy="152" rx="44" ry="15" fill="#ffffff" opacity="0.3" transform="rotate(-14 216 152)"/>'
            # cheekbones and the creases of the grin
            f'<path d="M214,318 Q194,334 186,346" fill="none" stroke="{OUT}" stroke-width="5" stroke-linecap="round" opacity="0.6"/>'
            f'<path d="M298,318 Q318,334 326,346" fill="none" stroke="{OUT}" stroke-width="5" stroke-linecap="round" opacity="0.6"/>'
            f'<path d="M244,438 Q256,446 268,438" fill="none" stroke="{OUT}" stroke-width="4" stroke-linecap="round" opacity="0.5"/>'
            f'{brows(brow)}{eyes(eye)}'
            f'<path d="{NOSE}" fill="url(#{skin_grad})" stroke="{OUT}" stroke-width="8" stroke-linejoin="round"/>'
            f'<path d="M252,252 C250,280 242,300 246,318" fill="none" stroke="{NOSE_HI}" stroke-width="6" stroke-linecap="round" opacity="0.7"/>'
            f'<path d="M248,334 q8,6 18,0" fill="none" stroke="{OUT}" stroke-width="5" stroke-linecap="round"/>'
            f'{mouth(mouth_kind)}{extra}</g>')


def bust(skin_grad="skin"):
    vest = (f'<path d="M126,512 C130,468 160,434 210,414 L240,478 L242,512 Z" fill="url(#vest)" stroke="{OUT}" stroke-width="{SW}" stroke-linejoin="round"/>'
            f'<rect x="160" y="462" width="30" height="24" rx="4" fill="{BUCKLE}" stroke="{OUT}" stroke-width="5"/>'
            f'<rect x="168" y="469" width="14" height="10" fill="{VEST_D}"/>')
    return (f'<path d="M66,512 C72,452 126,418 200,404 L312,404 C386,418 440,452 446,512 Z" fill="{SHIRT}" stroke="{OUT}" stroke-width="{SW}" stroke-linejoin="round"/>'
            f'<path d="M222,352 L290,352 L294,420 Q256,432 218,420 Z" fill="url(#{skin_grad})" stroke="{OUT}" stroke-width="8"/>'
            f'{vest}<g transform="translate(512,0) scale(-1,1)">{vest}</g>'
            f'<path d="M230,412 L256,474 L282,412 Q256,424 230,412 Z" fill="#ffffff" stroke="{OUT}" stroke-width="6" stroke-linejoin="round"/>'
            f'<path d="M240,432 L272,432 M246,448 L266,448" stroke="{OUT}" stroke-width="3"/>')


def place(g, scale=1.0, x=0, y=0):
    return f'<g transform="translate({x},{y}) scale({scale})">{g}</g>'


def hand(cx, cy, s=1.0, angle=0, skin="skin"):
    claws = "".join(f'<path d="M{x},-40 l6,-22 l6,22 Z" fill="#e9e2b8" stroke="{OUT}" stroke-width="4" stroke-linejoin="round"/>' for x in (-30, -8, 14))
    return (f'<g transform="translate({cx},{cy}) rotate({angle}) scale({s})">{claws}'
            f'<rect x="-46" y="-40" width="92" height="84" rx="34" fill="url(#{skin})" stroke="{OUT}" stroke-width="{SW}"/>'
            + "".join(f'<path d="M{x},-38 v24" stroke="{OUT}" stroke-width="5" stroke-linecap="round"/>' for x in (-13, 9))
            + f'<path d="M-46,4 q-22,-6 -14,-30 q14,-6 22,12" fill="url(#{skin})" stroke="{OUT}" stroke-width="7" stroke-linejoin="round"/>'
            + '</g>')


def arrow(points, color, width=48):
    pts = " ".join(f"{x},{y}" for x, y in points)
    (x1, y1), (x2, y2) = points[-2], points[-1]
    a = math.atan2(y2 - y1, x2 - x1)
    W = 70
    tip = (x2 + math.cos(a) * 40, y2 + math.sin(a) * 40)
    bx, by = x2 - math.cos(a) * 28, y2 - math.sin(a) * 28
    b1 = (bx + math.cos(a + math.pi / 2) * W, by + math.sin(a + math.pi / 2) * W)
    b2 = (bx - math.cos(a + math.pi / 2) * W, by - math.sin(a + math.pi / 2) * W)
    hp = f"{tip[0]:.0f},{tip[1]:.0f} {b1[0]:.0f},{b1[1]:.0f} {b2[0]:.0f},{b2[1]:.0f}"
    return (f'<polyline points="{pts}" fill="none" stroke="{OUT}" stroke-width="{width + 20}" stroke-linejoin="round" stroke-linecap="round"/>'
            f'<polygon points="{hp}" fill="{OUT}" stroke="{OUT}" stroke-width="20" stroke-linejoin="round"/>'
            f'<polyline points="{pts}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"/>'
            f'<polygon points="{hp}" fill="{color}"/>'
            f'<polyline points="{pts}" fill="none" stroke="#ffffff" stroke-opacity="0.35" stroke-width="{width * 0.25:.0f}" stroke-linejoin="round" stroke-linecap="round" transform="translate(-6,-8)"/>')


def candle(x, top, bottom, up=True, w=34):
    return (f'<line x1="{x}" y1="{top - 26}" x2="{x}" y2="{bottom + 26}" stroke="{OUT}" stroke-width="8" stroke-linecap="round"/>'
            f'<rect x="{x - w / 2}" y="{top}" width="{w}" height="{bottom - top}" rx="6" fill="url(#{"up" if up else "down"})" stroke="{OUT}" stroke-width="8"/>')


def potion(cx, cy, r, liquid, level=1.0, angle=0):
    """A round flask; level 0..1 of liquid."""
    top = cy + r - 2 * r * level
    clip = f"pc{cx}{cy}"
    return (f'<g transform="rotate({angle} {cx} {cy})">'
            f'<clipPath id="{clip}"><circle cx="{cx}" cy="{cy}" r="{r}"/></clipPath>'
            f'<rect x="{cx - r * 0.32:.0f}" y="{cy - r * 1.55:.0f}" width="{r * 0.64:.0f}" height="{r * 0.8:.0f}" fill="#d9f2ff" fill-opacity="0.7" stroke="{OUT}" stroke-width="8"/>'
            f'<rect x="{cx - r * 0.4:.0f}" y="{cy - r * 1.85:.0f}" width="{r * 0.8:.0f}" height="{r * 0.4:.0f}" rx="6" fill="#9a6a3a" stroke="{OUT}" stroke-width="7"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#d9f2ff" fill-opacity="0.55"/>'
            f'<rect x="{cx - r}" y="{top:.0f}" width="{2 * r}" height="{2 * r}" fill="url(#{liquid})" clip-path="url(#{clip})"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{OUT}" stroke-width="9"/>'
            f'<ellipse cx="{cx - r * 0.38:.0f}" cy="{cy - r * 0.38:.0f}" rx="{r * 0.18:.0f}" ry="{r * 0.3:.0f}" fill="#ffffff" opacity="0.8" transform="rotate(30 {cx - r * 0.38:.0f} {cy - r * 0.38:.0f})"/>'
            f'</g>')


def svg(body, skin=SKIN):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">{defs(skin)}{body}</svg>'


def bust_head(h, scale=0.86, x=36, y=22):
    return bust() + place(h, scale, x, y)


# ---------------------------------------------------------------------------
# The emojis: the market first, then the MMO life
# ---------------------------------------------------------------------------
E = {}

E["goonstonks"] = svg(
    candle(70, 300, 380) + candle(130, 230, 330) + candle(190, 150, 260)
    + arrow([(40, 470), (190, 330), (280, 380), (452, 96)], UP)
    + place(head("normal", "high", "grin"), 0.72, 128, 150)
    + sparkle(472, 250, 26) + sparkle(380, 60, 18)
)

E["goonrekt"] = svg(
    candle(330, 90, 200, up=False) + candle(400, 170, 300, up=False) + candle(460, 260, 380, up=False)
    + arrow([(56, 52), (210, 200), (290, 150), (460, 440)], DOWN)
    + place(head("wide", "worried", "sad"), 0.72, -6, 136)
    + drop(300, 236, 20) + drop(84, 258, 14, angle=-20)
)

E["goonrich"] = svg(
    place(head("coin", "high", "grin", extra=drop(330, 432, 13, "#bfe9ff")), 0.96, 10, 10)
    + coin(70, 440, 40) + coin(446, 450, 34) + sparkle(452, 70, 26) + sparkle(60, 80, 20)
)

E["goonbag"] = svg(
    place(head("side", "high", "grin"), 0.7, 0, -20)
    + '<path d="M300,250 C268,270 268,300 296,316 C190,360 200,500 330,500 L410,500 C540,500 520,360 420,316 '
      'C448,300 448,270 416,250 C390,262 326,262 300,250 Z" fill="url(#sack)" stroke="' + OUT + '" stroke-width="10" stroke-linejoin="round"/>'
    + f'<path d="M292,318 Q358,336 424,318" fill="none" stroke="{OUT}" stroke-width="10" stroke-linecap="round"/>'
    + coin(358, 410, 58) + coin(250, 256, 22, False) + coin(474, 236, 18, False)
    + hand(244, 444, 0.9, -20) + hand(486, 440, 0.85, 20)
)

E["goonbite"] = svg(
    place(head("side", "raised", "bite"), 0.98, 5, 4)
    + sparkle(332, 352, 20, "#ffffff") + sparkle(440, 470, 18) + sparkle(64, 460, 14)
)

E["goonsmug"] = svg(
    bust_head(head("glasses", "raised", "smirk"))
    + f'<path d="M184,418 Q256,500 328,418" fill="none" stroke="{OUT}" stroke-width="20" stroke-linecap="round"/>'
    + f'<path d="M184,418 Q256,500 328,418" fill="none" stroke="{GOLD}" stroke-width="12" stroke-linecap="round" stroke-dasharray="15 7"/>'
    + coin(256, 468, 32)
)

E["goonbuy"] = svg(
    place(head("wide", "high", "grin"), 0.68, 82, -36)
    + f'<rect x="56" y="318" width="400" height="160" rx="34" fill="{UP_D}" stroke="{OUT}" stroke-width="10"/>'
    + f'<rect x="56" y="296" width="400" height="150" rx="34" fill="url(#up)" stroke="{OUT}" stroke-width="10"/>'
    + f'<rect x="80" y="308" width="352" height="22" rx="11" fill="#ffffff" opacity="0.35"/>'
    + label(256, 414, "BUY", 118, "#ffffff", sw=12, extra='letter-spacing="4"')
    + "".join(f'<path d="M{x},{y} l{dx},{dy}" stroke="{OUT}" stroke-width="10" stroke-linecap="round"/>' for x, y, dx, dy in
              ((40, 290, -26, -22), (472, 290, 26, -22), (30, 360, -24, 0), (482, 360, 24, 0)))
)

E["goonjackpot"] = svg(
    coin(60, 70, 30, False) + coin(450, 56, 26, False) + coin(470, 200, 20, False) + coin(40, 214, 22, False)
    + place(head("happy", "high", "laugh"), 0.68, 82, -34)
    + f'<rect x="36" y="300" width="440" height="176" rx="26" fill="#8b1d2c" stroke="{OUT}" stroke-width="10"/>'
    + f'<rect x="36" y="300" width="440" height="40" rx="20" fill="url(#gold)" stroke="{OUT}" stroke-width="8"/>'
    + "".join(f'<rect x="{x}" y="350" width="120" height="112" rx="16" fill="#fffbe8" stroke="{OUT}" stroke-width="8"/>'
              + label(x + 60, 444, "7", 104, "#e8172f") for x in (60, 196, 332))
    + sparkle(256, 312, 18, "#ffffff")
)

E["goonpray"] = svg(
    bust_head(head("plead", "worried", "wobble"), 0.86, 36, 4)
    + f'<path d="M248,342 l8,-30 l8,30 Z" fill="#e9e2b8" stroke="{OUT}" stroke-width="4" stroke-linejoin="round"/>'
    + f'<path d="M256,346 C222,348 196,392 190,440 C186,470 196,500 204,512 L256,512 Z" fill="url(#skin)" stroke="{OUT}" stroke-width="{SW}" stroke-linejoin="round"/>'
    + f'<path d="M256,346 C290,348 316,392 322,440 C326,470 316,500 308,512 L256,512 Z" fill="url(#skin)" stroke="{OUT}" stroke-width="{SW}" stroke-linejoin="round"/>'
    + f'<path d="M256,350 L256,512" stroke="{OUT}" stroke-width="7"/>'
    + "".join(f'<path d="M{a},{y} q{b},8 {c},4" fill="none" stroke="{OUT}" stroke-width="5" stroke-linecap="round"/>'
              for a, b, c, y in ((206, 20, 42, 404), (200, 22, 48, 432), (306, -20, -42, 404), (312, -22, -48, 432)))
    + sparkle(70, 110, 22) + sparkle(446, 100, 18) + sparkle(470, 330, 14)
)

E["goonbaron"] = svg(
    bust() + place(head("monocle", "raised", "smirk"), 0.82, 46, 60)
    + f'<ellipse cx="256" cy="168" rx="158" ry="32" fill="url(#hat)" stroke="{OUT}" stroke-width="10"/>'
    + f'<path d="M162,162 L178,24 Q256,4 334,24 L350,162 Q256,188 162,162 Z" fill="url(#hat)" stroke="{OUT}" stroke-width="10" stroke-linejoin="round"/>'
    + f'<path d="M168,120 Q256,142 344,120 L348,154 Q256,178 164,154 Z" fill="url(#gold)" stroke="{OUT}" stroke-width="6"/>'
    + coin(256, 144, 17, False)
)

E["goonrage"] = svg(
    place(head("rage", "angry", "gritted", earring=False), 0.96, 10, 10)
    + f'<g transform="translate(340,150) rotate(12)" stroke="{OUT}" stroke-width="6" fill="#ff2a2a">'
      '<path d="M-30,-8 q12,4 18,-14 q6,18 18,14 q-14,6 -8,22 q-10,-12 -18,0 q4,-16 -10,-22 Z"/></g>'
    + "".join(f'<path d="M{x},{y} q-16,-18 0,-34 q16,-16 0,-34" fill="none" stroke="#ffffff" stroke-width="16" stroke-linecap="round"/>'
              f'<path d="M{x},{y} q-16,-18 0,-34 q16,-16 0,-34" fill="none" stroke="{OUT}" stroke-width="4" stroke-linecap="round" opacity="0.5"/>'
              for x, y in ((40, 200), (472, 200), (70, 150), (442, 150))),
    skin=RAGE,
)

E["goonlaugh"] = svg(
    place(head("happy", "high", "laugh"), 0.96, 10, 4)
    + drop(112, 256, 22, angle=-50) + drop(400, 256, 22, angle=50)
    + drop(72, 306, 14, angle=-60) + drop(440, 306, 14, angle=60)
)

# --- MMO life -------------------------------------------------------------

E["goonloot"] = svg(
    '<circle cx="256" cy="250" r="250" fill="url(#glow)"/>'
    + "".join(f'<path d="M256,300 L{256 + 260 * math.cos(math.radians(a)):.0f},{300 + 260 * math.sin(math.radians(a)):.0f}" stroke="#fff3a0" stroke-width="16" opacity="0.55" stroke-linecap="round"/>'
              for a in range(200, 345, 24))
    # lid open behind
    + f'<path d="M70,300 L100,190 Q256,150 412,190 L442,300 Z" fill="url(#wood)" stroke="{OUT}" stroke-width="10" stroke-linejoin="round"/>'
    + place(head("coin", "high", "grin"), 0.62, 97, 30)
    + f'<rect x="60" y="300" width="392" height="190" rx="18" fill="url(#wood)" stroke="{OUT}" stroke-width="10"/>'
    + f'<path d="M60,300 Q256,262 452,300" fill="url(#gold)" stroke="{OUT}" stroke-width="8"/>'
    + coin(150, 300, 26, False) + coin(220, 290, 26, False) + coin(300, 292, 26, False) + coin(372, 302, 26, False)
    + f'<rect x="60" y="350" width="392" height="26" fill="url(#gold)" stroke="{OUT}" stroke-width="6"/>'
    + f'<rect x="226" y="340" width="60" height="70" rx="8" fill="url(#gold)" stroke="{OUT}" stroke-width="7"/>'
    + f'<circle cx="256" cy="368" r="9" fill="{OUT}"/><rect x="252" y="370" width="8" height="22" fill="{OUT}"/>'
    + sparkle(70, 120, 22, "#ffffff") + sparkle(448, 110, 20, "#ffffff")
)

E["goonoom"] = svg(
    place(head("wide", "worried", "wobble"), 0.84, 12, -20)
    + potion(400, 400, 64, "mana", 0.12, angle=14)
    + label(134, 466, "OOM", 90, "#5fb4ff", sw=13)
    + drop(380, 120, 18)
)

E["goonghost"] = svg(
    f'<g opacity="0.92">'
    + f'<path d="M176,320 C150,420 196,470 226,504 C240,476 262,496 276,474 C298,502 352,470 336,320 Z" fill="url(#ghost)" stroke="{OUT}" stroke-width="10" stroke-linejoin="round"/>'
    + place(head("normal", "worried", "small", skin_grad="ghost", earring=False), 0.9, 26, -20)
    + '</g>'
    + f'<ellipse cx="256" cy="66" rx="100" ry="22" fill="none" stroke="#fff6b0" stroke-width="12"/>'
    + f'<ellipse cx="256" cy="66" rx="100" ry="22" fill="none" stroke="{OUT}" stroke-width="3"/>'
    + sparkle(64, 420, 18, "#e6fbff") + sparkle(450, 440, 14, "#e6fbff")
)

E["goonafk"] = svg(
    place(head("closed", "none", "small"), 0.92, 4, 30)
    + f'<path d="M210,402 q4,30 -6,52 q18,-6 16,-48" fill="#bfe9ff" stroke="{OUT}" stroke-width="5"/>'
    + label(392, 150, "Z", 96, "#ffffff", sw=12) + label(448, 86, "Z", 64, "#ffffff", sw=10) + label(486, 44, "z", 44, "#ffffff", sw=8)
)

E["goonlfg"] = svg(
    place(head("wide", "high", "grin"), 0.68, 82, -36)
    + f'<rect x="240" y="300" width="32" height="212" fill="url(#wood)" stroke="{OUT}" stroke-width="8"/>'
    + f'<rect x="46" y="292" width="420" height="160" rx="14" fill="url(#wood)" stroke="{OUT}" stroke-width="10" transform="rotate(-4 256 372)"/>'
    + f'<rect x="64" y="308" width="384" height="128" rx="8" fill="#e8c48a" stroke="{OUT}" stroke-width="5" transform="rotate(-4 256 372)"/>'
    + label(256, 414, "LFG", 116, "#c0261b", sw=10, extra='transform="rotate(-4 256 372)" letter-spacing="4"')
    + hand(70, 336, 0.7, -14) + hand(442, 316, 0.7, 14)
)

E["goonninja"] = svg(
    place(head("ninja", "angry", "smirk"), 0.94, 14, 8)
    # mask tails flapping behind the right ear
    + f'<path d="M370,240 C420,220 460,250 500,224 C480,262 430,262 382,262 Z" fill="#1b1b22" stroke="{OUT}" stroke-width="6"/>'
    + f'<path d="M372,258 C420,270 450,310 498,300 C470,334 420,300 380,276 Z" fill="#1b1b22" stroke="{OUT}" stroke-width="6"/>'
    + '<path d="M60,470 C40,420 70,380 116,380 C160,380 186,420 168,470 Z" fill="url(#sack)" stroke="' + OUT + '" stroke-width="9"/>'
    + coin(114, 444, 24) + sparkle(160, 380, 14, "#ffffff")
)

E["goonneed"] = svg(
    place(head("wide", "high", "grin"), 0.66, 87, -40)
    + f'<polygon points="256,262 420,354 420,476 256,512 92,476 92,354" fill="#f2eee2" stroke="{OUT}" stroke-width="10" stroke-linejoin="round"/>'
    + f'<polygon points="256,300 380,372 256,500 132,372" fill="#ffffff" stroke="{OUT}" stroke-width="5" stroke-linejoin="round" opacity="0.9"/>'
    + label(256, 452, "100", 88, "url(#gold)", sw=10)
    + sparkle(66, 290, 22) + sparkle(452, 270, 20)
)

E["goonpot"] = svg(
    place(head("happy", "high", "grin"), 0.86, 0, -20)
    + potion(390, 392, 72, "hp", 0.75, angle=-18)
    + label(110, 470, "+HP", 82, "#5dff5d", sw=11)
    + sparkle(470, 280, 18, "#ffffff")
)

ORDER = ["goonstonks", "goonrekt", "goonrich", "goonbag", "goonbite", "goonsmug",
         "goonbuy", "goonjackpot", "goonpray", "goonbaron", "goonrage", "goonlaugh",
         "goonloot", "goonoom", "goonghost", "goonafk", "goonlfg", "goonninja", "goonneed", "goonpot"]

PAGE = """<!DOCTYPE html><html><head><meta charset="utf-8"><title>Goonberg goblin emojis</title>
<style>
 body{margin:0;font-family:Segoe UI,Arial,sans-serif;background:#1e1f22;color:#dbdee1}
 h1{font-size:18px;margin:16px}
 .grid{display:grid;grid-template-columns:repeat(5,1fr);gap:12px;padding:0 16px 16px}
 .card{background:#313338;border-radius:10px;padding:10px;text-align:center}
 .card.light{background:#ffffff;color:#313338}
 .row{display:flex;align-items:flex-end;justify-content:center;gap:10px}
 code{font-size:13px}
</style></head><body>
<h1>Goonberg goblin emojis: Discord dark, then light (128 / 48 / 22 px)</h1>
<div class="grid" id="dark"></div><div class="grid" id="light"></div>
<script>
const SVGS = __SVGS__;
const ORDER = __ORDER__;
function url(name){return "data:image/svg+xml;charset=utf-8,"+encodeURIComponent(SVGS[name]);}
function load(name){return new Promise((res,rej)=>{const i=new Image();i.onload=()=>res(i);i.onerror=rej;i.src=url(name);});}
window.exportPNG = async function(name, size){
  size = size || 128;
  const img = await load(name);
  const c = document.createElement("canvas"); c.width = c.height = size;
  const g = c.getContext("2d"); g.imageSmoothingQuality = "high";
  g.drawImage(img, 0, 0, size, size);
  return c.toDataURL("image/png");
};
for (const theme of ["dark","light"]) {
  const grid = document.getElementById(theme);
  for (const n of ORDER) {
    const d = document.createElement("div"); d.className = "card" + (theme === "light" ? " light" : "");
    d.innerHTML = '<div class="row"><img width="128" height="128" src="'+url(n)+'"><img width="48" height="48" src="'+url(n)+'"><img width="22" height="22" src="'+url(n)+'"></div><code>:'+n+':</code>';
    grid.appendChild(d);
  }
}
</script></body></html>"""


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "dist", "discord-emojis")
    os.makedirs(out, exist_ok=True)
    page = PAGE.replace("__SVGS__", json.dumps(E)).replace("__ORDER__", json.dumps(ORDER))
    with open(os.path.join(out, "emojis.html"), "w", encoding="utf-8") as f:
        f.write(page)
    for name in ORDER:
        with open(os.path.join(out, name + ".svg"), "w", encoding="utf-8") as f:
            f.write(E[name])
    print("wrote", len(ORDER), "emojis to", out)


if __name__ == "__main__":
    main()
