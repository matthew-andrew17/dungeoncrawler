#!/usr/bin/env python3
"""Item icons (ITEM_PLAN I1): one hand-built 32x32 pixel icon per item base (game/data/items/bases) and one
bespoke icon per Celebrity unique (game/data/items/uniques); the biome weapons, and what they look like in the hand
(held.png), are painted in biome_weapon_art.py. Runs alone (needs Pillow only):

    python3 art/item_art.py          # from the repo root; add out.png for a look at the biome weapons

Writes game/assets/items/icons.png (a grid sheet, 8 icons per row, ids sorted: bases first, then uniques)
and game/assets/items/item_art_meta.gd (ItemArtMeta: SIZE and RECTS, id -> Rect2i).

Look: a hard 1px dark outline (the neighbour's colour, darkened), light from the top left. Every filled
shape gets an automatic bevel: highlight on its top/left edge, two shadow tones on its bottom/right edge,
so each is 4-toned without hand shading. Fine details (stripes, glints) are painted on top with px/line.
A new base or unique needs an entry in ICONS below: the unit test fails until it has one.
"""
from __future__ import annotations

import math
import os
import re
import sys

from PIL import Image, ImageDraw

S = 32
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DATA = os.path.join(ROOT, "game", "data", "items")
OUT = os.path.join(ROOT, "game", "assets", "items")
COLS = 8


def hexc(s):
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


def mixc(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3)) + (255,)


def col(c):
    return hexc(c) if isinstance(c, str) else c


def tones(c):
    c = col(c)
    return {
        "hi": mixc(c, (255, 250, 235, 255), 0.42),
        "base": c,
        "sh": mixc(c, (30, 24, 60, 255), 0.30),
        "lo": mixc(c, (20, 14, 44, 255), 0.52),
    }


class Canvas:
    """A square pixel canvas (class_art.py paints on a bigger one)."""

    def __init__(self, size=S):
        self.s = size
        self.img = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    # -- masks ----------------------------------------------------------------------------------
    def _mask(self, fn):
        m = Image.new("L", (self.s, self.s), 0)
        fn(ImageDraw.Draw(m))
        return m.load(), m

    def fill(self, fn, c, bevel=True):
        px, _ = self._mask(fn)
        t = tones(c)
        out = self.img.load()

        def on(x, y):
            return 0 <= x < self.s and 0 <= y < self.s and px[x, y] > 0

        for y in range(self.s):
            for x in range(self.s):
                if not on(x, y):
                    continue
                if not bevel:
                    out[x, y] = t["base"]
                    continue
                if not on(x + 1, y) or not on(x, y + 1):
                    out[x, y] = t["lo"]
                elif not on(x - 1, y) or not on(x, y - 1):
                    out[x, y] = t["hi"]
                elif not on(x + 1, y + 1) or not on(x + 2, y) or not on(x, y + 2):
                    out[x, y] = t["sh"]
                else:
                    out[x, y] = t["base"]

    def poly(self, pts, c, bevel=True):
        self.fill(lambda d: d.polygon([tuple(p) for p in pts], fill=255), c, bevel)

    def rect(self, x0, y0, x1, y1, c, bevel=True):
        self.fill(lambda d: d.rectangle([x0, y0, x1, y1], fill=255), c, bevel)

    def ell(self, x0, y0, x1, y1, c, bevel=True):
        self.fill(lambda d: d.ellipse([x0, y0, x1, y1], fill=255), c, bevel)

    def ringshape(self, cx, cy, ro, ri, c, bevel=True):
        def f(d):
            d.ellipse([cx - ro, cy - ro, cx + ro, cy + ro], fill=255)
            d.ellipse([cx - ri, cy - ri, cx + ri, cy + ri], fill=0)
        self.fill(f, c, bevel)

    def stick(self, p0, p1, w0, w1, c, bevel=True):
        dx, dy = p1[0] - p0[0], p1[1] - p0[1]
        n = math.hypot(dx, dy) or 1
        nx, ny = -dy / n, dx / n
        pts = [(p0[0] + nx * w0 / 2, p0[1] + ny * w0 / 2), (p1[0] + nx * w1 / 2, p1[1] + ny * w1 / 2),
               (p1[0] - nx * w1 / 2, p1[1] - ny * w1 / 2), (p0[0] - nx * w0 / 2, p0[1] - ny * w0 / 2)]
        self.poly(pts, c, bevel)

    def curve(self, pts, w, c, bevel=True):
        self.fill(lambda d: d.line([tuple(p) for p in pts], fill=255, width=w, joint="curve"), c, bevel)

    # -- raw detail -----------------------------------------------------------------------------
    def px(self, x, y, c):
        if 0 <= x < self.s and 0 <= y < self.s and self.img.getpixel((int(x), int(y)))[3] > 0:
            self.img.putpixel((int(x), int(y)), col(c))

    def dot(self, x, y, c):
        """Paint even on transparent pixels."""
        if 0 <= x < self.s and 0 <= y < self.s:
            self.img.putpixel((int(x), int(y)), col(c))

    def line(self, p0, p1, c, w=1, over=False):
        m = Image.new("L", (self.s, self.s), 0)
        ImageDraw.Draw(m).line([tuple(p0), tuple(p1)], fill=255, width=w)
        mp, cc = m.load(), col(c)
        for y in range(self.s):
            for x in range(self.s):
                if mp[x, y] and (over or self.img.getpixel((x, y))[3] > 0):
                    self.img.putpixel((x, y), cc)

    def hline(self, x0, x1, y, c):
        for x in range(x0, x1 + 1):
            self.px(x, y, c)

    def vline(self, x, y0, y1, c):
        for y in range(y0, y1 + 1):
            self.px(x, y, c)

    def pts(self, lst, c):
        for x, y in lst:
            self.px(x, y, c)

    def sparkle(self, x, y, c="ffffff"):
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            self.dot(x + dx, y + dy, c)

    # -- finish ---------------------------------------------------------------------------------
    def finish(self):
        src = self.img
        out = src.copy()
        sp, op = src.load(), out.load()
        for y in range(self.s):
            for x in range(self.s):
                if sp[x, y][3] > 0:
                    continue
                best = None
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.s and 0 <= ny < self.s and sp[nx, ny][3] > 0:
                        best = sp[nx, ny]
                        break
                if best:
                    op[x, y] = mixc(best, (14, 10, 24, 255), 0.78)
        return out


def unit(p0, p1):
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    n = math.hypot(dx, dy) or 1
    return dx / n, dy / n


def along(p0, p1, t):
    return (p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t)


def across(p, d, half):
    nx, ny = -d[1], d[0]
    return (p[0] + nx * half, p[1] + ny * half), (p[0] - nx * half, p[1] - ny * half)


def arc_pts(cx, cy, rx, ry, a0, a1, n=14):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


# --- palette ------------------------------------------------------------------------------------
STEEL, STEEL_D = "c9d1dc", "8d97a6"
IRON = "7b8493"
WOOD, WOOD_D, WOOD_L = "9a6a3c", "6b4426", "c08b52"
GOLD, GOLD_D = "ecbd3e", "b8851f"
LEATH = "7a4e2d"
WHITE = "f4f1ea"
BLACK = "2c2a33"
RED = "d6403a"
SKIN = "e8b890"


# --- weapons: swords ----------------------------------------------------------------------------
def sword(c, blade, grip, guard, pommel, bw=4.0, tip=(27, 4), base=(12, 19), gw=10.0, fuller=None):
    d = unit(base, tip)
    neck = along(base, tip, 0.86)
    c.stick(base, neck, bw + 1.5, bw + 0.5, blade)
    px_, py_ = across(neck, d, (bw + 0.5) / 2)
    c.poly([px_, py_, (tip[0] + d[0] * 2, tip[1] + d[1] * 2)], blade)
    if fuller:
        c.line(along(base, tip, 0.12), along(base, tip, 0.8), fuller)
    g0, g1 = across(base, d, gw / 2)
    c.stick(g0, g1, 3.0, 3.0, guard)
    g = (base[0] - d[0] * 1.5, base[1] - d[1] * 1.5)
    e = (base[0] - d[0] * 8, base[1] - d[1] * 8)
    c.stick(g, e, 3.2, 3.2, grip)
    c.ell(e[0] - 2, e[1] - 2, e[0] + 2, e[1] + 2, pommel)
    return d


def i_rusty_longsword(c):
    sword(c, "9a7f68", WOOD_D, "6e5646", "6e5646", bw=5.0, tip=(27, 4), base=(13, 18), gw=11, fuller="6e563f")
    for x, y in ((18, 12), (21, 9), (16, 15), (24, 7), (19, 11)):
        c.px(x, y, "c4682d")
    for x, y in ((17, 13), (22, 8), (20, 10)):
        c.px(x, y, "8a4a22")
    c.dot(25, 7, "b07a52")


def i_bootleg_katana(c):
    # A long, slightly curved blade, round guard, wrapped grip, a holographic sticker.
    blade = [(11, 20), (13, 22 - 2)]
    c.poly([(13, 19), (15, 21), (24, 11), (28, 3), (25, 5), (15, 14)][:0] or [(12, 20), (14, 21), (24, 12), (28, 3), (22, 8)], "e6ebf2")
    c.line((14, 19), (26, 6), "ffffff")
    c.line((13, 20), (22, 10), "aab4c2")
    c.ell(8, 18, 16, 26, GOLD_D)
    c.ell(10, 20, 14, 24, "3a2f2a")
    c.stick((10, 22), (3, 29), 3.4, 3.4, "2f2b3a")
    for t in (0.2, 0.45, 0.7):
        x, y = along((10, 22), (3, 29), t)
        c.px(round(x), round(y) - 1, "c23a4a")
        c.px(round(x) + 1, round(y), "c23a4a")
    c.ell(1, 27, 5, 31, GOLD_D)
    c.rect(20, 16, 24, 19, "ff8fd0")
    c.px(21, 17, "ffffff")
    c.px(23, 18, "7fe8ff")


def i_cheese_knife(c):
    d = (0.7071, -0.7071)
    # Wide perforated blade with a forked tip.
    c.poly([(11, 19), (13, 14), (22, 5), (28, 4), (27, 6), (25, 7), (26, 9), (28, 9), (27, 11), (21, 17), (15, 21)], "dfe5ec")
    c.line((13, 18), (24, 7), "ffffff")
    for x, y in ((17, 14), (20, 11), (15, 17), (22, 13), (19, 16)):
        c.dot(x, y, (30, 24, 40, 255)) if False else c.px(x, y, "6e7886")
    c.stick((12, 19), (6, 25), 3.6, 3.6, "f0b93a")
    c.stick((10, 17), (14, 21), 2.6, 2.6, STEEL_D)
    c.ell(2, 24, 7, 29, "c98a22")
    c.px(7, 23, "fff1a8")
    # a wedge of cheese beside it
    c.poly([(20, 25), (30, 22), (30, 29), (20, 29)], "f3c63a")
    c.ell(23, 25, 24, 26, "d49a1c")
    c.ell(27, 26, 28, 27, "d49a1c")
    c.px(26, 23, "fff0a0")


def i_sword_of_office(c):
    d = sword(c, "e4e9f0", "7a2230", GOLD, GOLD, bw=5.0, tip=(27, 4), base=(13, 18), gw=12, fuller=GOLD_D)
    c.ell(9, 22, 12, 25, "9b2c3c")
    c.px(9, 22, "fff1a8")
    # tassel
    c.stick((6, 26), (5, 30), 2.0, 3.0, "d6403a")
    c.px(6, 22, "ffe9a8")


# --- weapons: blunt -----------------------------------------------------------------------------
def i_claw_hammer(c):
    c.stick((8, 27), (21, 11), 3.4, 3.4, WOOD)
    c.line((9, 26), (20, 12), WOOD_L)
    c.poly([(15, 8), (19, 5), (28, 9), (26, 13), (22, 11), (18, 13)], "b9c2ce")
    c.poly([(15, 8), (11, 5), (9, 9), (12, 11), (17, 13)], "a3adba")
    c.px(20, 7, "ffffff")
    c.px(21, 8, "ffffff")
    c.rect(24, 9, 27, 12, "8d97a6")


def i_sledgehammer(c):
    c.stick((6, 28), (20, 12), 3.4, 3.4, WOOD)
    c.line((7, 27), (19, 13), WOOD_L)
    c.poly([(13, 11), (21, 3), (30, 12), (22, 20)], "9aa3b0")
    c.line((15, 11), (21, 5), "dfe5ec", 1)
    c.line((17, 9), (23, 15), "6d7684", 1) if False else None
    c.poly([(15, 13), (22, 6), (24, 8), (17, 15)], "bcc5d0")
    c.px(19, 7, "ffffff")
    c.stick((3, 29), (8, 24), 3.4, 3.4, "3d3a46")


def i_tire_iron(c):
    # Lug wrench: a long steel bar, a socket at the top, a flat chisel end below.
    c.stick((7, 27), (22, 10), 3.2, 3.2, "7e8794")
    c.line((8, 26), (21, 11), "c4ccd6")
    c.ringshape(24, 8, 5.5, 3, "8d97a6")
    c.px(21, 5, "ffffff")
    c.px(20, 6, "ffffff")
    c.poly([(3, 29), (5, 24), (9, 27)], "6a727e")
    c.px(5, 27, "a9b2be")


def i_folding_chair(c):
    iron = "8d97a6"
    # backrest rail, seat, X legs
    c.stick((9, 4), (9, 18), 3, 3, iron)
    c.rect(8, 5, 18, 8, "b9c2ce")
    c.rect(8, 15, 24, 18, "aab3bf")
    c.stick((10, 18), (24, 29), 2.6, 2.6, iron)
    c.stick((22, 18), (8, 29), 2.6, 2.6, iron)
    c.px(9, 6, "ffffff")
    c.px(10, 16, "ffffff")
    c.rect(6, 28, 10, 29, "3d3a46")
    c.rect(22, 28, 26, 29, "3d3a46")


def i_commemorative_plaque(c):
    c.rect(3, 6, 28, 26, "7a4a2c")
    c.line((5, 8), (26, 8), "b57a45")
    c.rect(6, 9, 25, 23, "e6bd48")
    c.rect(7, 10, 24, 22, "f2d26a", bevel=False)
    c.hline(10, 21, 13, "a87a1c")
    c.hline(9, 22, 16, "b8851f")
    c.hline(11, 20, 19, "b8851f")
    c.dot(5, 7, "ffe9a8")
    for x, y in ((5, 8), (26, 8), (5, 24), (26, 24)):
        c.px(x, y, "e8d9a8")


# --- weapons: staffs ----------------------------------------------------------------------------
def i_curtain_rod(c):
    c.stick((5, 27), (25, 7), 2.6, 2.6, "d9d4c0")
    c.line((6, 26), (24, 8), "ffffff")
    c.ell(24, 2, 30, 8, "c9a24a")
    c.px(25, 3, "fff3b8")
    c.ell(1, 25, 7, 31, "c9a24a")
    c.px(2, 26, "fff3b8")
    for t in (0.35, 0.6):
        x, y = along((5, 27), (25, 7), t)
        c.ringshape(round(x), round(y) + 1, 3.2, 1.2, "9aa0a8")


def i_mop_staff(c):
    c.stick((5, 28), (21, 12), 3, 3, "c9a76a")
    c.line((6, 27), (20, 13), "ead3a0")
    # mop head: a hub and drooping strings
    c.ell(19, 7, 26, 14, "b9b4a2")
    for i, x in enumerate(range(18, 29, 2)):
        c.stick((x, 12), (x + (i % 3) - 1, 17 + (i % 2) * 3), 2.4, 2.0, "e8e4d6" if i % 2 else "cfcab6")
    c.px(22, 9, "ffffff")


def i_selfie_stick(c):
    c.stick((5, 28), (20, 13), 3.2, 3.2, "3a3844")
    c.stick((12, 21), (18, 15), 2.0, 2.0, "8d97a6")
    c.line((6, 27), (19, 14), "6a6878")
    c.stick((3, 29), (8, 24), 4.2, 4.2, "7a4e2d")
    # phone in a clamp
    c.rect(17, 2, 27, 13, "2a2832")
    c.rect(18, 3, 26, 11, "2c6fc4")
    c.line((19, 4), (22, 4), "9fd4ff")
    c.px(20, 5, "9fd4ff")
    c.rect(15, 5, 17, 10, "8d97a6")
    c.rect(27, 5, 28, 10, "8d97a6")


# --- weapons: bows ------------------------------------------------------------------------------
def bow_frame(c, limb, w=3, grip=None, bulge=1.0, string="f2f2f2", arrow=True):
    pts = arc_pts(13, 16, 12 * bulge, 14, -70, 70, 14)
    pts = [(2 + x - 13 + 12, y) for x, y in pts]
    c.curve(pts, w, limb)
    top, bot = pts[0], pts[-1]
    c.line(top, bot, string)
    if grip:
        c.stick((pts[7][0] - 0.5, 12), (pts[7][0] - 0.5, 20), w + 1.5, w + 1.5, grip)
    if arrow:
        c.stick((10, 16), (29, 16), 1.6, 1.6, "d9c9a0")
        c.poly([(29, 16), (25, 13), (25, 19)], "dfe5ec")
        c.poly([(9, 16), (6, 13), (8, 16), (6, 19)], "d6403a")
    return pts


def i_hobby_bow(c):
    bow_frame(c, "a8743f", 3, "6b4426")
    c.line((6, 13), (6, 19), "e8d9a8")


def i_compound_bow(c):
    pts = bow_frame(c, "2f3a30", 3, "1f2420", 0.8)
    for p in (pts[0], pts[-1]):
        c.ell(round(p[0]) - 3, round(p[1]) - 3, round(p[0]) + 3, round(p[1]) + 3, "8d97a6")
        c.px(round(p[0]) - 1, round(p[1]) - 1, "ffffff")
    c.line(pts[0], (pts[7][0] + 5, 16), "cfd5dd")
    c.line(pts[-1], (pts[7][0] + 5, 16), "cfd5dd")
    c.rect(2, 22, 5, 24, "d6403a")


def i_warranty_void_bow(c):
    bow_frame(c, "8b6a3b", 3, "6b4426", 1.0)
    for y in (8, 17, 24):
        c.rect(3, y, 8, y + 2, "d9d6c8")
        c.hline(3, 8, y + 1, "b0ad9c")
    c.rect(11, 12, 19, 18, "e8c93a")
    c.hline(12, 18, 14, "b32d2d")
    c.hline(12, 17, 16, "b32d2d")


def i_repo_crossbow(c):
    # side-on crossbow: stock to the left, bow arms top and bottom at the right, a bolt loaded.
    c.stick((2, 17), (26, 17), 4, 3, "6b4426")
    c.rect(2, 15, 9, 20, "52331f")
    c.curve(arc_pts(23, 16, 6, 13, -80, 80, 12), 3, "3f3a46")
    c.line((24, 3), (24, 29), "e8e2d0")
    c.stick((9, 16), (29, 16), 1.8, 1.8, "d9c9a0")
    c.poly([(29, 16), (25, 14), (25, 18)], "dfe5ec")
    c.rect(13, 19, 17, 22, "8d97a6")
    c.rect(18, 8, 21, 12, "d6403a")
    c.px(19, 9, "ffb0a8")


# --- headgear -----------------------------------------------------------------------------------
def dome(c, cx, cy, rx, ry, color):
    c.fill(lambda d: d.pieslice([cx - rx, cy - ry, cx + rx, cy + ry], 180, 360, fill=255), color)


def i_hard_hat(c):
    dome(c, 16, 21, 12, 15, "f6c91f")
    c.rect(3, 21, 29, 25, "e0aa14")
    c.rect(4, 22, 28, 22, "ffe36a", bevel=False)
    c.rect(13, 6, 18, 20, "ffd83f")
    c.hline(14, 17, 7, "fff3a8")
    c.px(8, 13, "fff3a8")
    c.px(9, 12, "fff3a8")


def i_bike_helmet(c):
    dome(c, 16, 22, 13, 16, "e8559a")
    c.rect(4, 22, 28, 25, "c93c80")
    for x in (10, 16, 22):
        c.stick((x, 11), (x + (x - 16) * 0.3, 19), 3, 3, "3b1f35", bevel=False)
    c.line((8, 14), (11, 10), "ffc2e0")
    c.stick((6, 25), (8, 30), 1.6, 1.6, "2f2b3a")
    c.stick((26, 25), (24, 30), 1.6, 1.6, "2f2b3a")
    c.rect(14, 28, 18, 30, "bfc6d0")


def i_costume_wizard_hat(c):
    c.poly([(10, 22), (14, 11), (19, 3), (24, 7), (22, 12), (23, 22)], "6f4bc0")
    c.poly([(19, 3), (24, 7), (28, 9), (25, 5)], "5638a0")
    c.ell(2, 21, 30, 29, "5a3aa8")
    c.rect(10, 20, 24, 23, "e8c93a")
    c.rect(15, 20, 18, 23, "fff1a8", bevel=False)
    for x, y in ((14, 14), (19, 9), (18, 17)):
        c.sparkle(x, y, "ffe27a") if False else c.px(x, y, "ffe27a")
    c.px(17, 12, "ffe27a")
    c.px(20, 16, "ffe27a")
    c.rect(24, 24, 28, 28, "f5f1e0")  # a price tag
    c.px(26, 26, "d6403a")


def i_groundskeepers_straw_hat(c):
    c.ell(2, 17, 30, 29, "e6c970")
    dome(c, 16, 20, 9, 13, "d9b85a")
    c.rect(8, 17, 24, 20, "7a4e2d")
    c.hline(9, 23, 18, "a8743f")
    for x in range(5, 28, 3):
        c.px(x, 24, "b8923a")
    for x in range(4, 27, 3):
        c.px(x, 26, "b8923a")
    c.pts([(12, 9), (14, 8), (16, 8)], "f6e3a0")
    c.px(25, 14, "f6e3a0") if False else None


def i_hazmat_hood(c):
    c.fill(lambda d: (d.ellipse([5, 3, 27, 28], fill=255), d.rectangle([5, 18, 27, 30], fill=255)), "f0cf2a")
    c.ell(9, 8, 23, 20, "263a4a")
    c.ell(11, 9, 20, 15, "4f8fb0", bevel=False)
    c.line((11, 10), (14, 9), "d5f1ff")
    c.rect(11, 22, 21, 29, "c9a31c")
    c.ell(13, 23, 19, 28, "6b727c")
    c.pts([(15, 25), (17, 25), (15, 26), (17, 26)], "2a2e36")
    c.rect(4, 26, 9, 30, "d6403a") if False else None


def i_mourning_veil(c):
    c.ell(3, 14, 29, 22, "35323f")
    dome(c, 16, 17, 8, 12, "403c4c")
    c.rect(9, 13, 23, 16, "1d1b24")
    c.hline(10, 22, 14, "6c6780")
    # veil mesh draping below
    c.poly([(5, 20), (27, 20), (29, 30), (3, 30)], "2a2832")
    for y in range(22, 30, 2):
        for x in range(5 + (y % 4), 28, 4):
            c.px(x, y, "6b6680")
    c.px(24, 10, "ff9fb8")
    c.px(25, 11, "ff9fb8")


def i_tinfoil_hat(c):
    c.poly([(5, 27), (9, 14), (14, 5), (18, 3), (23, 13), (27, 27), (16, 29)], "cfd6de")
    c.poly([(14, 5), (18, 3), (17, 14), (13, 12)], "f0f4f8")
    c.poly([(18, 3), (23, 13), (27, 27), (21, 27), (20, 14)], "9aa4b2")
    c.line((9, 24), (13, 13), "ffffff")
    c.line((15, 28), (16, 16), "79828f")
    c.line((8, 18), (14, 20), "8892a0")
    c.line((19, 20), (25, 18), "7a8492")
    c.px(14, 8, "ffffff")


# --- body armour --------------------------------------------------------------------------------
SHIRT = [(10, 4), (14, 6), (18, 6), (22, 4), (30, 10), (26, 16), (23, 14), (23, 29), (9, 29), (9, 14), (6, 16), (2, 10)]


def shirt(c, color, neck="1e1a26"):
    c.poly(SHIRT, color)
    c.poly([(14, 4), (18, 4), (16, 9)], neck)


def i_hi_vis_vest(c):
    c.poly([(9, 4), (14, 5), (18, 5), (23, 4), (27, 9), (24, 29), (8, 29), (5, 9)], "f2761c")
    c.poly([(14, 5), (18, 5), (16, 12)], "1e1a26")
    c.rect(7, 18, 25, 21, "e8eef4", bevel=False)
    c.hline(7, 25, 19, "ffffff")
    c.vline(11, 8, 28, "e8eef4")
    c.vline(21, 8, 28, "e8eef4")
    c.vline(16, 12, 28, "8d97a6")
    c.px(11, 12, "ffffff")


def i_butchers_apron(c):
    c.poly([(11, 3), (13, 3), (14, 8), (18, 8), (19, 3), (21, 3), (23, 10), (25, 29), (7, 29), (9, 10)], "efebe0")
    c.rect(11, 18, 21, 24, "d9d4c4")
    c.hline(12, 20, 18, "b8b3a2")
    c.rect(12, 12, 14, 13, "b32d2d")
    c.dot(17, 22, "a3262a") if False else None
    for x, y, r in ((13, 14, 1), (19, 20, 2), (10, 26, 1), (22, 14, 1)):
        c.ell(x - r, y - r, x + r, y + r, "b32d2d", bevel=False)
    c.stick((6, 14), (10, 8), 1.6, 1.6, "d9d4c4")
    c.stick((26, 14), (22, 8), 1.6, 1.6, "d9d4c4")


def i_cardboard_armor(c):
    c.poly([(8, 5), (13, 6), (19, 6), (24, 5), (29, 10), (26, 17), (24, 15), (24, 29), (8, 29), (8, 15), (6, 17), (3, 10)], "b88a54")
    c.rect(9, 6, 23, 8, "9a6c3c") if False else None
    c.poly([(13, 4), (19, 4), (16, 9)], "6b4426")
    c.rect(14, 8, 18, 29, "e0cf9a")  # packing tape
    c.rect(8, 17, 24, 20, "e0cf9a")
    c.hline(9, 23, 18, "f2e6b8")
    for x, y in ((10, 24), (11, 24), (12, 24)):
        c.px(x, y, "6b4426")
    c.pts([(20, 24), (21, 24), (22, 24), (21, 25), (21, 26)], "b32d2d")
    c.vline(9, 8, 15, "8a5f31")


def i_display_blazer(c):
    c.poly([(9, 4), (14, 6), (18, 6), (23, 4), (30, 11), (27, 19), (24, 17), (24, 29), (8, 29), (8, 17), (5, 19), (2, 11)], "7f86b8")
    c.poly([(12, 5), (20, 5), (16, 14)], "e8ebf4")
    c.poly([(12, 5), (16, 14), (13, 21), (10, 10)], "666ea0")
    c.poly([(20, 5), (16, 14), (19, 21), (22, 10)], "666ea0")
    c.rect(15, 14, 17, 29, "6b739f")
    c.px(15, 19, "e8c93a")
    c.px(15, 24, "e8c93a")
    c.rect(19, 22, 22, 24, "4e5586")
    c.rect(21, 3, 24, 5, "f5f1e0")  # a "DISPLAY MODEL" tag
    c.px(22, 4, "d6403a")


def i_ergonomic_lumbar_belt(c):
    c.poly([(3, 9), (29, 9), (28, 23), (4, 23)], "6f7886")
    c.rect(3, 9, 29, 11, "8d97a6")
    c.rect(11, 12, 21, 21, "4e5664")
    c.rect(12, 13, 20, 14, "7d8796", bevel=False)
    c.stick((2, 16), (30, 16), 2, 2, "c9d1dc") if False else None
    c.rect(6, 14, 10, 19, "3aa8c9")
    c.rect(22, 14, 26, 19, "3aa8c9")
    c.hline(7, 9, 16, "9fe3f7")
    c.hline(23, 25, 16, "9fe3f7")
    c.rect(14, 15, 18, 19, GOLD)
    c.px(15, 16, "fff1a8")


def i_riot_shield_vest(c):
    c.poly([(9, 4), (14, 6), (18, 6), (23, 4), (28, 9), (25, 28), (7, 28), (4, 9)], "2c3a5c")
    c.poly([(14, 6), (18, 6), (16, 11)], "151a2c")
    c.poly([(9, 11), (23, 11), (22, 25), (16, 28), (10, 25)], "47587f")
    c.line((11, 13), (21, 13), "7c8fb8")
    c.rect(6, 17, 8, 21, "9aa4b2")
    c.rect(24, 17, 26, 21, "9aa4b2")
    c.pts([(14, 17), (15, 17), (16, 18), (17, 17), (18, 17)], "151a2c") if False else None
    c.hline(12, 20, 19, "2c3a5c")
    c.hline(12, 20, 22, "2c3a5c")
    c.px(15, 15, "e8c93a")
    c.px(16, 15, "e8c93a")
    c.px(17, 15, "e8c93a")


def i_sequin_jacket(c):
    c.poly(SHIRT, "d047c4")
    c.poly([(14, 4), (18, 4), (16, 9)], "1e1a26")
    c.poly([(11, 5), (14, 5), (16, 27), (14, 29), (10, 29)], "e870d8") if False else None
    c.vline(16, 9, 28, "8a2a82")
    for i, (x, y) in enumerate(((11, 12), (20, 10), (13, 19), (21, 18), (12, 25), (19, 24), (7, 12), (26, 12), (16, 14))):
        c.px(x, y, "ffffff" if i % 2 else "ffe27a")
    c.sparkle(24, 22, "ffffff") if False else None
    c.px(8, 13, "ffe27a")
    c.px(24, 14, "fff7c2")


def i_suit_of_actual_armour(c):
    c.ell(1, 3, 12, 12, "b2bbc8")  # pauldrons
    c.ell(20, 3, 31, 12, "b2bbc8")
    c.poly([(8, 5), (14, 6), (18, 6), (24, 5), (25, 20), (22, 28), (10, 28), (7, 20)], "cfd6e0")
    c.poly([(14, 6), (18, 6), (16, 11)], "3a4250")
    c.vline(16, 11, 27, "8d97a6")
    c.poly([(10, 12), (15, 15), (15, 20), (10, 17)], "e6ebf2") if False else None
    c.line((10, 15), (22, 15), "8d97a6")
    c.line((10, 20), (22, 20), "8d97a6")
    c.rect(9, 26, 23, 28, "8d97a6")
    c.px(4, 5, "ffffff")
    c.px(5, 5, "ffffff")
    c.px(11, 8, "ffffff")
    c.px(12, 9, "ffffff")
    c.px(22, 3, "ffffff") if False else None


def i_track_suit(c):
    c.poly(SHIRT, "3d86d8")
    c.poly([(13, 4), (19, 4), (19, 7), (13, 7)], "2d63a8")
    c.stick((10, 5), (2, 11), 2, 2, WHITE, bevel=False)
    c.stick((22, 5), (30, 11), 2, 2, WHITE, bevel=False)
    c.vline(10, 14, 28, WHITE)
    c.vline(22, 14, 28, WHITE)
    c.vline(16, 7, 29, "e8c93a")
    c.pts([(15, 12), (15, 18), (15, 24)], "cfd6e0")
    c.px(13, 18, "88b8f0")


# --- hands --------------------------------------------------------------------------------------
def glove(c, color, cuff, cuff_h=6, thumb="same", fingers=True, flip=False, fingertips=None):
    c.rect(8, 28 - cuff_h, 22, 29, cuff)
    c.rect(8, 15, 22, 28 - cuff_h, color) if False else None
    palm_bottom = 28 - cuff_h
    c.rect(8, 15, 22, palm_bottom + 1, color)
    xs = (8, 12, 16, 20)
    heights = (8, 5, 4, 7)
    for x, y in zip(xs, heights):
        c.rect(x, y, x + 3, 16, color)
    c.poly([(21, 18), (27, 11), (30, 14), (26, 22), (21, 24)], color)
    c.pts([(10, 10), (14, 7), (18, 6), (22, 9)], tones(color)["hi"])
    if fingertips:
        for x, y in zip(xs, heights):
            c.rect(x, y, x + 3, y + 2, fingertips)
    c.hline(9, 21, palm_bottom, tones(cuff)["lo"])
    for x in (11, 15, 19):
        c.vline(x, 14, 16, tones(color)["lo"])


def i_archivists_cotton_gloves(c):
    glove(c, "f2efe6", "dcd8cc", 5)
    c.hline(9, 21, 25, "ffffff")
    c.px(14, 21, "c8c4b8")


def i_butlers_gloves(c):
    glove(c, "fbfaf4", "2c2a33", 6)
    c.px(15, 22, "e8c93a") if False else None
    c.hline(9, 21, 24, "52505e")
    c.px(18, 19, "2c2a33")
    c.px(14, 19, "2c2a33")
    c.px(10, 19, "2c2a33")


def i_dish_gloves(c):
    glove(c, "f6d324", "f0b81a", 9)
    c.hline(9, 21, 25, "ffe97a")
    c.hline(9, 21, 20, "ffffff") if False else None
    c.px(11, 12, "fff7b0")
    c.px(15, 10, "fff7b0")
    for x in (10, 13, 16, 19):
        c.px(x, 27, "c88a10")
    c.ell(4, 21, 6, 23, "bfe8ff", bevel=False)  # soap bubble
    c.px(5, 21, "ffffff")


def i_fingerless_gloves(c):
    glove(c, "34323e", "24222c", 5, fingertips=SKIN)
    c.hline(9, 21, 24, "55536a")
    c.px(12, 20, "d6403a") if False else None
    c.px(14, 18, "8d97a6")
    c.px(18, 18, "8d97a6")


def i_oven_mitts(c):
    c.rect(7, 22, 23, 29, "bd2d2a")
    c.rect(7, 4, 23, 23, "e8453a")
    c.poly([(22, 16), (30, 10), (30, 20), (23, 23)], "e8453a")
    for x in range(10, 23, 4):
        c.vline(x, 5, 21, "a6241f")
    for y in range(8, 22, 4):
        c.hline(8, 22, y, "a6241f")
    c.hline(8, 22, 24, "f5f1e0")
    c.hline(8, 22, 26, "f5f1e0")
    c.px(10, 6, "ffb0a0")
    c.px(11, 6, "ffb0a0")
    c.ell(12, 0, 16, 3, "bd2d2a") if False else None


def i_pallet_gauntlets(c):
    c.rect(8, 22, 23, 29, "7a5a30")
    c.rect(7, 12, 23, 23, "c49a52")
    for x in (8, 12, 16, 20):
        c.rect(x, 4, x + 3, 13, "b0884a")
    c.poly([(22, 17), (29, 11), (30, 19), (23, 23)], "b0884a")
    c.hline(8, 22, 16, "7a5a30")
    c.hline(8, 22, 19, "7a5a30")
    for x, y in ((9, 14), (20, 14), (9, 25), (20, 25)):
        c.px(x, y, "dfe5ec")
    c.stick((7, 24), (23, 24), 2, 2, "5a4020")
    c.px(10, 6, "e6c98a")
    c.px(14, 6, "e6c98a")


# --- feet ---------------------------------------------------------------------------------------
def boot(c, upper, sole, h=14, toe=None, laces=None, cuff=None):
    top = 27 - h
    c.poly([(8, top), (18, top), (19, 21), (26, 22), (29, 25), (29, 27), (5, 27), (6, top + 6)][:0] or
           [(7, top), (18, top), (18, 21), (26, 22), (29, 25), (29, 28), (7, 28)], upper)
    c.rect(5, 27, 30, 30, sole)
    if toe:
        c.poly([(24, 22), (26, 22), (29, 25), (29, 28), (22, 28), (22, 23)], toe)
    if cuff:
        c.rect(6, top, 19, top + 2, cuff)
    if laces:
        for y in range(top + 4, 21, 3):
            c.hline(9, 14, y, laces)


def i_steel_toes(c):
    boot(c, "8a5a32", "2c2a33", 16, toe="c9d1dc", laces="e8d9a8", cuff="6b4426")
    c.px(25, 24, "ffffff")
    c.px(26, 24, "ffffff")
    c.hline(6, 29, 29, "52505e")


def i_foam_clogs(c):
    c.poly([(5, 14), (14, 10), (20, 14), (21, 20), (28, 22), (30, 27), (5, 28)], "3fc27c")
    c.rect(4, 26, 30, 30, "27995a")
    c.ell(8, 12, 18, 18, "2a2832") if False else None
    c.poly([(8, 12), (17, 12), (18, 18), (7, 18)], "1f6e45")
    for x, y in ((11, 22), (15, 21), (19, 23), (23, 24), (9, 24)):
        c.ell(x, y, x + 1, y + 1, "1b5c3a", bevel=False)
    c.stick((6, 14), (17, 11), 2.4, 2.4, "8ae6b0")
    c.px(9, 13, "ffffff")


def i_running_spikes(c):
    c.poly([(6, 8), (15, 6), (18, 15), (21, 19), (28, 21), (30, 26), (5, 27)], "ee6a2c")
    c.rect(4, 25, 30, 28, "f5f1e0")
    c.poly([(9, 8), (13, 7), (15, 14), (10, 15)], "ffa066")
    c.line((9, 22), (22, 22), "f5f1e0", 2)
    c.line((10, 17), (14, 20), "f5f1e0")
    for x in (7, 12, 17, 22, 27):
        c.poly([(x, 28), (x + 2, 28), (x + 1, 31)], "cfd6e0")
    c.px(8, 24, "ffffff") if False else None
    c.hline(6, 13, 12, "f5f1e0") if False else None


def i_socks_sandals(c):
    # a tall white striped sock ...
    c.rect(7, 3, 17, 22, "f4f1ea")
    c.poly([(7, 18), (17, 18), (27, 22), (28, 26), (7, 26)], "f4f1ea")
    c.hline(7, 17, 5, "d6403a")
    c.hline(7, 17, 7, "d6403a")
    c.hline(8, 16, 4, "ffffff")
    c.rect(5, 26, 30, 30, "9a6a3c")
    c.hline(5, 30, 26, "c08b52")
    # ... and the sandal straps over it
    c.rect(7, 19, 17, 21, "7a4e2d")
    c.stick((20, 20), (22, 26), 3, 3, "7a4e2d")
    c.px(12, 20, GOLD)
    c.px(21, 22, "c08b52")


def i_wader_boots(c):
    c.poly([(6, 2), (19, 2), (19, 20), (27, 22), (30, 25), (30, 29), (5, 29), (6, 12)], "5c7a34")
    c.rect(5, 28, 31, 31, "2c2a33")
    c.rect(6, 2, 19, 5, "7d9c4a")
    c.hline(7, 18, 3, "b5d078")
    c.rect(6, 10, 19, 12, "3f5624")
    c.rect(13, 9, 16, 13, GOLD)
    c.px(14, 10, "fff1a8")
    c.line((8, 14), (8, 26), "8aa95a")
    c.hline(21, 28, 24, "87a653") if False else None
    c.pts([(23, 23), (24, 23), (25, 23)], "87a653")


def i_concrete_overshoes(c):
    # a rough concrete block with a sneaker toe and laces poking out of the top
    c.poly([(3, 14), (9, 12), (22, 12), (29, 14), (30, 28), (26, 30), (6, 30), (2, 27)], "a3a4ab")
    c.poly([(9, 3), (19, 3), (21, 8), (28, 10), (29, 13), (22, 12), (9, 12)], "d9d6cc")
    c.rect(9, 2, 15, 6, "f5f1e0")
    c.hline(10, 14, 4, "b8b3a2")
    c.hline(12, 20, 9, "6b727c")
    c.hline(13, 19, 7, "6b727c")
    for x, y in ((6, 17), (13, 21), (21, 17), (25, 24), (9, 26), (18, 27)):
        c.px(x, y, "6e6f78")
        c.px(x + 1, y + 1, "c9cace")
    c.line((4, 22), (12, 24), "86878f")
    c.hline(5, 27, 14, "c9cace")


# --- rings --------------------------------------------------------------------------------------
def ring(c, band, gem=None, gem_shape="round", cx=16, cy=19, ro=10, ri=6.5):
    c.ringshape(cx, cy, ro, ri, band)
    if gem:
        if gem_shape == "round":
            c.ell(cx - 4, cy - ro - 4, cx + 4, cy - ro + 3, gem)
        elif gem_shape == "square":
            c.rect(cx - 5, cy - ro - 5, cx + 5, cy - ro + 3, gem)
        elif gem_shape == "diamond":
            c.poly([(cx - 5, cy - ro - 1), (cx - 2, cy - ro - 5), (cx + 2, cy - ro - 5), (cx + 5, cy - ro - 1), (cx, cy - ro + 4)], gem)


def i_class_ring(c):
    ring(c, GOLD, "c8283a", "square")
    c.px(12, 6, "ffb0b8")
    c.px(13, 6, "ffb0b8")
    c.hline(14, 18, 8, "8a1c2a")
    c.hline(14, 18, 10, "8a1c2a")
    c.px(7, 17, "fff1a8")
    c.rect(6, 17, 8, 20, GOLD_D) if False else None


def i_defunct_signet(c):
    ring(c, "e0b02e")
    c.ell(8, 2, 24, 14, "f0c840")
    c.ell(10, 4, 22, 12, "d49a1c", bevel=False)
    c.poly([(16, 5), (20, 8), (18, 11), (14, 11), (12, 8)], "f0c840", bevel=False)
    c.line((12, 3), (22, 13), "8a6612") if False else None
    c.line((9, 12), (13, 8), "8a6612")  # a scratch
    c.px(10, 4, "fff1a8")
    c.px(11, 3, "fff1a8")


def i_divorce_ring(c):
    c.ringshape(16, 20, 10, 6.5, "f1d36a")
    c.rect(15, 28, 17, 30, "000000", bevel=False) if False else None
    # snapped in two at the bottom
    for x in range(15, 18):
        for y in range(25, 31):
            c.img.putpixel((x, y), (0, 0, 0, 0))
    c.px(14, 27, "b8851f")
    c.poly([(11, 2), (14, 5), (18, 5), (21, 2), (20, 9), (16, 12), (12, 9)], "bfeaff")
    c.line((14, 4), (17, 4), "ffffff")
    c.px(13, 6, "ffffff")
    c.line((16, 5), (16, 10), "7fbfe0")
    c.hline(8, 12, 27, "b8851f")


def i_mood_ring(c):
    ring(c, "b9c2ce")
    c.ell(9, 1, 23, 13, "8a63e8")
    c.fill(lambda d: d.pieslice([11, 3, 21, 11], 0, 180, fill=255), "ff8fd0")
    c.fill(lambda d: d.pieslice([11, 3, 21, 11], 180, 300, fill=255), "5fd1ff")
    c.px(12, 4, "ffffff")
    c.px(13, 4, "ffffff")


def i_arcade_token(c):
    c.ell(3, 3, 28, 28, "ecbd3e")
    c.ringshape(15.5, 15.5, 9.5, 8, "c99420", bevel=False)
    c.ell(10, 10, 21, 21, "f7d35a", bevel=False)
    # a star stamped in the middle
    c.poly([(16, 9), (17.6, 14), (22, 14), (18.5, 17), (20, 22), (16, 19), (12, 22), (13.5, 17), (10, 14), (14.4, 14)], "b8851f", bevel=False)
    c.px(8, 6, "fff7c2")
    c.px(9, 5, "fff7c2")
    c.px(7, 8, "fff7c2")


# --- amulets ------------------------------------------------------------------------------------
def chain(c, a, b, tip, color="b9c2ce"):
    c.curve([a, ((a[0] + tip[0]) / 2 - 3, (a[1] + tip[1]) / 2), tip], 2, color, bevel=False)
    c.curve([b, ((b[0] + tip[0]) / 2 + 3, (b[1] + tip[1]) / 2), tip], 2, color, bevel=False)


def i_participation_medal(c):
    c.poly([(8, 2), (14, 2), (18, 14), (14, 14)], "2f6fd0")
    c.poly([(24, 2), (18, 2), (14, 14), (18, 14)], "d6403a")
    c.ell(7, 12, 25, 30, "cf8a3e")
    c.ell(10, 15, 22, 27, "e0a05a", bevel=False)
    c.poly([(16, 17), (17.2, 20.5), (21, 20.5), (18, 22.7), (19, 26), (16, 24), (13, 26), (14, 22.7), (11, 20.5), (14.8, 20.5)], "a8672a", bevel=False)
    c.px(10, 16, "ffe0b0")
    c.px(9, 18, "ffe0b0")


def i_coach_whistle(c):
    c.curve([(4, 3), (6, 9), (11, 14)], 2, "d6403a", bevel=False)
    c.curve([(28, 2), (25, 8), (22, 12)], 2, "d6403a", bevel=False)
    c.ell(7, 14, 24, 28, "c9d1dc")
    c.rect(18, 14, 30, 22, "aab3bf")
    c.ell(11, 18, 19, 25, "6e7886", bevel=False)
    c.rect(20, 15, 28, 16, "eef2f6", bevel=False)
    c.rect(24, 17, 26, 18, "3a3844", bevel=False)
    c.px(10, 17, "ffffff")
    c.px(11, 16, "ffffff")
    c.ell(14, 20, 15, 21, "2c2a33", bevel=False)


def i_compliance_pendant(c):
    chain(c, (6, 2), (26, 2), (16, 11))
    c.ell(5, 10, 27, 30, "9aa4b2")
    c.ell(8, 13, 24, 27, "c2cad4", bevel=False)
    c.line((11, 20), (15, 24), "38b36a", 3)
    c.line((15, 24), (22, 15), "38b36a", 3)
    c.px(9, 15, "ffffff")
    c.px(10, 14, "ffffff")


def i_panic_button(c):
    chain(c, (6, 2), (26, 2), (16, 10))
    c.rect(5, 17, 27, 30, "5a6270")
    c.rect(6, 18, 26, 20, "8a93a2", bevel=False)
    c.ell(8, 10, 24, 25, "d12f2f")
    c.ell(10, 11, 20, 17, "f0675f", bevel=False)
    c.px(11, 12, "ffd5d0")
    c.px(12, 12, "ffd5d0")
    c.px(7, 28, "e8c93a")
    c.px(25, 28, "e8c93a")
    c.hline(11, 21, 27, "e8c93a")


def i_rabbits_foot(c):
    c.ringshape(23, 5, 4, 2, "9aa4b2")
    c.stick((20, 8), (16, 12), 2.2, 2.2, "9aa4b2")
    c.poly([(11, 11), (21, 11), (23, 20), (20, 28), (14, 30), (9, 26), (8, 18)], "ede3d2")
    for x, y in ((9, 18), (12, 24), (21, 24), (22, 17)):
        c.px(x, y, "ffffff")
    c.px(12, 14, "ffffff")
    c.px(13, 13, "ffffff")
    for x in (12, 15, 18):
        c.stick((x, 27), (x, 30), 2.2, 2.2, "d8c8ae")
    c.line((10, 22), (22, 22), "cdbba0") if False else None
    c.px(19, 21, "c9b89c")
    c.px(14, 18, "c9b89c")
    c.px(11, 21, "c9b89c")


def i_staff_lanyard(c):
    c.curve([(5, 1), (7, 9), (14, 13)], 3, "2f6fd0", bevel=False)
    c.curve([(27, 1), (25, 9), (18, 13)], 3, "2f6fd0", bevel=False)
    c.hline(6, 8, 3, "8ab8ff") if False else None
    c.rect(14, 12, 18, 15, "9aa4b2")
    c.rect(7, 15, 25, 30, "f5f1e0")
    c.rect(7, 15, 25, 19, "2f6fd0")
    c.rect(9, 21, 14, 27, "8ab8d8")
    c.ell(10, 22, 13, 25, "e8b890", bevel=False)
    c.hline(16, 23, 22, "6e7886")
    c.hline(16, 22, 24, "6e7886")
    c.hline(16, 20, 26, "6e7886")
    c.hline(10, 22, 16, "9fc2ff")


# --- uniques ------------------------------------------------------------------------------------
def i_catering_ladle(c):
    c.stick((6, 28), (20, 14), 3, 3, "c9d1dc")
    c.line((7, 27), (19, 15), "ffffff")
    c.curve(arc_pts(15, 8, 5, 4, 200, 340, 6), 2, "c9d1dc") if False else None
    c.ell(16, 4, 30, 18, "d8dfe8")
    c.ell(18, 6, 28, 16, "6e7886", bevel=False)
    c.fill(lambda d: d.pieslice([18, 6, 28, 16], 0, 180, fill=255), "e8c93a", bevel=False)
    c.px(20, 8, "ffffff")
    c.px(21, 7, "ffffff")
    c.ell(3, 26, 8, 31, GOLD)
    c.px(4, 27, "fff1a8")
    c.rect(2, 22, 3, 22, GOLD) if False else None


def i_critics_monocle(c):
    c.curve([(21, 24), (24, 28), (22, 31)], 2, GOLD, bevel=False)
    c.curve([(24, 28), (28, 29), (30, 26)], 2, GOLD, bevel=False)
    c.ringshape(15, 14, 12, 9, GOLD)
    c.ell(7, 6, 23, 22, "bfe4f4", bevel=False)
    c.fill(lambda d: d.pieslice([7, 6, 23, 22], 0, 360, fill=255), "b4dcee", bevel=False)
    c.ell(9, 8, 20, 19, "d6eef8", bevel=False)
    c.line((10, 9), (14, 8), "ffffff", 2)
    c.px(10, 12, "ffffff")
    c.px(14, 14, "e84a5f") if False else None
    c.ringshape(15, 14, 12, 9, GOLD)
    c.px(8, 7, "fff1a8")
    c.px(9, 6, "fff1a8")
    c.stick((20, 22), (24, 28), 1.6, 1.6, GOLD_D)


def i_directors_chair(c):
    c.rect(5, 6, 27, 14, "3d4a8a") if False else None
    c.stick((6, 4), (6, 20), 3, 3, "6b4426")
    c.stick((26, 4), (26, 20), 3, 3, "6b4426")
    c.rect(5, 5, 27, 13, "c8283a")  # canvas back
    c.hline(7, 25, 6, "f0675f")
    c.hline(8, 24, 9, "f5f1e0")
    c.hline(10, 22, 11, "f5f1e0")
    c.rect(5, 15, 27, 19, "d6403a")
    c.stick((7, 19), (25, 29), 2.6, 2.6, "9a6a3c")
    c.stick((25, 19), (7, 29), 2.6, 2.6, "9a6a3c")
    c.stick((4, 14), (4, 20), 3, 3, "8b5a2f")
    c.stick((28, 14), (28, 20), 3, 3, "8b5a2f")
    c.rect(3, 13, 7, 15, "c08b52")
    c.rect(25, 13, 29, 15, "c08b52")


def i_employee_plaque(c):
    c.poly([(5, 3), (27, 3), (27, 22), (16, 30), (5, 22)], "8a5a2c")
    c.poly([(8, 6), (24, 6), (24, 21), (16, 27), (8, 21)], "ecbd3e")
    c.poly([(10, 8), (22, 8), (22, 20), (16, 24), (10, 20)], "f7d96a", bevel=False)
    c.poly([(16, 9), (17.6, 13), (22, 13), (18.4, 15.5), (19.8, 19.5), (16, 17), (12.2, 19.5), (13.6, 15.5), (10, 13), (14.4, 13)], "b8851f", bevel=False)
    c.px(9, 7, "fff7c2")
    c.px(10, 7, "fff7c2")
    c.rect(2, 8, 4, 12, "d6403a") if False else None
    c.px(6, 4, "d9a06a")


def i_funeral_gloves(c):
    glove(c, "2a2733", "1c1a22", 6)
    # lace: pale dots and scallops
    for x in range(9, 22, 2):
        c.px(x, 24, "8d87a6")
    for x in range(10, 22, 4):
        c.px(x, 26, "8d87a6")
    for x, y in ((10, 11), (14, 9), (18, 9), (12, 18), (17, 19), (21, 17)):
        c.px(x, y, "5d5870")
    c.px(24, 14, "8d87a6")
    c.px(8, 20, "8d87a6")
    c.ell(14, 21, 18, 25, "ffffff", bevel=False) if False else None
    c.px(15, 22, "d6403a")  # a single rose


def i_clems_ice_mitts(c):
    # Two-layer wool mittens, patched at the palm, with frost that never comes off.
    c.rect(7, 22, 23, 29, "b04038")
    c.ell(7, 3, 23, 19, "8fb4c8")
    c.rect(7, 10, 23, 23, "8fb4c8")
    c.poly([(22, 15), (29, 9), (31, 15), (23, 23)], "8fb4c8")
    for y in (24, 27):
        c.hline(8, 22, y, "d8685a")
    c.rect(11, 13, 17, 19, "c8b48a")
    for x, y in ((10, 13), (18, 15), (13, 20), (16, 12)):
        c.px(x, y, "5a4636")
    for x, y in ((10, 6), (12, 5), (15, 4), (17, 5), (20, 7), (9, 9), (14, 7), (21, 10), (27, 11), (29, 12), (18, 9)):
        c.px(x, y, "f4feff")


def i_hosts_boom_mic(c):
    c.stick((3, 29), (19, 13), 2.6, 2.6, "2f2b3a")
    c.line((4, 28), (18, 14), "6c6780")
    c.ell(14, 3, 30, 15, "5c5868")
    c.fill(lambda d: d.ellipse([15, 4, 29, 14], fill=255), "7a7686")
    for x, y in ((18, 6), (21, 5), (24, 6), (26, 9), (19, 9), (22, 8), (17, 11), (24, 11), (21, 12)):
        c.px(x, y, "a29eb4")
    for x, y in ((20, 7), (23, 9), (18, 8)):
        c.px(x, y, "514d5e")
    c.px(17, 5, "dedaea")
    c.rect(1, 27, 6, 31, "d6403a")
    c.px(2, 28, "ffb0a8")


def i_stunt_doubles_clogs(c):
    c.poly([(3, 12), (15, 8), (21, 13), (23, 19), (30, 22), (30, 27), (3, 27)], "e8c24a")
    c.rect(2, 25, 30, 30, "7a4e2d")
    c.hline(3, 29, 25, "a8743f")
    c.poly([(6, 12), (14, 10), (16, 16), (6, 18)], "2c2a33")
    c.line((8, 13), (13, 12), "5a566a")
    c.line((10, 20), (20, 25), "f5f1e0", 2)
    c.line((20, 20), (10, 25), "f5f1e0", 2)
    c.px(23, 21, "fff1a8")
    c.px(22, 20, "fff1a8")
    c.poly([(22, 14), (23.5, 17), (27, 17), (24.5, 19), (25.5, 22), (22, 20.5), (18.5, 22), (19.5, 19), (17, 17), (20.5, 17)], "d6403a", bevel=False) if False else None


def i_union_clipboard(c):
    c.rect(5, 4, 26, 30, "9a6a3c")
    c.rect(7, 7, 24, 28, "f5f1e0")
    c.rect(11, 2, 20, 8, "aab3bf")
    c.rect(13, 1, 18, 3, "6e7886")
    c.px(12, 3, "ffffff")
    for i, y in enumerate((11, 15, 19, 23)):
        c.rect(9, y, 11, y + 2, "d9d4c4", bevel=False)
        c.hline(13, 22, y + 1, "8d97a6")
        if i < 3:
            c.line((9, y + 2), (11, y), "38b36a") if i != 2 else None
    c.line((9, 20), (11, 19), "38b36a") if False else None
    c.px(10, 20, "38b36a")
    c.px(11, 19, "38b36a")
    c.hline(13, 18, 25, "d6403a")
    c.px(8, 8, "ffffff") if False else None


# --- weapons: lutes, daggers, fists (the Bard, Rogue and Monk bases) ----------------------------------
def i_rented_lute(c):
    c.stick((16, 16), (27, 5), 3, 3, "6d4c41")
    c.rect(25, 2, 29, 6, "4e342e")
    c.ell(4, 14, 18, 29, "b5793a")
    c.ell(8, 18, 14, 25, "d99a52")
    c.ell(9, 20, 13, 24, "2b1b12")
    c.line((15, 18), (26, 7), "f3e9d0")
    c.px(7, 17, "ffe0b0")


def i_battered_banjo(c):
    c.stick((15, 17), (28, 4), 3, 3, "8d6e63")
    c.rect(26, 1, 30, 5, "5d4037")
    c.ell(3, 13, 19, 29, "9e9e9e")
    c.ell(5, 15, 17, 27, "efe6d8")
    c.line((11, 21), (27, 5), "ffffff")
    for x, y in ((8, 19), (13, 24), (9, 25)):
        c.px(x, y, "c9bfa9")
    c.px(14, 18, "a1887f")


def i_kazoo_of_war(c):
    c.poly([(4, 24), (6, 19), (24, 9), (28, 11), (26, 17), (8, 27)], "e8c13a")
    c.rect(13, 12, 17, 16, "bdbdbd")
    c.line((7, 22), (24, 12), "fff4b0")
    c.ell(27, 9, 30, 14, "8d6e1f")
    c.px(15, 14, "6d6d6d")


def i_prop_dagger(c):
    c.poly([(14, 17), (25, 4), (28, 4), (27, 8), (17, 20)], "dfe5ea")
    c.line((16, 17), (26, 5), "ffffff")
    c.stick((12, 19), (20, 23), 3, 3, "8d97a6")
    c.stick((13, 20), (6, 28), 4, 4, "4e342e")
    c.dot(5, 29, "b0792a")
    c.px(21, 10, "d6403a")


def i_letter_opener(c):
    c.poly([(11, 21), (26, 3), (28, 3), (28, 5), (13, 23)], "cfd8dc")
    c.line((13, 20), (26, 4), "ffffff")
    c.stick((10, 22), (4, 28), 5, 5, "37474f")
    c.ell(9, 20, 13, 24, "8d97a6")
    c.px(6, 26, "ffd166")


def i_shiv(c):
    c.stick((6, 27), (18, 15), 4, 4, "4fc3f7")
    for t in (0.25, 0.5, 0.75):
        x, y = along((6, 27), (18, 15), t)
        c.px(round(x), round(y), "ffffff")
    c.poly([(17, 17), (27, 4), (29, 5), (22, 18), (19, 19)], "b0bec5")
    c.line((20, 14), (27, 5), "ffffff")
    c.stick((16, 16), (20, 20), 3.5, 3.5, "e8e8e8")


def i_hand_wraps(c):
    c.ell(7, 9, 25, 27, "ead9bd")
    for y in (12, 16, 20, 24):
        c.line((8, y), (24, y - 3), "c7b28c")
    c.rect(11, 5, 21, 10, "ead9bd")
    c.px(12, 7, "ffffff")
    c.rect(14, 26, 18, 30, "d6c5a2")


def i_knuckle_tape(c):
    c.ringshape(16, 16, 13, 7, "9aa3ab")
    c.ringshape(16, 16, 9, 7, "b4bcc3", bevel=False)
    c.line((6, 10), (26, 10), "5f6b73")
    c.line((5, 20), (27, 20), "5f6b73")
    c.rect(24, 13, 30, 25, "9aa3ab")
    c.px(8, 12, "ffffff")


def i_oven_mitts_of_violence(c):
    c.ell(4, 10, 20, 28, "e0705a")
    c.rect(9, 3, 17, 14, "e0705a")
    c.ell(14, 10, 29, 26, "d4604a")
    c.rect(19, 4, 27, 14, "d4604a")
    for x, y in ((9, 18), (12, 22), (20, 18), (23, 22)):
        c.px(x, y, "ffd9c9")
    c.line((6, 12), (18, 12), "ffd9c9")
    c.px(25, 7, "ffb300")
    c.px(23, 5, "ff6f00")


def painters(prefix):
    """Every i_<id> icon or h_<id> held picture, here and in biome_weapon_art.py, by id."""
    # Imported here: it borrows this file's shapes, so it can't load before they exist.
    sys.modules.setdefault("item_art", sys.modules[__name__])
    import biome_weapon_art
    out = {}
    for names in (globals(), vars(biome_weapon_art)):
        for n, f in names.items():
            if n.startswith(prefix) and callable(f):
                out[n[len(prefix):]] = f
    return out


def read_ids():
    def ids(folder):
        out = []
        for fn in sorted(os.listdir(os.path.join(DATA, folder))):
            if fn.endswith(".tres"):
                with open(os.path.join(DATA, folder, fn), encoding="utf-8") as f:
                    m = re.search(r'^id = &"([^"]+)"', f.read(), re.M)
                out.append(m.group(1) if m else fn[:-5])
        return out
    return ids("bases"), ids("uniques")


def build(preview=None):
    ICONS, HELD = painters("i_"), painters("h_")
    bases, uniques = read_ids()
    order = sorted(bases) + sorted(uniques)
    missing = [i for i in order if i not in ICONS]
    if missing:
        raise SystemExit("no icon painted for: " + ", ".join(missing))
    rows = (len(order) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * S, rows * S), (0, 0, 0, 0))
    rects = {}
    for n, iid in enumerate(order):
        c = Canvas()
        ICONS[iid](c)
        x, y = (n % COLS) * S, (n // COLS) * S
        sheet.alpha_composite(c.finish(), (x, y))
        rects[iid] = (x, y, S, S)
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "icons.png"))
    held = [i for i in order if i in HELD]
    hands = Image.new("RGBA", (COLS * S, (len(held) + COLS - 1) // COLS * S), (0, 0, 0, 0))
    grips = {}
    for n, iid in enumerate(held):
        c = Canvas()
        HELD[iid](c)
        grips[iid] = ((n % COLS) * S, (n // COLS) * S, S, S)
        hands.alpha_composite(c.finish(), grips[iid][:2])
    hands.save(os.path.join(OUT, "held.png"))
    lines = [
        "class_name ItemArtMeta",
        "## GENERATED by art/item_art.py: do not edit by hand. Item icons (one per item base and Celebrity",
        "## unique): the sheet, the icon size and each id's rect in it.",
        "",
        'const PATH := "res://assets/items/icons.png"',
        "const SIZE := 32",
        "const RECTS := {",
    ]
    for iid in order:
        x, y, w, h = rects[iid]
        lines.append('\t&"%s": Rect2i(%d, %d, %d, %d),' % (iid, x, y, w, h))
    lines += ["}", "", "## What a contestant holds, for weapons painted that way (WeaponArt.draw_held): lying along +x, the hand at GRIP.",
              'const HELD_PATH := "res://assets/items/held.png"', "const GRIP := Vector2(2, 16)", "const HELD := {"]
    for iid, rect in grips.items():
        lines.append('\t&"%s": Rect2i(%d, %d, %d, %d),' % ((iid,) + rect))
    lines.append("}")
    with open(os.path.join(OUT, "item_art_meta.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("ok: %d item icons (%d bases, %d uniques)" % (len(order), len(bases), len(uniques)))
    return sheet


if __name__ == "__main__":
    build()
    if len(sys.argv) > 1:
        # A look at the biome weapons: icons over held pictures, four times their size.
        import biome_weapon_art
        ids = [n[2:] for n in vars(biome_weapon_art) if n.startswith("i_")]
        ICONS, HELD = painters("i_"), painters("h_")
        look = Image.new("RGBA", (12 * 34, (len(ids) + 11) // 12 * 68), (52, 50, 62, 255))
        for n, iid in enumerate(ids):
            for k, fn in enumerate((ICONS[iid], HELD.get(iid))):
                if fn:
                    c = Canvas()
                    fn(c)
                    look.alpha_composite(c.finish(), (n % 12 * 34 + 1, (n // 12 * 2 + k) * 34 + 1))
        look.resize((look.width * 4, look.height * 4), Image.NEAREST).save(sys.argv[1])
