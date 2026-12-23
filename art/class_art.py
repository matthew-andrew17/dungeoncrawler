#!/usr/bin/env python3
"""Class logos: one 48x48 pixel badge per base class and subclass (game/data/classes). Runs alone (needs Pillow only):

    python3 art/class_art.py               # from the repo root
    python3 art/class_art.py preview.png   # also a 4x sheet, one row per base class, to look at

Writes game/assets/classes/logos.png (a grid sheet, ids sorted) and game/assets/classes/class_art_meta.gd
(ClassArtMeta: SIZE and RECTS, id -> Rect2i). Draw them in the game with ClassLogo.

One family, read in this order:
  plate    the badge's shape is the BASE class: Fighter shield, Mage gem, Hunter target, Bard plectrum, Rogue
           diamond, Monk octagon. A subclass keeps its base's plate, so you can tell where it came from.
  symbol   one bold object, no two alike, readable as a silhouette. It may poke out over the rim.
  colour   the plate and rim take the class's `accent` from its .tres.
  star     a gold star on the lower rim: promoted. Base classes have none.
A new class needs an entry in LOGOS: test_class_logos fails until it has one.
"""
from __future__ import annotations

import os
import re
import sys

from PIL import Image, ImageDraw

from item_art import Canvas, arc_pts, mixc

N = 48
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DATA = os.path.join(ROOT, "game", "data", "classes")
OUT = os.path.join(ROOT, "game", "assets", "classes")
COLS = 6

INK = (13, 12, 24, 255)
CREAM, STEEL, STEEL_D = "f3ecdc", "d5dce8", "8b95a8"
GOLD, GOLD_D = "f2c14a", "b07a22"
WOOD, WOOD_D = "a87042", "6e4528"
RED, BLOOD = "e04a3f", "a81f2c"
DARK = "2a2638"


def flip(pts):
    """The other half of a shape that is the same on both sides (the canvas is 48 wide: x <-> 47 - x)."""
    return [(N - 1 - x, y) for x, y in reversed(pts)]


def both(pts):
    return list(pts) + flip(pts)


# --- plates (the base class) ----------------------------------------------------------------------
# Left half, top to bottom.
PLATES = {
    "fighter": [(23, 3), (18, 5), (11, 6), (5, 5), (4, 7), (4, 23), (6, 30), (10, 36), (16, 41), (23, 45)],
    "pyromancer": [(23, 1), (4, 12), (4, 35), (23, 46)],
    "bard": [(23, 3), (14, 3), (7, 5), (3, 9), (2, 14), (4, 21), (8, 29), (14, 37), (19, 43), (23, 45)],
    "rogue": [(23, 0), (0, 23), (0, 24), (23, 47)],
    "monk": [(23, 2), (14, 2), (2, 14), (2, 33), (14, 45), (23, 45)],
}


def plate_mask(base, inset=0):
    m = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(m)
    if base == "hunter":
        d.ellipse([2, 2, N - 3, N - 3], fill=255)
    else:
        d.polygon(both(PLATES[base]), fill=255)
    for _ in range(inset):
        src, out = m.load(), Image.new("L", (N, N), 0)
        o = out.load()
        for y in range(1, N - 1):
            for x in range(1, N - 1):
                if src[x, y] and src[x - 1, y] and src[x + 1, y] and src[x, y - 1] and src[x, y + 1]:
                    o[x, y] = 255
        m = out
    return m


def paint_plate(base, accent):
    """Ink edge, a bright rim lit from the top left, a dark groove, then a deep field with a lighter upper half."""
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    rings = [plate_mask(base, i).load() for i in (0, 1, 3, 4)]
    white, night = (255, 252, 240, 255), (16, 14, 34, 255)
    for y in range(N):
        for x in range(N):
            if not rings[0][x, y]:
                continue
            if not rings[1][x, y]:
                px[x, y] = INK
            elif not rings[2][x, y]:
                lit = x + y < N - 6
                px[x, y] = mixc(accent, white, 0.35) if lit else (mixc(accent, night, 0.12) if x + y < N + 14 else mixc(accent, night, 0.4))
            elif not rings[3][x, y]:
                px[x, y] = mixc(accent, night, 0.86)
            else:
                # Two flat tones split on a slant: a badge, not a gradient.
                px[x, y] = mixc(accent, night, 0.62 if x + y * 2 < 66 else 0.72)
    return img


# --- symbols --------------------------------------------------------------------------------------
def fighter(c):
    # A longsword, point up, in front of the shield.
    c.poly(both([(23, 0), (20, 5), (20, 28)]), STEEL)
    c.line((23, 5), (23, 27), STEEL_D)
    c.line((24, 5), (24, 27), "ffffff")
    c.poly(both([(23, 28), (12, 28), (10, 26), (10, 31), (13, 32), (23, 32)]), GOLD)
    c.rect(21, 33, 26, 38, WOOD_D)
    c.hline(21, 26, 35, WOOD)
    c.ell(20, 38, 27, 43, GOLD)


def berserker(c):
    # A heart run through and still beating.
    c.poly(both([(23, 16), (19, 11), (14, 11), (10, 15), (10, 21), (13, 27), (23, 37)]), RED)
    c.poly([(25, 14), (21, 20), (26, 23), (21, 29), (24, 36), (24, 29), (30, 23), (25, 20), (28, 14)], BLOOD, bevel=False)
    c.line((14, 15), (13, 19), "ffb3a5", 2)
    # The sword through it, from the upper right.
    c.stick((29, 17), (38, 7), 4, 4, STEEL)
    c.stick((33, 5), (41, 12), 3, 3, GOLD)
    c.stick((39, 6), (43, 2), 3, 3, WOOD)
    c.poly([(17, 27), (20, 31), (9, 38)], STEEL)


def gladiator(c):
    # A crested helmet, face on.
    c.poly(both([(23, 2), (17, 4), (12, 9), (9, 16), (14, 14), (23, 11)]), RED)
    for x in (15, 19, 28, 32):
        c.line((x, 5), (x, 12), BLOOD)
    c.poly(both([(23, 10), (16, 12), (12, 17), (11, 26), (13, 35), (19, 39), (21, 38), (21, 29), (23, 28)]), GOLD)
    c.poly([(14, 22), (21, 24), (21, 27), (15, 26)], DARK, bevel=False)
    c.poly([(33, 22), (26, 24), (26, 27), (32, 26)], DARK, bevel=False)
    c.rect(22, 28, 25, 39, DARK, bevel=False)
    c.line((23, 12), (23, 24), "fff0b0", 2)
    c.line((12, 19), (35, 19), GOLD_D)


def duelist(c):
    # Two rapiers crossed.
    for m in (False, True):
        f = (lambda p: (N - 1 - p[0], p[1])) if m else (lambda p: p)
        c.stick(f((37, 6)), f((15, 31)), 2.4, 3.6, STEEL)
        c.stick(f((9, 28)), f((18, 35)), 3, 3, GOLD)
        c.ringshape(*f((13, 33)), 5, 3, GOLD)
        c.stick(f((14, 33)), f((9, 39)), 3.4, 3.4, "4a6fae")


def mage(c):
    # A four-pointed spark with two missiles circling it: magic with no element.
    c.curve(arc_pts(23.5, 24, 15, 6, 0, 360, 40), 2, "8f7be0", bevel=False)
    c.poly(both([(23, 6), (20, 19), (8, 23), (8, 24), (20, 28), (23, 41)]), CREAM)
    c.poly(both([(23, 17), (17, 23), (17, 24), (23, 30)]), "b89dff")
    c.rect(22, 22, 25, 25, "ffffff", bevel=False)
    c.ell(33, 12, 38, 17, "b89dff")
    c.ell(9, 31, 14, 36, "b89dff")


def pyromancer(c):
    c.poly([(25, 3), (28, 9), (34, 15), (33, 10), (38, 18), (38, 28), (34, 36), (27, 40), (20, 40), (13, 36), (10, 29), (10, 22),
            (14, 15), (15, 20), (19, 14)], "f0532a")
    c.poly([(25, 14), (28, 20), (32, 25), (32, 31), (28, 37), (20, 37), (16, 32), (16, 26), (20, 24), (22, 19)], "ffa22e")
    c.poly([(24, 24), (28, 30), (27, 36), (21, 36), (20, 31)], "fff0a8")


def geomancer(c):
    # Three spikes breaking the floor.
    lit, side, deep = "dcd8cf", "8e8a92", "5a4a34"
    for pts, dark in (([(11, 16), (7, 27), (9, 37), (19, 37), (17, 24)], [(11, 16), (13, 28), (13, 37), (19, 37), (17, 24)]),
                      ([(37, 14), (30, 25), (29, 37), (39, 37), (41, 26)], [(37, 14), (36, 27), (35, 37), (39, 37), (41, 26)]),
                      ([(23, 3), (16, 17), (16, 37), (32, 37), (31, 16)], [(23, 3), (25, 20), (24, 37), (32, 37), (31, 16)])):
        c.poly(pts, lit)
        c.poly(dark, side, bevel=False)
    c.line((20, 17), (19, 27), side)
    c.poly([(5, 33), (12, 36), (17, 32), (23, 35), (30, 32), (36, 36), (42, 33), (38, 40), (9, 40)], deep)


def necromancer(c):
    # A skull with something still switched on behind the eyes.
    c.poly(both([(23, 4), (16, 5), (11, 9), (9, 15), (10, 22), (14, 26), (15, 30), (23, 31)]), CREAM)
    c.rect(16, 30, 31, 36, CREAM)
    for x in (19, 23, 24, 28):
        c.vline(x, 31, 36, "6b5d78")
    for x in (13, 26):
        c.ell(x, 15, x + 8, 23, DARK, bevel=False)
        c.ell(x + 2, 17, x + 6, 21, "8dff9a", bevel=False)
    c.poly(both([(23, 23), (21, 27), (23, 27)]), DARK, bevel=False)


def hunter(c):
    # A strung bow with the arrow leaving the plate.
    c.curve(arc_pts(17, 24, 15, 18, -82, 82, 26), 4, WOOD)
    c.rect(30, 20, 34, 28, "e8d9b0")
    c.line((19, 6), (12, 24), CREAM, over=True)
    c.line((12, 24), (19, 42), CREAM, over=True)
    c.stick((11, 24), (39, 24), 2.4, 2.4, CREAM)
    c.poly([(47, 24), (38, 18), (40, 24), (38, 30)], STEEL)
    c.poly([(7, 19), (13, 19), (17, 24), (13, 29), (7, 29), (11, 24)], RED)


def sniper(c):
    # Crosshairs, and an eye that isn't blinking.
    c.ringshape(23.5, 23.5, 15.5, 12.5, CREAM)
    for a, b in (((22, 3), (25, 14)), ((22, 33), (25, 44)), ((3, 22), (14, 25)), ((33, 22), (44, 25))):
        c.rect(*a, *b, CREAM)
    c.poly(both([(23, 17), (18, 18), (13, 23), (13, 24), (18, 29), (23, 30)]), "ffffff")
    c.ell(19, 19, 28, 28, "e0b52e")
    c.ell(21, 21, 26, 26, DARK, bevel=False)
    c.rect(22, 21, 23, 22, "ffffff", bevel=False)


def beastmaster(c):
    # The Trash Panda, promoted.
    fur, light, dark = "8f929e", "eceae4", "34323f"
    c.poly([(8, 7), (17, 11), (10, 20)], fur)
    c.poly([(39, 7), (30, 11), (37, 20)], fur)
    c.poly([(11, 10), (15, 12), (12, 16)], dark, bevel=False)
    c.poly([(36, 10), (32, 12), (35, 16)], dark, bevel=False)
    c.poly(both([(23, 10), (15, 11), (9, 18), (6, 26), (12, 31), (18, 37), (23, 39)]), fur)
    c.poly(both([(23, 15), (17, 14), (10, 19), (12, 22), (23, 21)]), light, bevel=False)
    c.poly(both([(23, 21), (17, 19), (10, 22), (9, 27), (14, 29), (20, 27), (23, 23)]), dark, bevel=False)
    c.poly(both([(23, 26), (20, 28), (17, 32), (23, 37)]), light, bevel=False)
    for x in (15, 30):
        c.rect(x, 22, x + 2, 25, "ffd75a", bevel=False)
        c.px(x + 1, 24, dark)
    c.poly(both([(23, 30), (21, 30), (21, 32), (23, 34)]), dark, bevel=False)
    c.line((23, 11), (23, 20), dark, 2)


def poacher(c):
    # A sprung jaw trap with venom on its teeth.
    c.curve(arc_pts(23.5, 26, 16, 15, 180, 360, 24), 4, STEEL_D)
    c.curve(arc_pts(23.5, 26, 16, 11, 0, 180, 24), 4, STEEL_D)
    for x, y in ((12, 17), (18, 13), (26, 13), (32, 17)):
        c.poly([(x - 1, y - 1), (x + 5, y - 1), (x + 2, y + 9)], CREAM)
    for x, y in ((13, 34), (20, 37), (27, 34)):
        c.poly([(x - 1, y), (x + 5, y), (x + 2, y - 9)], CREAM)
    c.ell(4, 22, 11, 29, STEEL)
    c.ell(36, 22, 43, 29, STEEL)
    c.poly(both([(23, 18), (19, 26), (20, 30), (23, 31)]), "8fe03a")
    c.line((21, 25), (21, 27), "e6ffb0")


def bard(c):
    # The lute, held up like a trophy.
    c.stick((22, 26), (35, 9), 4.5, 4, WOOD_D)
    c.stick((33, 12), (40, 7), 5, 5, WOOD_D)
    for p in ((34, 5), (38, 12), (31, 8), (41, 4)):
        c.rect(p[0], p[1], p[0] + 2, p[1] + 2, GOLD)
    c.ell(8, 17, 29, 37, "d98d45")
    c.ell(13, 14, 29, 30, "d98d45")
    c.ell(15, 19, 25, 29, "e9a55e", bevel=False)
    c.ell(16, 21, 23, 28, DARK, bevel=False)
    c.line((13, 33), (34, 8), CREAM)
    c.line((15, 35), (36, 10), CREAM)
    c.stick((10, 29), (17, 35), 2.6, 2.6, WOOD_D)


def warcaller(c):
    # A war drum with the sticks crossed over it.
    c.stick((8, 6), (29, 20), 3, 3, WOOD)
    c.stick((39, 6), (18, 20), 3, 3, WOOD)
    c.ell(4, 3, 11, 10, CREAM)
    c.ell(36, 3, 43, 10, CREAM)
    c.poly(both([(23, 21), (10, 21), (13, 38), (23, 40)]), "c94a3c")
    for a, b in (((11, 23), (18, 38)), ((18, 38), (23, 24)), ((24, 24), (29, 38)), ((29, 38), (36, 23))):
        c.line(a, b, "ffe2a0")
    c.ell(9, 15, 38, 26, GOLD)
    c.ell(12, 17, 35, 24, CREAM)


def lorekeeper(c):
    # An open book with the good bit marked.
    c.poly(both([(23, 14), (15, 10), (7, 11), (7, 33), (15, 32), (23, 36)]), "7a3f2c")
    c.poly(both([(23, 14), (16, 9), (9, 10), (9, 30), (16, 29), (23, 33)]), CREAM)
    c.line((23, 14), (23, 33), "a08a68")
    c.line((24, 14), (24, 33), "a08a68")
    for y in (15, 19, 23):
        c.line((12, y - 1), (19, y + 1), "a08a68")
        c.line((35, y - 1), (28, y + 1), "a08a68")
    c.poly([(29, 9), (33, 9), (33, 24), (31, 21), (29, 24)], RED)


def dissident(c):
    # The banned song: a note, struck out.
    c.ringshape(23.5, 21, 16, 12.5, RED)
    c.ell(14, 24, 22, 31, CREAM)
    c.ell(25, 22, 33, 29, CREAM)
    c.rect(20, 10, 22, 27, CREAM)
    c.rect(31, 8, 33, 25, CREAM)
    c.poly([(20, 10), (33, 7), (33, 12), (20, 15)], CREAM)
    c.stick((12, 10), (35, 33), 4, 4, RED)


def rogue(c):
    # A dagger, point down, longer than its plate.
    c.poly(both([(23, 45), (19, 37), (18, 19)]), STEEL)
    c.line((23, 20), (23, 41), STEEL_D)
    c.line((24, 20), (24, 41), "ffffff")
    c.poly(both([(23, 15), (13, 15), (11, 18), (14, 20), (23, 20)]), GOLD)
    c.rect(21, 7, 26, 15, "2f6b55")
    c.hline(21, 26, 9, "79d9b0")
    c.hline(21, 26, 12, "79d9b0")
    c.ell(20, 2, 27, 8, GOLD)


def shadow(c):
    # A hood with nobody in it.
    c.poly(both([(23, 5), (17, 10), (12, 18), (9, 30), (12, 36), (23, 38)]), "4f7f73")
    c.poly(both([(23, 12), (18, 17), (15, 25), (17, 32), (23, 35)]), "0c1016", bevel=False)
    c.poly([(17, 23), (22, 25), (21, 27), (18, 26)], "b6ffe4", bevel=False)
    c.poly([(30, 23), (25, 25), (26, 27), (29, 26)], "b6ffe4", bevel=False)
    c.line((23, 6), (23, 11), "8fc4b5", 2)


def acrobat(c):
    # A shoe that has stopped touching the ground.
    c.poly([(20, 14), (28, 14), (28, 22), (37, 25), (39, 30), (38, 32), (18, 32)], "f0f5ef")
    c.rect(17, 31, 39, 34, "2f8f63")
    c.rect(19, 12, 29, 15, "2f8f63")
    c.line((26, 21), (30, 19), "2f8f63")
    c.line((29, 23), (33, 21), "2f8f63")
    for i, (x, y, w) in enumerate(((5, 11, 17), (8, 17, 13), (11, 23, 9))):
        c.poly([(x, y), (x + w, y + 4), (x + w, y + 9), (x + 5, y + 6)], ("a5f7cf", "8be8bb", "71d8a6")[i])


def cutpurse(c):
    # Someone else's purse, slit.
    c.poly(both([(23, 17), (18, 17), (12, 24), (10, 32), (14, 38), (23, 39)]), "9b6233")
    c.poly(both([(23, 8), (15, 9), (18, 15), (23, 16)]), "b97b45")
    c.rect(17, 15, 30, 18, RED)
    c.poly([(17, 24), (29, 32), (27, 34), (16, 27)], DARK, bevel=False)
    for x, y in ((25, 30), (31, 35), (20, 27)):
        c.ell(x - 3, y - 3, x + 4, y + 4, GOLD)
        c.rect(x, y - 1, x + 1, y + 2, GOLD_D, bevel=False)


def monk(c):
    # A wrapped fist, coming at you, thumb across the front.
    skin, crease = "e2a878", "8f5534"
    c.poly([(16, 30), (32, 30), (34, 41), (14, 41)], CREAM)
    for y in (34, 38):
        c.line((14, y + 1), (34, y - 2), "a8977a")
    c.poly([(8, 13), (12, 9), (35, 9), (39, 13), (39, 27), (34, 33), (13, 33), (8, 27)], skin)
    for x in (16, 23, 31):
        c.line((x, 10), (x, 22), crease)
    # The tape over the knuckles.
    c.rect(8, 13, 39, 18, CREAM)
    for x in (16, 23, 31):
        c.line((x, 13), (x, 18), "a8977a")
    c.poly([(8, 22), (26, 21), (30, 24), (28, 29), (13, 30), (8, 27)], "f0bd90")
    c.line((13, 30), (28, 29), crease)
    c.line((29, 28), (31, 24), crease)
    c.rect(24, 23, 27, 25, "ffe0c4", bevel=False)


def iron_body(c):
    # An anvil. It has been hit before, and it's the hammer that cracked.
    c.poly([(4, 13), (12, 12), (40, 12), (40, 19), (33, 21), (29, 26), (30, 31), (36, 34), (36, 39), (12, 39), (12, 34), (18, 31),
            (19, 26), (15, 21), (8, 18)], "aeb6c4")
    c.line((13, 14), (38, 14), "ffffff")
    c.rect(33, 13, 35, 15, DARK, bevel=False)
    c.poly([(9, 3), (23, 3), (23, 10), (9, 10)], STEEL_D)
    c.poly([(26, 2), (33, 4), (32, 10), (26, 10), (28, 6)], STEEL_D)
    for x, y in ((24, 1), (36, 5), (36, 9), (6, 7)):
        c.dot(x, y, "ffd86a")


def pressure_point(c):
    # An open hand with the points marked on it.
    skin = "dbeef5"
    c.poly([(14, 25), (33, 24), (33, 34), (29, 40), (19, 40), (14, 34)], skin)
    for x, y0 in ((14, 13), (19, 8), (24, 7), (29, 11)):
        c.rect(x, y0, x + 4, 27, skin)
    c.rect(15, 26, 32, 33, skin, bevel=False)
    c.poly([(33, 31), (39, 22), (42, 24), (37, 34), (30, 38)], skin)
    for x, y in ((16, 17), (21, 12), (26, 11), (31, 15), (38, 26)):
        c.rect(x - 1, y - 1, x + 1, y + 1, RED, bevel=False)
    c.ringshape(23.5, 31.5, 6, 4, RED, bevel=False)
    c.rect(22, 30, 25, 33, RED, bevel=False)


def drunken_master(c):
    # The gourd, tipped, not empty yet.
    c.ell(9, 21, 29, 40, "d9803a")
    c.ell(20, 11, 34, 25, "d9803a")
    c.ell(20, 19, 27, 26, "d9803a", bevel=False)
    c.line((19, 18), (29, 27), RED, 3)
    c.stick((31, 14), (35, 9), 5, 5, WOOD_D)
    c.ell(13, 25, 17, 30, "ffd3a0", bevel=False)
    c.poly([(37, 9), (42, 16), (42, 20), (39, 22), (36, 20), (36, 15)], "8fdcff")
    c.ell(9, 9, 14, 14, "8fdcff")
    c.ell(15, 5, 18, 8, "8fdcff")


LOGOS = {
    "fighter": fighter, "berserker": berserker, "gladiator": gladiator, "duelist": duelist,
    "pyromancer": mage, "pyromancer_fire": pyromancer, "geomancer": geomancer, "necromancer": necromancer,
    "hunter": hunter, "sniper": sniper, "beastmaster": beastmaster, "poacher": poacher,
    "bard": bard, "warcaller": warcaller, "lorekeeper": lorekeeper, "dissident": dissident,
    "rogue": rogue, "shadow": shadow, "acrobat": acrobat, "cutpurse": cutpurse,
    "monk": monk, "iron_body": iron_body, "pressure_point": pressure_point, "drunken_master": drunken_master,
}


def star(img):
    """The promotion star, on the plate's lower rim."""
    c = Canvas(N)
    c.poly(both([(23, 36), (21, 40), (17, 40), (20, 43), (19, 47), (23, 45)]), GOLD)
    img.alpha_composite(c.finish())


def read_classes():
    """id -> (base id, accent) for every class but the unclassed contestant."""
    out = {}
    for fn in sorted(os.listdir(DATA)):
        if not fn.endswith(".tres"):
            continue
        with open(os.path.join(DATA, fn), encoding="utf-8") as f:
            text = f.read()
        cid = re.search(r'^id = &"([^"]+)"', text, re.M).group(1)
        base = re.search(r'^promotes_from = &"([^"]+)"', text, re.M)
        rgb = [float(v) for v in re.search(r"^accent = Color\(([^)]*)\)", text, re.M).group(1).split(",")[:3]]
        if cid != "contestant":
            out[cid] = (base.group(1) if base else cid, tuple(round(v * 255) for v in rgb) + (255,))
    return out


def logo(cid, base, accent):
    img = paint_plate(base, accent)
    c = Canvas(N)
    LOGOS[cid](c)
    img.alpha_composite(c.finish())
    if base != cid:
        star(img)
    return img


def build(preview=None):
    classes = read_classes()
    missing = [i for i in classes if i not in LOGOS]
    if missing:
        raise SystemExit("no logo painted for: " + ", ".join(missing))
    order = sorted(classes)
    sheet = Image.new("RGBA", (COLS * N, (len(order) + COLS - 1) // COLS * N), (0, 0, 0, 0))
    lines = [
        "class_name ClassArtMeta",
        "## GENERATED by art/class_art.py: do not edit by hand. Class logos (one per base class and subclass): the",
        "## sheet, the logo size and each id's rect in it.",
        "",
        'const PATH := "res://assets/classes/logos.png"',
        "const SIZE := %d" % N,
        "const RECTS := {",
    ]
    painted = {}
    for n, cid in enumerate(order):
        painted[cid] = logo(cid, *classes[cid])
        x, y = n % COLS * N, n // COLS * N
        sheet.alpha_composite(painted[cid], (x, y))
        lines.append('\t&"%s": Rect2i(%d, %d, %d, %d),' % (cid, x, y, N, N))
    lines.append("}")
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "logos.png"))
    with open(os.path.join(OUT, "class_art_meta.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("ok: %d class logos" % len(order))
    if preview:
        rows = [k for k in LOGOS if classes[k][0] == k]
        board = Image.new("RGBA", (4 * (N + 6), len(rows) * (N + 6)), (22, 26, 44, 255))
        for r, base in enumerate(rows):
            for k, cid in enumerate([i for i in LOGOS if classes[i][0] == base]):
                board.alpha_composite(painted[cid], (k * (N + 6) + 3, r * (N + 6) + 3))
        board.resize((board.width * 4, board.height * 4), Image.NEAREST).save(preview)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else None)
