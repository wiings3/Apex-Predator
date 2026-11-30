#!/usr/bin/env python3
"""Generates the retro 1-bit-inspired sprite sheets in art/.
Each sprite is a flat WHITE silhouette with transparent negative space (eyes,
stripes, open jaws) and no shading; the game tints it with one colour from the
fixed palette (scripts/ui/palette.gd). All art faces right (+X)."""
from PIL import Image
import os, math
OUT = os.path.join(os.path.dirname(__file__), "..", "art")
def hx(s): s = s.lstrip('#'); return tuple(int(s[i:i+2], 16) for i in (0, 2, 4)) + (255,)
# --- fixed palette (keep in sync with scripts/ui/palette.gd) ---
GREEN = hx("8EA45B")    # player crocodile
OLIVE = hx("5E7A3E")    # rival / dominant crocodiles
TAN   = hx("C09050")    # gazelle, shoreline
CREAM = hx("E6E4D6")    # zebra, UI
BLUE  = hx("6FA0B4")    # fish, water lines
AMBER = hx("E0B76D")    # warning / dominant eyes
CLEAR = (0, 0, 0, 0)
PAD = 2

def sheet(w, h, frames):
    return Image.new("RGBA", ((w + PAD * 2) * frames, h + PAD * 2), CLEAR)

def put(img, f, w, x, y, c):
    fx, fy = f * (w + PAD * 2) + PAD + x, PAD + y
    if 0 <= fx < img.width and 0 <= fy < img.height:
        img.putpixel((fx, fy), c)

def croc(L, H, name, col, eye=CLEAR):
    """Iconic top-down croc: tapered tail, round body with a dashed spine (negative
    space), neck notch, broad head with protruding eye bumps, narrow snout, splayed
    two-segment legs. Frames: walk A, walk B, bite (open jaws)."""
    img = sheet(L, H, 3)
    cy = (H - 1) / 2.0
    def th(t):
        if t < 0.40: return 0.5 + (H * 0.27 - 0.5) * (t / 0.40)
        if t < 0.66:
            k = (t - 0.40) / 0.26
            return H * 0.27 + H * 0.07 * math.sin(k * math.pi)
        if t < 0.70: return H * 0.20
        if t < 0.84: return H * 0.25
        return H * 0.16 - (H * 0.16 - max(0.6, H * 0.08)) * ((t - 0.84) / 0.16)
    eye_x = int(L * 0.76)
    for f in range(3):
        for x in range(L):
            t = x / (L - 1)
            for y in range(H):
                dy = abs(y - cy)
                if dy <= th(t):
                    c = col
                    if L >= 24 and 0.22 < t < 0.64 and dy < 0.6 and x % 3 == 0:
                        c = CLEAR                          # dashed spine
                    if f == 2 and t > 0.84 and dy < 0.6 + (t - 0.84) * H * 0.6:
                        c = CLEAR                          # open jaws (V)
                    put(img, f, L, x, y, c)
        # eye bumps protruding from the head outline
        e = H * 0.25
        put(img, f, L, eye_x, int(math.floor(cy - e)) - 0, col)
        put(img, f, L, eye_x, int(math.ceil(cy + e)) + 0, col)
        if H >= 12:
            put(img, f, L, eye_x, int(math.floor(cy - e)) - 1, col)
            put(img, f, L, eye_x, int(math.ceil(cy + e)) + 1, col)
        # legs: out from the body edge, then a toe bent fore/aft; alternate per frame
        reach = max(1, H // 5)
        for lx_t, fwd in ((0.44, -1), (0.62, 1)):
            lx = int(L * lx_t)
            bend = fwd if f != 1 else -fwd
            for side in (-1, 1):
                edge = cy + side * th(lx_t)
                for k in range(1, reach + 1):
                    yy = int(round(edge + side * k))
                    put(img, f, L, lx, yy, col)
                    if max(1, L // 18) > 1:
                        put(img, f, L, lx + 1, yy, col)
                yy = int(round(edge + side * reach))
                put(img, f, L, lx + bend, yy, col)
                if L >= 24:
                    put(img, f, L, lx + 2 * bend, yy, col)
    img.save(os.path.join(OUT, name + ".png"))

def from_grid(name, frames):
    h = len(frames[0]); w = len(frames[0][0])
    img = sheet(w, h, len(frames))
    for f, rows in enumerate(frames):
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                if ch == '#':
                    put(img, f, w, x, y, (255, 255, 255, 255))
    img.save(os.path.join(OUT, name + ".png"))

# Hand-authored 1-bit silhouettes (facing right). '.' = negative space.
FISH = [
 ["#...##..",
  ".######.",
  ".#######",
  "#...##.."],
 [".#..##..",
  "#######.",
  "########",
  ".#..##.."],
]
for fr in FISH:   # eye notch
    fr[1] = fr[1][:6] + "." + fr[1][7:]

GAZELLE = [
 ["...#.....#....",
  "...#.....#....",
  "..#######..#..",
  ".#########.#..",
  "#####.######..",
  "#####.######..",
  ".#########.#..",
  "..#######..#..",
  "...#.....#....",
  "...#.....#...."],
 ["..#.......#...",
  "..#.......#...",
  "..#######..#..",
  ".#########.#..",
  "#####.######..",
  "#####.######..",
  ".#########.#..",
  "..#######..#..",
  "..#.......#...",
  "..#.......#..."],
]
for fr in GAZELLE:   # head + horns to the right, eye gap
    fr[3] = fr[3][:11] + "#.."
    fr[4] = fr[4][:10] + "####"
    fr[5] = fr[5][:10] + "####"
    fr[6] = fr[6][:11] + "#.."

ZEBRA = [
 ["....................",
  "....................",
  "....##.......##.....",
  "....#.........#.....",
  "..#.##.##.##.###....",
  ".##.##.##.##.###.##.",
  "##.###.##.##.####.##",
  ".##.##.##.##.###.##.",
  "..#.##.##.##.###....",
  "....#.........#.....",
  "....##.......##.....",
  "....................",
  "...................."],
 ["....................",
  "....................",
  "...##.........##....",
  "....#.........#.....",
  "..#.##.##.##.###....",
  ".##.##.##.##.###.##.",
  "##.###.##.##.####.##",
  ".##.##.##.##.###.##.",
  "..#.##.##.##.###....",
  "....#.........#.....",
  "...##.........##....",
  "....................",
  "...................."],
]

def head_down(fr, head_cols):
    """Grazing/drinking pose: head pulled 1 px back toward the body (top-down: the
    muzzle drops out of the silhouette). Only the rightmost head columns change."""
    out = []
    w = len(fr[0])
    for r in fr:
        row = list(r)
        tip = max([i for i, c in enumerate(row) if c == '#'] or [-1])
        if tip >= w - head_cols:
            row[tip] = '.'
        out.append("".join(row))
    return out

def rest_pose(fr, leg_rows):
    """Resting pose: legs tucked (outer leg rows cleared), same body silhouette."""
    out = []
    for y, r in enumerate(fr):
        out.append("." * len(r) if y in leg_rows else r)
    return out

# frames: 0 walk A, 1 walk B, 2 head down (graze/drink), 3 rest
GAZELLE.append(head_down(GAZELLE[0], 4)); GAZELLE.append(rest_pose(GAZELLE[0], (0, 9)))
ZEBRA.append(head_down(ZEBRA[0], 4)); ZEBRA.append(rest_pose(ZEBRA[0], (2, 10)))

def fish(): from_grid("fish", FISH)
def gazelle(): from_grid("gazelle", GAZELLE)
def zebra(): from_grid("zebra", ZEBRA)

os.makedirs(OUT, exist_ok=True)
W = (255, 255, 255, 255)
GREEN = OLIVE = TAN = CREAM = BLUE = W   # tinted in-engine
croc(18, 8, "croc_juvenile", W); croc(24, 10, "croc_subadult", W)
croc(34, 14, "croc_adult", W); croc(42, 18, "croc_apex", W)
croc(30, 12, "croc_rival", W); croc(48, 20, "croc_dominant", W)
fish(); gazelle(); zebra()
print("art ok")
