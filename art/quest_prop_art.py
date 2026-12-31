"""Bigger things a quest has you work (QuestLog.LOOKS drawn from a sheet, not by code): the woods gate's winch, the
North Lawn's lamps and the sundial that says which comes first, and the gate the winch lifts.

    python3 art/quest_prop_art.py [preview.png]

Output, in game/assets/sprites/:
  quest_props.png  64x64 frames, feet at (32, 54) (QuestProps in entities/props/quest_props.gd):
    row 0  the winch: no handle, then a full turn of the crank in 8 frames
    row 1  the lamps: sunrise, noon, sunset, night, unlit; then the same four lit
    row 2  the sundial, with 0-4 of its marks lit
  winch_gate.png   three 96x144 layers of gate_art's wood gate: what lies beyond, the hurdle, the arch (WinchGate)
"""
import math
import os
import sys

from PIL import Image

import gate_art as ga
import make_slice as ms
from biome_art import h32, scale

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sprites")
S, CX, FOOT = 64, 32, 54
c = ga.c
WOOD, WOOD_HI, WOOD_LO = c("8a5f38"), c("b88a55"), c("523619")
IRON, IRON_HI, IRON_LO = c("5a6272"), c("98a2b4"), c("2e323e")
BRASS, BRASS_HI, BRASS_LO = c("c9a24a"), c("f8dc84"), c("7a5a22")
ROPE, ROPE_LO = c("d8bc84"), c("94733f")
STONE, STONE_HI, STONE_LO = c("9a978c"), c("c6c2b4"), c("66645e")
INK = c("1c1a24")
SUN, DUSK, MOON = c("ffd45a"), c("f0793c"), c("bcd0f4")


class Pic:
    def __init__(self):
        self.img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        self.px = self.img.load()

    def dot(self, x, y, col):
        x, y = int(math.floor(x)), int(math.floor(y))
        if 0 <= x < S and 0 <= y < S:
            self.px[x, y] = col + (255,)

    def rect(self, x0, y0, x1, y1, col):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.dot(x, y, col(x, y) if callable(col) else col)

    def ellipse(self, cx, cy, rx, ry, col):
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                    self.dot(x, y, col(x, y) if callable(col) else col)

    def bar(self, a, b, width, col, hi=None):
        """A thick line; its upper left edge in `hi`."""
        n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) * 2) + 1
        for layer, tone in ((0, col), (1, hi)):
            if tone is None:
                continue
            for i in range(n + 1):
                x, y = a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n
                if layer:
                    self.dot(x - width / 2, y - width / 2, tone)
                else:
                    for dy in range(width):
                        for dx in range(width):
                            self.dot(x - width / 2 + dx, y - width / 2 + dy, tone)

    def done(self):
        return ms.outline(self.img)


def plinth(p, rx, ry, cy=FOOT - 3, tall=4):
    p.ellipse(CX, cy + tall, rx, ry, lambda x, y: STONE_LO if x > CX - rx // 3 else STONE)
    p.rect(CX - rx, cy, CX + rx - 1, cy + tall, lambda x, y: STONE_LO if x > CX + rx // 3 or (x + y * 3) % 11 == 0 else STONE)
    p.ellipse(CX, cy, rx, ry, lambda x, y: STONE_HI if h32(x // 3, y // 2, 4) % 5 else STONE)


# ------------------------------------------------------------------ the winch
COG = (42, 30)
TEETH = 12


def winch(turn):
    """`turn`: None without its handle, else 0-7, an eighth of a turn each. The cog moves on a tooth over the whole
    turn, so the frames loop."""
    p = Pic()
    plinth(p, 27, 7, FOOT - 6)
    phase = 0.0 if turn is None else turn / 8.0
    # Back legs, then the drum with the gate's rope wound round it, then the front legs.
    p.bar((13, 45), (19, 14), 3, WOOD_LO)
    p.bar((52, 45), (46, 14), 3, WOOD_LO)
    for y in range(19, 39):
        t = (y + 0.5 - 29) / 10.0
        for x in range(14, 42):
            on_rope = 18 <= x < 38
            tone = scale(ROPE if on_rope else WOOD, 1.12 - 0.62 * abs(t + 0.35))
            if on_rope and int(x + (y - 19) * 0.25 + phase * 4) % 4 == 0:
                tone = scale(ROPE_LO, 1.0 - 0.4 * max(0.0, t))
            p.dot(x, y, tone)
    for x in (16, 38):                                                       # its iron hoops
        for y in range(17, 41):
            t = (y + 0.5 - 29) / 12.0
            p.rect(x, y, x + 1, y, scale(IRON_HI, 1.0 - 0.6 * abs(t + 0.4)))
    p.bar((9, 49), (16, 12), 4, WOOD, WOOD_HI)
    p.bar((23, 49), (16, 12), 4, WOOD, WOOD_HI)
    p.bar((11, 41), (21, 41), 3, WOOD_LO)
    p.rect(13, 9, 19, 14, IRON)                                              # a strapped head, and a bolt
    p.rect(13, 9, 19, 9, IRON_HI)
    p.dot(16, 11, IRON_HI)
    p.rect(14, 27, 18, 31, IRON_LO)
    p.rect(15, 28, 17, 30, BRASS)
    # The great cog, on the near end of the drum.
    cx, cy = COG
    for y in range(cy - 17, cy + 18):
        for x in range(cx - 17, cx + 18):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            r, a = math.hypot(dx, dy), (math.atan2(dy, dx) / math.tau * TEETH - phase) % 1.0
            light = -(dx + dy) / (r + 0.01) * 0.22 + 1.0
            if r <= 13.5 or (r <= 16.5 and a < 0.52):
                if r > 10:
                    p.dot(x, y, scale(IRON_HI if r > 12.4 else IRON, light))
                elif r <= 4.5:
                    p.dot(x, y, scale(BRASS, light))
    for k in range(6):                                                       # spokes, with the drum showing between
        a = (k / 6.0 + phase / TEETH) * math.tau
        p.bar((cx + 4 * math.cos(a), cy + 4 * math.sin(a)), (cx + 10 * math.cos(a), cy + 10 * math.sin(a)), 2, IRON, IRON_HI)
    # The front leg on this side, short: the cog turns in front of it. A pawl drops into its teeth.
    p.bar((56, 49), (52, 44), 4, WOOD, WOOD_HI)
    p.bar((30, 49), (33, 44), 4, WOOD, WOOD_HI)
    p.bar((29, 11), (36, 16 - (1 if turn is not None and turn % 2 else 0)), 3, BRASS, BRASS_HI)
    p.rect(27, 9, 30, 12, IRON_LO)
    # The socket the handle goes in, or the handle.
    if turn is None:
        p.rect(cx - 3, cy - 3, cx + 2, cy + 2, BRASS_HI)
        p.rect(cx - 2, cy - 2, cx + 1, cy + 1, INK)
    else:
        a = phase * math.tau - math.pi / 3
        end = (cx + 14 * math.cos(a), cy + 14 * math.sin(a))
        p.bar((cx, cy), end, 5, INK)
        p.bar((cx, cy), end, 3, c("b9c2d2"), c("eef2fa"))
        p.rect(cx - 3, cy - 3, cx + 2, cy + 2, IRON_HI)
        p.rect(cx - 1, cy - 1, cx, cy, IRON_LO)
        gx, gy = int(end[0]), int(end[1])
        p.rect(gx - 4, gy - 4, gx + 3, gy + 3, INK)
        p.rect(gx - 3, gy - 3, gx + 2, gy + 2, c("c4763a"))
        p.rect(gx - 3, gy - 3, gx, gy - 2, c("f0b070"))
    return p.done()


# ------------------------------------------------------------------ the lamps and their sundial
# 9x9: # the light, - the horizon. Told apart by shape, not colour.
EMBLEMS = [
    ("....#....", ".#.....#.", "....#....", "...###...", "#.#####.#", "..#####..", "---------", ".........", "...---..."),   # sunrise
    ("....#....", ".#..#..#.", "...###...", "..#####..", "#######.#", "..#####..", "...###...", ".#..#..#.", "....#...."),   # noon
    (".........", "---------", "..#####..", "#.#####.#", "...###...", "....#....", ".#.....#.", "....#....", "........."),   # sunset
    ("...###...", "..##.....", ".##....#.", ".##......", ".##...#..", ".###.....", "..###..#.", "...####..", "........."),   # night
]
TONES = [SUN, c("fff0a0"), DUSK, MOON]


def emblem(p, k, x, y, lit):
    for j, row in enumerate(EMBLEMS[k]):
        for i, ch in enumerate(row):
            if ch != ".":
                tone = TONES[k] if ch == "#" else BRASS_HI
                p.dot(x + i, y + j, tone if lit else scale(tone, 0.72))


def lamp(k, lit):
    """A garden lamp as tall as a person, with its hour on a plaque."""
    p = Pic()
    p.ellipse(CX, FOOT, 9, 4, STONE_LO)
    p.ellipse(CX, FOOT - 3, 9, 4, STONE)
    p.ellipse(CX, FOOT - 4, 6, 2.5, STONE_HI)
    p.rect(CX - 2, 24, CX + 1, FOOT - 4, IRON)
    p.rect(CX - 2, 24, CX - 2, FOOT - 4, IRON_HI)
    p.rect(CX - 4, 46, CX + 3, 47, IRON_LO)
    p.rect(CX - 7, 22, CX + 6, 23, IRON_HI)                                  # the lantern
    glass = c("ffdf8a") if lit else c("2c3a4a")
    for y in range(9, 22):
        half = 4 + (21 - y) // 5
        p.rect(CX - half, y, CX + half - 1, y, glass)
        for x in (CX - half, CX - 1, CX + half - 1):
            p.dot(x, y, IRON)
    if lit:
        p.ellipse(CX - 0.5, 16, 3, 4.5, c("fffbe0"))
    else:
        p.rect(CX - 1, 17, CX, 21, c("e8dcc0"))
        p.rect(CX - 5, 11, CX - 4, 14, c("5a708a"))
    for i in range(5):
        p.rect(CX - 8 + i * 2, 8 - i, CX + 7 - i * 2, 8 - i, IRON if i % 2 else IRON_HI)
    p.rect(CX - 1, 2, CX, 3, BRASS_HI)
    p.ellipse(CX, 34, 8, 8, BRASS_LO)                                        # the plaque
    p.ellipse(CX - 0.4, 33.6, 7.2, 7.2, BRASS)
    p.ellipse(CX, 34, 6.4, 6.4, c("2a2438"))
    emblem(p, k, CX - 5, 29, True)
    return p.done()


def sundial(lit):
    """An upright dial on a step: the four hours round its face, each with its number in notches underneath."""
    p = Pic()
    plinth(p, 24, 6, FOOT - 5, 4)
    p.rect(9, 12, 54, 48, lambda x, y: scale(STONE, 0.95 + (h32(x // 5, y // 4, 9) % 5) * 0.03))
    p.rect(9, 10, 54, 13, STONE_HI)
    p.rect(12, 7, 51, 9, STONE)
    p.rect(20, 4, 43, 6, STONE_HI)
    p.rect(52, 14, 54, 48, STONE_LO)
    p.rect(9, 14, 10, 48, STONE_HI)
    p.rect(12, 15, 51, 46, STONE_LO)
    p.rect(13, 16, 51, 46, c("3a3648"))
    for k, (x, y) in enumerate(((14, 21), (28, 17), (41, 21), (28, 33))):
        on = k < lit
        emblem(p, k, x, y, on)
        for i in range(k + 1):
            p.rect(x + 4 - k + i * 2, y + 10, x + 4 - k + i * 2, y + 11, BRASS_HI if on else STONE_HI)
    for i in range(26):
        x = 9 + h32(i, 5) % 46
        p.dot(x, 47 + h32(i, 6) % 3, c("5a7a3a") if i % 3 else c("7a9a4a"))
    return p.done()


def props():
    sheet = Image.new("RGBA", (S * 9, S * 3), (0, 0, 0, 0))
    rows = [[winch(None)] + [winch(i) for i in range(8)],
            [lamp(k, False) for k in range(4)] + [lamp(k, True) for k in range(4)],
            [sundial(n) for n in range(5)]]
    for j, row in enumerate(rows):
        for i, img in enumerate(row):
            sheet.paste(img, (i * S, j * S))
    return sheet


# ------------------------------------------------------------------ the gate it lifts
def winch_gate():
    beyond, hurdle, arch = (Image.new("RGBA", (ga.W, ga.H), (0, 0, 0, 0)) for _ in range(3))
    view = ga.Flat()
    ga.vista(view, "wood")
    ga.slant(view.img, beyond, ga.DEPTH)
    ga.slant(ga.shut("wood", chained=False).img, hurdle, ga.DEPTH // 2 + 1)
    ga.front(arch, *ga.frame("wood", True))
    sheet = Image.new("RGBA", (ga.W * 3, ga.H), (0, 0, 0, 0))
    for i, img in enumerate((beyond, hurdle, ms.outline(arch))):
        sheet.paste(img, (i * ga.W, 0))
    return sheet


if __name__ == "__main__":
    a, b = props(), winch_gate()
    a.save(os.path.join(OUT, "quest_props.png"))
    b.save(os.path.join(OUT, "winch_gate.png"))
    if len(sys.argv) > 1:
        page = Image.new("RGBA", (a.width, a.height + b.height), c("2b412a") + (255,))
        page.alpha_composite(a, (0, 0))
        page.alpha_composite(b, (0, a.height))
        page.resize((page.width * 3, page.height * 3), Image.NEAREST).save(sys.argv[1])
