"""The Sewers' own machinery: the sludge skip that runs to and fro on a sunken rail (MovingHazard look "skip"),
its track and the stops at its ends (HazardTrack), and the outfall a river pours out of (Outfall).

    python3 art/hazard_art.py [preview.png]

Output: game/assets/sprites/sewer_works.png, one row per kind (ROWS), 48x64 frames, feet at (24, 56) like the
prop sheet. `_x` pieces lie along the grid's x axis (down-right on screen), `_y` ones along y (down-left).
"""
import os
import sys

from PIL import Image

from biome_art import P, PROP_ANCHOR, PROP_H, PROP_W, Prop, hx
from dressing_art import SW

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sprites", "sewer_works.png")
C = hx({"iron": "4e4a48", "iron_hi": "746c66", "iron_lo": "302d2e", "rust": "8a4a2a", "rust_hi": "b4683a", "rust_lo": "5c3020",
        "bed": "20262a", "bed_lo": "161a1e", "tie": "4a3626", "tie_hi": "5e4632", "yellow": "c79a2c", "yellow_lo": "8a6a22",
        "black": "1c1a1c", "lamp": "ffb43a", "lamp_hi": "fff0b0", "lamp_off": "7a4a1c",
        "sludge": "35521c", "sludge_hi": "6fae3a", "sludge_lit": "a8d860", "sludge_lo": "1e3210",
        "brick": "6a5648", "brick_hi": "86705e", "brick_lo": "463830", "mouth": "0c100c"})
SKIP_FRAMES = 4


class Along:
    """Draws in track space: `a` runs along the track, `b` across it (towards the camera), whichever axis that is."""

    def __init__(self, along_x):
        self.s = Prop()
        self.x = along_x

    def p(self, a, b, z=0.0):
        return P(self.s.ax, self.s.ay, *((a, b) if self.x else (b, a)), z)

    def poly(self, pts, c):
        self.s.poly([self.p(*q) for q in pts], c)

    def line(self, pts, c, width=1):
        self.s.line([self.p(*q) for q in pts], c, width)

    def box(self, a0, a1, b0, b1, z0, z1, top, side, end):
        """`side` is the long face towards the camera, `end` the face at a1. Lit from the left, so along y they swap tone."""
        self.poly([(a0, b1, z0), (a1, b1, z0), (a1, b1, z1), (a0, b1, z1)], side)
        self.poly([(a1, b0, z0), (a1, b1, z0), (a1, b1, z1), (a1, b0, z1)], end)
        self.poly([(a0, b0, z1), (a1, b0, z1), (a1, b1, z1), (a0, b1, z1)], top)

    def wheel(self, a, b, r, frame):
        x, y = self.p(a, b, r)
        self.s.ell(x - r, y - r, x + r, y + r, C["iron_lo"])
        self.s.ell(x - r + 1, y - r + 1, x + r - 1, y + r - 1, C["rust"])
        dx, dy = ((1, 0), (1, 1), (0, 1), (-1, 1))[frame]
        self.s.line([(x - dx, y - dy), (x + dx, y + dy)], C["iron_hi"])


def skip(along_x, frame):
    """An iron tipping skip brim-full of what the Sewers are for, a hazard-striped bumper and a lamp at each end."""
    t = Along(along_x)
    side, end = (C["iron"], C["iron_lo"]) if along_x else (C["iron_lo"], C["iron"])
    t.box(-9, 9, -4, 4, 2.5, 5, C["rust_lo"], C["rust_lo"], C["rust_lo"])                       # the frame
    for a in (-6, 6):
        t.wheel(a, 4.4, 2.6, frame)
    # The tub flares: wider at the brim than at the frame.
    brim, foot, z0, z1 = (9.5, 6), (7, 4), 5, 14
    t.poly([(-foot[0], foot[1], z0), (foot[0], foot[1], z0), (brim[0], brim[1], z1), (-brim[0], brim[1], z1)], side)
    t.poly([(foot[0], -foot[1], z0), (foot[0], foot[1], z0), (brim[0], brim[1], z1), (brim[0], -brim[1], z1)], end)
    for a in (-0.62, 0, 0.62):                                                                    # pressed ribs
        t.line([(a * foot[0], foot[1], z0 + 1), (a * brim[0], brim[1], z1 - 1)], C["iron_hi"] if along_x else C["iron"])
    t.poly([(-6.4, 4.9, 8), (-3.2, 4.9, 8), (-3.6, 5.3, 10.5), (-7, 5.3, 10.5)], C["rust"])      # rust patches
    t.line([(3, 4.6, 7.5), (6, 4.6, 7.5)], C["rust"])
    rim = [(-brim[0], -brim[1], z1), (brim[0], -brim[1], z1), (brim[0], brim[1], z1), (-brim[0], brim[1], z1)]
    t.poly(rim, C["rust_hi"])
    t.poly([(-8.3, -4.8, z1), (8.3, -4.8, z1), (8.3, 4.8, z1), (-8.3, 4.8, z1)], C["sludge_lo"])
    lean = (0, 1, 0, -1)[frame] * 0.8                                                             # it slops about
    t.poly([(-7.6, -4, z1 + lean), (7.6, -4, z1 - lean), (7.6, 4, z1 - lean), (-7.6, 4, z1 + lean)], C["sludge"])
    t.poly([(-5, -2.5, z1 + 1.5 + lean), (3, -3, z1 + 2), (5, 2, z1 + 1.5 - lean), (-3, 2.8, z1 + 2)], C["sludge_hi"])
    t.line([(-3, -0.5, z1 + 2.2), (1, -1, z1 + 2.2)], C["sludge_lit"])
    bx, by = t.p((-5, 2, 5, -1)[frame], (1, 2, -1, -2)[frame], z1 + 2)
    t.s.dot(round(bx), round(by), C["sludge_lit"])
    drip = (0, 1, 2, 3)[frame]                                                                    # and over the side
    t.line([(-1.5, 6, z1), (-1.5, 5.6, z1 - 3 - drip)], C["sludge_hi"], 2)
    t.line([(5, 6, z1), (5, 5.8, z1 - 2)], C["sludge_hi"])
    # The bumper across the leading end you can see, striped, and the lamps.
    for i in range(6):
        b0 = -6 + i * 2
        t.poly([(10, b0, 2.5), (10, b0 + 2, 2.5), (10, b0 + 2, 6), (10, b0, 6)], C["yellow"] if i % 2 else C["black"])
    for i in range(9):
        a0 = -9 + i * 2
        t.poly([(a0, 4.6, 2.6), (a0 + 2, 4.6, 2.6), (a0 + 2, 4.6, 4.6), (a0, 4.6, 4.6)], C["yellow_lo"] if i % 2 else C["black"])
    for a in (-6, 6):
        t.wheel(a, 5, 2.6, frame)
    lit = frame % 2 == 0
    for a in (-8.8, 8.8):
        x, y = t.p(a, 0, z1 + 1)
        t.s.rect(round(x) - 1, round(y) - 3, round(x) + 1, round(y), C["iron_lo"])
        t.s.rect(round(x) - 1, round(y) - 5, round(x) + 1, round(y) - 3, C["lamp"] if lit else C["lamp_off"])
        if lit:
            t.s.dot(round(x), round(y) - 4, C["lamp_hi"])
    return t.s.done().img


def rail(along_x, salt):
    """One cell of track let into the paving: a dark bed, ties, two rusted rails, worn yellow edging, a spill."""
    t = Along(along_x)
    t.poly([(-8, -5, 0), (8, -5, 0), (8, 5, 0), (-8, 5, 0)], C["bed"])
    t.line([(-8, -5, 0), (8, -5, 0)], C["bed_lo"])
    for a in (-6, -2, 2, 6):
        t.poly([(a - 0.9, -4.4, 0), (a + 0.9, -4.4, 0), (a + 0.9, 4.4, 0), (a - 0.9, 4.4, 0)], C["tie_hi"] if (a + salt) % 3 else C["tie"])
    for b in (-3, 3):
        t.line([(-8, b, 0), (8, b, 0)], C["rust_lo"], 2)
        t.line([(-8, b, 1), (8, b, 1)], C["iron_hi"] if b > 0 else C["rust_hi"])
    for b in (-6, 6):
        for a in range(-8, 8, 4):
            if (a // 4 + salt * 3 + b) % 5:                                                       # paint worn off in places
                t.line([(a + 0.3, b, 0), (a + 2.4, b, 0)], C["yellow_lo"] if (a + salt) % 3 else C["yellow"])
    if salt == 1:
        t.poly([(-3, -1.5, 0), (1, -2, 0), (4, 0.5, 0), (0, 1.8, 0), (-4, 1, 0)], C["sludge"])
        t.line([(-2, 0, 0), (1, 0, 0)], C["sludge_hi"])
    if salt == 2:
        t.poly([(2, 2, 0), (6, 1, 0), (7, 4, 0), (3, 5.5, 0)], C["sludge_lo"])
    return t.s.img


def stop(along_x, far):
    """The end of the line: a striped timber bolted across the rails, low enough to step over, with a lamp let into it.
    `far` is the end at the high side."""
    t = Along(along_x)
    a = 6 if far else -6
    t.box(a - 1.6, a + 1.6, -6.5, 6.5, 0, 2.5, C["yellow"], C["yellow_lo"], C["yellow_lo"])
    for i in range(-6, 6, 4):
        t.poly([(a - 1.6, i, 2.5), (a - 1.6, i + 2, 2.5), (a + 1.6, i + 2, 2.5), (a + 1.6, i, 2.5)], C["black"])
        t.poly([(a + 1.6, i, 0), (a + 1.6, i + 2, 0), (a + 1.6, i + 2, 2.5), (a + 1.6, i, 2.5)], C["black"])
    x, y = t.p(a, 0, 2.5)
    t.s.rect(round(x) - 1, round(y) - 1, round(x) + 1, round(y), C["lamp"])
    t.s.dot(round(x), round(y) - 1, C["lamp_hi"])
    return t.s.done().img


def outfall(along_x):
    """The pipe a river comes out of: a ring of brick on the back wall, bars, and what is behind them. The feet are the
    middle of the wall's foot; for a river along x it faces down-right, along y down-left."""
    t = Along(along_x)
    steps = 14

    def arch(half, top, base=-1.0):
        import math
        return [(0, -half, base), (0, half, base)] + [(0, half * math.cos(math.pi * i / steps), top - half * 0.8 + half * 0.8 * math.sin(math.pi * i / steps))
                                                       for i in range(steps + 1)]
    t.poly(arch(13, 20), C["brick_lo"])
    t.poly(arch(12, 19), C["brick"])
    outer = arch(12.4, 19.4)[2:]
    inner = arch(9.5, 15.5)[2:]
    for i in range(0, steps + 1):
        t.line([inner[i], outer[i]], C["brick_lo"])
    for i in range(0, steps, 3):
        t.poly([inner[i], outer[i], outer[i + 1], inner[i + 1]], C["brick_hi"])
    t.poly(arch(9.5, 15.5), C["brick_lo"])
    t.poly(arch(8.6, 14.6), C["mouth"])
    t.poly([(0, -8.6, -1), (0, 8.6, -1), (0, 8.6, 1), (0, 3, 2), (0, -4, 1.4), (0, -8.6, 2)], C["sludge"])   # the sludge coming through
    t.line([(0, -8, 1.6), (0, -3, 1), (0, 3, 1.8), (0, 8, 0.8)], C["sludge_hi"])
    for b in (-5.5, -2, 1.5, 5):
        t.line([(0, b, -1), (0, b, 13 - abs(b) * 0.45)], C["rust"])
    t.line([(0, -8.4, 7.5), (0, 8.4, 7.5)], C["rust_hi"])
    for b, n in ((-6, 5), (0.5, 3), (4, 6)):
        t.line([(0, b, 1), (0, b, max(-1, 1 - n))], C["sludge_hi"])
        t.line([(0, b + 0.8, 0.5), (0, b + 0.8, -1)], C["sludge_lit"] if n > 4 else C["sludge_hi"])
    return t.s.img


ROWS = [
    ("skip_x", [skip(True, i) for i in range(SKIP_FRAMES)]),
    ("skip_y", [skip(False, i) for i in range(SKIP_FRAMES)]),
    ("rail", [rail(True, 0), rail(True, 1), rail(True, 2), rail(False, 0), rail(False, 1), rail(False, 2)]),
    ("fixed", [stop(True, False), stop(True, True), stop(False, False), stop(False, True), outfall(True), outfall(False)]),
]


def build():
    cols = max(len(frames) for _, frames in ROWS)
    sheet = Image.new("RGBA", (cols * PROP_W, len(ROWS) * PROP_H), (0, 0, 0, 0))
    for y, (_, frames) in enumerate(ROWS):
        for x, img in enumerate(frames):
            sheet.alpha_composite(img, (x * PROP_W, y * PROP_H))
    sheet.save(OUT)
    return sheet


if __name__ == "__main__":
    assert PROP_ANCHOR == (24, 56), "SewerWorks (entities/props/sewer_works.gd) draws from this anchor"
    made = build()
    if len(sys.argv) > 1:
        back = Image.new("RGBA", made.size, (70, 84, 92, 255))
        back.alpha_composite(made)
        back.resize((made.width * 4, made.height * 4), Image.NEAREST).save(sys.argv[1])
