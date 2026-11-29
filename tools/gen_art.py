#!/usr/bin/env python3
"""Generates the original placeholder pixel-art sprite sheets in art/.
All art faces right (+X). Sheets are horizontal frame strips."""
from PIL import Image
import os
OUT = os.path.join(os.path.dirname(__file__), "..", "art")
def hx(s): s = s.lstrip('#'); return tuple(int(s[i:i+2], 16) for i in (0, 2, 4)) + (255,)
CD, CL = hx("526B3D"), hx("8EA45B")
TAN, LIGHT, FISH, BLACK = hx("B68D55"), hx("D9D6BF"), hx("779BA9"), hx("000000")
EYE = hx("E0B76D")
PAD = 2

def sheet(w, h, frames):
    return Image.new("RGBA", ((w + PAD * 2) * frames, h + PAD * 2), (0, 0, 0, 0))

def put(img, f, w, x, y, c):
    fx = f * (w + PAD * 2) + PAD + x
    fy = PAD + y
    if 0 <= x < w + PAD and -PAD <= y < img.height - PAD:
        img.putpixel((fx, fy), c)

def croc(L, H, name, dark=CD, light=CL):
    img = sheet(L, H, 3)
    cy = (H - 1) / 2.0
    for f in range(3):
        for x in range(L):
            t = x / (L - 1)
            if t < 0.40:
                th = 0.6 + (H * 0.27 - 0.6) * (t / 0.40)
            elif t < 0.74:
                th = H * 0.30
            else:
                th = H * 0.24 - (H * 0.24 - max(0.8, H * 0.10)) * ((t - 0.74) / 0.26)
            for y in range(H):
                dy = abs(y - cy)
                if dy <= th:
                    c = dark
                    if 0.15 < t < 0.74 and dy < 0.9 and x % 2 == 0:
                        c = light   # back ridge scutes
                    if t >= 0.74 and dy >= th - 0.9:
                        c = light   # jaw line
                    if f == 2 and t > 0.80 and dy < 0.9:
                        c = (0, 0, 0, 0)  # open jaws (bite frame)
                    put(img, f, L, x, y, c)
        # eyes
        ex = int(L * 0.76)
        put(img, f, L, ex, int(cy - H * 0.22), EYE)
        put(img, f, L, ex, int(round(cy + H * 0.22)), EYE)
        # legs: back pair at 0.44, front pair at 0.66, alternating stride
        lw = max(1, L // 16)
        for lx_t, phase in ((0.44, 1), (0.66, -1)):
            shift = (phase if f == 1 else 0)
            lx = int(L * lx_t) + shift
            th = H * 0.30
            top = list(range(0, int(cy - th) + 2))
            bot = list(range(int(cy + th), H))
            for ys, edge in ((top, 0), (bot, H - 1)):
                for yy in ys:
                    for d in range(lw):
                        put(img, f, L, lx + d + (shift if yy == edge else 0), yy, dark)
    img.save(os.path.join(OUT, name + ".png"))

def fish():
    W, H = 8, 4
    img = sheet(W, H, 2)
    for f in range(2):
        body = {2: [0, 1, 2, 3], 3: [0, 1, 2, 3], 4: [0, 1, 2, 3], 5: [1, 2], 6: [1, 2], 7: [0, 1, 2, 3]}
        for x in range(W):
            if x >= 2 and x <= 6:
                rows = [1, 2] if x in (2, 6) else [0, 1, 2, 3]
                if x == 6: rows = [1, 2]
                for y in rows: put(img, f, W, x, y, FISH)
            elif x == 7: pass
        # head to the right
        put(img, f, W, 7, 1, FISH); put(img, f, W, 7, 2, FISH)
        # tail fork on the left
        off = 0 if f == 0 else 1
        put(img, f, W, 1, 1 - off + 0, FISH); put(img, f, W, 0, 0 + off, FISH)
        put(img, f, W, 1, 2 + off - 0, FISH); put(img, f, W, 0, 3 - off, FISH)
        put(img, f, W, 6, 1, LIGHT)
    img.save(os.path.join(OUT, "fish.png"))

def ellipse(img, f, W, cx, cy, rx, ry, col_fn):
    for y in range(-int(ry) - 1, int(ry) + 2):
        for x in range(-int(rx) - 1, int(rx) + 2):
            if (x / rx) ** 2 + (y / ry) ** 2 <= 1.0:
                put(img, f, W, int(cx + x), int(cy + y), col_fn(int(cx + x), int(cy + y)))

def gazelle():
    W, H = 14, 10
    img = sheet(W, H, 2)
    for f in range(2):
        ellipse(img, f, W, 6, 4.5, 4.2, 2.0, lambda x, y: TAN)
        for x in range(10, 13):
            put(img, f, W, x, 4, TAN); put(img, f, W, x, 5, TAN)
        put(img, f, W, 12, 4, LIGHT if False else TAN)
        # horns
        put(img, f, W, 13, 3, LIGHT); put(img, f, W, 13, 6, LIGHT); put(img, f, W, 12, 2, LIGHT); put(img, f, W, 12, 7, LIGHT)
        put(img, f, W, 11, 4, BLACK)  # eye
        put(img, f, W, 1, 4, LIGHT)   # tail
        s = 1 if f == 1 else 0
        for lx in (4, 8):
            for side, ys in ((-1, (2, 1)), (1, (7, 8))):
                for y in ys:
                    put(img, f, W, lx + (s if lx == 8 else -s), y, TAN)
    img.save(os.path.join(OUT, "gazelle.png"))

def zebra():
    W, H = 20, 13
    img = sheet(W, H, 2)
    for f in range(2):
        ellipse(img, f, W, 8.5, 6, 6.2, 3.3, lambda x, y: BLACK if x % 3 == 0 and 3 < x < 14 else LIGHT)
        for x in range(14, 19):
            for y in (5, 6, 7):
                put(img, f, W, x, y, LIGHT if x < 18 else TAN)
        put(img, f, W, 19, 6, TAN)
        put(img, f, W, 16, 5, BLACK)
        for x in range(9, 15):
            put(img, f, W, x, 6, BLACK if x % 2 == 0 else LIGHT)   # mane
        put(img, f, W, 1, 6, LIGHT); put(img, f, W, 0, 6, BLACK)
        s = 1 if f == 1 else 0
        for lx in (5, 12):
            for ys in ((3, 2, 1), (9, 10, 11)):
                for y in ys:
                    put(img, f, W, lx + (s if lx == 12 else -s), y, LIGHT)
    img.save(os.path.join(OUT, "zebra.png"))

os.makedirs(OUT, exist_ok=True)
croc(18, 8, "croc_juvenile"); croc(24, 10, "croc_subadult"); croc(34, 14, "croc_adult"); croc(42, 18, "croc_apex")
croc(30, 12, "croc_rival"); croc(48, 20, "croc_dominant")
fish(); gazelle(); zebra()
print("art ok")
