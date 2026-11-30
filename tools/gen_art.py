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

# Hand-tuned top-down crocodile silhouettes. Each size lists its top-half body rows
# (mirrored for the bottom) as filled x-ranges, plus hip and shoulder x. Legs are
# short 2-px stubs angled back (hind) and forward (front); walk frames swing the
# diagonal pairs by 1 px; the bite frame opens a V in the snout.
SPEC = {  # (L,H): (top-half rows from row legs.., hip, shoulder)
 (18,8):  ([[(6,11),(13,14)], [(0,17)]], 6, 10),
 (24,10): ([[(8,14),(17,17)], [(4,4),(6,15),(17,21)], [(0,23)]], 8, 13),
 (30,12): ([[(10,18),(21,22)], [(6,6),(8,19),(21,25)], [(4,27)], [(0,29)]], 11, 17),
 (34,14): ([[(11,20),(24,25)], [(7,7),(9,21),(23,27)], [(5,32)], [(0,33)]], 14, 20),
 (42,18): ([[(18,26),(31,32)], [(13,13),(15,15),(17,27),(30,34)], [(11,35)], [(6,39)], [(0,41)]], 19, 25),
 (48,20): ([[(20,30),(35,36)], [(15,15),(17,17),(19,31),(34,39)], [(13,40)], [(9,43)], [(5,45)], [(0,47)]], 21, 29),
}
def croc_grid(L, H, f):
    rows, hip, sh = SPEC[(L,H)]
    g = [[0]*L for _ in range(H)]
    nleg = H//2 - len(rows)
    def p(x, y):
        if 0 <= x < L and 0 <= y < H: g[y][x] = 1
    for i, segs in enumerate(rows):
        for a, b in segs:
            for x in range(a, b+1): p(x, nleg+i); p(x, H-1-(nleg+i))
    nl = min(3, nleg)
    tw = 3 if L >= 30 else 2
    for side in (0, 1):
        for base, front in ((hip, 0), (sh, 1)):
            d = 1 if front else -1
            sw = 0 if f == 2 else (1 if (front + side + f) % 2 == 0 else -1)
            b = base + sw
            for k in range(nl):
                y = nleg-1-k
                if side: y = H-1-y
                x = b + d*k
                w = tw if (k == nl-1 and nl > 1) else 2
                xs = [x + j for j in range(w)] if d > 0 else [x + 1 - j for j in range(w)]
                for xx in xs: p(xx, y)
    if f == 2:
        cy = H//2
        s = L - max(4, round(L*0.17))
        for x in range(s+1, L):
            o = min(1 + (x - s - 1)//2, len(rows) - 1)
            for y in range(cy - o, cy + o): g[y][x] = 0
    return g

def croc(L, H, name, col, eye=CLEAR):
    img = sheet(L, H, 3)
    for f in range(3):
        for y, row in enumerate(croc_grid(L, H, f)):
            for x, v in enumerate(row):
                if v: put(img, f, L, x, y, col)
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
# frames: fish 0/1 swim; prey 0 walk A, 1 walk B, 2 head down (graze/drink), 3 rest
FISH = [
 ['#..#....',
  '.#######',
  '.#######',
  '#..#....'],
 ['.#.#....',
  '########',
  '.#######',
  '...#....'],
]
GAZELLE = [
 ['..............',
  '....#...#.....',
  '....#...#.....',
  '...######..#..',
  '.#############',
  '.#############',
  '...######..#..',
  '....#...#.....',
  '....#...#.....',
  '..............'],
 ['..............',
  '...#...#......',
  '...#...#......',
  '...######..#..',
  '.#############',
  '.#############',
  '...######..#..',
  '...#...#......',
  '...#...#......',
  '..............'],
 ['..............',
  '....#...#.....',
  '....#...#.....',
  '...######..#..',
  '.############.',
  '.############.',
  '...######..#..',
  '....#...#.....',
  '....#...#.....',
  '..............'],
 ['..............',
  '..............',
  '..............',
  '...######..#..',
  '.#############',
  '.#############',
  '...######..#..',
  '..............',
  '..............',
  '..............'],
]
ZEBRA = [
 ['....................',
  '....##.....##.......',
  '....##.....##.......',
  '....##########......',
  '...###.##.##.##.#...',
  '#..###.##.##.######.',
  '######.##.##.#######',
  '#..###.##.##.######.',
  '...###.##.##.##.#...',
  '....##########......',
  '....##.....##.......',
  '....##.....##.......',
  '....................'],
 ['....................',
  '.....##...##........',
  '.....##...##........',
  '....##########......',
  '...###.##.##.##.#...',
  '#..###.##.##.######.',
  '######.##.##.#######',
  '#..###.##.##.######.',
  '...###.##.##.##.#...',
  '....##########......',
  '.....##...##........',
  '.....##...##........',
  '....................'],
 ['....................',
  '....##.....##.......',
  '....##.....##.......',
  '....##########......',
  '...###.##.##.##.#...',
  '#..###.##.##.#####..',
  '######.##.##.######.',
  '#..###.##.##.#####..',
  '...###.##.##.##.#...',
  '....##########......',
  '....##.....##.......',
  '....##.....##.......',
  '....................'],
 ['....................',
  '....................',
  '....................',
  '....##########......',
  '...###.##.##.##.#...',
  '#..###.##.##.######.',
  '######.##.##.#######',
  '#..###.##.##.######.',
  '...###.##.##.##.#...',
  '....##########......',
  '....................',
  '....................',
  '....................'],
]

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
