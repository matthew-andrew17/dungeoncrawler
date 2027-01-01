"""Fronts of Ashgate's terraced houses (world/terrace.gd): one house is 48x40, a cell of wall is 16 px, so three cells
wide and two storeys tall. Row 0 has somebody in, row 1 has nobody: the city is being emptied. The bottom 24 rows are
also a one-storey house of their own. The last column is a plain pier, for walls that aren't a round number of houses.
Run alone (a path as argument writes a big preview) or from make_slice.py; writes game/assets/tiles/terraces.png."""
import os
import random
import sys
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "tiles", "terraces.png")
W, H = 48, 40


def c(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


RED = [c("94503c"), c("a85e46"), c("7e4234"), c("5a3029")]
PLUM = [c("7c4444"), c("8e5250"), c("693a3c"), c("48282e")]
STOCK = [c("a88a5c"), c("bc9e6c"), c("93764e"), c("6a5438")]
SOOT = [c("6a5a58"), c("7a6a66"), c("5a4c4c"), c("3e3438")]
STONE, STONE_HI, STONE_LO = c("a8a298"), c("cac4b6"), c("716c6a")
LIT, LIT_HI, LIT_LO, DARK, DARK_HI = c("ffc766"), c("fff0bc"), c("e0903c"), c("1c2438"), c("3c4c6c")
IRON, IRON_HI, BRASS = c("24262e"), c("4c505e"), c("e2b850")
LEAF, LEAF_HI = c("3c6a42"), c("649a56")
WOOD, WOOD_HI, WOOD_LO = c("7a5636"), c("a07a50"), c("543a26")
CREAM = c("ece2c8")


class Front:
    def __init__(self, seed, bricks, lit):
        self.im = Image.new("RGB", (W, H))
        self.p = self.im.load()
        self.rng = random.Random(seed)
        self.lit = lit
        self.brick(0, 0, W, H, bricks)
        for y in range(H):                                       # the rain runs down between two houses
            self.p[0, y] = bricks[3]
        self.pipe = 46
        self.rect(self.pipe, 3, 1, H - 3, IRON_HI)
        self.rect(self.pipe + 1, 3, 1, H - 3, IRON)

    def rect(self, x, y, w, h, col):
        for j in range(max(0, y), min(H, y + h)):
            for i in range(max(0, x), min(W, x + w)):
                self.p[i, j] = col

    def brick(self, x, y, w, h, b):
        tones = {}
        for j in range(y, y + h):
            row = j // 3
            for i in range(x, x + w):
                k = (i + (row % 2) * 3) // 6
                t = tones.setdefault((k, row), self.rng.choice([b[0], b[0], b[0], b[1], b[2]]))
                self.p[i, j] = b[3] if j % 3 == 2 or (i + (row % 2) * 3) % 6 == 5 else t

    def cornice(self, y=0, col=STONE):
        self.rect(0, y, W, 1, mix(col, (255, 255, 255), 0.25))
        self.rect(0, y + 1, W, 1, col)
        self.rect(0, y + 2, W, 1, mix(col, (0, 0, 0), 0.5))
        for x in range(2, W, 5):
            self.rect(x, y + 2, 2, 1, col)

    def course(self, y):
        self.rect(0, y, W, 1, STONE)
        self.rect(0, y + 1, W, 1, STONE_LO)

    def plinth(self):
        self.rect(0, H - 3, W, 1, STONE)
        self.rect(0, H - 2, W, 2, STONE_LO)

    def sash(self, x, y, w=8, h=11, curtain=None, lit=None, box=False, arch=False):
        lit = self.lit if lit is None else lit
        self.rect(x - 1, y - 2, w + 2, 2, STONE_HI)
        self.rect(x - 1, y, w + 2, h, mix(STONE, (0, 0, 0), 0.45))
        for j in range(h):
            for i in range(w):
                g = (LIT_HI if j < h * 0.35 else LIT if j < h * 0.75 else LIT_LO) if lit else (DARK_HI if (i + j) % 7 == 0 and j < h - 3 else DARK)
                self.p[x + i, y + j] = g
        if curtain:
            cc = mix(curtain, LIT, 0.25) if lit else mix(curtain, DARK, 0.6)
            for j in range(h):
                k = 2 if j < h * 0.6 else 1
                self.rect(x, y + j, k, 1, cc)
                self.rect(x + w - k, y + j, k, 1, cc)
        frame = CREAM if lit else mix(CREAM, DARK, 0.45)
        self.rect(x + w // 2 - (0 if w % 2 else 0), y, 1, h, frame)
        self.rect(x, y + h // 2, w, 1, frame)
        if arch:
            for i in (0, w - 1):
                self.p[x + i, y] = STONE
        self.rect(x - 1, y + h, w + 2, 1, STONE_HI)
        self.rect(x - 1, y + h + 1, w + 2, 1, mix(STONE_LO, (0, 0, 0), 0.4))
        if box:
            self.rect(x, y + h - 1, w, 2, WOOD_LO)
            for i in range(w):
                self.p[x + i, y + h - 2 - (i * 7 % 3 == 0)] = LEAF_HI if i % 2 else self.rng.choice([c("d8605a"), c("e8c860"), LEAF])

    def door(self, x, col, w=9, lit=None):
        lit = self.lit if lit is None else lit
        y = H - 20
        self.rect(x - 2, y - 1, w + 4, 20, STONE)
        self.rect(x - 3, y - 2, w + 6, 1, STONE_HI)
        self.rect(x + w + 1, y, 1, 18, STONE_LO)
        self.rect(x, y + 1, w, 3, LIT_HI if lit else DARK_HI)
        for i in range(1, w, 3):
            self.rect(x + i, y + 1, 1, 3, STONE)
        self.rect(x, y + 4, w, 14, col)
        hi, lo = mix(col, (255, 255, 255), 0.22), mix(col, (0, 0, 0), 0.4)
        for px in (x + 1, x + w - 4):
            for py, ph in ((y + 6, 4), (y + 12, 4)):
                self.rect(px, py, 3, ph, lo)
                self.rect(px, py, 3, 1, hi)
        self.rect(x + w // 2, y + 11, 1, 1, BRASS)
        self.rect(x + w - 1, y + 10, 1, 2, BRASS)
        self.rect(x - 3, H - 2, w + 6, 1, STONE_HI)
        self.rect(x - 4, H - 1, w + 8, 1, STONE)

    def awning(self, x, y, w, a, b, drop=5):
        for j in range(drop):
            for i in range(w):
                col = a if (i // 4) % 2 == 0 else b
                self.p[x + i, y + j] = mix(col, (0, 0, 0), 0.08 * j)
        for i in range(w):
            if i % 4 in (1, 2):
                self.p[x + i, y + drop] = mix(a if (i // 4) % 2 == 0 else b, (0, 0, 0), 0.35)

    def letters(self, x, y, w, col):
        """A shop sign, read from across the street: strokes, not words."""
        i = x
        while i < x + w - 2:
            k = self.rng.choice([1, 2, 2, 3])
            self.rect(i, y, 1, 3, col)
            if k > 1:
                self.rect(i, y + self.rng.choice([0, 1, 2]), k, 1, col)
            i += k + 1


def terrace(lit, bricks=RED, door=c("2f5a5a"), curtain=c("b04a44"), seed=1, flip=False, box=True):
    f = Front(seed, bricks, lit)
    f.cornice()
    f.sash(6, 7, curtain=curtain)
    f.sash(20, 7, curtain=curtain, lit=False)
    f.sash(33, 7, curtain=curtain)
    f.course(H - 23)
    if flip:
        f.door(6, door)
        f.sash(23, H - 17, 16, 11, curtain, box=box)
    else:
        f.sash(6, H - 17, 16, 11, curtain, box=box)
        f.door(31, door)
    f.plinth()
    return f.im


def shop(lit, bricks, fascia, a, goods, seed):
    f = Front(seed, bricks, lit)
    f.cornice()
    f.sash(7, 6, 7, 9, CREAM)
    f.sash(20, 6, 7, 9, CREAM, lit=False)
    f.sash(33, 6, 7, 9, CREAM)
    f.rect(0, H - 22, 46, 22, fascia)
    f.rect(0, H - 22, 46, 1, mix(fascia, (255, 255, 255), 0.35))
    f.letters(9, H - 20, 28, BRASS)
    f.awning(1, H - 16, 44, a, CREAM)
    y = H - 11
    for x, w in ((3, 15), (30, 14)):
        f.rect(x, y, w, 7, LIT if lit else DARK)
        if lit:
            f.rect(x, y, w, 2, LIT_HI)
        for i in range(x + 1, x + w - 1, 3):                     # what's in the window
            g = f.rng.choice(goods)
            f.rect(i, y + 5, 2, 2, g if lit else mix(g, DARK, 0.7))
        f.rect(x + w // 2, y, 1, 7, fascia)
        f.rect(x, y + 7, w, 1, mix(fascia, (255, 255, 255), 0.25))
    f.rect(20, y, 8, 11, mix(fascia, (0, 0, 0), 0.35))
    f.rect(22, y + 1, 4, 5, LIT if lit else DARK)
    f.rect(26, y + 7, 1, 1, BRASS)
    f.rect(18, H - 1, 12, 1, STONE)
    return f.im


def pub(lit, seed):
    green = c("1f4a40")
    f = Front(seed, PLUM, lit)
    f.cornice(0, BRASS)
    for x in (6, 20, 33):
        f.sash(x, 6, 8, 9, c("8a3a3a"), lit=lit and x != 20)
    f.rect(0, H - 22, 46, 22, green)
    f.rect(0, H - 22, 46, 5, c("142e2a"))
    f.rect(0, H - 22, 46, 1, BRASS)
    f.rect(0, H - 17, 46, 1, BRASS)
    f.letters(7, H - 21, 32, BRASS)
    for x in (3, 17, 34):
        w = 9
        f.rect(x, H - 15, w, 9, LIT if lit else DARK)
        for i in range(w):
            for j in range(9):
                if (i + j) % 4 == 0 or (i - j) % 4 == 0:
                    f.p[x + i, H - 15 + j] = LIT_LO if lit else DARK_HI
        f.rect(x, H - 15, w, 1, BRASS)
    f.rect(27, H - 16, 6, 15, mix(green, (0, 0, 0), 0.4))
    f.rect(28, H - 14, 4, 5, LIT_HI if lit else DARK)
    for x in range(1, 46, 3):
        f.rect(x, H - 5, 1, 4, mix(green, (255, 255, 255), 0.14))
    f.rect(26, H - 1, 8, 1, STONE)
    return f.im


def boarded(seed):
    """Cleared already: planks over the windows and the Board's paper on the door."""
    f = Front(seed, SOOT, False)
    f.cornice()
    for x in (6, 20, 33):
        f.sash(x, 7)
    f.course(H - 23)
    f.sash(6, H - 17, 16, 11)
    f.door(31, c("4a3a34"))
    for x, y, w in ((4, H - 15, 20), (4, H - 10, 20), (5, 9, 10), (32, 13, 10)):
        for i in range(w):
            j = y + (i // 7)
            f.rect(x + i, j, 1, 3, WOOD_HI if i % 9 else WOOD_LO)
            f.p[x + i, j + 2] = WOOD_LO
    f.rect(33, H - 13, 5, 6, CREAM)
    f.rect(34, H - 12, 3, 1, c("b03a34"))
    f.rect(34, H - 10, 3, 1, STONE_LO)
    f.plinth()
    return f.im


def warehouse(lit, seed):
    f = Front(seed, STOCK, lit)
    f.cornice(0, STONE)
    for x in (4, 18, 33):
        f.sash(x, 6, 10, 10, lit=lit and x == 33, arch=True)
        f.rect(x + 3, 6, 1, 10, IRON)
        f.rect(x + 7, 6, 1, 10, IRON)
    f.course(H - 23)
    f.rect(9, H - 19, 26, 19, STONE)
    f.rect(10, H - 18, 24, 18, WOOD_LO)
    for x in range(10, 34, 3):
        f.rect(x, H - 18, 2, 18, WOOD)
    f.rect(21, H - 18, 2, 18, IRON)
    for y in (H - 14, H - 6):
        f.rect(10, y, 24, 1, IRON_HI)
    f.rect(37, H - 18, 6, 3, IRON)                               # a lamp on a bracket
    f.rect(38, H - 15, 4, 3, LIT_HI if lit else DARK_HI)
    f.plinth()
    return f.im


def ivy(lit, seed):
    im = Front(seed, RED, lit)
    im.cornice()
    for x in (6, 20, 33):
        im.sash(x, 7, curtain=c("4a6a9a"), lit=lit and x == 20)
    im.course(H - 23)
    im.sash(22, H - 17, 17, 11, c("4a6a9a"))
    im.door(7, c("8a3a34"))
    for _ in range(230):
        x = int(im.rng.triangular(38, 47, 46))
        y = im.rng.randrange(1, H - 2)
        if x - 38 > (y - 4) * -0.2:
            im.rect(x, y, 2, 1, im.rng.choice([LEAF, LEAF, LEAF_HI, c("284a34")]))
    im.plinth()
    return im.im


def pier(lit):
    f = Front(77, RED, lit)
    f.cornice()
    f.course(H - 23)
    f.plinth()
    return f.im


FRUIT = [c("d8605a"), c("e8a03c"), c("8ab04a")]
BREAD = [c("d8a050"), c("b87838"), c("ecc880")]
CLOTH = [c("5a86c0"), c("c05a7a"), c("e8e0cc")]
KINDS = [
    lambda lit: terrace(lit, RED, c("2f5a5a"), c("b04a44"), 1),
    lambda lit: terrace(lit, STOCK, c("7a2c30"), c("4a6a9a"), 2, True),
    lambda lit: shop(lit, RED, c("28405a"), c("b03a34"), FRUIT, 3),
    lambda lit: terrace(lit, PLUM, c("33456e"), c("c8a860"), 4, False, False),
    lambda lit: pub(lit, 5),
    lambda lit: boarded(6),
    lambda lit: shop(lit, STOCK, c("5a2a34"), c("34608c"), CLOTH + BREAD, 7),
    lambda lit: ivy(lit, 8),
    lambda lit: warehouse(lit, 9),
    pier,
]


def build(out=OUT):
    sheet = Image.new("RGB", (W * len(KINDS), H * 2))
    for i, kind in enumerate(KINDS):
        for row in (0, 1):
            sheet.paste(kind(row == 0), (i * W, row * H))
    sheet.save(out)
    return sheet


if __name__ == "__main__":
    s = build()
    if len(sys.argv) > 1:
        s.resize((s.width * 4, s.height * 4), 0).save(sys.argv[1])
