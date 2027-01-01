#!/usr/bin/env python3
"""The conversation portraits: one painted 84x98 bust for everybody who speaks (CastPortrait: the dialogue
box, the premiere's cast cards, the pause menu's Cast tab), and the contestants' own busts in parts that take
their colours in the game. Runs alone (needs Pillow and numpy):

    python3 art/portrait_art.py [preview.png] [--only=chad,mavis]      # from the repo root

Writes game/assets/portraits/portraits.png (8 per row, ids sorted), contestants.png with its key sheet
contestant_keys.png, and portrait_art_meta.gd (PortraitArtMeta). With a path, also a 4x contact sheet.
Then `dev.gd -- setup` to import.

A new character is a `p_<id>` function: backdrop, `p.figure(rim)`, then the sitter from back to front. The
brush is art/portrait_paint.py. What makes one theirs, in this order: a silhouette nobody else has (hair,
hat, shoulders), a place from their story behind them, a light from that place on their edge, and a face with
one feeling on it. The show-runners look right (they stand on the left of the box), everybody else looks left.
No two characters share a portrait (test_portraits).
"""
from __future__ import annotations

import math
import os
import sys

import numpy as np
from PIL import Image

from portrait_paint import INK, SS, TONES, H, W, Face, Paint, glasses, mix, panel, ramp, rgb, skin, torso

COLS = 8
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "assets", "portraits")
GOLD, BRASS, STEEL, WHITE = ramp("e8b848"), ramp("c08a3c", "2a1020"), ramp("9aa4b4"), ramp("ece8e0", "4a4668", "ffffff")
WOOD = ramp("6a4228")
FLAME = ["e86a20", "ff9a30", "ffb840", "ffd860", "fff0a0", "ffffe0"]
FONT = {"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111", "F": "111100110100100",
        "G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "K": "101101110101101", "L": "100100100100111", "M": "1000111011101011000110001", "N": "111101101101101",
        "O": "010101101101010", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010",
        "Y": "101101010010010", "0": "111101101101111", "2": "110001010100111", "1": "010110010010111", "?": "110001010000010"}


def text(p, x, y, words, color, a=1.0):
    """Five rows high; a letter is as wide as it needs."""
    for ch in words:
        bits = FONT.get(ch, "0" * 15)
        w = len(bits) // 5
        for i, bit in enumerate(bits):
            if bit == "1":
                p.px(x + i % w, y + i // w, color, a)
        x += w + 1


def rect(x0, y0, x1, y1):
    return [(x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0)]


def candle(p, x, y, h, w=4):
    p.part(rect(x - w / 2, y, x + w / 2, y + h), ramp("e8dcc0"), form=1.5, base=0.6, cast=0)
    p.part([(x + 0.3, y - 10), (x + w * 0.55, y - 3.5), (x, y), (x - w * 0.55, y - 3.5)], FLAME, form=2, base=0.7, cast=0)
    p.halo(x, y - 4, 20, 0.3)


def shoulders_cloth(p, n=8, amp=0.08, width=1.8, cx=42):
    p.flow([(cx - 25, 76), (cx - 21, 100)], [(cx + 25, 76), (cx + 21, 100)], n, amp, width)


def leaves(p, x0, y0, x1, y1, colors, n=60, r=3.0, base=0.4):
    """A bank of foliage: many small discs, lit from above."""
    p.part([(x0, y0 + 6), ((x0 + x1) / 2, y0 + 3), (x1, y0 + 6), (x1, y1 + 4, 0), (x0, y1 + 4, 0)], colors, form=3, base=base - 0.22, k=0.1, cast=0)
    for _ in range(n):
        x, y = p.rng.uniform(x0, x1), p.rng.uniform(y0, y1)
        p.part(p.oval(x, y, r * p.rng.uniform(0.7, 1.3), r * p.rng.uniform(0.5, 0.9), p.rng.uniform(-0.6, 0.6)), colors, form=1.5,
               base=base + p.rng.uniform(-0.1, 0.1) - 0.12 * (y - y0) / max(1, y1 - y0), k=0.4, cast=0.10, edge=0.05)


def shelves(p, rows, colors, step=7, wood="4a2e1e"):
    for y in rows:
        x = -3
        while x < 86:
            w = step + p.rng.randint(-1, 1)
            c = p.rng.choice(colors)
            p.part(rect(x, y - 16 + p.rng.randint(0, 5), x + w - 1, y + 7), ramp(c), form=1, base=0.3, k=0.2, cast=0.1)
            p.tone(rect(x + 1, y - 6, x + w - 2, y - 2), 0.16, 0)
            x += w
        p.part(rect(0, y + 7, 84, y + 10), ramp(wood), form=1, base=0.4)


def moustache(p, f, colors, w=10, h=4.5, droop=3.0, thick=1.0, lift=0.0):
    x, y = f.fx + f.d * 0.6, f.ny + f.h * 0.055 - lift
    p.part([(x, y - h * 0.3), (x + w * 0.5, y - h * 0.15), (x + w, y + droop), (x + w * 0.72, y + droop + h * 0.45 * thick), (x + w * 0.3, y + h * 0.62 * thick), (x, y + h * 0.35),
            (x - w * 0.3, y + h * 0.62 * thick), (x - w * 0.72, y + droop + h * 0.45 * thick), (x - w, y + droop), (x - w * 0.5, y - h * 0.15)],
           colors, form=2, base=0.52, cast=0.28)
    for s in (-1, 1):
        p.flow([(x + s, y - 1), (x + s * w * 0.6, y), (x + s * w, y + droop)], [(x + s, y + h * 0.5), (x + s * w * 0.5, y + h * 0.7), (x + s * w * 0.8, y + droop + h * 0.4)], 4, 0.16, 1.0)


def lanyard(p, x, y, color, card, top=64, spread=12):
    for s in (-1, 1):
        p.part(p.stroke([(x + s * spread, top), (x + s * 3, y)], 2.2), ramp(color), form=1, cast=0.15)
    p.part(rect(x - 7, y, x + 7, 100), ramp(card), form=1, base=0.62, k=0.1)


# --- Velocorp ------------------------------------------------------------------------------------------
def p_corporate_bro(p):
    """Chad: a corner office over a lit city, a swoop of blond, aviators, a fleece vest and a popped collar."""
    p.gradient(ramp("4a4a80", "0c1028", "ffb070"), 0.36, 0.3)
    p.tone(p.oval(64, 92, 60, 40), 0.35, 12, False)
    city = ramp("1c2444", "0a0c1c", "ffd27a", hi=0.8)
    for x, w, t in ((0, 11, 44), (12, 9, 30), (22, 8, 50), (56, 9, 34), (66, 10, 22), (77, 8, 40)):
        p.part(rect(x, t, x + w, 99), city, form=1, base=0.28, k=0.1, edge=0.05, cast=0)
        for yy in range(t + 3, 96, 4):
            for xx in range(x + 2, x + w - 1, 3):
                if p.rng.random() < 0.55:
                    p.tone(rect(xx, yy, xx + 1, yy + 2), 0.5, 0)
    p.figure("ffa050")
    torso(p, ramp("a9cdf0"), top=65, width=74)
    p.flow([(24, 70), (26, 98)], [(60, 70), (58, 98)], 6, 0.07, 2)
    vest = ramp("2c3e80")
    panel(p, [(2, 76), (14, 69), (29, 64), (37, 99), (0, 99)], vest, form=6)
    for i in range(4):
        p.crease([(0, 80 + i * 6), (36, 81 + i * 6)], -0.13, 1.4)
    panel(p, [(82, 76), (70, 69), (56, 64), (48, 99), (84, 99)], vest, form=6)
    for i in range(4):
        p.crease([(48, 81 + i * 6), (84, 80 + i * 6)], -0.13, 1.4)
    p.grid(60, 82, ["G...G", "G...G", ".G.G.", "..G.."], {"G": "ffd060"})
    f = Face(p, skin("e39a66"), top=15, chin=60, w=32, jaw=0.90, chinw=0.50, d=1, neck=16)
    white = ramp("e8eefc", "5a6aa0", "ffffff")
    panel(p, [(27, 56), (36, 69), (31, 75), (22, 66)], white)
    panel(p, [(58, 56), (47, 69), (51, 75), (62, 66)], white)
    f.nose(0.96, 0.9, 0.82)
    f.lines(1)
    p.crease([(f.fx + 1, f.chin - 3.5), (f.fx + 1, f.chin - 1)], -0.16, 1, 0.3, f.mask)
    hair = ramp("e8b440", "5a2c18", "fff6c0")
    p.part([f.at(-1.04, .52), f.at(-1.1, .3), f.at(-.95, .02), f.at(-.4, -.14), f.at(.4, -.17), f.at(1.05, -.09), f.at(1.28, .05), f.at(1.05, .17), f.at(.75, .22),
            f.at(.2, .20), f.at(-.35, .24), f.at(-.72, .32), f.at(-.8, .44), f.at(-.84, .56)], hair, base=.55, cast=.25)
    p.flow([f.at(-.98, .4), f.at(-.85, .0), f.at(0, -.10), f.at(1.1, -.02)], [f.at(-.82, .5), f.at(-.6, .24), f.at(.1, .16), f.at(1.0, .14)], 9, .2, 1.4)
    glasses(p, f, "aviator", "f0c860", 5.2, ("2a1c3c", "e88a50", 0.94))
    f.brows("a8702a", 2, 0, 1.5)
    f.mouth("grin", w=12, x=0.5, y=0.5)
    ex, ey = f.at(-1, .56)
    p.part(p.oval(ex, ey, 2.4, 3.0), ramp("2a2c38"), form=1, base=0.5)
    p.part(p.stroke([(ex + 1, ey + 2), (ex + 5, ey + 7), (ex + 9, ey + 9)], 1.3), ramp("2a2c38"), form=1)
    p.px(ex, ey - 1, "60e0ff")


def p_regional_manager(p):
    """The Regional Manager: a corner office that is also a drain. Navy suit, rubber waders, a combover and no neck."""
    p.gradient(ramp("4a5a4a", "0c1418"), 0.4, 0.2)
    brick = ramp("5a6450", "10161a", "c8e0a0")
    for y in range(0, 98, 8):
        for x in range(-8 + (y // 8 % 2) * 7, 90, 14):
            p.part(rect(x, y, x + 13, y + 7), brick, form=1, base=0.34 + p.rng.uniform(-.06, .06), k=0.2, cast=0)
    p.part(p.oval(66, 24, 21), ramp("7a8078"), form=2, base=0.45, cast=0.2)
    p.part(p.oval(66, 24, 16.5), ramp("10181a", "04080a"), form=2, base=0.3, cast=0)
    for i in range(3):
        p.crease([(60 + i * 5, 36), (59 + i * 6, 60), (60 + i * 6, 98)], 0.35, 3, 0.8, False, 0)
    p.halo(8, 20, 40, 0.2)
    p.figure("a8e070")
    torso(p, ramp("38488c"), top=69, width=80, slope=9)
    shoulders_cloth(p, 6)
    panel(p, [(33, 68), (42, 100), (51, 68)], WHITE, form=2)
    p.part([(39, 72, 0), (45, 72, 0), (44, 77, 0), (48, 100, 0), (36, 100, 0), (40, 77, 0)], ramp("c02a30"), form=2)
    lap = ramp("2c3a78")
    panel(p, [(33, 67), (24, 74), (29, 80), (26, 83), (38, 100), (39, 88)], lap)
    panel(p, [(51, 67), (60, 74), (55, 80), (58, 83), (46, 100), (45, 88)], lap)
    for a, b in (((14, 74), (19, 100)), ((70, 74), (65, 100))):
        p.part(p.stroke([a, b], 6, smooth=False), ramp("6a7440"), form=2, cast=.25)
        p.part(rect(b[0] - 3, 88, b[0] + 2.5, 93), BRASS, form=1)
    f = Face(p, skin("e0a488"), top=20, chin=67, w=39, jaw=1.02, chinw=0.62, cheek=1.06, neck=24, neck_y=78)
    p.part([f.at(.7, .87), f.at(.3, 1.06), f.at(-.3, 1.10), f.at(-.85, .95), f.at(-.98, .74), f.at(-.5, .92), f.at(.2, .94)], f.sk, form=2.5, base=.46, cast=0)
    f.nose(1.0, 1.25, 1.35)
    f.lines(2)
    hair = ramp("6a4a34", "1c0c14")
    p.part([f.at(-1.02, .58), f.at(-1.09, .3), f.at(-.98, .1), f.at(-.86, .24), f.at(-.86, .46), f.at(-.94, .6)], hair, form=2)
    p.part([f.at(-1.0, .22), f.at(-.8, .0), f.at(0, -.09), f.at(.8, .0), f.at(1.0, .2), f.at(.6, .10), f.at(0, .07), f.at(-.7, .16)], hair, form=2, base=.5)
    p.flow([f.at(-.9, .14), f.at(-.2, .0), f.at(.9, .12)], [f.at(-.8, .2), f.at(-.1, .07), f.at(.8, .14)], 6, .24, 1.1)
    moustache(p, f, ramp("5a3c2a", "1c0c14"), 9, 5, 2.4, 1.1)
    f.eyes("5a4a30", 2, 0, bags=1)
    f.brows("4a3020", 3, 1, -0.5, 0.4)
    f.mouth("frown", w=8, y=3)
    f.blush("d0503a", 0.3, 3)


def p_vp_of_synergy(p):
    """The VP of Synergy: a glass office, 212 slides, swept white hair and a chair he won't leave."""
    p.gradient(ramp("7aa0b8", "18243c", "ffffff"), 0.5, 0.35)
    p.part(rect(-2, 3, 46, 50), ramp("e4ecf0", "4a5a78", "ffffff"), form=1, base=.52, k=.1, cast=.2)
    for i, h in enumerate((8, 13, 10, 19, 24)):
        p.part(rect(i * 6, 48 - h, 4 + i * 6, 48), ramp("5a90b8"), form=1, base=.5, cast=0)
    p.part([(-2, 32, 0), (7, 22, 0), (12, 26, 0), (20, 11, 0), (16, 9, 0), (26, 4, 0), (28, 15, 0), (24, 13, 0), (13, 32, 0), (7, 28, 0), (-2, 38, 0)], ramp("e83a30"), form=1, base=.55, cast=.12)
    # The Big Chair.
    chair = ramp("6a2c28", "14060c")
    p.part([(21, 100, 0), (19, 46), (26, 17), (44, 9), (66, 14), (76, 42), (74, 100, 0)], chair, form=6, base=.42, cast=.25)
    for y in (24, 44, 64):
        for x in (27, 46, 67):
            p.spot(x, y, 1.6, 1.6, -.3, .5)
            p.crease([(x, y), (x + 10, y + 10)], -.12, 1.2)
            p.crease([(x, y), (x - 10, y + 10)], -.12, 1.2)
    p.figure("bfe8ff")
    torso(p, ramp("2a3c74"), top=67, width=74, slope=8)
    shoulders_cloth(p, 6, .07)
    panel(p, [(34, 66), (42, 98), (50, 66)], WHITE, form=2)
    p.part([(39, 70, 0), (45, 70, 0), (44, 75, 0), (47, 100, 0), (37, 100, 0), (40, 75, 0)], ramp("e8bc3c"), form=2)
    lap = ramp("20305e")
    panel(p, [(34, 64), (24, 71), (29, 77), (26, 80), (39, 100), (39, 84)], lap)
    panel(p, [(50, 64), (60, 71), (55, 77), (58, 80), (45, 100), (45, 84)], lap)
    panel(p, [(60, 84), (69, 82), (68, 87), (61, 88)], ramp("e85a78"), form=1)
    f = Face(p, skin("c88a5e"), top=16, chin=61, w=31, jaw=.86, chinw=.44, neck=14)
    f.nose(1.05, .95, .9, 1.0)
    f.lines(3)
    beard = ramp("e4e6ee", "4a4a78", "ffffff")
    p.part([f.at(.86, .66), f.at(.78, .86), f.at(.42, 1.0), f.at(.1, 1.06), f.at(-.4, 1.03), f.at(-.88, .84), f.at(-.98, .56), f.at(-.8, .7), f.at(-.45, .84), f.at(-.2, .76), f.at(.2, .745), f.at(.55, .76), f.at(.7, .78)],
           beard, form=2.5, base=.5, cast=.12)
    p.flow([f.at(-.9, .64), f.at(-.5, .92), f.at(.1, 1.0)], [f.at(-.7, .76), f.at(-.3, .88), f.at(.1, .9)], 5, .14, 1)
    hair = ramp("eceef4", "4a4a78", "ffffff")
    p.part([f.at(-.98, .56), f.at(-1.12, .3), f.at(-1.05, .0), f.at(-.5, -.16), f.at(.2, -.18), f.at(.85, -.06), f.at(1.05, .16), f.at(.98, .3), f.at(.8, .2), f.at(.35, .1), f.at(-.2, .17), f.at(-.7, .28), f.at(-.82, .46)],
           hair, base=.54, cast=.22)
    p.flow([f.at(.8, .2), f.at(.2, .06), f.at(-.5, .2), f.at(-.95, .5)], [f.at(.8, -.04), f.at(.1, -.16), f.at(-.7, -.06), f.at(-1.08, .3)], 9, .16, 1.3)
    f.eyes("6a8aa0", 2, 0, tilt=0)
    f.brows("d4d8e4", 2, 1, 0.5, 1.4, uneven=1)
    f.mouth("smirk", w=9)
    p.dash([f.at(-.98, .62), f.at(-.7, .8), f.at(-.05, .87)], "20222c")
    p.part(p.oval(*f.at(-1.0, .55), 2.2, 3.2), ramp("30343e"), form=1)


def p_facilities(p):
    """Gordon: thirty years of keeping the lights on. Racking, a hi-vis vest, a tie, and his own label on him."""
    p.gradient(ramp("50586a", "10121e"), .36, .2)
    for y in (30, 64, 96):
        x = -4
        while x < 84:
            w = p.rng.randint(13, 19)
            hh = p.rng.randint(13, 22)
            p.part(rect(x, y - hh, x + w, y), ramp(p.rng.choice(["b08a5a", "a07a4c", "c09a68"])), form=1, base=.36, k=.2, cast=.15)
            p.part(rect(x + 3, y - hh * .6, x + w - 3, y - hh * .6 + 4), ramp("f0ecd8"), form=1, base=.5, cast=0)
            x += w + 1
        p.part(rect(0, y, 84, y + 3), ramp("d86a28"), form=1, base=.45)
    p.val -= .06
    p.halo(16, 4, 50, .28)
    p.figure("d8e8ff")
    torso(p, ramp("dce4f0"), top=68, width=70, slope=10)
    shoulders_cloth(p, 8, .07)
    vest = ramp("e0dc28", "3a3810", "ffffb0")
    panel(p, [(5, 79), (15, 73), (31, 67), (37, 100), (4, 100)], vest, form=5)
    p.part([(4, 86, 0), (34, 86, 0), (35.5, 92, 0), (4, 92, 0)], ramp("d8dce4"), form=1, clip=p.mask)
    panel(p, [(79, 79), (69, 73), (53, 67), (47, 100), (80, 100)], vest, form=5)
    p.part([(80, 86, 0), (50, 86, 0), (48.5, 92, 0), (80, 92, 0)], ramp("d8dce4"), form=1, clip=p.mask)
    p.part([(39.5, 71, 0), (44.5, 71, 0), (43.5, 75, 0), (46, 100, 0), (38, 100, 0), (40.5, 75, 0)], ramp("8a2a34"), form=2)
    p.part(rect(51, 76, 76, 83), ramp("f6f4ea"), form=1, base=.7, k=.05)
    text(p, 52, 77, "GORDON", "2a2a3a")
    f = Face(p, skin("e2ac8c"), top=19, chin=63, w=31, jaw=.92, chinw=.46, cheek=1.02, neck=14)
    panel(p, [(33, 63), (41, 71), (34, 76), (29, 68)], WHITE, form=1.5)
    panel(p, [(52, 63), (43, 71), (50, 76), (56, 68)], WHITE, form=1.5)
    f.nose(1.05, 1.1, 1.15)
    f.lines(3)
    hair = ramp("8e9098", "2a2438")
    p.part([f.at(-1.0, .6), f.at(-1.12, .36), f.at(-1.0, .12), f.at(-.84, .24), f.at(-.84, .5)], hair, form=2)
    p.part([f.at(-1.0, .2), f.at(-.7, .0), f.at(0, -.07), f.at(.75, .02), f.at(.98, .2), f.at(.5, .1), f.at(-.1, .08), f.at(-.7, .17)], hair, form=2, base=.52)
    p.flow([f.at(-.9, .14), f.at(-.1, .0), f.at(.85, .12)], [f.at(-.8, .18), f.at(-.1, .07), f.at(.8, .15)], 6, .22, 1)
    f.eyes("6a5a40", 3, 0, tilt=1, bags=1)
    f.brows("7a7c86", 2, -1, 0.5)
    glasses(p, f, "square", "24242e", 5.4)
    f.mouth("worry", w=8)


def p_temp(p):
    """Temp #212, who is called Colin: an empty office at eight in the morning, a borrowed hoodie, a visitor's badge."""
    p.gradient(ramp("c8d0c4", "4a5a6a", "fffff0"), .55, .4)
    p.part(rect(50, 6, 84, 44), ramp("fce8b0", "c08a50", "ffffff"), form=1, base=.62, k=.05, cast=0)
    for y in range(8, 44, 5):
        p.part(rect(50, y, 84, y + 1.6), ramp("b8c0b8"), form=1, base=.55, cast=0)
    p.part(rect(0, 50, 84, 100), ramp("8a9ab0"), form=1, base=.45, k=.1, cast=0)
    p.part(rect(0, 48, 84, 51), ramp("5a6a80"), form=1, base=.5)
    p.tone(rect(3, 62, 22, 80), .16, .3)
    p.tone([(50, 51, 0), (84, 51, 0), (70, 100, 0), (36, 100, 0)], .14, 1)
    p.figure("ffe8a0")
    hood = ramp("7a86b0")
    p.part([(16, 74), (22, 60), (42, 57), (63, 60), (69, 74), (56, 82), (28, 82)], hood, form=4, base=.36)
    torso(p, hood, top=71, width=66, slope=10)
    shoulders_cloth(p, 9, .1, 2.2)
    f = Face(p, skin("c88c64"), top=19, chin=61, w=29, jaw=.80, chinw=.36, neck=11)
    p.part([(23, 66), (32, 68), (42, 78), (53, 68), (62, 66), (58, 78), (43, 88), (27, 78)], hood, form=3, base=.52)
    p.part(rect(41.4, 82, 42.8, 88), ramp("eceae0"), form=1)
    for x in (34, 50):
        p.part(p.stroke([(x, 80), (x + (x - 42) * .1, 94)], 1.4), WHITE, form=1)
    for s in (-1, 1):
        p.part(p.stroke([(42 + s * 14, 68), (42 + s * 3, 87)], 2), ramp("d83a48"), form=1, cast=.1)
    p.part(rect(33, 86, 51, 100), ramp("fafaf0"), form=1, base=.75, k=.05)
    p.part(rect(33, 86, 51, 89), ramp("d83a48"), form=1, base=.55, cast=0)
    text(p, 37, 91, "212", "3a3a52")
    f.nose(.92, .85, .85, turn=.5)
    hair = ramp("4a3024", "140a14", "d89a60")
    p.part([f.at(-1.0, .56), f.at(-1.2, .34), f.at(-1.24, .1), f.at(-1.0, -.06), f.at(-.8, -.2) + (0,), f.at(-.5, -.12), f.at(-.2, -.26) + (0,), f.at(.1, -.13), f.at(.5, -.2) + (0,), f.at(.7, -.06), f.at(1.14, .0) + (0,),
            f.at(1.04, .2), f.at(.98, .38), f.at(.8, .24) + (0,), f.at(.55, .3), f.at(.3, .18) + (0,), f.at(-.05, .28), f.at(-.3, .19) + (0,), f.at(-.6, .32), f.at(-.82, .4)], hair, base=.48, cast=.24)
    p.flow([f.at(-.2, -.1), f.at(-.9, .1), f.at(-1.05, .5)], [f.at(-.1, .1), f.at(-.6, .2), f.at(-.86, .46)], 6, .2)
    p.flow([f.at(-.1, -.12), f.at(.4, .0), f.at(.95, .22)], [f.at(-.1, .1), f.at(.2, .16), f.at(.7, .2)], 5, .2)
    f.eyes("5a7a3a", 4, 0)
    f.brows("3a2418", 2, -1, 2)
    f.mouth("gap", w=10)
    f.blush("d05a40", .25)


def p_dock_master(p):
    """The Dock Master: a hobgoblin as wide as his bay doors, a yard cap, and tusks he signs for things with."""
    p.gradient(ramp("5a5448", "14101a"), .4, .25)
    for y in range(0, 98, 6):
        p.part(rect(0, y, 84, y + 5), ramp("6a6e78"), form=1.2, base=.3, k=.3, cast=0)
    for i in range(-2, 9):
        p.part([(i * 14, 0, 0), (i * 14 + 7, 0, 0), (i * 14, 9, 0), (i * 14 - 7, 9, 0)], ramp("e8b828"), form=1, base=.42, cast=0)
    p.halo(74, 12, 46, .32)
    p.figure("ffb040")
    hide = ramp("7c9a4c", "1c2030", "f0f0a0")
    torso(p, ramp("e4cc2c", "3a2c10", "ffffb0"), top=68, width=92, slope=5, form=10)
    chest = p.mask
    p.flow([(8, 74), (12, 100)], [(76, 74), (72, 100)], 9, .09, 2)
    for x0, x1 in ((6, 20), (64, 78)):
        p.part(rect(x0, 66, x1, 100), ramp("d4dae0"), form=2, clip=chest, cast=.1)
    f = Face(p, hide, top=19, chin=68, w=42, jaw=1.10, chinw=.74, cheek=1.05, neck=30, neck_y=80, ear=False)
    for s, k in ((-1, 1.0), (1, .8)):
        x, y = f.at(s * .92, .5)
        o = f.d * s
        p.part([(x - o * 2, y - 4), (x + o * 12 * k, y - 13), (x + o * 19 * k, y - 20, 0), (x + o * 15 * k, y - 4), (x + o * 6, y + 5), (x - o * 2, y + 5)], hide, form=3, base=.46)
        p.part([(x + o * 1, y - 2), (x + o * 10 * k, y - 10), (x + o * 15 * k, y - 15, 0), (x + o * 11 * k, y - 4), (x + o * 4, y + 2)], ramp("a86a58", "2a1420"), form=2, base=.38, cast=0)
    panel(p, [(24, 70), (42, 82), (60, 70), (66, 76), (43, 94), (19, 76)], ramp("2a3458"), form=3)
    f.nose(1.02, 1.6, 1.5)
    f.lines(2)
    p.part([f.at(.62, .80), f.at(.3, .77), f.at(-.3, .77), f.at(-.72, .80), f.at(-.6, .86), f.at(0, .885), f.at(.5, .86)], ramp("2a0c18", "0c0408", "7a3040"), form=1, base=.3, clip=f.mask)
    for t, h in ((.46, 9), (-.5, 10.5)):
        x, y = f.at(t, .86)
        p.part([(x - 2.4, y + 1), (x - 1.8, y - h * .6), (x + .3, y - h, 0), (x + 2.2, y - h * .5), (x + 2.4, y + 1)], ramp("f0e4c0"), form=1.4, base=.6)
    for t in (-.2, 0, .2):
        x, y = f.at(t, .86)
        p.part([(x - 1.4, y, 0), (x, y - 3, 0), (x + 1.4, y, 0)], ramp("e0d4b0"), form=1)
    cap = ramp("2c3660")
    p.part([f.at(1.02, .3), f.at(1.1, .05), f.at(.6, -.18), f.at(-.3, -.24), f.at(-1.05, -.1), f.at(-1.12, .15), f.at(-1.0, .32), f.at(0, .24)], cap, form=5, base=.5)
    p.part([f.at(1.2, .37), f.at(.9, .27), f.at(0, .22), f.at(-.7, .27), f.at(-.6, .34), f.at(.3, .35), f.at(1.0, .43)], ramp("181c30"), form=1.6, base=.45, cast=.34)
    p.part(p.oval(*f.at(.12, .1), 4, 4.4), GOLD, form=2, base=.6)
    p.part(p.oval(*f.at(.12, .1), 1.6), ramp("7a2020"), form=1)
    f.eyes("f0c020", 2, -1, white="f8f0a0", tilt=-1)
    f.brows("2a3420", 3, 2, -1.2, 0)


# --- Gravemark -------------------------------------------------------------------------------------------
def p_auteur(p):
    """Viktor Gravemark: by candlelight only. A beret at a festival angle, smoked glasses, a long red scarf."""
    p.gradient(ramp("2c3450", "080812", "ffb060"), .34, .16)
    p.part(p.oval(18, 20, 11), ramp("d8d4c0", "4a5070", "ffffff"), form=5, base=.5, cast=0)
    for c in ((14, 17, 2.5), (22, 24, 3), (19, 13, 1.5)):
        p.spot(c[0], c[1], c[2], c[2], -.12, .8)
    candle(p, 74, 50, 60, 5)
    candle(p, 81, 64, 60, 4)
    candle(p, 64, 66, 60, 4)
    p.figure("ffa048")
    torso(p, ramp("2a2838", "08060e", "b0a0c8"), top=66, width=62, slope=12)
    shoulders_cloth(p, 7, .09)
    f = Face(p, skin("dcc0ac", "3a2038"), top=16, chin=62, w=28, jaw=.70, chinw=.28, cheek=.98, d=1, neck=11)
    p.part([(33, 63), (43, 66), (53, 62), (54, 72), (43, 77), (32, 73)], ramp("2a2838", "08060e", "b0a0c8"), form=3)
    scarf = ramp("b82230", "2c0414", "ff9a70")
    p.part([(28, 68), (42, 74), (58, 66), (64, 72), (58, 80), (43, 85), (27, 80), (22, 73)], scarf, form=3.5)
    p.flow([(26, 71), (42, 77), (60, 69)], [(27, 78), (42, 83), (60, 77)], 5, .14)
    p.part([(48, 79), (60, 77), (66, 100, 0), (50, 100, 0)], scarf, form=3)
    p.flow([(51, 80), (53, 100)], [(59, 79), (63, 100)], 4, .14)
    f.nose(1.1, .85, .8, 1.2)
    f.lines(1)
    hair = ramp("3a2c2c", "0c060c", "e0a070")
    p.part([f.at(-.9, .2), f.at(-1.08, .4), f.at(-1.12, .7), f.at(-1.2, .88), f.at(-.98, .84), f.at(-.86, .6), f.at(-.82, .4)], hair, form=2)
    p.flow([f.at(-.9, .3), f.at(-1.0, .6), f.at(-1.1, .84)], [f.at(-.85, .4), f.at(-.9, .6), f.at(-.95, .8)], 4, .2, 1)
    p.part([f.at(.36, .885), f.at(.3, 1.0), f.at(.16, 1.12) + (0,), f.at(-.02, 1.0), f.at(-.06, .885), f.at(.15, .90)], hair, form=1.6, base=.45)
    p.part(p.stroke([f.at(.16, .775), f.at(.4, .77), f.at(.62, .70)], 1.5, True), hair, form=1)
    p.part(p.stroke([f.at(.16, .775), f.at(-.06, .77), f.at(-.28, .70)], 1.5, True), hair, form=1)
    beret = ramp("302c40", "08060e", "c8a8b8")
    p.part([f.at(1.0, .22), f.at(1.02, .08), f.at(.5, -.12), f.at(-.4, -.2), f.at(-1.3, -.12), f.at(-1.62, .08), f.at(-1.4, .28), f.at(-.9, .3), f.at(0, .2)], beret, form=5, base=.48, cast=.3)
    p.crease([f.at(.6, .0), f.at(-.4, -.02), f.at(-1.3, .14)], -.14, 2, .8)
    p.part(p.stroke([f.at(-.3, -.17), f.at(-.26, -.26)], 2.2), beret, form=1)
    glasses(p, f, "round", "0c0a14", 4.8, ("0c0a18", "3a2438", 1.0), shine=False)
    for cx in (f.near, f.far):
        p.grid(cx + 0.4, f.ey - 1.4, ["f.", "fF", "Ff"], {"f": "ff9a30", "F": "ffe890"})
    f.brows("2c2020", 1, -2, 1.5)
    f.mouth("flat", w=6)


def _lady(p, ghost=False):
    if ghost:
        p.gradient(ramp("2c4a68", "080c1c", "c8fff0"), .36, .2)
        for x, w in ((6, 13), (30, 12), (66, 13)):
            p.part([(x, 96, 0), (x, 22), (x + w / 2, 10, 0), (x + w, 22), (x + w, 96, 0)], ramp("5a8ab0", "10203c", "f0ffff"), form=1, base=.5, k=.1, cast=0)
            p.part(rect(x + w / 2 - .6, 12, x + w / 2 + .6, 96), ramp("182440"), form=1, cast=0)
            for y in (30, 50, 70):
                p.part(rect(x, y, x + w, y + 1.2), ramp("182440"), form=1, cast=0)
    else:
        p.gradient(ramp("5a1c34", "12081a", "ff9a60"), .45, .25)
        for x in range(-2, 90, 12):
            p.crease([(x, 0), (x + 1, 98)], -.10, 4, 1, False, False)
            for y in range(6 + (x // 12 % 2) * 8, 98, 16):
                p.spot(x + 6, y, 2.2, 3.4, .09, .6, False)
        p.part([(6, 60), (18, 60), (13.5, 66), (13.5, 99, 0), (10.5, 99, 0), (10.5, 66)], ramp("a87c34"), form=1.5)
        candle(p, 12, 34, 26, 4.4)
    p.figure("a0ffe8" if ghost else "ff8a4a")
    sk = ramp("9ad0d8", "1c3060", "f4ffff") if ghost else ramp("d8d4e0", "3a2c58", "ffffff")
    torso(p, sk, top=68, width=60, slope=10)
    f = Face(p, sk, cx=43, top=17, chin=60, w=28, jaw=.72, chinw=.26, cheek=1.0, neck=10.5, ear=False)
    p.crease([(30, 74), (38, 79), (43, 81)], -.14, 1.4, .6, False)
    p.crease([(60, 74), (50, 79), (45, 81)], -.14, 1.4, .6, False)
    gown = ramp("4a90a8", "0c1838", "e0fff8") if ghost else ramp("a01c40", "1c0618", "ff9a90")
    p.part([(8, 82), (20, 78), (33, 84), (43, 89), (54, 84), (66, 78), (78, 82), (82, 99, 0), (4, 99, 0)], gown, form=5)
    p.flow([(16, 80), (20, 99)], [(70, 80), (66, 99)], 9, .12, 1.8)
    lace = ramp("70b8c8", "1c3060", "ffffff") if ghost else ramp("e8c0c8", "4a1838", "ffffff")
    for i in range(12):
        t = i / 11
        x = 12 + 60 * t
        y = 80.5 + 8 * math.sin(math.pi * t) - (1.5 if .2 < t < .8 else 0)
        p.part(p.oval(x, y, 3.2, 2.4), lace, form=1.4, base=.5, cast=.12)
    p.part([(35, 64), (43, 67.5), (52, 64), (52, 68), (43, 71.5), (35, 68)], ramp("1c4058" if ghost else "2a1a30"), form=1.5)
    p.part(p.oval(43, 72.5, 2.6, 3.2), ramp("60f0d8" if ghost else "d82a48", "3a0418", "ffd0d0"), form=1.5, base=.6)
    f.nose(1.0, .8, .7, .5)
    hair = ramp("4a7a98", "0c1430", "d8fff8") if ghost else ramp("2c2038", "080410", "a890c8")
    if ghost:  # it has come down, and it isn't obeying gravity
        p.part([f.at(1.02, .55), f.at(1.12, .3), f.at(.9, .02), f.at(.3, -.1), f.at(-.5, -.1), f.at(-1.2, .0), f.at(-1.9, .1), f.at(-2.5, -.12) + (0,), f.at(-2.1, .32), f.at(-2.6, .52) + (0,), f.at(-1.7, .62), f.at(-2.1, .98) + (0,),
                f.at(-1.2, .85), f.at(-.95, .62), f.at(-.9, .42), f.at(-.55, .24), f.at(.1, .13), f.at(.6, .2), f.at(.88, .36)], hair, form=4, base=.45)
        p.flow([f.at(.1, .1), f.at(-.7, .2), f.at(-1.1, .6), f.at(-1.9, .9)], [f.at(.1, -.08), f.at(-.8, -.02), f.at(-1.6, .15), f.at(-2.4, -.05)], 12, .2)
    else:
        p.part([f.at(1.02, .55), f.at(1.12, .3), f.at(.9, .02), f.at(.3, -.1), f.at(-.5, -.1), f.at(-1.1, .08), f.at(-1.3, .4), f.at(-1.22, .7), f.at(-1.05, .82), f.at(-.95, .62), f.at(-.9, .42), f.at(-.55, .24), f.at(.1, .13),
                f.at(.6, .2), f.at(.88, .36)], hair, form=4, base=.42)
        p.flow([f.at(.1, .1), f.at(-.7, .2), f.at(-1.05, .5), f.at(-1.05, .78)], [f.at(.1, -.08), f.at(-.8, -.02), f.at(-1.25, .35), f.at(-1.15, .75)], 7, .2)
        bx, by = f.at(-.35, -.2)
        p.part(p.oval(bx, by, 9, 7), hair, form=4, base=.45)
        p.flow([(bx - 8, by), (bx, by - 6), (bx + 8, by)], [(bx - 8, by + 2), (bx, by + 5), (bx + 8, by + 2)], 6, .2)
    p.flow([f.at(.1, .1), f.at(.7, .18), f.at(.95, .4)], [f.at(.1, -.08), f.at(.8, .02), f.at(1.05, .35)], 5, .2)
    p.part([f.at(.85, .17), f.at(.1, .04), f.at(-.8, .13), f.at(-.8, .08), f.at(-.5, .0), f.at(-.3, -.03), f.at(-.1, -.13) + (0,), f.at(.1, -.04), f.at(.5, .02), f.at(.8, .1)], ramp("b0f0e0", "1c4060", "ffffff") if ghost else GOLD, form=1, base=.6)
    p.part(p.oval(*f.at(-.08, .015), 1.7), ramp("60f0d8" if ghost else "d82a48", "3a0418", "ffd0d0"), form=1, base=.6)
    if not ghost:
        p.part(p.oval(*f.at(-.93, .74), 1.6), ramp("f4ecec"), form=1, base=.6)
    f.eyes("e0fff0" if ghost else "9a3a5a", 3, -1, lash=True, shadow="3a70a0" if ghost else "8a5a8a", tilt=-1, white="f0fff8" if ghost else "f4efe4")
    f.brows("1c3858" if ghost else "241828", 1, 2, 1.5, 2)
    f.mouth("frown", lip="3a88a0" if ghost else "b01838", w=7)
    p.px(f.near + 3, f.my - 3, "241828")


def p_lady_hollowmere(p):
    """Lady Hollowmere, twenty years ready to die: porcelain, garnets and candlelight."""
    _lady(p)


def p_lady_ghost(p):
    """The late Lady Hollowmere, furious about it: the same face by moonlight, with its hair down."""
    _lady(p, True)


def _edmund(p, unmasked):
    """Edmund and the Intern are one man: the same face, once you have seen it with the hair out of its eyes."""
    if unmasked:
        p.gradient(ramp("8ab0c8", "2c3c60", "fff4d0"), .62, .4)
        p.part(p.oval(68, 30, 40, 20), ramp("ffe0a8", "c88a70", "ffffff"), form=9, base=.6, cast=0)
        leaves(p, -4, 70, 90, 100, ramp("5a7a4a"), 40, 4)
        p.part([(8, 66, 0), (8, 44, 0), (14, 36, 0), (20, 44, 0), (20, 66, 0)], ramp("5a5a78"), form=1, base=.45, cast=0)
        p.part(rect(20, 50, 40, 68), ramp("5a5a78"), form=1, base=.4, cast=0)
        p.tone(rect(12, 47, 15, 52), .5, 0)
        p.tone(rect(26, 55, 29, 60), .5, 0)
    else:
        p.gradient(ramp("4a4038", "100c14", "ffd890"), .4, .22)
        p.part(rect(0, 10, 84, 24), WOOD, form=2, base=.36)
        for x in (6, 22, 62, 78):  # the servants' bells
            p.part(p.stroke([(x, 24), (x + 3, 27), (x, 30)], 1.6), BRASS, form=1, base=.4)
            p.part([(x - 1, 30), (x + 1, 30), (x + 4.4, 39, 0), (x - 4.4, 39, 0)], BRASS, form=2, base=.5)
            p.part(rect(x - 4, 14, x + 4, 18), ramp("e0d4b0"), form=1, base=.45, cast=0)
        p.halo(20, 60, 44, .22)
    p.figure("fff0c0" if unmasked else "e8a858")
    shirt = ramp("ece4d4", "4a4060", "ffffff")
    torso(p, shirt, top=68, width=60, slope=12)
    shoulders_cloth(p, 9, .1)
    f = Face(p, skin("e4b494"), top=18, chin=61, w=27.5, jaw=.76, chinw=.30, cheek=.95, neck=10.5)
    if unmasked:
        coat = ramp("4a5c80")
        panel(p, [(11, 80), (21, 73), (33, 67), (38, 100), (8, 100)], coat, form=4)
        panel(p, [(73, 80), (63, 73), (52, 67), (46, 100), (76, 100)], coat, form=4)
        panel(p, [(34, 62), (40, 74), (33, 80), (28, 68)], shirt, form=2)
        panel(p, [(51, 62), (45, 74), (52, 80), (57, 68)], shirt, form=2)
    else:
        coat = ramp("38303e", "0c0812", "c0a0a0")
        panel(p, [(17, 77), (30, 68), (40, 86), (41, 100), (12, 100)], coat, form=4)
        panel(p, [(67, 77), (54, 68), (44, 86), (43, 100), (72, 100)], coat, form=4)
        panel(p, [(34, 63), (42, 71), (36, 77), (30, 68)], shirt, form=2)
        panel(p, [(51, 63), (43, 71), (49, 77), (55, 68)], shirt, form=2)
        p.dash([(34, 69), (42, 83)], "6a5a48")
        p.dash([(50, 69), (43, 83)], "6a5a48")
        p.part(p.oval(42.5, 86, 3.4), GOLD, form=1.4, base=.6)
        p.part(p.oval(42.5, 86, 1.3), ramp("2a2028"), form=1, cast=0)
        p.part(rect(41.7, 89, 43.4, 98), GOLD, form=1, base=.6)
        p.part(rect(43, 94, 46, 97), GOLD, form=1, base=.55)
    f.nose(1.02, .8, .75, .4)
    hair = ramp("4c3226", "10080e", "d89c68") if unmasked else ramp("3e2c28", "0e080e", "b88a68")
    if unmasked:
        p.part([f.at(-.98, .62), f.at(-1.16, .4), f.at(-1.14, .1), f.at(-.7, -.1), f.at(0, -.16), f.at(.7, -.08), f.at(1.06, .1), f.at(1.04, .38), f.at(.9, .3), f.at(.66, .16), f.at(.4, .3) + (0,), f.at(.2, .17), f.at(-.3, .25), f.at(-.8, .38), f.at(-.84, .54)],
               hair, base=.5, cast=.2)
        p.flow([f.at(.4, .08), f.at(-.3, .1), f.at(-.85, .34), f.at(-.92, .58)], [f.at(.7, -.05), f.at(-.2, -.14), f.at(-1.05, .06), f.at(-1.08, .44)], 9, .18)
    else:
        p.part([f.at(-.98, .7), f.at(-1.2, .5), f.at(-1.22, .1), f.at(-.7, -.12), f.at(0, -.18), f.at(.7, -.1), f.at(1.12, .12), f.at(1.1, .5), f.at(.94, .62) + (0,), f.at(.84, .4), f.at(.7, .52), f.at(.52, .60) + (0,), f.at(.3, .5), f.at(.1, .3),
                f.at(-.2, .36) + (0,), f.at(-.35, .26), f.at(-.7, .38), f.at(-.86, .56)], hair, base=.44, cast=.26)
        p.flow([f.at(-.2, -.14), f.at(-.9, .1), f.at(-1.1, .6)], [f.at(-.1, .12), f.at(-.6, .24), f.at(-.9, .54)], 6, .2)
        p.flow([f.at(-.1, -.14), f.at(.6, .1), f.at(.92, .5)], [f.at(-.1, .1), f.at(.15, .26), f.at(.5, .54)], 7, .2)
    f.eyes("6a8a6a", 3, 0, tilt=1, bags=0 if unmasked else 1)
    f.brows("3a241c", 1, -1, 1)
    f.mouth("smile" if unmasked else "flat", w=7)
    if unmasked:
        f.blush("d8705a", .22)
    else:  # soot, or dust; he does the grates as well
        for x, y in ((-3, 3), (-2, 3), (-4, 4), (-3, 4), (-1, 4)):
            p.px(f.near + x + 2, f.ey + y + 3, "5a4848", .45)


def p_intern(p):
    """The Intern: under the servants' bells, hair in his eyes, the clock key on a string."""
    _edmund(p, False)


def p_edmund(p):
    """Edmund Hollowmere, out of the house at last: daylight, his own coat, and you can see his eyes."""
    _edmund(p, True)


def p_missing_poster(p):
    """Nobody has a photograph of Edmund. The poster has been up for twenty years, and look at the hair on it."""
    p.gradient(WOOD, .36, .26)
    for x in range(0, 90, 14):
        p.crease([(x, 0), (x, 98)], -.25, 1.6, .3, False, False)
        p.flow([(x + 2, 0), (x + 4, 50), (x + 2, 98)], [(x + 12, 0), (x + 10, 50), (x + 12, 98)], 5, .06, 1, False)
    paper = ramp("dcc49a", "4a3030", "fff4d8")
    p.part([(12, 6, 0), (70, 4, 0), (73, 9), (72, 50), (74, 92), (70, 94, 0), (46, 92), (40, 95), (13, 93, 0), (11, 60), (14, 30)], paper, form=3, base=.56, k=.3, cast=.4, drop=(2, 3))
    p.crease([(12, 48), (73, 50)], -.12, 1.4)
    p.crease([(42, 5), (41, 94)], -.08, 1.4)
    p.tone([(56, 78), (74, 70), (76, 96), (52, 96)], -.12, 3)
    p.part(rect(22, 24, 63, 74), ramp("b89a70", "3a2428"), form=2, base=.46, k=.15, cast=0)
    ph = p.mask
    sep = ramp("6a4a3a", "24141c", "d8b080")
    p.part([(24, 76, 0), (27, 66), (37, 61), (48, 61), (58, 66), (61, 76, 0)], sep, form=4, base=.38, clip=ph, cast=0)
    p.part(p.oval(42.5, 47, 9.5, 13), sep, form=5, base=.46, clip=ph, cast=0)
    p.part([(31, 53), (30, 40), (35, 31), (43, 29), (52, 32), (55, 42), (54, 53, 0), (51, 44), (45, 52, 0), (41, 43), (36, 44), (33, 50)], ramp("3e2a26", "140a12"), form=3, base=.4, clip=ph, cast=0)
    p.part(p.oval(42, 7, 2.2), ramp("a8a8b0"), form=1, base=.6)
    text(p, 27, 14, "MISSING", "7a1c20")
    text(p, 27, 79, "20 YEARS", "5a3a34")
    for i in range(3):
        p.dash([(24, 87 + i * 2), (60 - i * 9, 87 + i * 2)], "8a6a52", .6)


def p_ossuary_curator(p):
    """The Ossuary Curator: the dial he keeps behind him like a halo, bone above, brass below, one lens."""
    p.gradient(ramp("3a3440", "0c0810", "ffd890"), .32, .16)
    for x, y in ((6, 74), (18, 80), (70, 78), (80, 70), (2, 88), (84, 86)):
        p.part(p.oval(x, y, 6.5, 6), ramp("b8ac90"), form=3, base=.36, cast=.2)
        for s in (-2.4, 2.4):
            p.spot(x + s, y + .6, 1.6, 1.8, -.4, .3)
        p.spot(x, y + 3.4, .8, 1, -.3, .3)
    p.part(p.oval(43, 34, 35), WOOD, form=3, base=.42)
    p.part(p.oval(43, 34, 32), BRASS, form=2, base=.5)
    p.part(p.oval(43, 34, 29.5), ramp("ecdfb8", "5a4038", "fffbe8"), form=8, base=.48, k=.25)
    for i in range(12):
        a = i / 12 * math.tau
        r0, r1 = (23, 28) if i % 3 == 0 else (25, 28)
        p.part(p.stroke([(43 + r0 * math.sin(a), 34 - r0 * math.cos(a)), (43 + r1 * math.sin(a), 34 - r1 * math.cos(a))], 2 if i % 3 == 0 else 1.2, smooth=False), ramp("3a2430"), form=1, cast=0)
    p.part(p.stroke([(43, 34), (65, 17)], 1.8, smooth=False), ramp("2a1c2c"), form=1, cast=.15)
    p.part(p.stroke([(43, 34), (22, 24)], 2.4, smooth=False), ramp("2a1c2c"), form=1, cast=.15)
    p.figure("ffc860")
    torso(p, ramp("38343c", "0c0810", "d0b890"), top=68, width=62, slope=11)
    shoulders_cloth(p, 7, .1)
    panel(p, [(33, 68), (42, 98), (51, 68)], ramp("7a5a34"), form=3)
    panel(p, [(34, 66), (42, 78), (50, 66)], WHITE, form=2)
    panel(p, [(37, 69), (42, 72), (47, 69), (47, 76), (42, 73), (37, 76)], ramp("7a2430"), form=1.5)
    bone = ramp("d8ccae", "3a2838", "fffcec")
    f = Face(p, bone, cx=43, top=16, chin=52, w=27, jaw=.8, chinw=.5, cheek=.96, neck=8, neck_y=70, ear=False)
    for i in range(5):  # the neck is a stack of washers
        p.part(p.oval(44, 57 + i * 2.6, 6.2, 1.9), BRASS, form=1.2, base=.5)
    # Brass from the cheekbones down: a jaw on a hinge.
    p.part([f.at(.92, .78), f.at(.7, 1.04), f.at(.34, 1.22), f.at(-.3, 1.22), f.at(-.86, 1.0), f.at(-.98, .7), f.at(-.6, .84), f.at(0, .90), f.at(.6, .86)], BRASS, form=3.5, base=.5, cast=.25)
    p.part(p.oval(*f.at(-.8, .76), 2.8), GOLD, form=1.4, base=.6)
    p.px(*f.at(-.8, .76), "4a2c20")
    for i in range(6):
        x = f.at(.44 - i * .18, 0)[0]
        p.part(rect(x - 1, f.top + f.h * .87, x + 1, f.top + f.h * .97), ramp("ece4cc"), form=1, base=.58, cast=.1)
    for q in ((.5, 1.1), (-.55, 1.06)):
        p.px(*f.at(*q), "5a3420")
    # Bone: hollow sockets, no nose to speak of, a crack.
    nx, ny = f.at(.22, .72)
    p.part([(nx, ny - 4), (nx + 2.2, ny + 1.4), (nx, ny + .6), (nx - 2, ny + 1.4)], ramp("2a1a28"), form=1, base=.3, cast=0)
    for cx, r in ((f.near, 4.6), (f.far, 3.9)):
        p.part(p.oval(cx, f.ey - 1, r, 4.4), ramp("2a1a28", "0c0610", "8a5a40"), form=2, base=.25, cast=0)
    x, y = f.near, f.ey - 1
    p.part(p.oval(x, y, 5.6), GOLD, form=1, base=.6)
    p.part(p.oval(x, y, 4.0), ramp("4ab0b0", "0c2030", "e8ffff"), form=3, base=.5, cast=0)
    p.px(x - 1, y - 2, "ffffff")
    p.px(x - 2, y - 1, "ffffff", .7)
    p.grid(f.far - 1, f.ey - 2, ["oo", "oO"], {"o": "ff9a30", "O": "ffe080"})
    p.dash([(x + 5, y + 2), (x + 8, y + 12), (x + 5, y + 26), (54, 78)], "e8c060")
    p.dash([f.at(.3, .06), f.at(.14, .16), f.at(.24, .24), f.at(.1, .34)], "6a5a58")
    hair = ramp("9a9490", "2a2030", "ffffff")
    p.part([f.at(-.86, .66), f.at(-1.1, .5), f.at(-1.12, .2), f.at(-.7, -.02), f.at(-.2, -.07), f.at(.1, .0), f.at(-.4, .12), f.at(-.8, .32), f.at(-.8, .52)], hair, form=2.5, base=.5)
    p.flow([f.at(-.1, -.02), f.at(-.7, .1), f.at(-.95, .55)], [f.at(-.2, -.06), f.at(-.9, .02), f.at(-1.08, .4)], 5, .2, 1)


def p_solicitor(p):
    """Mr. Thrushwood: a wet window at midnight, deed boxes, side-whiskers and a very high collar."""
    p.gradient(ramp("3a4458", "0c0e1a", "e8d8a0"), .36, .22)
    p.part(rect(48, 2, 82, 58), ramp("5a4030"), form=1.5, base=.4)
    for x in (51, 67):
        for y in (5, 32):
            p.part(rect(x, y, x + 13, y + 24), ramp("4a6a90", "0c1428", "e0f0ff"), form=1, base=.36, k=.1, cast=0)
            for i in range(6):
                q = p.rng.uniform(x + 1, x + 12), p.rng.uniform(y, y + 16)
                p.crease([q, (q[0] - 1.5, q[1] + 7)], .28, 1, .2)
    for y, t in ((22, "H"), (44, "O"), (66, "L"), (88, "M")):
        p.part(rect(-2, y - 18, 24, y), ramp("34403c"), form=1.5, base=.42)
        p.part(rect(4, y - 12, 18, y - 5), ramp("d8c48a"), form=1, base=.5, cast=0)
        text(p, 9, y - 11, t, "3a2a30")
    p.figure("b8d0ff")
    coat = ramp("2c2834", "08060e", "a8a0b8")
    torso(p, coat, top=69, width=54, slope=14)
    shoulders_cloth(p, 6, .09)
    panel(p, [(35, 68), (42, 94), (49, 68)], WHITE, form=2)
    f = Face(p, skin("d8b498", "40243c"), top=14, chin=62, w=26, jaw=.70, chinw=.34, cheek=.92, neck=9.5)
    panel(p, [(32, 58), (41, 66), (41, 75), (32, 71)], WHITE, form=1.5)
    panel(p, [(52, 58), (43, 66), (43, 75), (52, 71)], WHITE, form=1.5)
    p.part([(33, 71), (42, 73), (51, 71), (52, 76), (45, 77), (48, 86, 0), (42, 82), (36, 86, 0), (39, 77), (32, 76)], ramp("343048"), form=2)
    panel(p, [(32, 70), (22, 78), (30, 84), (40, 100), (38, 86)], ramp("221e2a", "08060e", "a8a0b8"))
    panel(p, [(52, 70), (62, 78), (54, 84), (44, 100), (46, 86)], ramp("221e2a", "08060e", "a8a0b8"))
    f.nose(1.14, .85, .95, 1.6)
    f.lines(4)
    grey = ramp("b4b4c0", "38344c", "ffffff")
    for s, k in ((-1, 1.0), (1, .72)):
        p.part([f.at(s * .98, .3), f.at(s * 1.1, .42), f.at(s * (1.02 + .18 * k), .62), f.at(s * (.98 + .22 * k), .78), f.at(s * .84, .88), f.at(s * .56, .84), f.at(s * .80, .66), f.at(s * .84, .44)], grey, form=2.5, base=.52)
        p.flow([f.at(s * 1.0, .4), f.at(s * 1.1, .6), f.at(s * 1.15, .85)], [f.at(s * .88, .5), f.at(s * .84, .7), f.at(s * .7, .86)], 5, .2, 1)
    p.spot(*f.at(-.25, .12), 5, 2.6, .2, 1.2, f.mask)
    f.eyes("7a8a9a", 2, 0, bags=1)
    f.brows("b0b0bc", 2, 0, 0, 1.6)
    glasses(p, f, "round", "d8b050", 4.2, y=.6)
    p.dash([(f.near + 4, f.ey + 3), (f.near + 6, f.ey + 14), (f.near + 3, 74)], "14101c")
    f.mouth("purse", w=6)


def p_cousin(p):
    """Cousin Percival: the lawn he means to put forty flats on, a hunting cap, tweed and a surveyor's tape."""
    p.gradient(ramp("a8b8c0", "3a4a6a", "fff0d0"), .6, .5)
    p.part([(-2, 44), (20, 38), (50, 42), (86, 36), (86, 100, 0), (-2, 100, 0)], ramp("5e8a44", "14282c", "e8f0a0"), form=6, base=.46, cast=0)
    for i in range(5):
        p.tone([(i * 20 - 10, 100, 0), (i * 20, 100, 0), (38 + i * 4, 42, 0), (36 + i * 4, 42, 0)], .08, .4, False)
    for x, y, s in ((8, 50, 1.4), (22, 43, .8), (72, 44, 1.0)):
        p.part(rect(x, y - 14 * s, x + 1.6, y + 10 * s), WOOD, form=1, cast=0)
        p.part([(x + 1.4, y - 14 * s, 0), (x + 1.4 + 9 * s, y - 10.5 * s, 0), (x + 1.4, y - 7 * s, 0)], ramp("e8582a"), form=1, base=.55, cast=0)
    p.figure("fff0b0")
    tweed = ramp("9a7e4c", "2a1c20", "ffeab0")
    torso(p, tweed, top=69, width=76, slope=9)
    for i in range(12):
        p.crease([(i * 8 - 6, 66), (i * 8 - 6, 100)], -.08, 1.2, .3, taper=0)
        p.crease([(0, 66 + i * 5), (84, 66 + i * 5)], .07, 1, .3, taper=0)
    panel(p, [(32, 68), (42, 100), (52, 68)], ramp("b84a34"), form=3)
    for y in (84, 91):
        p.part(p.oval(42, y, 1.4), GOLD, form=1, base=.6)
    panel(p, [(35, 67), (42, 80), (50, 67)], ramp("f0ead8"), form=2)
    p.part([(37, 71), (42, 74), (47, 71), (47.6, 77), (42, 75.4), (36.4, 77)], ramp("3a6a4a"), form=1.5)
    f = Face(p, skin("eca488"), top=22, chin=66, w=37, jaw=1.0, chinw=.56, cheek=1.08, neck=19, neck_y=76)
    p.part([f.at(.7, .9), f.at(.2, 1.07), f.at(-.4, 1.07), f.at(-.85, .92), f.at(-.4, .93), f.at(.2, .94)], f.sk, form=2, base=.5, cast=0)
    tape = ramp("f0cc38")
    for a in ([(23, 70), (28, 82), (29, 100)], [(62, 70), (57, 82), (55, 100)]):
        p.part(p.stroke(a, 5), tape, form=1.4, base=.56)
        for i in range(7):
            y = 74 + i * 4
            x = a[0][0] + (a[2][0] - a[0][0]) * min(1, (y - 70) / 14)
            p.dash([(x, y), (x + 2, y)], "5a4420", .8)
    f.nose(.92, 1.1, 1.15, turn=1.0)
    f.lines(1)
    hair = ramp("b06a34", "34101a", "ffd890")
    p.part([f.at(-.94, .66), f.at(-1.08, .46), f.at(-1.02, .26), f.at(-.84, .3), f.at(-.86, .56)], hair, form=2)
    moustache(p, f, hair, 8, 3.6, -1.5, .9)
    p.part([f.at(1.0, .32), f.at(1.06, .1), f.at(.6, -.14), f.at(-.2, -.2), f.at(-.9, -.08), f.at(-1.1, .16), f.at(-1.02, .34), f.at(0, .26)], tweed, form=5, base=.52, cast=.2)
    for i in range(5):
        p.crease([f.at(-.9 + i * .42, -.2), f.at(-1.0 + i * .48, .32)], -.1, 1.2, .3)
    p.crease([f.at(-1, .08), f.at(0, .0), f.at(1, .08)], .1, 1.2, .3)
    p.part([f.at(1.5, .39), f.at(1.0, .26), f.at(.2, .22), f.at(-.3, .28), f.at(.3, .345), f.at(1.0, .42)], ramp("7a6038"), form=1.6, base=.5, cast=.3)
    p.part([f.at(-1.42, .44), f.at(-1.1, .26), f.at(-.7, .27), f.at(-.8, .36), f.at(-1.1, .44)], ramp("7a6038"), form=1.6, base=.45, cast=.25)
    p.part(p.oval(*f.at(-.05, -.18), 2.6, 1.8), ramp("7a6038"), form=1)
    f.eyes("4a7ab0", 2, 0)
    f.brows("9a5a2a", 2, 0, .4, 1.6)
    f.mouth("grin", w=9, y=1.5)
    f.blush("e04a38", .38, 3)


def p_topiary_dragon(p):
    """The Topiary Dragon: forty years of yew by moonlight, clipped to a point, with berries for eyes."""
    p.gradient(ramp("2c4468", "080c1c", "e8f0ff"), .42, .24)
    p.part(p.oval(20, 18, 11), ramp("e0e4e8", "5a6a90", "ffffff"), form=5, base=.6, cast=0)
    p.halo(20, 18, 42, .3)
    leaves(p, -4, 74, 90, 100, ramp("28443c", "080c18", "a8c8c0"), 50, 4, .32)
    p.figure("d0e8ff")
    yew, dark = ramp("3f7a3c", "0a1c28", "e0f090"), ramp("2c5a34", "081420", "b8d880")

    def bush(pts, form=6, base=.46, c=yew):
        m = p.part(pts, c, form=form, base=base, edge=.06)
        ys, xs = np.where(m[::SS, ::SS])
        for _ in range(len(xs) // 5):  # clipped leaves, all over
            i = p.rng.randrange(len(xs))
            p.spot(xs[i], ys[i], 1.2, .8, p.rng.choice((-.16, .14, .1)), .3, m, p.rng.uniform(-1, 1))
        return m

    # A wing like a hedge buttress, the neck, and the clipped cones down the back of it.
    bush([(60, 100, 0), (66, 60), (72, 40), (88, 26, 0), (88, 100, 0)], 4, .34, dark)
    for q in ((74, 44), (80, 38)):
        p.crease([q, (q[0] - 2, 98)], .16, 1.6, .5)
    for x, y, s in ((58, 26, 1.0), (68, 38, 1.0), (74, 54, 1.0), (76, 72, 1.0)):
        bush([(x - 7, y + 9, 0), (x + 13, y - 9, 0), (x + 5, y + 13, 0)], 2.5, .5)
    bush([(40, 100, 0), (42, 80), (48, 64), (52, 44), (62, 36), (72, 52), (74, 74), (74, 100, 0)])
    for i in range(5):  # the pale front of the throat, in rings
        p.crease([(42 - i * .4, 72 + i * 6.4), (50, 75 + i * 6.4), (56, 73 + i * 6.4)], -.24, 1.8, .4)
    # Horns, swept back, and a frill behind the jaw.
    bush([(48, 26), (56, 14), (70, 5), (82, 4, 0), (72, 12), (64, 22), (57, 32)], 3, .52)
    bush([(42, 24), (46, 12), (56, 2), (66, -2, 0), (58, 8), (53, 18), (50, 28)], 3, .42, dark)
    for pts in ([(52, 44, 0), (72, 40, 0), (58, 54, 0)], [(50, 50, 0), (68, 58, 0), (50, 62, 0)]):
        bush(pts, 2.5, .5)
    # The jaws, open. Smoke's worth of moonlight between them.
    bush([(14, 68), (28, 66), (42, 58), (54, 56), (50, 68), (38, 75), (22, 76), (12, 74)], 4, .42)
    p.part([(12, 55), (28, 56), (46, 52), (50, 58), (40, 64), (24, 69), (13, 69)], ramp("3a1020", "0a0408", "c84a50"), form=3, base=.3, cast=0)
    bush([(56, 50), (60, 36), (54, 26), (44, 24), (36, 29), (26, 34), (16, 36), (9, 34), (5, 40), (4, 48), (7, 55), (12, 56), (22, 55), (34, 55), (46, 54)], 7, .54)
    bush([(6, 38, 0), (9, 25, 0), (16, 37, 0)], 2, .56)  # the horn on its nose
    p.crease([(20, 44), (34, 42), (44, 46)], -.16, 2.4, .8)
    for i, (x, h) in enumerate(((9, 7), (15, 5), (21, 5), (27, 4.4), (33, 4), (39, 3.4))):
        y = 55 - i * .2
        p.part([(x - 1.8, y - .6, 0), (x + 1.8, y - .6, 0), (x, y + h, 0)], ramp("e0e4b0"), form=1, base=.6, cast=0)
    for i, (x, h) in enumerate(((14, 6), (21, 5), (28, 4.4), (35, 4))):
        y = 69 - i * 1.4
        p.part([(x - 1.6, y + .6, 0), (x + 1.6, y + .4, 0), (x, y - h, 0)], ramp("e0e4b0"), form=1, base=.55, cast=0)
    p.part(p.oval(11, 42, 2.0, 1.4, .4), ramp("10201c", "04080c"), form=1, base=.25, cast=0)
    for x, y, q in ((3, 34, 2), (0, 28, 3)):
        p.part(p.oval(x, y, q, q * .8), ramp("a8c0d0", "3a4a68"), form=2, base=.5, cast=0)
    # A brow like a hedge, over one red berry.
    p.part(p.oval(42, 39, 5.6, 3.8, .2), ramp("10201c", "04080c"), form=1, base=.2, cast=0)
    p.part(p.oval(41.6, 39.4, 3.6, 3), ramp("f0303c", "5a0418", "ffd8c0"), form=2, base=.62, cast=0)
    p.dash([(41, 37), (41, 42)], "2a0410")
    p.px(39, 38, "ffffff")
    bush([(30, 33), (40, 30), (52, 34), (56, 40), (48, 37), (38, 35.5)], 2, .58)
    for x, y in ((62, 58), (68, 74), (56, 88), (60, 44), (66, 92), (80, 60)):
        p.part(p.oval(x, y, 1.6), ramp("e8283a"), form=1, base=.6)


# --- the Bureau --------------------------------------------------------------------------------------------
def p_commissioner(p):
    """Prudence Vellum: pigeonholes to the ceiling, a silver-streaked knot of hair, half-moons on a chain."""
    p.gradient(ramp("3a4a68", "0c1020"), .3, .2)
    for y in range(-4, 98, 14):
        for x in range(-3, 84, 13):
            p.part(rect(x, y, x + 12, y + 13), ramp("5a6a88"), form=1, base=.42, cast=0, k=.2)
            p.part(rect(x + 1.5, y + 1.5, x + 10.5, y + 12), ramp("141c30"), form=1, base=.3, cast=0)
            for i in range(p.rng.randint(1, 4)):
                p.part(rect(x + 2, y + 10 - i * 2, x + 9 + p.rng.randint(0, 1), y + 11.4 - i * 2), ramp(p.rng.choice(["e8e0cc", "d8ccb0", "b8c8d8"])), form=1, base=.45, cast=0)
    p.halo(20, 20, 46, .2)
    p.figure("a8d0ff")
    suit = ramp("5c6884")
    torso(p, suit, top=67, width=62, slope=10)
    shoulders_cloth(p, 6, .06)
    f = Face(p, skin("8a5638", "2a0c20", "ffd8a8"), top=18, chin=61, w=28, jaw=.76, chinw=.32, cheek=1.02, d=1, neck=11)
    panel(p, [(34, 66), (42, 92), (51, 66)], WHITE, form=2)
    p.part([(33, 62), (42, 67), (52, 61), (53, 68), (43, 73), (33, 69)], WHITE, form=2, base=.56)
    p.part(p.oval(43, 73, 3.6, 3), ramp("4a7ac8"), form=1.5, base=.6)
    lap = ramp("4a5670")
    panel(p, [(33, 67), (24, 74), (30, 80), (39, 100), (40, 88)], lap)
    panel(p, [(53, 66), (62, 74), (56, 80), (46, 100), (45, 88)], lap)
    p.part(rect(62, 82, 69, 87), GOLD, form=1, base=.55)
    f.nose(1.0, 1.0, 1.0, .3)
    f.lines(2)
    hair = ramp("38343e", "0c0812", "d8d8e8")
    p.part([f.at(-.92, .58), f.at(-1.1, .4), f.at(-1.12, .12), f.at(-.7, -.08), f.at(0, -.13), f.at(.7, -.06), f.at(1.04, .14), f.at(1.0, .36), f.at(.84, .24), f.at(.4, .13), f.at(-.1, .14), f.at(-.6, .24), f.at(-.82, .4)], hair, base=.44)
    p.flow([f.at(.5, .1), f.at(-.2, .1), f.at(-.8, .3)], [f.at(.6, -.06), f.at(-.2, -.1), f.at(-1.0, .1)], 7, .14)
    p.part([f.at(.35, .13), f.at(.1, -.02), f.at(-.6, -.08), f.at(-.95, .04), f.at(-.5, .0), f.at(.0, .06), f.at(.2, .14)], ramp("d8d8e4"), form=1, base=.6, cast=0)
    bx, by = f.at(-.3, -.2)
    p.part(p.oval(bx, by, 8.5, 6.5), hair, form=3.5, base=.46)
    p.flow([(bx - 8, by), (bx, by - 5), (bx + 8, by)], [(bx - 8, by + 1), (bx, by + 5), (bx + 8, by + 1)], 6, .2)
    p.part(p.stroke([(bx - 4, by - 1), (bx + 3, by - 4)], 1.4), ramp("d8d8e4"), form=1, base=.6, cast=0)
    p.part(p.oval(*f.at(-1.0, .72), 1.6), ramp("f4ecec"), form=1, base=.65)
    f.eyes("5a3a20", 3, 0, lash=True)
    f.brows("2a1c20", 1, 1, 1.5, 1.6, uneven=1)
    glasses(p, f, "half", "f0c860", 4.6, y=2.2)
    p.dash([(f.near - 5, f.ey + 3), f.at(-1.12, .8), (33, 74), (30, 84)], "e8c060", .8)
    f.mouth("purse", lip="9a3840", w=7)


def p_inspector(p):
    """Harold Bligh: thirty-one years, one clipboard, a kind moustache, and the lamp he left on for you."""
    p.gradient(ramp("4a3c34", "0c080e", "ffc870"), .28, .16)
    for y in (12, 34, 56, 78):
        for x in (-2, 13, 58, 73):
            p.part(rect(x, y - 12, x + 13, y + 8), ramp("6a6458"), form=1, base=.34, k=.2)
            p.part(rect(x + 3, y - 7, x + 10, y - 3), ramp("d8c8a0"), form=1, base=.42, cast=0)
            p.part(rect(x + 5, y, x + 8, y + 1.6), BRASS, form=1, base=.5, cast=0)
    p.part(rect(11, 9, 21, 25), ramp("3a3038"), form=1.4)
    p.part(rect(12.6, 11, 19.4, 22.6), FLAME, form=3, base=.66, cast=0)
    p.part([(12, 9), (16, 4), (20, 9)], ramp("3a3038"), form=1)
    p.halo(16, 16, 60, .5)
    p.figure("ffc060")
    torso(p, ramp("4a5068"), top=69, width=68, slope=10)
    vest = ramp("ee8a28", "3a1418", "ffeaa0")
    panel(p, [(8, 80), (18, 73), (32, 68), (42, 86), (42, 100), (6, 100)], vest, form=5)
    p.part([(6, 86, 0), (42, 86, 0), (42, 91, 0), (6, 91, 0)], ramp("e8ecdc"), form=1, clip=p.mask)
    panel(p, [(76, 80), (66, 73), (52, 68), (42, 86), (42, 100), (78, 100)], vest, form=5)
    p.part([(42, 86, 0), (78, 86, 0), (78, 91, 0), (42, 91, 0)], ramp("e8ecdc"), form=1, clip=p.mask)
    p.part([(37, 68, 0), (47, 68, 0), (43, 86, 0), (41, 86, 0)], ramp("b8c8dc"), form=2)
    p.part([(40, 71, 0), (44, 71, 0), (43, 84, 0), (41.6, 84, 0)], ramp("4a6a4a"), form=1)
    f = Face(p, skin("e0a484"), top=21, chin=64, w=31, jaw=.90, chinw=.46, cheek=1.04, neck=14)
    f.nose(.98, 1.15, 1.2)
    f.lines(3)
    hair = ramp("b8aca4", "3a2c3c", "ffffff")
    p.part([f.at(-.94, .64), f.at(-1.1, .46), f.at(-1.04, .24), f.at(-.84, .3), f.at(-.86, .54)], hair, form=2)
    moustache(p, f, ramp("c0b2a6", "3a2c3c", "ffffff"), 9.5, 5.5, 2.2, 1.15)
    hat = ramp("f0f0ec", "5a5a78", "ffffff")
    p.part([f.at(1.1, .26), f.at(1.08, .02), f.at(.6, -.22), f.at(-.2, -.3), f.at(-.9, -.16), f.at(-1.16, .08), f.at(-1.14, .28), f.at(0, .2)], hat, form=6, base=.54)
    for t in (.3, -.1, -.5):
        p.crease([f.at(t * .9, -.26), f.at(t, .18)], -.13, 1.4, .4)
        p.crease([f.at(t * .9 + .08, -.26), f.at(t + .08, .18)], .12, 1.2, .4)
    p.part([f.at(1.42, .33), f.at(.9, .22), f.at(0, .175), f.at(-.8, .22), f.at(-1.3, .31), f.at(-.8, .31), f.at(0, .27), f.at(.9, .32)], hat, form=1.4, base=.5, cast=.32)
    p.part(p.oval(*f.at(.08, .07), 3.2), ramp("3a7ac0"), form=1, base=.55)
    p.part(p.stroke([f.at(-1.16, .52), f.at(-.6, .38)], 1.8, smooth=False), ramp("e8c040"), form=1, base=.6)
    f.eyes("5a7a90", 2, 0, tilt=1, bags=1)
    f.brows("b0a49c", 2, -1, .2)
    f.mouth("smile", w=6, y=3)
    f.blush("d86a50", .25)
    board = [(54, 78), (76, 74), (82, 100), (58, 100)]
    panel(p, board, ramp("8a5a34"), form=1.5, base=.5, cast=.3)
    panel(p, [(57, 80), (74, 77), (79, 100), (61, 100)], ramp("f4f0e0"), form=1, base=.7)
    p.part(rect(62, 74, 70, 79), STEEL, form=1.5, base=.6)
    for i in range(4):
        p.dash([(61 + i, 84 + i * 4), (72 + i, 82 + i * 4)], "8a90a8", .8)


def p_clerk_of_records(p):
    """The Clerk of Records: three hundred years of stocktaking. No colour left but the ink."""
    p.gradient(ramp("2c3448", "06080e", "d8e8ff"), .3, .12)
    for s in (0, 1):
        for i in range(7):  # shelves running away into the dark
            y = i * 14 - 4
            x0, x1, y1 = (0, 26, 40 + (y - 40) * .4) if s == 0 else (84, 58, 40 + (y - 40) * .4)
            p.part([(x0, y, 0), (x1, y1, 0), (x1, y1 + 3.6, 0), (x0, y + 9, 0)], ramp("6a6a70"), form=1, base=.34, cast=0)
            for j in range(6):
                t = j / 6
                xx = x0 + (x1 - x0) * t
                p.crease([(xx, y + (y1 - y) * t), (xx, y + 9 + (y1 + 3.6 - y - 9) * t)], -.2, 1, .2)
    p.halo(42, 24, 34, .22)
    p.figure("b8d8ff")
    robe = ramp("2a2c3c", "06060c", "a8b0d0")
    torso(p, robe, top=65, width=66, slope=16)
    shoulders_cloth(p, 9, .12, 2)
    for x in (14, 69):
        p.part([(x - 5, 80, 0), (x + 5, 80, 0), (x + 4, 87, 0), (x - 4, 87, 0)], ramp("c89a30"), form=1, base=.5)
    ash = ramp("a4aab4", "1c2038", "ffffff")
    f = Face(p, ash, top=16, chin=64, w=26, jaw=.66, chinw=.34, cheek=.94, neck=9, form=5)
    panel(p, [(33, 64), (41, 68), (40, 86), (32, 84)], WHITE, form=1.5)
    panel(p, [(51, 64), (43, 68), (44, 86), (52, 84)], WHITE, form=1.5)
    for q in ((.60, .72, .7), (-.6, .72, .9)):
        p.spot(*f.at(q[0], q[1]), 3, 6, -.24 * q[2], 1.6, f.mask)
    f.nose(1.16, .8, .8, 1.2)
    f.lines(4)
    cap = ramp("24263a", "06060c", "8890b8")
    p.part([f.at(1.0, .26), f.at(1.06, .08), f.at(.7, -.08), f.at(0, -.13), f.at(-.7, -.08), f.at(-1.08, .08), f.at(-1.04, .3), f.at(0, .19)], cap, form=4, base=.46)
    p.crease([f.at(1, .22), f.at(0, .15), f.at(-1, .26)], .2, 1.2, .3)
    for s in (-1, 1):
        p.part([f.at(s * .92, .24), f.at(s * 1.08, .4), f.at(s * 1.0, .62), f.at(s * .86, .5)], ramp("c8ccd8"), form=1.4, base=.5)
    for cx, r in ((f.near, 4.4), (f.far, 3.7)):
        p.part(p.oval(cx, f.ey, r, 3.2), ramp("1c2038"), form=1.4, base=.28, cast=0, clip=f.mask)
        for i, a in ((-2, .5), (-1, 1), (0, 1), (1, 1), (2, .5)):
            p.px(cx + i, f.ey, "e8ffff" if a == 1 else "80c0f0", a)
        p.px(cx, f.ey - 1, "a0e0ff", .8)
        p.px(cx - 1, f.ey - 1, "a0e0ff", .8)
        p.px(cx, f.ey + 1, "80c0f0", .5)
    f.brows("5a6078", 1, 1, 0, .6)
    f.mouth("flat", w=8)
    for x, y, n in ((f.near - 1, f.ey + 4, 9), (f.fx + 2, f.my + 2, 5)):  # ink, where anybody else has tears
        for i in range(n):
            p.px(x, y + i, "14142c", .85 if i < n - 2 else .6)
    # The Great Stamp, over his shoulder.
    p.part(p.stroke([(66, 100), (72, 74)], 5, smooth=False), WOOD, form=2)
    p.part([(60, 66, 0), (82, 70, 0), (80, 78, 0), (58, 74, 0)], ramp("8a5a34"), form=2)
    p.part([(61, 61, 0), (83, 65, 0), (82, 70, 0), (60, 66, 0)], ramp("c82a34"), form=1.4, base=.55)


def p_archivist(p):
    """Mavis Penhallow: forty-one years on probation. Lamplight on spines, a pencil in her bun, a cardigan."""
    p.gradient(ramp("6a4a2a", "140c10", "ffd890"), .35, .2)
    shelves(p, (18, 46, 74), ["b49a64", "8a7448", "c8b684", "7a4a34", "5c6a58"])
    p.val -= .08
    p.halo(18, 20, 50, .34)
    p.figure("ffd080")
    torso(p, ramp("6fa088"), top=69, width=58, slope=12)
    p.flow([(18, 78), (20, 98)], [(66, 78), (64, 98)], 16, .07, 1.2)
    panel(p, [(33, 69), (42, 86), (51, 69), (47, 64), (37, 64)], ramp("f2e6d6"), form=2)
    for y in (90, 96):
        p.part(p.oval(42, y, 1.4), ramp("8a5a3a"), form=1, base=.6)
    f = Face(p, skin("e6b498"), top=20, chin=61, w=30, jaw=.86, chinw=.36, cheek=1.04, neck=11)
    panel(p, [(33, 64), (41, 72), (34, 77), (28, 69)], ramp("f6ecdf"), form=2)
    panel(p, [(51, 64), (43, 72), (50, 77), (56, 69)], ramp("f6ecdf"), form=2)
    p.part(p.oval(42, 73, 3.4, 2.8), ramp("e0a0a0", "5a2838"), form=1.5, base=.6)
    f.nose(.95, .9, 1.1)
    f.lines(3)
    hair = ramp("c8c0c4", "4a3450", "ffffff")
    p.part([f.at(.96, .5), f.at(1.12, .3), f.at(1.02, .04), f.at(.5, -.12), f.at(-.3, -.14), f.at(-1, -.02), f.at(-1.25, .25), f.at(-1.2, .52), f.at(-1.02, .6), f.at(-.92, .4), f.at(-.6, .2), f.at(0, .14), f.at(.55, .2), f.at(.85, .34)], hair, base=.52)
    p.flow([f.at(0, .12), f.at(-.7, .2), f.at(-1.05, .52)], [f.at(0, -.12), f.at(-.8, -.02), f.at(-1.2, .45)], 8, .16)
    p.flow([f.at(0, .12), f.at(.6, .18), f.at(.95, .44)], [f.at(0, -.12), f.at(.7, -.04), f.at(1.08, .36)], 6, .16)
    b = f.at(-.5, -.2)
    p.part(p.oval(*b, 8, 6.5), hair, form=3, base=.52)
    p.flow([(b[0] - 7, b[1]), (b[0], b[1] - 5), (b[0] + 7, b[1])], [(b[0] - 7, b[1] + 1), (b[0], b[1] + 5), (b[0] + 7, b[1] + 1)], 6, .16)
    p.part([(b[0] - 13, b[1] + 4), (b[0] + 11, b[1] - 6), (b[0] + 12, b[1] - 5), (b[0] - 12, b[1] + 5.4)], ramp("e8c040"), form=1, base=.6)
    p.part([(b[0] - 13, b[1] + 4), (b[0] - 15.5, b[1] + 6.4, 0), (b[0] - 12, b[1] + 5.4)], ramp("5a4438"), form=1, base=.4)
    f.eyes("5a7a6a", 3, 0, tilt=1)
    f.brows("a89aa0", 1, -1, .5)
    glasses(p, f, "round", "8a4a3a", 5.4)
    f.mouth("smile", w=9)
    f.blush()


def p_the_great_file(p):
    """The Great File: a filing room that stood up. A card index for a head and one wax seal for an eye."""
    p.gradient(ramp("3a3c44", "0a0a12", "ffe8b0"), .34, .16)
    for _ in range(26):
        x, y, a = p.rng.uniform(0, 84), p.rng.uniform(0, 70), p.rng.uniform(0, 3)
        c, s = math.cos(a) * 4.5, math.sin(a) * 4.5
        p.part([(x - c - s * .6, y - s + c * .6, 0), (x + c - s * .6, y + s + c * .6, 0), (x + c + s * .6, y + s - c * .6, 0), (x - c + s * .6, y - s - c * .6, 0)], ramp("c8bc98"), form=1, base=p.rng.uniform(.26, .5), cast=0)
    p.figure("ffd890")
    steel = ramp("6e8078", "141a24", "e8f4e0")
    for x0, x1, y in ((-4, 18, 72), (66, 88, 72)):
        p.part(rect(x0, y, x1, 100), steel, form=3, base=.46)
    p.part([(12, 66, 0), (72, 66, 0), (75, 100, 0), (9, 100, 0)], steel, form=4, base=.5)
    for y in (69, 85):
        p.part(rect(15, y, 69, y + 14), steel, form=1.6, base=.52)
        p.part(rect(33, y + 2, 51, y + 6), ramp("f0e4b8"), form=1, base=.6, cast=.1)
        p.part(rect(36, y + 8, 48, y + 11), ramp("22282c"), form=1, base=.4)
    p.part(rect(33, 60, 52, 67), ramp("48524c"), form=1.5)
    card = ramp("dcc684", "3a2420", "fff8d8")
    for i, (c, h) in enumerate((("f0e8d0", 9), ("e88a88", 13), ("ece4c8", 8), ("8ab4d0", 14), ("f4ecd4", 10), ("a8c878", 12))):
        x = 18 + i * 8
        p.part([(x, 22, 0), (x + 1, 22 - h, 0), (x + 7, 21 - h, 0), (x + 8, 22, 0)], ramp(c), form=1, base=.58)
    p.part([(16, 20, 0), (68, 18, 0), (70, 60, 0), (18, 62, 0)], card, form=4, base=.54)
    p.crease([(17, 27), (69, 25)], -.22, 1.4, .3)
    p.crease([(17, 29), (69, 27)], .18, 1.2, .3)
    for x in (17, 66):
        p.part(rect(x, 20, x + 3, 61), BRASS, form=1, base=.5)
    wax = ramp("d02c34", "3a0414", "ffc0a0")
    p.part([(28, 36), (36, 30), (47, 31), (55, 38), (55, 48), (47, 55), (36, 54), (29, 47)], wax, form=4, base=.52)
    p.part(p.oval(42, 42.5, 8.2), wax, form=2, base=.46, cast=.1)
    p.part(p.oval(42, 42.5, 6.2), ramp("ff6a50", "7a0c1c", "fff0c0"), form=3, base=.56, cast=0)
    p.dash([(41, 38), (41, 47)], "4a0414")
    p.dash([(42, 38), (42, 47)], "4a0414")
    p.px(38, 39, "ffffff")
    p.px(39, 39, "ffffff", .7)
    p.part([(26, 29, 0), (42, 33, 0), (59, 28, 0), (59, 31, 0), (42, 36, 0), (26, 32, 0)], ramp("a08850"), form=1, base=.45)
    p.part([(30, 58, 0), (54, 56.6, 0), (58, 74, 0), (50, 72, 0), (46, 76, 0), (40, 72, 0), (33, 76, 0)], ramp("f8f4e4"), form=2, base=.62)
    for i in range(4):
        p.dash([(35, 62 + i * 3), (50 - i * 2, 61 + i * 3)], "8a8ca0", .8)


def p_foreman(p):
    """The Foreman, 1712: two weeks from finished for three hundred years. A tricorn, a kind face, no colour."""
    p.gradient(ramp("5a4a48", "120c16", "ffd8a8"), .34, .22)
    for y in range(0, 98, 8):
        for x in range(-8 + (y // 8 % 2) * 7, 90, 14):
            if x + y * .4 < 62 or p.rng.random() < .3:
                p.part(rect(x, y, x + 13, y + 7), ramp("8a4a3c", "1c0c18"), form=1, base=.34 + p.rng.uniform(-.06, .06), k=.2, cast=0)
    for a, b in (((62, -2), (66, 100)), ((78, -2), (79, 100))):
        p.part(p.stroke([a, b], 4, smooth=False), WOOD, form=1.5, base=.4)
    p.part(rect(54, 30, 86, 34), WOOD, form=1.5, base=.46)
    p.figure("d8fff0")
    sh = lambda c: ramp(c, "143848", "f4fff4")
    coat = sh("4e8e88")
    torso(p, coat, top=68, width=68, slope=10)
    shoulders_cloth(p, 8, .1)
    panel(p, [(32, 67), (42, 100), (52, 67)], sh("7cb0a4"), form=3)
    sk = sh("94cfc0")
    f = Face(p, sk, top=20, chin=63, w=32, jaw=.94, chinw=.48, cheek=1.03, neck=15)
    p.part([(31, 66), (42, 70), (53, 66), (54, 73), (46, 77), (48, 90, 0), (42, 86), (36, 90, 0), (38, 77), (30, 73)], sh("d0f0e0"), form=2.5, base=.54)
    p.flow([(38, 77), (37, 90)], [(46, 77), (47, 90)], 4, .16)
    f.nose(1.0, 1.25, 1.35)
    f.lines(3)
    hair = sh("6aa098")
    p.part([f.at(-.9, .8), f.at(-1.12, .86), f.at(-1.3, .66), f.at(-1.18, .5), f.at(-1.24, .34), f.at(-1.0, .2), f.at(-.84, .36), f.at(-.88, .6)], hair, form=2.5)
    p.part([f.at(.9, .74), f.at(1.06, .56), f.at(1.0, .3), f.at(.88, .4), f.at(.9, .56)], hair, form=2)
    p.part([f.at(-.96, .56), f.at(-1.0, .82), f.at(-.7, .94), f.at(-.56, .82), f.at(-.76, .7)], hair, form=2)
    hat = sh("35706e")
    p.part([f.at(.86, .28), f.at(.8, -.04), f.at(.3, -.2), f.at(-.4, -.2), f.at(-.86, -.02), f.at(-.94, .28)], hat, form=4, base=.42)
    p.part([f.at(1.66, .06) + (0,), f.at(1.1, .32), f.at(.2, .29), f.at(-.8, .32), f.at(-1.72, .02) + (0,), f.at(-1.2, .06), f.at(-.5, .13), f.at(.16, .02) + (0,), f.at(.6, .13), f.at(1.1, .1)], hat, form=3, base=.52, cast=.3)
    p.crease([f.at(1.6, .06), f.at(1.05, .14), f.at(.6, .17), f.at(.16, .06), f.at(-.5, .17), f.at(-1.2, .1), f.at(-1.65, .03)], .24, 1.3, .3)
    f.eyes("2c6a70", 3, 0, tilt=1, white="f4fff8")
    f.brows("3e7a78", 2, -1, 1)
    f.mouth("smile", w=9)
    pipe = sh("e0f4e4")
    x, y = f.at(.5, .85)
    p.part(p.stroke([(x, y), (x - 8, y + 5), (x - 13, y + 7)], 1.5), pipe, form=1, base=.62)
    p.part([(x - 16, y + 1, 0), (x - 11, y + 1, 0), (x - 11.6, y + 8), (x - 15, y + 8)], pipe, form=1.4, base=.6)
    for i, (dx, dy, r) in enumerate(((-14, -4, 1.6), (-16, -10, 2.2), (-13, -17, 2.8))):
        p.part(p.oval(x + dx, y + dy, r, r * .8), sh("c0e8dc"), form=1.4, base=.6 - i * .06, cast=0)
    p.after += [(xx, yy, rgb("5a4a48"), .16) for yy in range(90, 98) for xx in range(W) if (xx + yy) % 2 == 0]


# --- the campaign: Marrowfield and the Dungeon under it ---------------------------------------------------------
def p_scientist(p):
    """Dr. Ottoline Vask: lit by the Vat. Brass goggles in a storm of hair, a scorched coat, no sleep, all heart."""
    p.gradient(ramp("1c4a50", "04101a", "b0fff0"), .3, .16)
    p.part(rect(56, -2, 82, 100), ramp("48e0c8", "0c3a48", "f0fff8"), form=7, base=.42, k=.2, cast=0)
    for _ in range(14):
        p.part(p.oval(p.rng.uniform(59, 79), p.rng.uniform(4, 96), p.rng.uniform(.8, 2.4)), ramp("a0fff0", "38b0a8", "ffffff"), form=1, base=.6, cast=0)
    for y in (8, 90):
        p.part(rect(53, y, 84, y + 5), BRASS, form=1.6, base=.5)
    for pts in ([(0, 14), (18, 14), (24, 22), (24, 60)], [(0, 26), (10, 26), (14, 34), (14, 98)]):
        p.part(p.stroke(pts, 4.4), ramp("a86a44"), form=1.6, base=.42)
    p.part(p.oval(8, 60, 7), BRASS, form=1.6, base=.5)
    p.part(p.oval(8, 60, 5.2), ramp("e8e0c8"), form=1, base=.55, cast=0)
    p.dash([(8, 60), (11, 57)], "c02a2a")
    p.figure("70ffe0")
    torso(p, ramp("dfe0d8", "3a4a68", "ffffff"), top=68, width=62, slope=11)
    shoulders_cloth(p, 9, .1)
    p.tone(p.oval(66, 84, 6, 4), -.3, 1.6)
    panel(p, [(33, 67), (42, 100), (51, 67)], ramp("3c4a78"), form=3)
    p.part([(34, 64), (42, 68), (50, 64), (51, 71), (42, 75), (33, 71)], ramp("3c4a78"), form=2.5)
    f = Face(p, skin("e4b08e"), top=21, chin=62, w=28, jaw=.76, chinw=.30, cheek=1.0, neck=10)
    lap = ramp("eceae0", "3a4a68", "ffffff")
    panel(p, [(32, 66), (20, 75), (28, 81), (39, 100), (38, 86)], lap)
    panel(p, [(52, 66), (64, 75), (56, 81), (45, 100), (46, 86)], lap)
    f.nose(1.0, .85, .85, .4)
    f.lines(2)
    hair = ramp("5e4a50", "14101e", "f0e8e8")
    p.part([f.at(1.0, .6), f.at(1.3, .52), f.at(1.6, .3) + (0,), f.at(1.3, .22), f.at(1.6, -.02) + (0,), f.at(1.1, -.04), f.at(1.1, -.3) + (0,), f.at(.5, -.2), f.at(.1, -.42) + (0,), f.at(-.3, -.24), f.at(-.9, -.4) + (0,), f.at(-1.0, -.14),
            f.at(-1.7, -.2) + (0,), f.at(-1.44, .06), f.at(-1.95, .2) + (0,), f.at(-1.5, .36), f.at(-1.84, .62) + (0,), f.at(-1.34, .62), f.at(-1.4, .88) + (0,), f.at(-1.0, .76), f.at(-.9, .5), f.at(-.7, .28), f.at(-.2, .2), f.at(.3, .2), f.at(.8, .3), f.at(.92, .44)], hair, form=4, base=.44)
    p.flow([f.at(-.1, .18), f.at(-.8, .3), f.at(-1.1, .78)], [f.at(-.2, -.3), f.at(-1.2, -.1), f.at(-1.7, .3)], 12, .22)
    p.flow([f.at(.1, .18), f.at(.7, .24), f.at(1.05, .55)], [f.at(.1, -.3), f.at(.9, -.1), f.at(1.4, .2)], 8, .22)
    p.part([f.at(-.45, -.18), f.at(-.8, .0), f.at(-1.12, .3), f.at(-.96, .26), f.at(-.62, .04)], ramp("b8b4c4"), form=1, base=.62, cast=0)
    p.part([f.at(1.0, .24), f.at(0, .10), f.at(-1.04, .24), f.at(-1.04, .32), f.at(0, .18), f.at(1.0, .32)], ramp("5a3424"), form=1.2)
    for t, r in ((-.30, 5.4), (.46, 4.8)):
        x, y = f.at(t, .17)
        p.part(p.oval(x, y, r), BRASS, form=1.6, base=.55, cast=.25)
        p.part(p.oval(x, y, r - 1.8), ramp("48d8c8", "0c3a48", "ffffff"), form=2.4, base=.52, cast=0)
        p.px(x - 1.6, y - 1.6, "ffffff")
        p.px(x - .6, y - 1.8, "ffffff", .7)
    f.eyes("3a8a88", 4, 0, bags=1)
    f.brows("4a383e", 1, -1, .6, 1.2)
    f.mouth("smile", w=8)
    for x, y in ((0, 0), (1, 0), (0, 1), (-1, 1), (1, -1)):
        p.px(f.near + 1 + x, f.ey + 9 + y, "a84a3a", .6)


def p_warden(p):
    """Warden Ashby: the only road north, and the eyes of his dogs behind him. Muffler, badge, moustache, patience."""
    p.gradient(ramp("384450", "080a12", "c8d8e0"), .42, .12)
    for x, w in ((3, 7), (16, 4), (28, 3), (58, 4), (70, 8), (82, 5)):
        p.part([(x - w * .5, 100, 0), (x - w * .35, -2, 0), (x + w * .35, -2, 0), (x + w * .6, 100, 0)], ramp("262c34", "06080e"), form=1.6, base=.34, cast=0)
        p.crease([(x + w * .2, 30), (x + w * 1.6, 14)], -.2, 1.4, .3, False)
    for x, y in ((9, 58), (75, 52)):
        p.part([(x - 6, y + 9), (x - 5, y - 4), (x - 5.4, y - 9, 0), (x - 1, y - 4), (x + 3, y - 4), (x + 6, y - 9, 0), (x + 6, y + 9)], ramp("14161c", "040408"), form=2, base=.3, cast=0)
        for s in (-2, 3):
            p.px(x + s, y, "ffc040")
            p.px(x + s + 1, y, "ff8020")
    p.figure("c0d0e0")
    torso(p, ramp("5a6678"), top=67, width=76, slope=9)
    cape = ramp("424c5c", "0c0e1a", "d0d8e8")
    p.part([(2, 82), (12, 72), (30, 65), (54, 65), (72, 72), (82, 82), (84, 96), (60, 92), (43, 95), (22, 92), (0, 96)], cape, form=6)
    p.flow([(26, 68), (10, 92)], [(58, 68), (74, 92)], 10, .1, 2)
    f = Face(p, skin("cc9878", "3a1c34"), top=18, chin=65, w=29, jaw=.80, chinw=.42, cheek=.94, neck=13)
    muf = ramp("9a2c38", "240818", "ffb098")
    p.part([(27, 60), (43, 66), (59, 59), (63, 68), (58, 77), (43, 81), (26, 77), (22, 68)], muf, form=3.5)
    p.flow([(25, 64), (43, 70), (60, 63)], [(26, 75), (43, 80), (60, 75)], 6, .15)
    p.dash([(28, 84), (36, 88), (46, 88), (54, 83)], "e8c060")
    p.part(rect(53, 82, 57, 91), STEEL, form=1.4, base=.65)
    f.nose(1.08, 1.05, 1.05, 1.2)
    f.lines(3)
    grey = ramp("a8acb4", "2c2c44", "ffffff")
    p.part([f.at(-.92, .7), f.at(-1.1, .5), f.at(-1.02, .26), f.at(-.84, .3), f.at(-.82, .6)], grey, form=2)
    moustache(p, f, ramp("d0d2d6", "3a3850", "ffffff"), 12, 6, 4.0, 1.25)
    tweed = ramp("5c5040", "14101a", "d8c8a0")
    p.part([f.at(1.0, .32), f.at(1.14, .1), f.at(.7, -.12), f.at(-.2, -.18), f.at(-1.05, -.08), f.at(-1.24, .16), f.at(-1.08, .34), f.at(0, .28)], tweed, form=5, base=.5)
    p.crease([f.at(.2, -.14), f.at(.6, .06), f.at(.95, .28)], -.16, 1.4, .4)
    p.crease([f.at(-.2, -.14), f.at(-.5, .06), f.at(-.7, .3)], -.16, 1.4, .4)
    p.part([f.at(1.36, .42), f.at(1.0, .28), f.at(.2, .245), f.at(-.6, .3), f.at(-.4, .36), f.at(.4, .37), f.at(1.1, .46)], ramp("3a3228", "0c0a12"), form=1.4, base=.46, cast=.36)
    p.part([f.at(.46, .02) + (0,), f.at(-.04, .02) + (0,), f.at(-.04, .15), f.at(.21, .235) + (0,), f.at(.46, .15)], GOLD, form=1.4, base=.6)
    f.eyes("8aa0b0", 2, -1, bags=1)
    f.brows("c0c4c8", 2, 2, -.6, .4)


def p_farmer(p):
    """Mabel Thresh: everything from the stream to the skyline. Straw, sun, a red neckerchief and one eyebrow."""
    p.gradient(ramp("f0b860", "8a4a60", "fffbe0"), .5, .66)
    p.part(p.oval(68, 30, 11), ramp("fff0b0", "f0b050", "ffffff"), form=4, base=.75, cast=0)
    p.halo(68, 30, 36, .25)
    p.part([(-2, 56), (30, 50), (60, 54), (86, 48), (86, 100, 0), (-2, 100, 0)], ramp("c88a34", "4a2028", "ffec90"), form=5, base=.5, cast=0)
    for i in range(60):
        x, y = p.rng.uniform(-2, 86), p.rng.uniform(56, 100)
        p.crease([(x, y + 6), (x + 1, y - 3)], p.rng.choice((.2, -.16)), 1.3, .2, False)
    p.part([(4, 52, 0), (4, 44, 0), (10, 39, 0), (16, 44, 0), (16, 52, 0)], ramp("a83a34"), form=1, base=.45, cast=0)
    p.figure("fff0a0")
    jac = ramp("6e7c44", "1c1c24", "fff0a8")
    torso(p, jac, top=69, width=66, slope=11)
    shoulders_cloth(p, 7, .09)
    panel(p, [(33, 68), (42, 100), (51, 68)], ramp("e0cc9c"), form=3)
    for i in range(3):
        p.crease([(36 + i * 4, 70), (39 + i * 2, 100)], -.12, 1.2)
    f = Face(p, skin("cc8558", "4a1828"), top=21, chin=64, w=30, jaw=.88, chinw=.42, cheek=1.02, neck=13)
    panel(p, [(33, 68), (22, 76), (31, 82), (38, 100), (40, 86)], ramp("5a6638", "1c1c24", "fff0a8"))
    panel(p, [(52, 68), (62, 76), (53, 82), (46, 100), (45, 86)], ramp("5a6638", "1c1c24", "fff0a8"))
    ker = ramp("cc3a30", "3a0818", "ffd090")
    p.part([(30, 65), (43, 70), (55, 65), (56, 71), (47, 76), (43, 86, 0), (38, 76), (29, 71)], ker, form=2.5)
    for x, y in ((35, 70), (43, 73), (50, 70), (42, 79)):
        p.px(x, y, "ffe8d0")
    f.nose(1.0, 1.05, 1.1)
    f.lines(4)
    hair = ramp("d0c8bc", "4a3848", "ffffff")
    p.part([f.at(-.86, .3), f.at(-1.1, .36), f.at(-1.2, .6), f.at(-1.16, .86), f.at(-.98, 1.0), f.at(-1.0, .76), f.at(-.86, .56)], hair, form=2)
    p.flow([f.at(-.95, .4), f.at(-1.1, .7), f.at(-1.02, .96)], [f.at(-.88, .45), f.at(-.98, .65), f.at(-1.0, .85)], 4, .18, 1)
    p.part([f.at(.88, .3), f.at(1.06, .42), f.at(1.04, .62), f.at(.94, .5)], hair, form=2)
    straw = ramp("e8c25c", "5a2c20", "fffbc8")
    p.part([f.at(.78, .24), f.at(.76, -.14), f.at(.4, -.3), f.at(-.4, -.3), f.at(-.82, -.12), f.at(-.86, .24)], straw, form=5, base=.54)
    for i in range(6):
        p.crease([f.at(.8, -.2 + i * .07), f.at(0, -.23 + i * .07), f.at(-.85, -.2 + i * .07)], -.1 if i % 2 else .1, 1, .3)
    p.part([f.at(.8, .15), f.at(0, .11), f.at(-.86, .15), f.at(-.87, .24), f.at(0, .2), f.at(.8, .24)], ramp("8a3428"), form=1.4)
    p.part([f.at(2.05, .3), f.at(1.4, .2), f.at(.6, .175), f.at(0, .20), f.at(-.7, .18), f.at(-1.5, .2), f.at(-2.2, .34), f.at(-1.4, .40), f.at(-.5, .33), f.at(.4, .325), f.at(1.4, .38)], straw, form=2.4, base=.54, cast=.42, drop=(1.4, 4))
    for i in range(4):
        p.crease([f.at(1.9, .3), f.at(0, .22 + i * .03), f.at(-2.0, .33)], -.1 if i % 2 else .1, .9, .25)
    f.eyes("6a7a40", 2, 0)
    f.brows("9a8a7c", 2, 0, -.6, 1, uneven=1)
    f.mouth("smirk", w=9)
    x, y = f.at(.42, .82)
    p.dash([(x, y + 1), (x - 9, y - 2), (x - 13, y - 5)], "ffe890")
    p.grid(x - 16, y - 8, ["g..", ".gg", "g.g"], {"g": "ffe890"})


def p_drains(p):
    """Nell Cray, county drains: the pumps her gran brought her to hear. A lamp on her hat and river on her face."""
    p.gradient(ramp("24406a", "060a18", "c0f0ff"), .28, .2)
    p.part(p.oval(42, 46, 50, 52), ramp("4a5a78", "0c1020"), form=3, base=.42, cast=0)
    p.part(p.oval(42, 48, 43, 46), ramp("34446a", "0a0c1c"), form=3, base=.36, cast=0)
    p.part(p.oval(42, 50, 36, 40), ramp("142444", "04060e"), form=4, base=.3, cast=0)
    for i in range(14):
        a = i / 14 * math.tau
        p.crease([(42 + 37 * math.cos(a), 49 + 40 * math.sin(a)), (42 + 50 * math.cos(a), 46 + 52 * math.sin(a))], -.2, 1.2, .3, False)
    for i in range(9):
        y = 74 + i * 3
        p.crease([(p.rng.uniform(-4, 20), y), (40, y - 1), (p.rng.uniform(60, 88), y)], .28, 1.6, .4, False)
    p.halo(12, 12, 50, .2)
    p.figure("78d0ff")
    coat = ramp("ee7a28", "3a1020", "ffe0a0")
    torso(p, coat, top=68, width=64, slope=10)
    shoulders_cloth(p, 7, .1)
    p.part(rect(4, 87, 80, 92), ramp("e4e8dc"), form=1, base=.6, clip=p.mask)
    f = Face(p, skin("8e5636", "2a0a20", "ffd0a0"), top=21, chin=62, w=28.5, jaw=.80, chinw=.34, cheek=1.02, neck=11)
    panel(p, [(32, 63), (42, 78), (36, 84), (25, 70)], ramp("d86820", "3a1020", "ffe0a0"), form=2.5)
    panel(p, [(53, 63), (43, 78), (49, 84), (60, 70)], ramp("d86820", "3a1020", "ffe0a0"), form=2.5)
    hair = ramp("3a2630", "0a060e", "c88a80")
    for pts in ([f.at(-.96, .4), f.at(-1.18, .66), f.at(-1.2, .95), f.at(-1.0, 1.2), f.at(-1.05, 1.5)],):
        for i in range(7):  # a braid over one shoulder
            t = i / 6
            k = t * (len(pts) - 1)
            a, b = pts[int(min(k, len(pts) - 2))], pts[int(min(k, len(pts) - 2)) + 1]
            u = k - int(min(k, len(pts) - 2))
            x, y = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u
            p.part(p.oval(x, y, 3.8 - t, 4.6, .5 if i % 2 else -.5), hair, form=2, base=.5)
        p.part(rect(x - 2.4, y + 2, x + 2.4, y + 4.4), ramp("48b8e8"), form=1, base=.6)
    p.part([f.at(.88, .28), f.at(1.02, .4), f.at(.98, .6), f.at(.88, .46)], hair, form=1.6)
    f.nose(.95, 1.1, 1.05)
    f.lines(1)
    hat = ramp("f4cc34", "5a2418", "ffffd0")
    p.part([f.at(1.08, .26), f.at(1.08, .02), f.at(.6, -.24), f.at(-.2, -.32), f.at(-.9, -.18), f.at(-1.18, .08), f.at(-1.14, .28), f.at(0, .2)], hat, form=6, base=.52)
    p.crease([f.at(-.5, -.28), f.at(-.6, .18)], -.14, 1.4, .4)
    p.crease([f.at(.74, -.18), f.at(.86, .18)], -.14, 1.4, .4)
    p.part([f.at(1.44, .33), f.at(.9, .22), f.at(0, .175), f.at(-.8, .22), f.at(-1.34, .31), f.at(-.8, .31), f.at(0, .275), f.at(.9, .33)], hat, form=1.4, base=.5, cast=.32)
    x, y = f.at(.14, .0)
    p.part(p.oval(x, y, 5.4), ramp("4a4e5c"), form=1.8, base=.5)
    p.part(p.oval(x, y, 3.8), ["f0c060", "ffe890", "fffbd0", "ffffff"], form=2, base=.75, cast=0)
    for i, a in ((6, .5), (7, .4), (8, .3), (9, .2)):
        for s in (-1, 1):
            p.px(x + s * i, y, "fff6c0", a)
        p.px(x, y - i, "fff6c0", a)
    f.eyes("4a2a18", 4, 0, lash=True)
    f.brows("2a1a20", 2, 0, 1.2)
    f.mouth("grin", w=10)
    for q in ((-1, 9), (0, 9), (0, 10), (1, 10)):
        p.px(f.near + q[0], f.ey + q[1], "3a4a6a", .6)


def p_clem(p):
    """Clem, under-cook, sixteen: sent out for ice in a hurry, a while ago. Frost on him, and still worried about being late."""
    p.gradient(ramp("3a6a8c", "081226", "c8f0ff"), .6, .3)
    for x, y, w, h in ((-4, 60, 30, 40), (-4, 34, 24, 26), (60, 52, 30, 48), (66, 24, 24, 28)):
        p.part(rect(x, y, x + w, y + h), ramp("7ab8d4", "1c3a60", "f4feff"), form=3, base=.5)
        p.part(rect(x + 1, y + 1, x + w - 1, y + 3.4), ramp("d8f2fa", "5a90b8", "ffffff"), form=1, base=.62, cast=0)
        p.crease([(x + 5, y + 6), (x + w * .6, y + h - 4)], .2, 1.4, .3, False, 0)
    for x, n in ((10, 15), (22, 9), (34, 12), (56, 8), (70, 14)):
        p.part([(x - 2.4, -2, 0), (x + 2.4, -2, 0), (x, n, 0)], ramp("c8ecf8", "4a80a8", "ffffff"), form=1.4, base=.6, cast=0)
    candle(p, 74, 24, 9)
    p.halo(74, 14, 34, .35)
    p.figure("c8f0ff")
    torso(p, ramp("dfe2e0", "4a5478", "ffffff"), top=74, width=52, slope=12)
    shoulders_cloth(p, 7, .1)
    for y in (84, 93):
        for x in (35, 48):
            p.part(p.oval(x, y, 1.7), ramp("8a90a4"), form=1, base=.55)
    f = Face(p, skin("d4b4b4", "3c2450", "f0f8ff"), top=25, chin=69, w=27, jaw=.84, chinw=.42, cheek=1.0, neck=10)
    sc = ramp("b04038", "301028", "ffc0a0")
    p.part([(28, 72), (42, 77), (55, 71), (60, 79), (43, 88), (24, 80)], sc, form=3)
    p.flow([(27, 75), (42, 81), (57, 74)], [(27, 80), (42, 86), (57, 79)], 5, .16)
    p.part([(48, 83), (56, 80), (60, 100, 0), (50, 100, 0)], sc, form=2.5)
    f.nose(1.0, 1.1, 1.0, .8)
    hair = ramp("8a5638", "28101c", "e0f4ff")
    p.part([f.at(-.9, .56), f.at(-1.14, .4), f.at(-1.1, .1), f.at(-.6, .1), f.at(-.2, .2), f.at(.2, .12), f.at(.7, .18), f.at(1.04, .1), f.at(1.06, .42), f.at(.86, .5), f.at(.78, .3), f.at(.3, .3), f.at(-.2, .34), f.at(-.66, .28)], hair, form=3, base=.48)
    hat = ramp("f0f2f0", "56608a", "ffffff")
    p.part([f.at(.98, .14), f.at(1.22, -.2), f.at(1.1, -.52), f.at(.5, -.5), f.at(.1, -.66), f.at(-.5, -.52), f.at(-1.12, -.56), f.at(-1.36, -.22), f.at(-1.04, .14)], hat, form=6, base=.54)
    p.flow([f.at(.7, .04), f.at(.8, -.4)], [f.at(-.8, .04), f.at(-.9, -.42)], 8, .14, 2)
    p.part([f.at(1.02, .18), f.at(0, .12), f.at(-1.08, .18), f.at(-1.06, -.02), f.at(0, -.08), f.at(1.02, -.02)], hat, form=1.8, base=.56, cast=.3)
    f.eyes("5a86a0", 4, -1, tilt=0, bags=1)
    f.brows("6a4030", 1, -2, 1.5)
    f.mouth("worry", w=7)
    f.blush("7a9ae0", .3, 3)
    for q in ((-.5, .47), (-.3, .46), (.4, .47), (.56, .46), (.06, .72), (-.1, .26), (.3, .22), (-.6, .3), (.7, .36)):   # rime on the lashes and the fringe
        p.px(*f.at(*q), "f4feff", .9)
    for _ in range(26):
        p.px(p.rng.uniform(18, 64), p.rng.uniform(72, 97), "f4feff", .7)


def p_miller(p):
    """Pell: flour to the eyebrows, and his own mill turning behind him."""
    p.gradient(ramp("8ec0dc", "3a5a8a", "ffffff"), .58, .74)
    for x, y, r in ((12, 20, 7), (20, 17, 8), (28, 21, 6), (70, 66, 8), (80, 62, 9)):
        p.part(p.oval(x, y, r, r * .6), ramp("f4f4f0", "9ab4d0", "ffffff"), form=3, base=.62, cast=0)
    p.part([(58, 100, 0), (61, 30, 0), (77, 30, 0), (82, 100, 0)], ramp("d8c8b0", "5a4460"), form=5, base=.5, cast=0)
    p.part([(59, 31), (69, 20), (79, 31)], ramp("8a4438"), form=2, base=.5, cast=0)
    for i in range(4):
        a = i * math.pi / 2 + .5
        dx, dy = math.cos(a), math.sin(a)
        p.part([(69 + dx * 5, 32 + dy * 5, 0), (69 + dx * 34, 32 + dy * 34, 0), (69 + dx * 34 - dy * 8, 32 + dy * 34 + dx * 8, 0), (69 + dx * 7 - dy * 8, 32 + dy * 7 + dx * 8, 0)], ramp("f4ecd8", "7a6a80", "ffffff"), form=1, base=.58, cast=.08)
        for j in range(1, 6):
            q = 5 + j * 5
            p.crease([(69 + dx * q, 32 + dy * q), (69 + dx * q - dy * 8, 32 + dy * q + dx * 8)], -.2, 1, .2, taper=0)
        p.part(p.stroke([(69, 32), (69 + dx * 36, 32 + dy * 36)], 1.8, smooth=False), WOOD, form=1, cast=0)
    p.figure("ffffff")
    torso(p, ramp("b8a88c"), top=69, width=70, slope=10)
    shoulders_cloth(p, 7, .09)
    panel(p, [(25, 72), (60, 72), (66, 100), (19, 100)], ramp("f0ead8", "5a5070", "ffffff"), form=4)
    p.flow([(30, 74), (28, 100)], [(56, 74), (58, 100)], 6, .08)
    for a in ([(27, 74), (33, 66)], [(58, 74), (52, 66)]):
        p.part(p.stroke(a, 4), ramp("f0ead8", "5a5070", "ffffff"), form=1.5)
    f = Face(p, skin("ecc0a4"), top=24, chin=66, w=35, jaw=.98, chinw=.54, cheek=1.08, neck=17, neck_y=77)
    p.part([f.at(.7, .9), f.at(.2, 1.08), f.at(-.4, 1.08), f.at(-.86, .92), f.at(-.4, .93), f.at(.2, .94)], f.sk, form=2, base=.5, cast=0)
    f.nose(.95, 1.35, 1.5)
    f.lines(2)
    white = ramp("f0e8dc", "6a5870", "ffffff")
    p.part([f.at(-.92, .66), f.at(-1.12, .5), f.at(-1.06, .28), f.at(-.84, .32), f.at(-.84, .56)], white, form=2)
    moustache(p, f, white, 13, 6.5, 0.6, 1.2)
    cap = ramp("faf6ea", "6a6488", "ffffff")
    p.part([f.at(1.0, .22), f.at(1.4, .02), f.at(1.1, -.26), f.at(.4, -.32), f.at(-.3, -.4), f.at(-1.0, -.3), f.at(-1.42, -.04), f.at(-1.06, .24)], cap, form=6, base=.54)
    p.flow([f.at(.8, .16), f.at(.9, -.2)], [f.at(-.9, .18), f.at(-1.0, -.24)], 9, .1, 2)
    p.part([f.at(1.04, .16), f.at(0, .11), f.at(-1.08, .17), f.at(-1.08, .3), f.at(0, .24), f.at(1.03, .3)], cap, form=1.8, base=.55, cast=.25)
    f.eyes("5a7a9a", 2, 0, tilt=1)
    f.brows("fffaf0", 2, -1, .6)
    f.mouth("open", w=5, y=3.4)
    f.blush("e8705a", .34, 3)
    for _ in range(34):
        p.px(p.rng.uniform(20, 66), p.rng.uniform(30, 96), "ffffff", .75)


def p_keeper(p):
    """Head Keeper Penstock: forty years without a day off, looking out of a copper diving helmet."""
    p.gradient(ramp("2c4a5a", "060c18", "ffe0a0"), .3, .16)
    for cx, cy, r in ((10, 20, 24), (80, 60, 26)):
        p.part(p.oval(cx, cy, r), ramp("9a3438", "20060e"), form=2, base=.42, cast=.2)
        p.part(p.oval(cx, cy, r - 5), ramp("1c3040", "060a14"), form=2, base=.3, cast=0)
        for i in range(6):
            a = i / 6 * math.tau + .3
            p.part(p.stroke([(cx, cy), (cx + (r - 3) * math.cos(a), cy + (r - 3) * math.sin(a))], 3.4, smooth=False), ramp("9a3438", "20060e"), form=1.4, base=.4)
        p.part(p.oval(cx, cy, 5), BRASS, form=2, base=.5)
    p.figure("ffc070")
    cop = ramp("c8683a", "2a0c1c", "ffe8b8")
    torso(p, ramp("8a8260"), top=74, width=84, slope=7)
    shoulders_cloth(p, 8, .1, 2)
    p.part([(10, 84), (18, 72), (42, 67), (66, 72), (75, 84), (68, 94), (42, 99), (16, 94)], cop, form=5)
    for x, y in ((15, 84), (24, 91), (42, 94), (60, 91), (70, 84)):
        p.part(p.oval(x, y, 2.4), GOLD, form=1.2, base=.6)
    p.part([(42, 6), (62, 11), (74, 28), (75, 50), (67, 68), (54, 76), (31, 76), (18, 68), (10, 50), (11, 28), (23, 11)], cop, form=11, base=.5)
    p.spot(24, 22, 8, 6, .28, 3)
    p.part(p.stroke([(48, 9), (52, 0), (62, -4)], 6), cop, form=2)
    for x in (73, 11.5):
        p.part(p.oval(x, 42, 4, 8), GOLD, form=2, base=.46)
        p.part(p.oval(x, 42, 2, 5.6), ramp("2a6a78", "06141e", "d0ffff"), form=2, base=.4, cast=0)
    p.part(p.oval(40, 43, 25, 26), GOLD, form=2.4, base=.5, cast=.25)
    for i in range(12):
        a = i / 12 * math.tau
        p.spot(40 + 23.2 * math.cos(a), 43 + 24.2 * math.sin(a), 1.2, 1.2, -.34, .3)
    p.part(p.oval(40, 43, 21, 22), ramp("1c1420", "06040a", "4a3a40"), form=3, base=.3)
    p.window = p.mask
    f = Face(p, skin("d8906e", "4a1428"), cx=41, top=19, chin=66, w=33, jaw=.94, chinw=.5, cheek=1.04, neck=16, ear=False)
    f.nose(1.0, 1.3, 1.35)
    f.lines(4)
    chop = ramp("d0bc9c", "4a2830", "fffbe8")
    for s in (-1, 1):
        p.part([f.at(s * .84, .3), f.at(s * 1.16, .42), f.at(s * 1.2, .8), f.at(s * .8, 1.06), f.at(s * .36, 1.0), f.at(s * .5, .82), f.at(s * .76, .72), f.at(s * .82, .5)], chop, form=3)
        p.flow([f.at(s * .92, .36), f.at(s * 1.04, .7), f.at(s * .7, 1.0)], [f.at(s * .84, .44), f.at(s * .82, .7), f.at(s * .45, .9)], 5, .2, 1.1)
    p.window = None
    f.eyes("5a90a8", 3, 0, bags=1)
    f.brows("c8b090", 3, 2, -.6, .6)
    f.mouth("open", w=8, y=.5)
    f.blush("d04a38", .3, 3)


def p_executive(p):
    """Chair Calloway of the Board: a tower over Ashgate at sunset. Silver, charcoal, the chain of office."""
    p.gradient(ramp("c0503c", "1c0c28", "ffd890"), .62, .3)
    p.part(p.oval(62, 64, 13), ["f07040", "ffa050", "ffd880", "fff0c0"], form=6, base=.6, cast=0)
    for x, w, t in ((-2, 10, 72), (7, 7, 60), (13, 10, 76), (24, 6, 66), (56, 9, 78), (64, 7, 68), (72, 12, 74)):
        p.part([(x, 100, 0), (x, t, 0), (x + w / 2, t - 7, 0), (x + w, t, 0), (x + w, 100, 0)], ramp("4a2038", "140818", "ffb060"), form=1, base=.32, cast=0)
        p.tone(rect(x + 2, t + 5, x + 3.4, t + 8), .6, 0)
    for x in (26, 58):
        p.part(rect(x, 0, x + 2.4, 100), ramp("1c1420"), form=1, base=.4, cast=0)
    p.figure("ff9050")
    suit = ramp("3a3a4a", "0a0812", "d8c8d0")
    torso(p, suit, top=66, width=62, slope=8)
    shoulders_cloth(p, 5, .07)
    f = Face(p, skin("e4bca4", "42203c"), top=17, chin=61, w=27, jaw=.74, chinw=.26, cheek=1.0, neck=10)
    panel(p, [(35, 62), (42, 88), (50, 62)], ramp("f0ece4", "4a4668", "ffffff"), form=2)
    lap = ramp("2a2a38", "0a0812", "d8c8d0")
    panel(p, [(34, 60), (22, 70), (29, 77), (39, 100), (40, 84)], lap)
    panel(p, [(51, 60), (63, 70), (55, 77), (45, 100), (44, 84)], lap)
    for i in range(15):
        t = i / 14
        x = 20 + 45 * t
        y = 74 + 17 * math.sin(math.pi * t)
        p.part(p.oval(x, y, 2.3, 1.9), GOLD, form=1.2, base=.62, cast=.2)
    p.part(p.oval(42.5, 93, 5), GOLD, form=2, base=.6)
    p.part(p.oval(42.5, 93, 2.6), ramp("8a1c30", "20040c", "ffb0a0"), form=1.4, base=.5)
    f.nose(1.02, .8, .75, .6)
    f.lines(1)
    hair = ramp("d4d6e4", "38345c", "ffffff")
    p.part([f.at(1.04, .74) + (0,), f.at(1.18, .5), f.at(1.14, .16), f.at(.8, -.06), f.at(.1, -.16), f.at(-.7, -.1), f.at(-1.2, .12), f.at(-1.36, .5), f.at(-1.4, .96) + (0,), f.at(-1.06, .84), f.at(-.86, .7), f.at(-.86, .42), f.at(-.5, .22),
            f.at(.05, .09), f.at(.1, .10), f.at(.6, .24), f.at(.9, .5)], hair, form=4, base=.52)
    p.flow([f.at(.05, .06), f.at(-.6, .22), f.at(-.9, .5), f.at(-1.0, .82)], [f.at(.1, -.13), f.at(-.8, -.04), f.at(-1.26, .4), f.at(-1.34, .9)], 9, .24)
    p.crease([f.at(.1, -.14), f.at(.06, .08)], -.4, 1.4, .3)
    p.flow([f.at(.1, .06), f.at(.6, .2), f.at(1.0, .6)], [f.at(.15, -.13), f.at(.86, .04), f.at(1.12, .5)], 5, .15)
    f.eyes("4a90c0", 2, -1, lash=True, shadow="8a7090", tilt=-1)
    f.brows("70708a", 1, 1, 1.4, 1.8)
    f.mouth("smirk", lip="b0303c", w=8)


def p_duchess(p):
    """Duchess, a cow. She was in Barn 7 when it went, and somebody has been feeding her."""
    p.gradient(ramp("9ad0e8", "4a7ab0", "ffffff"), .6, .8)
    p.part([(-2, 50), (30, 44), (86, 50), (86, 100, 0), (-2, 100, 0)], ramp("6aa84a", "1c3c3c", "f0ffa0"), form=5, base=.5, cast=0)
    for i in range(26):
        x, y = p.rng.uniform(0, 84), p.rng.uniform(54, 98)
        p.part(p.oval(x, y, 1.3), ramp(p.rng.choice(["ffffff", "ffe060", "f0a0c0"])), form=1, base=.65, cast=0)
    p.figure("fff8c0")
    hide = ramp("f4ead8", "5a4460", "ffffff")
    patch = ramp("8a5030", "240c1c", "ffd0a0")
    p.part([(12, 100, 0), (18, 78), (28, 66), (56, 64), (72, 76), (80, 100, 0)], hide, form=8)
    p.part([(58, 66), (72, 76), (80, 100, 0), (60, 100, 0), (56, 84)], patch, form=5, base=.42, clip=p.mask, cast=0)
    for s, c in ((-1, patch), (1, hide)):
        x = 42 + s * 15
        p.part([(x, 28), (x + s * 8, 22), (x + s * 19, 25), (x + s * 23, 32), (x + s * 15, 37), (x + s * 5, 36)], c, form=3)
        p.part([(x + s * 4, 30), (x + s * 12, 27), (x + s * 18, 31), (x + s * 12, 34)], ramp("e8a498", "6a2838"), form=2, base=.46, cast=0)
        p.part([(x - s * 5, 20), (x - s * 1, 12), (x + s * 6, 6), (x + s * 7, 2, 0), (x + s * 3, 3), (x - s * 6, 9), (x - s * 11, 19)], ramp("dccaa0", "4a3440"), form=2)
    p.part([(42, 13), (54, 16), (59, 27), (57, 42), (54, 54), (54, 66), (42, 72), (30, 66), (30, 54), (26, 42), (24, 27), (30, 16)], hide, form=7, base=.54)
    head = p.mask
    p.part([(24, 26), (30, 15), (40, 13), (39, 26), (36, 40), (29, 46), (25, 38)], patch, form=5, base=.46, clip=head, cast=0)
    p.part([(54, 42), (60, 30), (60, 48), (54, 56)], patch, form=4, base=.4, clip=head, cast=0)
    p.part([(28, 58), (34, 53), (42, 52), (50, 53), (56, 58), (57, 67), (51, 75), (42, 77), (33, 75), (27, 67)], ramp("f0b0a4", "6a2840", "fff0e8"), form=5, base=.54)
    for x in (35, 49):
        p.part(p.oval(x, 63, 2.6, 3.4, .3 if x < 42 else -.3), ramp("7a3444", "2a0818"), form=1, base=.35, cast=0)
    p.dash([(36, 71), (41, 73), (43, 73), (48, 71)], "7a3444")
    p.part([(34, 17), (37, 9), (42, 7), (48, 9), (50, 17), (46, 24, 0), (43, 20), (39, 25, 0), (38, 19)], ramp("c88a58", "3a1420", "ffe8b0"), form=2.5, base=.54)
    p.flow([(38, 10), (38, 24)], [(47, 10), (47, 23)], 5, .16)
    for x, s in ((31, -1), (53, 1)):
        p.part(p.oval(x, 35.5, 5, 4.6), ramp("c89070", "4a2030") if s < 0 else ramp("e8d4c4", "5a4460"), form=2, base=.55, cast=0)
        p.grid(x - 3, 32, [".LLLLL.", "LDDDDDL", "DwwDDDD", "DwDDdDD", "DDDddDD", ".DDDDD.", "..sss.."], {"L": "2a1420", "d": "7a4a38", "D": "1c0c14", "w": "ffffff", "s": "fff0dc"})
        for i in range(3):
            p.px(x + s * (4 + i * .5), 33 - i * 1.6 + (i == 0), "2a1420")
            p.px(x + s * (5 + i * .5), 32 - i * 1.6 + (i == 0), "2a1420", .7)
    p.part([(20, 81), (42, 86), (64, 79), (66, 84), (42, 92), (19, 87)], ramp("a83440"), form=2)
    p.part([(36, 88), (48, 88), (51, 99), (33, 99)], GOLD, form=3, base=.58)
    fx, fy = 60, 19
    for i in range(6):
        a = i / 6 * math.tau
        p.part(p.oval(fx + 3.2 * math.cos(a), fy + 3.2 * math.sin(a), 2.4), ramp("fff8f0"), form=1.2, base=.66, cast=.1)
    p.part(p.oval(fx, fy, 2.2), ramp("f8c030"), form=1, base=.6)


def p_gatekeeper(p):
    """The Gatekeeper: thirty years at the gate, and somebody at his fire at last. A lantern, a beard, wool."""
    p.gradient(ramp("2c3258", "080818", "ff9a50"), .34, .3)
    for _ in range(22):
        x, y = p.rng.uniform(0, 84), p.rng.uniform(0, 34)
        p.px(x, y, "e8e8ff", p.rng.uniform(.4, .9)) if x < 14 or x > 66 else None
    p.part([(-2, 100, 0), (-2, 24, 0), (12, 24, 0), (12, 100, 0)], ramp("5a5468"), form=3, base=.36, cast=0)
    p.part([(-2, 26), (12, 12), (42, 2), (72, 12), (86, 26), (86, 14), (70, -2), (42, -8), (12, -2), (-2, 14)], ramp("5a5468"), form=3, base=.4, cast=0)
    for y in range(30, 100, 11):
        p.crease([(-2, y), (12, y)], -.2, 1.3, .3, False)
    for x in (66, 72, 78):
        p.part(rect(x, 14, x + 2, 100), ramp("20202c"), form=1, base=.4, cast=0)
    p.halo(74, 92, 50, .5)
    p.halo(8, 80, 20, .2)
    p.figure("ff9038")
    coat = ramp("7a6a3e", "1c1420", "ffd890")
    torso(p, coat, top=68, width=76, slope=9)
    shoulders_cloth(p, 7, .11, 2)
    p.part([(20, 74), (30, 64), (43, 72), (56, 64), (66, 74), (58, 84), (43, 90), (28, 84)], ramp("b0a48c", "2c2434", "fff0c8"), form=4)
    p.flow([(24, 74), (43, 80), (62, 74)], [(28, 82), (43, 88), (58, 82)], 6, .14, 1.4)
    f = Face(p, skin("cc8a68", "42142c"), top=22, chin=62, w=32, jaw=.92, chinw=.5, cheek=1.04, neck=16)
    f.nose(1.0, 1.25, 1.35)
    f.lines(4)
    beard = ramp("b8b0ac", "382c44", "fff4e0")
    p.part([f.at(.92, .54), f.at(1.06, .78), f.at(.86, 1.06), f.at(.36, 1.3), f.at(-.1, 1.36), f.at(-.7, 1.2), f.at(-1.08, .9), f.at(-1.12, .5), f.at(-.92, .46), f.at(-.76, .68), f.at(-.4, .8), f.at(-.1, .74), f.at(.3, .725), f.at(.6, .77), f.at(.76, .7)],
           beard, form=4.5, base=.5, cast=.2)
    p.flow([f.at(-1.0, .6), f.at(-.9, .95), f.at(-.3, 1.3)], [f.at(-.5, .8), f.at(-.35, 1.0), f.at(-.05, 1.3)], 7, .17)
    p.flow([f.at(.95, .64), f.at(.8, 1.0), f.at(.2, 1.3)], [f.at(.55, .8), f.at(.4, 1.0), f.at(.0, 1.3)], 6, .17)
    moustache(p, f, beard, 10, 5, 3, 1.1)
    wool = ramp("8a3a34", "240a1c", "ffb080")
    p.part([f.at(1.06, .26), f.at(1.06, .0), f.at(.6, -.24), f.at(-.2, -.34), f.at(-.9, -.2), f.at(-1.16, .04), f.at(-1.12, .28), f.at(0, .2)], wool, form=5.5, base=.5)
    p.flow([f.at(.9, .16), f.at(.6, -.18)], [f.at(-1.0, .18), f.at(-.7, -.24)], 10, .13, 1.6)
    p.part([f.at(1.12, .14), f.at(0, .06), f.at(-1.2, .14), f.at(-1.2, .32), f.at(0, .24), f.at(1.1, .33)], wool, form=2, base=.5, cast=.25)
    p.flow([f.at(1.05, .16), f.at(1.05, .32)], [f.at(-1.14, .16), f.at(-1.14, .32)], 15, .16, 1.2)
    f.eyes("6a5a3a", 2, 0, tilt=1)
    f.brows("a8a09c", 3, -1, 0)
    f.mouth("smile", w=6, y=2.6)
    # His lantern, held up to see who it is.
    p.part(p.stroke([(9, 66), (13, 60), (17, 66)], 1.6), ramp("3a3440"), form=1)
    p.part(rect(6, 66, 20, 69), ramp("3a3440"), form=1, base=.5)
    p.part(rect(7, 69, 19, 86), FLAME, form=4, base=.62)
    p.part([(13, 71), (16, 79), (13, 84), (10, 79)], ["ffd860", "fff0a0", "ffffff"], form=2, base=.8, cast=0)
    for x in (7, 18):
        p.part(rect(x, 69, x + 1.4, 86), ramp("3a3440"), form=1, base=.45, cast=0)
    p.part(rect(5, 86, 21, 90), ramp("3a3440"), form=1, base=.5)


def _city(p, sky="3a3a66", low="0c0c20", lit=.8):
    """Ashgate behind somebody: roofs, chimneys and a few windows still lit."""
    p.gradient(ramp(sky, low, "f0b070"), .5, .26)
    for x, w, t in ((-3, 13, 44), (9, 11, 34), (19, 10, 50), (54, 11, 40), (64, 10, 30), (73, 14, 46)):
        p.part([(x, 100, 0), (x, t, 0), (x + w / 2, t - 6, 0), (x + w, t, 0), (x + w, 100, 0)], ramp("38304c", "0c0818", "c08a70"), form=1, base=.34, cast=0)
        p.part(rect(x + 2, t - 9, x + 4.4, t), ramp("4a3448", "0c0818"), form=1, base=.34, cast=0)
        for i in range(3):
            if p.rng.random() < lit:
                q = t + 6 + i * 11
                p.part(rect(x + 3, q, x + 5.4, q + 4), FLAME, form=1, base=.66, cast=0)
                p.part(rect(x + 6.4, q, x + 8.8, q + 4), FLAME, form=1, base=.6, cast=0)


def p_lamplighter(p):
    """Wren Cray, lamplighter: her sister's face and her own street behind it, lit by what she's just lit."""
    _city(p)
    p.part(rect(70, 26, 72.6, 100), ramp("20202c"), form=1, base=.4, cast=0)
    p.part([(65, 26, 0), (63, 10, 0), (79.6, 10, 0), (77.6, 26, 0)], FLAME, form=3, base=.72, cast=0)
    p.part([(61, 10, 0), (71.3, 2, 0), (81.6, 10, 0)], ramp("20202c"), form=1, base=.45, cast=0)
    p.halo(71, 18, 54, .5)
    p.figure("ffb858")
    coat = ramp("34486a", "0a0a1c", "ffd890")
    torso(p, coat, top=69, width=62, slope=11)
    shoulders_cloth(p, 7, .1)
    for i in range(3):
        p.part(p.oval(42 + i * .5, 88 + i * 6, 1.8), GOLD, form=1, base=.62)
    f = Face(p, skin("8e5636", "2a0a20", "ffd0a0"), top=21, chin=62, w=28, jaw=.80, chinw=.34, cheek=1.02, neck=11)
    muf = ramp("e0a030", "5a1c18", "fff0a8")
    p.part([(28, 64), (42, 68), (57, 63), (60, 70), (55, 77), (42, 80), (29, 77), (25, 70)], muf, form=4)
    p.flow([(28, 67), (42, 72), (57, 66)], [(29, 75), (42, 78), (57, 74)], 5, .16, 1.3)
    p.part([(31, 76), (39, 78), (37, 97, 0), (29, 95, 0)], muf, form=2.4)
    for x in (30, 33, 36):
        p.crease([(x, 90), (x - .4, 97)], -.22, 1)
    hair = ramp("2c1e28", "08040c", "c88a80")
    for q in ((-.92, .3), (-1.02, .42), (-1.02, .56), (-.92, .68), (.9, .3), (.98, .42)):   # cropped close: she works near flames
        p.part(p.oval(*f.at(*q), 3), hair, form=2, base=.5, cast=.1)
    f.nose(.95, 1.1, 1.0)
    f.lines(1)
    cap = ramp("5a5040", "14101c", "ffe0a0")
    p.part([f.at(1.0, .2), f.at(1.06, .02), f.at(.7, -.2), f.at(-.1, -.28), f.at(-.9, -.18), f.at(-1.24, .06), f.at(-1.1, .28), f.at(-.4, .22), f.at(.5, .18)], cap, form=5, base=.52)
    p.flow([f.at(.9, .14), f.at(.2, -.24)], [f.at(-1.08, .2), f.at(-.4, -.26)], 7, .1, 1.4)
    p.part([f.at(1.42, .26), f.at(1.2, .13), f.at(.4, .15), f.at(-.3, .22), f.at(.3, .28), f.at(1.0, .31)], cap, form=1.6, base=.42, cast=.3)
    p.part(p.oval(*f.at(.42, .04), 2.4), GOLD, form=1.4, base=.64)
    f.eyes("8a5a2a", 3, 1, lash=True, tilt=1)
    f.brows("2a1a20", 2, -1, .4)
    f.mouth("smile", "a8584a", 8)


def p_bargewoman(p):
    """Jessamy Quill: forty years on the canal. Grey plaits, a red headscarf, and roses painted on everything she owns."""
    p.gradient(ramp("36567a", "0a1226", "ffc070"), .5, .3)
    p.part(rect(-2, 54, 86, 100), ramp("1c3450", "060c18"), form=2, base=.36, cast=0)
    for i in range(8):
        y = 57 + i * 5
        p.crease([(p.rng.uniform(-4, 14), y), (p.rng.uniform(66, 88), y - 1)], .24, 1.4, .4, False)
    p.part([(48, 56, 0), (48, 38, 0), (88, 34, 0), (88, 56, 0)], ramp("2f6a4c", "0a1c1c", "ffe0a0"), form=2, base=.5, cast=0)
    p.part([(46, 39, 0), (46, 35, 0), (88, 30, 0), (88, 35, 0)], ramp("c83c34", "3a0818", "ffd090"), form=1, base=.52, cast=0)
    p.part(rect(66, 40, 74, 49), FLAME, form=2, base=.66, cast=0)
    for x in (53, 59, 80):                                                      # canal roses
        p.part(p.oval(x, 46, 3), ramp("e86a5a", "6a1428", "ffe0d0"), form=1.4, base=.6, cast=0)
        p.px(x + 3, 48, "8ad070")
        p.px(x - 3, 48, "8ad070")
    p.figure("ffb060")
    torso(p, ramp("7a3a4a", "1c0818", "ffd0a0"), top=69, width=74, slope=9)
    shoulders_cloth(p, 7, .1)
    panel(p, [(30, 72), (56, 72), (60, 100), (26, 100)], ramp("2c4a5c", "0a1020", "ffe0b0"), form=4)
    for x in (31, 54):
        p.part(p.oval(x, 76, 2.2), GOLD, form=1, base=.62)
    f = Face(p, skin("c88460", "46162a"), top=22, chin=65, w=33, jaw=.94, chinw=.5, cheek=1.08, neck=16)
    gray = ramp("b4b0b4", "3a3048", "fff4e4")
    for sx in (-1, 1):                                                           # two plaits, thick as mooring rope
        for i in range(8):
            x, y = f.at(sx * (1.04 + .05 * math.sin(i)), .5)
            p.part(p.oval(x + (.8 if i % 2 else -.8), y + i * 5.2, 4.2 - i * .12, 3.6, .5 if i % 2 else -.5), gray, form=2, base=.5)
        p.part(rect(x - 3, y + 38, x + 3, y + 41), ramp("c83c34"), form=1, base=.6)
    f.nose(.95, 1.25, 1.35)
    f.lines(4)
    sc = ramp("c83c34", "3a0818", "ffd090")
    p.part([f.at(1.02, .3), f.at(1.08, .06), f.at(.7, -.16), f.at(0, -.22), f.at(-.7, -.16), f.at(-1.1, .06), f.at(-1.06, .34), f.at(-.5, .2), f.at(.4, .17)], sc, form=5, base=.52)
    p.flow([f.at(1.0, .22), f.at(.6, -.12)], [f.at(-1.02, .26), f.at(-.7, -.1)], 6, .12, 1.5)
    for q in ((.6, .06), (.1, -.06), (-.4, .04), (-.8, .14), (-.1, .1)):
        x, y = f.at(*q)
        p.px(x, y, "ffe8d0")
        p.px(x + 1, y, "ffe8d0")
    for sx in (-1, 1):
        p.part(p.oval(*f.at(sx * .98, .72), 2.3), GOLD, form=1.2, base=.66)
    f.eyes("5a7a6a", 2, 0, tilt=1)
    f.brows("8a8088", 2, 0, .3)
    f.mouth("smirk", "a8504a", 10)


def p_constable(p):
    """Constable Tully, twenty-two: a helmet with room to grow into, and something he can't leave alone in his notebook."""
    _city(p, "4a4468", "101020", .4)
    p.halo(10, 20, 34, .24)
    p.figure("a8c0ff")
    blue = ramp("2a3a6a", "060818", "c8d8ff")
    torso(p, blue, top=68, width=60, slope=10)
    shoulders_cloth(p, 6, .09)
    f = Face(p, skin("ecc0a0", "5a2434"), top=26, chin=66, w=27, jaw=.82, chinw=.36, cheek=.98, neck=11, neck_y=76)
    p.part([(33, 66), (42, 70), (52, 66), (54, 73), (42, 77), (31, 73)], blue, form=2)
    for i in range(4):
        p.part(p.oval(42, 80 + i * 6, 1.9), ramp("c8ccd8", "3a4060", "ffffff"), form=1, base=.62)
    text(p, 34, 71, "9".replace("9", "0"), "f0f0f8")
    text(p, 47, 71, "4".replace("4", "1"), "f0f0f8")
    for sx in (-1, 1):                                                            # his ears hold it up
        p.part(p.oval(*f.at(sx * 1.08, .54), 3.4, 5), skin("ecb090", "5a2434"), form=2, base=.52)
    f.nose(.9, .95, 1.1, turn=.4)
    f.blush()
    f.freckles()
    hel = ramp("222c52", "04040e", "b8ccff")
    p.part([f.at(1.06, .3), f.at(1.08, .06), f.at(.86, -.34), f.at(.4, -.58), f.at(-.1, -.62), f.at(-.7, -.42), f.at(-1.1, .02), f.at(-1.14, .3), f.at(-.4, .22), f.at(.5, .2)], hel, form=7, base=.5)
    p.part([f.at(1.3, .36), f.at(1.1, .24), f.at(0, .17), f.at(-1.16, .26), f.at(-1.34, .38), f.at(-.4, .29), f.at(.5, .28)], hel, form=1.4, base=.56, cast=.3)
    p.crease([f.at(.1, -.6), f.at(.2, -.2), f.at(.24, .16)], .2, 1.4)
    p.part(p.oval(*f.at(-.05, -.66), 2.4), ramp("c8ccd8", "3a4060", "ffffff"), form=1.4, base=.6)
    x, y = f.at(.3, -.12)
    star = [(x + (5.6 if i % 2 == 0 else 2.6) * math.sin(i * math.pi / 5), y - (6 if i % 2 == 0 else 2.6) * math.cos(i * math.pi / 5), 0) for i in range(10)]
    p.part(star, ramp("d0d4e0", "3a4060", "ffffff"), form=1.4, base=.62)
    for sx in (-1, 1):
        p.crease([f.at(sx * .98, .32), f.at(sx * .8, .84), f.at(sx * .3, 1.02)], -.5, 1.3, .2)
    f.eyes("5a8ab0", 3, 0, tilt=1)
    f.brows("a06a3a", 1, -1, .8)
    p.dash([f.at(.52, .76), f.at(.2, .735), f.at(-.1, .76)], "b07a4a", .55)                 # the moustache is coming along
    f.mouth("worry", "b86a5a", 7)
    p.part([(54, 82, 0), (68, 78, 0), (72, 97, 0), (58, 101, 0)], ramp("efe6cc", "6a5a60", "ffffff"), form=1, base=.6)
    p.part([(54, 82, 0), (68, 78, 0), (68.6, 81, 0), (54.6, 85, 0)], ramp("20202c"), form=1, base=.5, cast=0)
    for i in range(4):
        p.dash([(58 + i, 88 + i * 3), (66 + i, 86 + i * 3)], "4a4a6a", .8)


def p_registrar(p):
    """Osric Pym, Registrar: bald as an egg, whiskers like two spaniels, a green eyeshade and ink to the elbow."""
    p.gradient(ramp("6a4a34", "180c14", "ffd890"), .4, .26)
    shelves(p, (6, 26, 46, 66, 86), ("8a3a34", "3a5a7a", "4a6a44", "b08a4a", "6a4a6a"))
    p.halo(12, 74, 46, .4)
    candle(p, 12, 80, 20)
    p.figure("ffc870")
    torso(p, ramp("ece4d2", "5a4a5c", "ffffff"), top=69, width=62, slope=12)
    shoulders_cloth(p, 7, .08)
    for pts in ([(33, 68), (20, 76), (24, 100), (38, 100)], [(52, 68), (64, 76), (61, 100), (47, 100)]):
        panel(p, pts, ramp("5c4438", "140810", "ffd8a0"), form=3)
    for x in (15, 65):
        p.part(rect(x, 86, x + 8, 89), ramp("4a8a5a"), form=1, base=.55)
    f = Face(p, skin("e8b498", "5a2430"), top=17, chin=64, w=30, jaw=.88, chinw=.42, cheek=1.04, neck=13)
    p.spot(*f.at(-.2, .04), 5, 3.4, .2)
    p.part([(34, 69), (41, 73), (34, 78)], ramp("8a2f4a", "20040c", "ffc0b0"), form=1.4)
    p.part([(51, 69), (43, 73), (51, 78)], ramp("8a2f4a", "20040c", "ffc0b0"), form=1.4)
    f.nose(1.0, 1.0, 1.2, .3)
    f.lines(4)
    w = ramp("e0dad0", "5a4658", "ffffff")
    for sx in (-1, 1):
        p.part([f.at(sx * .84, .42), f.at(sx * 1.12, .46), f.at(sx * 1.5, .74), f.at(sx * 1.52, 1.02), f.at(sx * 1.14, 1.1), f.at(sx * .8, .98), f.at(sx * .66, .8), f.at(sx * .82, .64)], w, form=4, base=.52)
        p.flow([f.at(sx * .9, .5), f.at(sx * .82, .7), f.at(sx * .9, .96)], [f.at(sx * 1.14, .52), f.at(sx * 1.42, .76), f.at(sx * 1.4, 1.0)], 7, .2)
    p.part([f.at(1.02, .26), f.at(.98, .13), f.at(0, .08), f.at(-1.0, .15), f.at(-1.06, .28), f.at(0, .2)], ramp("3a3a34"), form=1.4, base=.5)
    p.part([f.at(1.44, .4), f.at(1.06, .22), f.at(.1, .19), f.at(-.8, .24), f.at(-.6, .34), f.at(.3, .33), f.at(1.1, .4)], ramp("3aa060", "06301c", "d0ffb0"), form=2, base=.6, cast=.34)
    f.eyes("6a5a3a", 2, -1, bags=1, tilt=1)
    glasses(p, f, "half", "b8903c", 4)
    f.mouth("purse", "b06a5a", 7)
    p.part(p.stroke([(60, 98), (72, 66)], 2.2, smooth=False), ramp("f0ead8", "6a6080", "ffffff"), form=1)
    p.part([(71, 70), (68, 56), (76, 44), (80, 54), (75, 66)], ramp("f0ead8", "6a6080", "ffffff"), form=2.4)
    p.crease([(72, 68), (76, 48)], -.2, 1)


def p_lift_attendant(p):
    """Gus: forty-one years between Ground and Forty. The buttons are polished and so is he."""
    p.gradient(ramp("7a5a2c", "1c0c10", "fff0a8"), .56, .34)
    for x in range(-2, 88, 9):
        p.part(rect(x, 0, x + 1.4, 100), ramp("c89a3c", "3a1c14", "fff0a8"), form=1, base=.44, cast=0)
    for i in range(5):
        p.dash([(0, 20 * i + 6), (42, 20 * i - 6), (84, 20 * i + 6)], "e8c060", .3)
    p.part([(28, 13), (42, 4), (56, 13)], ramp("e8d8a0", "6a4a20", "ffffff"), form=2, base=.66, cast=0)
    p.halo(42, 6, 40, .4)
    p.figure("ffe080")
    red = ramp("8c2434", "20040c", "ffb890")
    torso(p, red, top=69, width=68, slope=7)
    shoulders_cloth(p, 4, .06)
    for sx in (-1, 1):
        p.part([(42 + sx * 24, 73), (42 + sx * 36, 77), (42 + sx * 37, 84), (42 + sx * 25, 80)], GOLD, form=2, base=.56)
        for i in range(4):
            p.part(p.oval(42 + sx * (9 - i), 78 + i * 6.4, 2), GOLD, form=1.2, base=.66)
        p.crease([(42 + sx * 11, 72), (42 + sx * 6, 100)], .22, 1.3)
    f = Face(p, skin("6a4030", "1c0814", "ffc890"), top=24, chin=66, w=29, jaw=.86, chinw=.42, cheek=1.02, neck=13, neck_y=77)
    p.part([(31, 67), (42, 71), (53, 67), (55, 74), (42, 78), (29, 74)], red, form=2)
    p.dash([(31, 71), (42, 75), (53, 71)], "f0c860")
    f.nose(.95, 1.35, 1.3)
    f.lines(4)
    white = ramp("e8e4e0", "4a3c54", "ffffff")
    for q in ((-.94, .34), (-1.02, .46), (-1.0, .6), (.92, .34), (.98, .48)):
        p.part(p.oval(*f.at(*q), 3), white, form=2, base=.52, cast=.1)
    moustache(p, f, white, 9, 3.4, 1.4, 1)
    box = [f.at(.86, .18), f.at(.8, -.18), f.at(-.1, -.26), f.at(-.94, -.16), f.at(-1.0, .2), f.at(0, .12)]
    p.part([(x, y, 0) for x, y in box], red, form=4, base=.54)
    p.part([f.at(.86, .16) + (0,), f.at(0, .09) + (0,), f.at(-1.0, .17) + (0,), f.at(-1.0, .25) + (0,), f.at(0, .17) + (0,), f.at(.86, .24) + (0,)], GOLD, form=1.4, base=.6)
    p.part(p.oval(*f.at(-.05, -.27), 2.2), GOLD, form=1.4, base=.64)
    p.crease([f.at(-.96, .28), f.at(-.8, .9), f.at(-.2, 1.04), f.at(.5, .98)], -.5, 1.2, .2)
    f.eyes("4a2c1c", 2, 0, tilt=2, bags=1)
    f.brows("f0ece8", 2, -1, .5)
    f.mouth("smile", "8a4a40", 9, y=1)


def p_baker(p):
    """Mrs Abara: the last oven lit in the Old Quarter. Flour, forearms, and enough buns for whoever comes back."""
    p.gradient(ramp("7a3a24", "180810", "ffc060"), .42, .3)
    for y in range(8, 100, 9):
        for x in range(-6 + (y // 9 % 2) * 8, 88, 16):
            p.part(rect(x, y, x + 15, y + 8), ramp("8a4a34", "240c14", "ffb070"), form=1.4, base=.36, cast=0)
    p.part([(54, 62, 0), (54, 36), (68, 24), (82, 36), (82, 62, 0)], FLAME, form=9, base=.6, cast=0)
    p.halo(68, 46, 50, .4)
    p.figure("ff9a40")
    torso(p, ramp("3a7a78", "06141c", "ffe0a0"), top=69, width=78, slope=8)
    shoulders_cloth(p, 7, .1)
    panel(p, [(27, 74), (58, 74), (64, 100), (21, 100)], ramp("f2ecdc", "6a5068", "ffffff"), form=5)
    for a in ([(29, 76), (35, 66)], [(56, 76), (50, 66)]):
        p.part(p.stroke(a, 4), ramp("f2ecdc", "6a5068", "ffffff"), form=1.5)
    for x, y in ((34, 84), (50, 90), (44, 80)):
        p.spot(x, y, 4, 3, -.08)
    f = Face(p, skin("5c3424", "1a0610", "ffb880"), top=24, chin=66, w=34, jaw=.96, chinw=.5, cheek=1.1, neck=17, neck_y=77)
    f.nose(.9, 1.4, 1.3)
    f.lines(2)
    wrap = ramp("f0b02c", "6a1c20", "fff8b0")
    p.part([f.at(1.0, .28), f.at(1.14, 0), f.at(.8, -.3), f.at(.1, -.44), f.at(-.7, -.36), f.at(-1.18, -.02), f.at(-1.06, .32), f.at(-.4, .16), f.at(.4, .13)], wrap, form=7, base=.52)
    p.flow([f.at(.96, .22), f.at(.9, -.16), f.at(.2, -.4)], [f.at(-1.0, .26), f.at(-.3, .02), f.at(-.6, -.32)], 8, .2, 1.6)
    p.part([f.at(.3, .0), f.at(.02, -.3), f.at(-.5, -.42), f.at(-.3, -.1), f.at(-.1, .1)], wrap, form=2.6, base=.58)
    for q in ((.7, .02), (.4, -.2), (-.6, -.1), (-.85, .1), (0, .06)):
        x, y = f.at(*q)
        for i in range(2):
            p.px(x + i, y, "3a7a78")
            p.px(x + i, y + 1, "c83c34")
    for sx in (-1, 1):
        p.part(p.oval(*f.at(sx * 1.0, .74), 2, 3), GOLD, form=1.2, base=.66)
    f.eyes("3a2018", 3, 0, lash=True, tilt=2)
    f.brows("20101a", 2, 0, .4)
    f.mouth("smile", "a84a4a", 11)
    f.blush("b84a3a", .22)
    for q in ((.5, .62), (.55, .66), (-.2, .3)):                                  # flour
        p.px(*f.at(*q), "fff8ec", .8)


def p_pip(p):
    """Pip, eight: a coat with room for next year, a label tied to it, and one mitten. She said she'd wait here, so she is."""
    _city(p, "44507c", "0c1026", .5)
    p.part(rect(4, 70, 7, 100), ramp("20202c"), form=1, base=.4, cast=0)
    p.halo(12, 40, 44, .3)
    p.figure("ffc070")
    coat = ramp("c84a3c", "3a0a20", "ffd8a0")
    torso(p, coat, top=77, width=52, slope=9)
    shoulders_cloth(p, 6, .1)
    for i in range(3):
        p.part(p.oval(42, 86 + i * 7, 2), ramp("4a3424"), form=1, base=.55)
    f = Face(p, skin("a86c4c", "3a1024", "ffd8a8"), top=34, chin=73, w=31, jaw=.94, chinw=.5, cheek=1.1, neck=10, neck_y=82, brow=1.02)
    p.part([(28, 75), (42, 80), (57, 75), (59, 81), (42, 87), (26, 81)], ramp("5aa0a8", "0a2434", "f0ffe8"), form=3)
    p.flow([(28, 77), (42, 82), (57, 77)], [(28, 81), (42, 86), (57, 81)], 4, .16, 1.2)
    hair = ramp("38222a", "0a040c", "d89a80")
    for sx in (-1, 1):                                                            # two puffs, one higher: her dad did them
        x, y = f.at(sx * 1.02, .06 if sx > 0 else .16)
        for i in range(9):
            a = i / 9 * math.tau
            p.part(p.oval(x + 5 * math.cos(a), y + 5 * math.sin(a), 4.2), hair, form=2, base=.46, cast=.05)
        p.part(p.oval(x, y, 5), hair, form=3, base=.5, cast=0)
        p.part(rect(x - sx * 6 - 1.6, y + 2, x - sx * 6 + 1.6, y + 6), ramp("f0c83c"), form=1, base=.62)
    p.part([f.at(.96, .4), f.at(1.0, .14), f.at(.6, -.06), f.at(0, -.1), f.at(-.6, -.06), f.at(-1.0, .14), f.at(-1.0, .44), f.at(-.6, .24), f.at(0, .17), f.at(.6, .22)], hair, form=4, base=.5)
    p.crease([f.at(.04, -.08), f.at(.02, .16)], -.3, 1.2)
    f.nose(.86, 1.0, 1.0, turn=.5)
    f.blush("d8584a", .34)
    f.eyes("4a2a1a", 4, 0, lash=True, tilt=1)
    f.brows("2a161c", 1, -1, .7)
    f.mouth("flat", "a8584a", 6)
    p.part([(50, 86, 0), (63, 84, 0), (64, 93, 0), (51, 95, 0)], ramp("f0e6c8", "7a6060", "ffffff"), form=1, base=.62)
    text(p, 53, 87, "N", "3a3440")
    text(p, 58, 86, "0", "3a3440")


def p_docker(p):
    """Tomas, Pip's dad: a coal wharf's worth of shoulder, a donkey jacket and somebody he hasn't stopped looking for."""
    p.gradient(ramp("4a4450", "0c0810", "ffb060"), .34, .3)
    for x, y, w, h in ((-2, 10, 22, 26), (18, 22, 16, 20), (58, 8, 28, 30), (-2, 40, 18, 30), (68, 42, 20, 30)):
        p.part(rect(x, y, x + w, y + h), ramp("6a4a34", "180c14", "ffc080"), form=1.6, base=.36, cast=.1)
        p.crease([(x, y), (x + w, y + h)], -.16, 1.6, .3, False)
    p.halo(74, 88, 40, .34)
    p.figure("ffa850")
    jac = ramp("363c50", "08080e", "ffd8a0")
    torso(p, jac, top=69, width=84, slope=7)
    shoulders_cloth(p, 6, .1)
    p.part([(4, 76), (26, 70), (22, 86), (0, 92)], ramp("6a4a34", "180c14", "ffd090"), form=3, clip=p.mask)
    p.part([(80, 76), (58, 70), (62, 86), (86, 92)], ramp("6a4a34", "180c14", "ffd090"), form=3, clip=p.mask)
    panel(p, [(34, 70), (42, 92), (51, 70)], ramp("a8a090", "34283a", "fff0d0"), form=2)
    f = Face(p, skin("8a5438", "2a0a1c", "ffcc98"), top=20, chin=65, w=32, jaw=.98, chinw=.52, cheek=1.02, neck=19)
    f.nose(1.0, 1.3, 1.2)
    f.lines(2)
    hair = ramp("20161c", "06030a", "b88070")
    p.part([f.at(.96, .44), f.at(1.04, .16), f.at(.8, -.06), f.at(0, -.12), f.at(-.84, -.06), f.at(-1.06, .16), f.at(-1.0, .46), f.at(-.8, .22), f.at(0, .14), f.at(.76, .2)], hair, form=4, base=.46)
    p.part([f.at(.86, .6), f.at(.8, .9), f.at(.4, 1.08), f.at(-.3, 1.08), f.at(-.86, .9), f.at(-.98, .56), f.at(-.7, .72), f.at(-.3, .72), f.at(.1, .69), f.at(.5, .72)], hair, form=3, base=.44, cast=.1)
    f.eyes("4a2a1a", 3, 1, tilt=2, bags=2)
    f.brows("1c1016", 3, -1, .6)
    f.mouth("open", "9a5448", 8)
    # The other mitten.
    p.part([(60, 88), (66, 80), (73, 82), (74, 94), (62, 97)], ramp("5aa0a8", "0a2434", "f0ffe8"), form=2.6, base=.56)
    p.part([(59, 90), (56, 84), (60, 82), (63, 88)], ramp("5aa0a8", "0a2434", "f0ffe8"), form=1.6, base=.56)
    p.dash([(63, 94), (73, 92)], "f0f0e0", .7)


def p_the_founder(p):
    """The Founder: bronze, weather, and a pigeon who has never once been asked to leave."""
    _city(p, "4a5a7c", "0c1020", .5)
    p.halo(42, 10, 60, .2)
    p.figure("c8f0d8")
    br = ramp("5a8a78", "0a1c22", "e8ffd8")
    dk = ramp("3e6a60", "08161c", "d0f0c8")
    torso(p, br, top=68, width=76, slope=6)
    shoulders_cloth(p, 7, .13, 2)
    panel(p, [(35, 66), (42, 94), (50, 66)], dk, form=2)
    panel(p, [(34, 64), (18, 74), (28, 82), (38, 100), (40, 84)], br)
    panel(p, [(51, 64), (66, 74), (56, 82), (46, 100), (44, 84)], br)
    p.part([(33, 66), (42, 70), (52, 66), (50, 76), (43, 84), (35, 76)], dk, form=2.4)
    f = Face(p, ramp("6a9a84", "0a1c22", "f0ffe0"), top=20, chin=63, w=31, jaw=.92, chinw=.48, cheek=1.0, neck=16)
    f.nose(1.05, 1.2, 1.1, .5)
    f.lines(3)
    for sx in (-1, 1):
        p.part([f.at(sx * .82, .3), f.at(sx * 1.1, .36), f.at(sx * 1.26, .66), f.at(sx * 1.1, .92), f.at(sx * .8, .84), f.at(sx * .86, .56)], br, form=3, base=.5)
        p.flow([f.at(sx * .88, .4), f.at(sx * .88, .8)], [f.at(sx * 1.1, .42), f.at(sx * 1.14, .8)], 5, .22)
    moustache(p, f, br, 13, 5, 1, 1.1)
    p.part([f.at(.86, .18) + (0,), f.at(.94, -.42) + (0,), f.at(-.94, -.46) + (0,), f.at(-.9, .2) + (0,), f.at(0, .12) + (0,)], dk, form=5, base=.52)
    p.part([f.at(1.34, .24), f.at(1.0, .12), f.at(0, .06), f.at(-1.0, .14), f.at(-1.36, .27), f.at(-.5, .2), f.at(.5, .18)], br, form=1.8, base=.56, cast=.3)
    for x0, y0, y1 in ((25, 24, 40), (55, 60, 76), (33, 76, 94), (48, 30, 36), (62, 80, 96), (20, 82, 96)):   # verdigris, running
        p.crease([(x0, y0), (x0 + .6, y1)], .26, 2, .5)
    f.eyes("c8f0d8", 2, 0, white="8ab8a0")
    f.brows("2a4a44", 3, 2, 0)
    f.mouth("frown", "3e6a60", 9)
    gr = ramp("8a90a4", "2a2c40", "ffffff")                                           # the pigeon
    x, y = 16, 74
    p.part([(x - 7, y + 1), (x - 9, y - 3), (x - 2, y - 6), (x + 4, y - 8), (x + 5, y - 3), (x + 1, y + 1)], gr, form=2.4, base=.55)
    p.part(p.oval(x + 5, y - 9, 2.8), ramp("5a7a8a", "2a2c40", "d0ffe0"), form=1.6, base=.55)
    p.px(x + 8, y - 9, "f0b040")
    p.px(x + 6, y - 10, "e84a2a")


def p_tamsin(p):
    """Tamsin, charcoal-burner: smoke keeps the wasps off. Copper hair in a scarf, soot, sparks, no fear at all."""
    p.gradient(ramp("4a5a4a", "0c1218", "ffd8a0"), .44, .2)
    for x, w in ((4, 6), (20, 4), (66, 5), (80, 7)):
        p.part([(x - w * .5, 100, 0), (x - w * .3, -2, 0), (x + w * .3, -2, 0), (x + w * .6, 100, 0)], ramp("2c3430", "080c10"), form=1.6, base=.36, cast=0)
    p.part([(54, 100, 0), (58, 82), (70, 72), (82, 80), (88, 100, 0)], ramp("4a3a34"), form=4, base=.4, cast=0)
    p.spot(70, 92, 6, 5, .7, 2, False)
    for x, y, r in ((68, 62, 7), (74, 50, 9), (66, 36, 11), (76, 20, 13), (62, 8, 12)):
        p.part(p.oval(x, y, r, r * .8), ramp("8a8a88", "3a4048", "e8e0d0"), form=4, base=.4, cast=0)
    p.halo(70, 90, 40, .3)
    p.figure("ff8a38")
    coat = ramp("5a4a40", "140c14", "ffc890")
    torso(p, coat, top=69, width=62, slope=11)
    shoulders_cloth(p, 8, .11)
    panel(p, [(33, 68), (42, 98), (51, 68)], ramp("a88e60"), form=3)
    f = Face(p, skin("dca27c"), top=21, chin=62, w=28, jaw=.80, chinw=.32, cheek=1.03, neck=11)
    hair = ramp("b8502a", "2c0818", "ffc070")
    p.part([f.at(-.8, .3), f.at(-1.2, .4), f.at(-1.5, .64), f.at(-1.42, .92), f.at(-1.66, 1.14), f.at(-1.36, 1.36) + (0,), f.at(-1.02, 1.2), f.at(-.98, .9), f.at(-.86, .6)], hair, form=3)
    p.flow([f.at(-.9, .4), f.at(-1.05, .8), f.at(-1.15, 1.26)], [f.at(-1.2, .46), f.at(-1.4, .84), f.at(-1.5, 1.2)], 7, .2)
    p.part([f.at(.9, .3), f.at(1.14, .44), f.at(1.1, .7), f.at(1.2, .9) + (0,), f.at(.96, .8), f.at(.92, .56)], hair, form=2)
    p.part([(32, 66), (43, 71), (54, 66), (57, 73), (43, 80), (29, 73)], ramp("c8a040"), form=2.5)
    p.flow([(31, 68), (43, 74), (55, 68)], [(31, 72), (43, 78), (55, 72)], 4, .14)
    f.nose(.92, .9, .9, turn=.6)
    f.freckles(n=14)
    p.part([f.at(.98, .36), f.at(1.0, .16), f.at(.6, .1), f.at(.2, .2), f.at(-.2, .15), f.at(-.7, .26), f.at(-.9, .44), f.at(-1.0, .2), f.at(0, .0), f.at(1.02, .12)], hair, form=2, base=.52)
    p.flow([f.at(.1, .1), f.at(.7, .14), f.at(.98, .32)], [f.at(.1, .16), f.at(.5, .15), f.at(.94, .34)], 4, .2, 1)
    sc = ramp("4a7a80", "0c1828", "fff0c0")
    p.part([f.at(1.04, .2), f.at(1.06, .0), f.at(.6, -.18), f.at(-.2, -.24), f.at(-.95, -.12), f.at(-1.2, .12), f.at(-1.1, .34), f.at(-.8, .2), f.at(-.1, .09), f.at(.6, .1)], sc, form=5, base=.5)
    p.flow([f.at(.9, .1), f.at(0, .02), f.at(-1.0, .22)], [f.at(.7, -.14), f.at(-.2, -.2), f.at(-1.1, .04)], 5, .14, 1.5)
    for t, y in ((.6, .0), (.1, -.1), (-.4, -.04), (-.8, .08), (.3, .02), (-.1, .02)):
        p.px(*f.at(t, y), "f0e0a0")
    for pts in ([f.at(-1.06, .2), f.at(-1.5, .08), f.at(-1.7, .2), f.at(-1.4, .3)], [f.at(-1.06, .24), f.at(-1.4, .36), f.at(-1.48, .54), f.at(-1.2, .42)]):
        p.part(pts, sc, form=1.6, base=.5)
    f.eyes("5a8a4a", 3, 0, lash=True)
    f.brows("8a3a20", 2, 0, 1)
    f.mouth("smirk", w=9)
    for q in ((-1, 8), (0, 8), (1, 8), (0, 9), (1, 9), (2, 9), (-7, 12), (-6, 12), (-6, 13)):
        p.px(f.near + q[0], f.ey + q[1], "2c2028", .42)
    for x, y in ((62, 30), (76, 44), (12, 52), (68, 58), (26, 14), (80, 66), (8, 28)):
        p.px(x, y, "ffb040")
        p.px(x + 1, y - 1, "ff7020", .6)


def p_wick(p):
    """Wick, Tamsin's man: a week in a dark shed, and quite good at it. All ears, stubble and daylight in slats."""
    p.gradient(ramp("3a2c28", "0c0810", "ffe8b0"), .3, .2)
    for x in range(-4, 90, 13):
        p.part(rect(x, -2, x + 11.4, 100), ramp("5a4232", "120a12"), form=1.4, base=.32, cast=0)
        p.flow([(x + 2, 0), (x + 3, 50), (x + 2, 98)], [(x + 10, 0), (x + 9, 50), (x + 10, 98)], 4, .06, 1)
        p.part(rect(x + 11.4, -2, x + 12.8, 100), ["ffd890", "fff0c8"], form=1, base=.7, cast=0)
    p.part([(70, 4), (78, 6), (76, 26), (72, 24)], ramp("8a8e98"), form=1.4, base=.4)
    p.part(rect(72.6, 24, 75, 52), WOOD, form=1, base=.45)
    p.figure("ffe0a0")
    torso(p, ramp("8a7a5a"), top=71, width=54, slope=14)
    shoulders_cloth(p, 8, .12)
    f = Face(p, skin("e4b090"), top=18, chin=65, w=25, jaw=.74, chinw=.38, cheek=.92, neck=9.5, ear=False)
    for s, k in ((-1, 1.0), (1, .7)):
        x, y = f.at(s * 1.0, .54)
        o = f.d * s
        p.part([(x - o, y - 5), (x + o * 5 * k, y - 7), (x + o * 6.4 * k, y - 1), (x + o * 3 * k, y + 5), (x - o, y + 5)], f.sk, form=2, base=.5)
        p.part([(x, y - 3), (x + o * 3.6 * k, y - 4.6), (x + o * 4 * k, y - .6), (x + o * 1.6 * k, y + 2.4)], ramp("c07058"), form=1, base=.4, cast=0)
    sc = ramp("5a7090")
    p.part([(31, 68), (42, 72), (53, 68), (57, 76), (43, 84), (27, 76)], sc, form=3)
    p.flow([(30, 71), (42, 76), (55, 71)], [(30, 76), (42, 82), (55, 76)], 5, .15)
    p.part([(46, 80), (54, 77), (60, 100, 0), (49, 100, 0)], sc, form=2.5)
    f.nose(1.12, .9, 1.1, .8)
    f.lines(1)
    for _ in range(44):
        t, y = p.rng.uniform(-.8, .74), p.rng.uniform(.76, .98)
        if abs(t) < 1.02 - max(0, y - .8) * 3 and not (.74 < y < .89 and -.2 < t < .5):
            p.px(*f.at(t, y), "7a5038", .45)
    hair = ramp("c09450", "3a1c20", "fff0b0")
    p.part([f.at(-.94, .5), f.at(-1.26, .34), f.at(-1.5, .3) + (0,), f.at(-1.28, .14), f.at(-1.5, .0) + (0,), f.at(-1.06, -.06), f.at(-1.0, -.22) + (0,), f.at(-.5, -.14), f.at(-.2, -.28) + (0,), f.at(.1, -.15), f.at(.6, -.22) + (0,), f.at(.8, -.04),
            f.at(1.24, .02) + (0,), f.at(1.06, .18), f.at(1.1, .4) + (0,), f.at(.84, .26), f.at(.6, .36) + (0,), f.at(.4, .22), f.at(.1, .34) + (0,), f.at(-.2, .21), f.at(-.5, .34) + (0,), f.at(-.74, .3), f.at(-.86, .44)], hair, form=4, base=.5)
    p.flow([f.at(0, -.14), f.at(-.7, .06), f.at(-1.0, .42)], [f.at(0, .1), f.at(-.4, .18), f.at(-.8, .34)], 7, .2)
    p.flow([f.at(.1, -.14), f.at(.6, .02), f.at(1.0, .28)], [f.at(.1, .1), f.at(.4, .16), f.at(.7, .24)], 5, .2)
    f.eyes("5a7aa0", 4, -1, tilt=0, bags=1)
    f.brows("8a6030", 1, -2, 1.6)
    f.mouth("worry", w=7)
    p.dash([f.at(.6, .24), f.at(.66, .3)], "a8e0ff")


def p_hob(p):
    """Hob, farmhand: he used to only have to count the sheep. A barn door, a flat straw fringe, a blade of beans."""
    p.gradient(ramp("8a3830", "20081a", "ffb080"), .44, .3)
    for x in range(-4, 90, 11):
        p.part(rect(x, -2, x + 10.4, 100), ramp("9c4034", "200a1a", "ffc090"), form=1.2, base=.4, k=.3, cast=0)
    for pts in ([(4, 4), (80, 4)], [(4, 60), (80, 60)], [(4, 6), (80, 58)]):
        p.part(p.stroke(pts, 6, smooth=False), ramp("ead8c0", "5a3448"), form=1.6, base=.46)
    p.figure("ffe8a8")
    torso(p, ramp("d8c89c", "4a3444"), top=68, width=82, slope=7)
    for x in range(4, 84, 8):
        p.crease([(x, 66), (x, 100)], -.12, 2, .4, taper=0)
    den = ramp("4a6a9a")
    p.part([(28, 84, 0), (57, 84, 0), (62, 100, 0), (23, 100, 0)], den, form=3)
    for a, b in (((25, 68), (30, 88)), ((60, 68), (55, 88))):
        p.part(p.stroke([a, b], 6, smooth=False), den, form=1.6)
        p.part(p.oval(b[0], b[1], 2.2), GOLD, form=1, base=.6)
    f = Face(p, skin("e09a70"), top=20, chin=66, w=35, jaw=1.0, chinw=.62, cheek=1.0, neck=22, neck_y=77)
    panel(p, [(28, 68), (41, 76), (34, 82), (22, 73)], ramp("e4d6b0", "4a3444"), form=2)
    panel(p, [(57, 68), (43, 76), (51, 82), (63, 73)], ramp("e4d6b0", "4a3444"), form=2)
    f.nose(.95, 1.25, 1.2, turn=.4)
    hair = ramp("e8c464", "6a3020", "fffbc8")
    p.part([f.at(-.94, .54), f.at(-1.12, .4), f.at(-1.12, .08), f.at(-.7, -.1), f.at(0, -.15), f.at(.7, -.09), f.at(1.08, .08), f.at(1.06, .4), f.at(.9, .36), f.at(.88, .27) + (0,), f.at(.4, .30), f.at(-.1, .28), f.at(-.6, .31), f.at(-.84, .30) + (0,), f.at(-.86, .5)],
           hair, form=4, base=.54)
    p.flow([f.at(-1.0, .06), f.at(-.95, .34)], [f.at(1.0, .04), f.at(.95, .3)], 17, .16, 1.4)
    p.crease([f.at(-.9, .06), f.at(0, .0), f.at(.9, .05)], .16, 3, 1)
    f.eyes("6a90b0", 3, 0, tilt=1)
    f.brows("b8843c", 2, -1, .2)
    f.mouth("flat", w=9)
    f.blush("e0604a", .34, 3)
    f.freckles("b0603a", 12)


def p_perrin(p):
    """Old Perrin, groundsman: he winds the gates shut and loses the handle. Moss, hedges at dusk, an ancient hat."""
    p.gradient(ramp("7a5a80", "20183c", "ffc890"), .62, .4)
    for x, r in ((10, 10), (74, 11)):
        for y, k in ((66, 1.0), (50, .78), (38, .55)):
            m = p.part(p.oval(x, y, r * k), ramp("3a5e44", "0c1428", "e8d090"), form=5, base=.42, cast=0)
            for _ in range(int(20 * k)):
                p.spot(x + p.rng.uniform(-r, r) * k, y + p.rng.uniform(-r, r) * k, 1.1, .8, p.rng.choice((-.15, .13)), .3, m)
    leaves(p, -4, 74, 90, 100, ramp("34563e", "0c1428", "e8d090"), 50, 4)
    p.figure("ffb070")
    coat = ramp("6a5c48", "18101c", "ffdca0")
    torso(p, coat, top=74, width=62, slope=8)
    shoulders_cloth(p, 7, .12, 2)
    f = Face(p, skin("c88a68", "42182c"), top=28, chin=70, w=29, jaw=.84, chinw=.42, cheek=1.02, neck=11, neck_y=82)
    f.nose(1.1, 1.3, 1.55, .6)
    f.lines(5)
    beard = ramp("e8e4dc", "4a4060", "ffffff")
    p.part([f.at(.94, .56), f.at(1.04, .86), f.at(.7, 1.1), f.at(.5, 1.46), f.at(.1, 1.66) + (0,), f.at(-.3, 1.4), f.at(-.8, 1.12), f.at(-1.12, .8), f.at(-1.1, .46), f.at(-.9, .46), f.at(-.72, .7), f.at(-.36, .82), f.at(-.1, .78), f.at(.3, .77), f.at(.6, .8), f.at(.78, .72)],
           beard, form=4, base=.52)
    p.flow([f.at(-1.0, .6), f.at(-.8, 1.0), f.at(.0, 1.55)], [f.at(-.4, .84), f.at(-.2, 1.1), f.at(.1, 1.6)], 8, .17)
    p.flow([f.at(.95, .66), f.at(.7, 1.0), f.at(.2, 1.55)], [f.at(.4, .84), f.at(.3, 1.1), f.at(.12, 1.6)], 6, .17)
    moustache(p, f, beard, 9, 4.4, 3.4, 1.0)
    hat = ramp("6e6248", "181424", "ffdca0")
    p.part([f.at(.84, .28), f.at(.8, -.16), f.at(.3, -.42), f.at(-.2, -.32), f.at(-.7, -.44), f.at(-1.0, -.14), f.at(-.98, .28)], hat, form=5, base=.48)
    p.crease([f.at(.3, -.36), f.at(-.1, -.14), f.at(-.6, -.36)], -.2, 3, 1)
    p.part([f.at(.85, .15), f.at(0, .1), f.at(-1.0, .15), f.at(-1.0, .25), f.at(0, .2), f.at(.86, .25)], ramp("3a3034"), form=1.4)
    p.part([f.at(1.9, .44), f.at(1.3, .26), f.at(.5, .2), f.at(-.6, .22), f.at(-1.5, .22), f.at(-2.1, .36), f.at(-1.4, .44), f.at(-.5, .36), f.at(.4, .35), f.at(1.2, .42)], hat, form=2.4, base=.48, cast=.42, drop=(1.4, 3.6))
    p.part(p.stroke([f.at(-.7, .18), f.at(-1.1, -.1), f.at(-1.4, -.36)], 2.4, 2), ramp("c85a3a"), form=1, base=.55)
    p.part(p.oval(*f.at(-1.3, .28), 4, 1.6), ramp("7a9a4a"), form=1.2, base=.5, cast=0)
    f.eyes("4a6a80", 2, 0, tilt=1, bags=1)
    f.brows("f0ece4", 3, 0, -.4, .8)


def p_cobb(p):
    """Cobb: his front step went on Tuesday, so he comes out of the window now. A nightcap and geraniums."""
    p.gradient(ramp("ddc6a0", "5a3c4a", "fffbe8"), .56, .44)
    for y in range(4, 98, 9):
        p.crease([(0, y), (84, y + p.rng.uniform(-1, 1))], -.06, 1.2, .4, False, 0)
    p.part(rect(10, 2, 76, 100), ramp("4a6a58"), form=2, base=.5, cast=.25)
    p.part(rect(15, 7, 71, 100), ramp("3a2c3c", "0c0814", "ffc070"), form=5, base=.3, k=.2, cast=0)
    p.spot(54, 34, 16, 20, .22, 7, False)
    for x in (0, 78):
        p.part(rect(x, 0, x + 7, 98), ramp("5a8a6c"), form=1.5, base=.5)
        for y in range(4, 96, 5):
            p.crease([(x + 1, y), (x + 6, y)], -.2, 1.2, .2)
    p.figure("ffd890")
    gown = ramp("dfe2ee", "4a4870", "ffffff")
    torso(p, gown, top=70, width=62, slope=11)
    for x in range(14, 74, 7):
        p.part(p.stroke([(x, 66), (x + (x - 42) * .06, 100)], 1.6, smooth=False), ramp("7a98c8"), form=1, base=.52, clip=p.mask if False else None, cast=0) if 16 < x < 70 else None
    f = Face(p, skin("e4a888"), top=24, chin=66, w=33, jaw=.96, chinw=.5, cheek=1.08, neck=15, neck_y=77)
    panel(p, [(31, 68), (42, 76), (35, 81), (26, 73)], gown, form=2)
    panel(p, [(54, 68), (43, 76), (50, 81), (59, 73)], gown, form=2)
    f.nose(.96, 1.3, 1.5)
    f.lines(2)
    hair = ramp("7a5038", "200c18", "ffc890")
    for s in (-1, 1):
        p.part([f.at(s * .88, .3), f.at(s * 1.12, .32), f.at(s * 1.3, .5), f.at(s * 1.14, .64), f.at(s * .96, .58), f.at(s * .86, .44)], hair, form=2)
    moustache(p, f, hair, 7, 4, 2.0, 1.1)
    cap = ramp("c86a78", "3a1430", "ffe8d8")
    p.part([f.at(1.0, .22), f.at(1.0, -.04), f.at(.5, -.26), f.at(-.2, -.4), f.at(-.9, -.44), f.at(-1.5, -.2), f.at(-1.86, .2), f.at(-1.9, .5), f.at(-1.62, .52), f.at(-1.5, .24), f.at(-1.12, .06), f.at(-1.04, .26), f.at(0, .2)], cap, form=4.5, base=.52)
    for i in range(6):
        t = i / 5
        p.crease([f.at(.9 - t * 1.6, -.4), f.at(.7 - t * 1.5, .24)], .16, 2.4, .4)
    p.part([f.at(1.06, .15), f.at(0, .08), f.at(-1.1, .15), f.at(-1.1, .3), f.at(0, .23), f.at(1.04, .3)], ramp("f4ecdc"), form=2, base=.58, cast=.25)
    p.part(p.oval(*f.at(-1.76, .6), 3.8), ramp("f4ecdc"), form=2, base=.6)
    f.eyes("5a6a50", 3, 0, tilt=1, bags=1)
    f.brows("5a3828", 2, -2, 1)
    f.mouth("flat", w=5, y=2.6)
    f.blush("e0705a", .3, 3)
    p.part(rect(4, 90, 80, 100), WOOD, form=2, base=.5, cast=.3)
    for x in range(8, 80, 9):
        if abs(x - 42) > 14:
            for _ in range(5):
                p.part(p.oval(x + p.rng.uniform(-4, 4), 89 + p.rng.uniform(-3, 2), 2.6, 1.8), ramp("4a8a48"), form=1, base=.48, cast=0)
            for _ in range(4):
                p.part(p.oval(x + p.rng.uniform(-3, 3), 85 + p.rng.uniform(-3, 2), 1.9), ramp("ee4a40", "5a0c20", "ffd0b0"), form=1, base=.6, cast=.1)


def p_notice(p):
    """A Board notice, nailed to a post in somebody's field."""
    p.gradient(ramp("a8b0b0", "4a5468", "fff0d0"), .6, .46)
    p.part([(-2, 66), (40, 60), (86, 66), (86, 100, 0), (-2, 100, 0)], ramp("8a7a48", "2c2430", "ffe8a0"), form=5, base=.46, cast=0)
    for i in range(30):
        x, y = p.rng.uniform(0, 84), p.rng.uniform(68, 98)
        p.crease([(x, y + 5), (x + 1, y - 3)], p.rng.choice((.18, -.18)), 1.2, .2, False)
    p.figure("fff0d0")
    p.part(rect(35, 4, 50, 100), WOOD, form=3, base=.5)
    p.flow([(37, 4), (37, 98)], [(48, 4), (48, 98)], 6, .1, 1)
    p.part([(12, 14, 0), (70, 11, 0), (73, 74, 0), (62, 76), (15, 78, 0)], ramp("f4eedc", "5a4a60", "ffffff"), form=3, base=.62, cast=.35)
    p.part([(62, 76, 0), (73, 74, 0), (64, 66)], ramp("c8bca4"), form=1.4, base=.5)
    p.part([(12.4, 18, 0), (70.3, 15, 0), (70.8, 26, 0), (12.9, 29, 0)], ramp("3a3a52"), form=1, base=.45, cast=0)
    for i, ch in enumerate("NOTICE"):
        text(p, 29 + i * 4, 21 - i // 3, ch, "f8f0dc")
    for i in range(7):
        p.dash([(18, 34 + i * 4.4), (64 - (i * 7) % 17, 32 + i * 4.4)], "7a7488", .8)
    p.part(p.oval(56, 66, 7.4), ramp("c82c38", "3a0414", "ffc0a0"), form=3, base=.54)
    p.part(p.oval(56, 66, 4.8), ramp("c82c38", "3a0414", "ffc0a0"), form=1.4, base=.46, cast=0)
    text(p, 55, 64, "B", "ffd0b0")
    for x, y in ((41, 14), (42, 75)):
        p.part(p.oval(x, y, 1.9), STEEL, form=1, base=.65, cast=.3)


def p_tube(p):
    """The speaking tube on Dr. Vask's door: brass, polite, and shut."""
    p.gradient(ramp("5a5048", "100c14", "ffd890"), .42, .24)
    leaves(p, -4, -6, 14, 100, ramp("4a6a3c", "0c1820"), 40, 4)
    leaves(p, 72, -6, 90, 100, ramp("4a6a3c", "0c1820"), 40, 4)
    p.part(rect(14, -2, 70, 100), ramp("5c6a70"), form=4, base=.42)
    for y in (6, 92):
        for x in (19, 42, 65):
            p.part(p.oval(x, y, 2), STEEL, form=1, base=.5)
    p.figure("ffd070")
    p.part(p.stroke([(62, -4), (62, 20), (58, 34), (46, 42)], 11), BRASS, form=3.4, base=.5)
    for y in (4, 16):
        p.part(rect(55, y, 69, y + 4), GOLD, form=1.6, base=.55)
    p.part(p.oval(40, 50, 23), BRASS, form=5, base=.5, cast=.35)
    p.part(p.oval(40, 50, 18.5), GOLD, form=3, base=.52, cast=.15)
    p.part(p.oval(40, 50, 14), ramp("2a1a20", "08040a", "8a5a30"), form=6, base=.32, k=-.4, cast=0)
    p.part(p.oval(40, 50, 7), ramp("140a10", "040206"), form=3, base=.25, cast=0)
    p.part([(18, 74, 0), (62, 74, 0), (62, 86, 0), (18, 86, 0)], GOLD, form=1.6, base=.6)
    text(p, 25, 78, "DR", "4a2c18")
    text(p, 36, 78, "VASK", "4a2c18")
    for x in (20.5, 59.5):
        p.px(x, 80, "4a2c18")


def p_system_ai(p):
    """The System AI: a terminal nobody has turned off, in a room nobody has been in. Two eyes and a line."""
    p.gradient(ramp("1c2c40", "04060e", "60ffff"), .3, .14)
    for x in (0, 15, 57, 72):
        p.part(rect(x, -2, x + 12, 100), ramp("243040", "06080e"), form=1.4, base=.36, cast=0)
        for y in range(3, 98, 7):
            p.part(rect(x + 2, y, x + 10, y + 4.6), ramp("10161f"), form=1, base=.4, cast=0)
            for i in range(3):
                if p.rng.random() < .55 and not (7 < x + 3 + i * 2 < 78 and y > 6):
                    p.px(x + 3 + i * 2, y + 2, p.rng.choice(["40ffd8", "40ffd8", "ffb040", "ff5050"]), .8)
    p.halo(42, 40, 48, .4)
    p.figure("60fff0")
    shell = ramp("cfc4a4", "3a2c40", "fffbe8")
    p.part([(14, 84, 0), (70, 84, 0), (78, 100, 0), (6, 100, 0)], shell, form=3, base=.52)
    for y in (88, 92, 96):
        for x in range(14 - (y - 88) // 2, 70, 5):
            p.part(rect(x, y, x + 3.8, y + 2.6), ramp("8a8070"), form=1, base=.58, cast=.1)
    p.part(rect(30, 74, 54, 85), shell, form=2, base=.42)
    p.part([(9, 14), (12, 10), (72, 10), (75, 14), (76, 70), (72, 76), (12, 76), (8, 70)], shell, form=5, base=.54)
    p.part([(14, 17), (17, 15), (67, 15), (70, 17), (71, 60), (68, 63), (16, 63), (13, 60)], ramp("6a6258"), form=1.6, base=.4, cast=0)
    scr = ramp("0e4a50", "021018", "80fff0")
    p.part([(17, 20), (20, 18), (64, 18), (67, 20), (68, 58), (65, 60), (19, 60), (16, 58)], scr, form=9, base=.36, k=-.3, cast=0)
    p.spot(42, 38, 18, 13, .22, 6)
    for y in range(18, 60, 2):
        for x in range(17, 67):
            p.px(x, y, "021018", .22)
    c, g = "7affee", "2ac8b8"
    for x in (28, 49):
        for j in range(7):
            for i in range(7):
                if (i in (0, 6)) and (j in (0, 6)):
                    continue
                p.px(x + i, 30 + j, c if 0 < i < 6 and 0 < j < 6 else g)
        p.px(x + 1, 31, "ffffff")
        p.px(x + 2, 31, "ffffff")
    for i in range(16):
        p.px(34 + i, 49, c)
        p.px(34 + i, 50, g, .6)
    p.px(33, 48, c)
    p.px(50, 48, c)
    for i in range(9):
        p.px(21 + i, 22 + i % 2 * 0, g, .5) if i % 3 else None
    for i in range(7):
        p.px(23 - i // 2 + 0, 24 + i, "d0fff8", .35)
    p.part(p.oval(66, 69.5, 1.8), ["30ff70", "a0ffb0"], form=1, base=.8)
    p.part(rect(14, 68, 34, 71), ramp("5a5248"), form=1, base=.4, cast=0)


# --- the contestants: parts that take their colours in the game --------------------------------------------------
# Painted in key colours: `keys` says which pixels are skin, hair, jacket, collar and shirt, and CastPortrait
# gives each its own ramp from the player's ContestantLook.
KEYS = ["skin", "hair", "jacket", "accent", "shirt", "hat"]
HATS = ["cap", "brim", "cone", "dome"]


def _hat(p, f, kind):
    c = ramp("b0b0b0", "201828", "ffffff")
    if kind == "cone":
        p.part([f.at(1.0, .27), f.at(.62, -.1), f.at(.05, -.44) + (0,), f.at(-.6, -.12), f.at(-1.06, .27), f.at(0, .2)], c, form=4, base=.54, key="hat", cast=.25)
        p.flow([f.at(.1, -.36), f.at(.8, .2)], [f.at(0, -.36), f.at(-.95, .2)], 7, .16, 1.4)
    elif kind == "brim":
        p.part([f.at(1.06, .25), f.at(1.06, .0), f.at(.6, -.2), f.at(-.2, -.27), f.at(-.9, -.14), f.at(-1.14, .06), f.at(-1.1, .27), f.at(0, .19)], c, form=6, base=.54, key="hat")
        for t in (.3, -.4):
            p.crease([f.at(t * .9, -.24), f.at(t, .18)], -.15, 1.4, .4)
        p.part([f.at(1.44, .32), f.at(.9, .21), f.at(0, .165), f.at(-.8, .21), f.at(-1.34, .30), f.at(-.8, .30), f.at(0, .265), f.at(.9, .32)], c, form=1.4, base=.52, cast=.32, key="hat")
    elif kind == "dome":
        p.part([f.at(1.08, .3), f.at(1.12, .02), f.at(.6, -.2), f.at(-.2, -.26), f.at(-.9, -.16), f.at(-1.2, .06), f.at(-1.16, .36), f.at(-.8, .28), f.at(0, .2)], c, form=6, base=.52, key="hat")
        for t in (.62, .16, -.3, -.76):
            p.part([f.at(t + .1, -.12), f.at(t - .06, -.13), f.at(t - .14, .12), f.at(t + .1, .11)], ramp("2a2834"), form=1.2, base=.36, cast=0)
    else:
        p.part([f.at(1.0, .28), f.at(1.06, .04), f.at(.6, -.15), f.at(-.2, -.2), f.at(-.9, -.1), f.at(-1.12, .1), f.at(-1.06, .3), f.at(0, .22)], c, form=5, base=.53, key="hat")
        p.crease([f.at(.0, -.18), f.at(.1, .2)], -.12, 1.2, .4)
        p.part([f.at(1.46, .36), f.at(1.0, .24), f.at(.3, .2), f.at(-.2, .25), f.at(.4, .315), f.at(1.1, .39)], c, form=1.4, base=.46, cast=.3, key="hat")


def contestant(p, race, body, hat=""):
    female = body == "female"
    # A studio backdrop: two lights, nothing else. Everybody starts with nothing else.
    p.gradient(ramp("34446a", "0a0c1c", "e0f0ff"), .44, .2)
    p.tone([(4, -4, 0), (22, -4, 0), (56, 100, 0), (6, 100, 0)], .12, 3, False)
    p.tone([(80, -4, 0), (62, -4, 0), (30, 100, 0), (78, 100, 0)], .12, 3, False)
    p.figure("bfe0ff")
    grey = lambda v: ramp("%02x%02x%02x" % (v, v, v), "201828", "ffffff")
    jac, sh, acc = grey(150), grey(200), grey(190)
    wide = {"human": 64, "goblin": 52, "hill_dwarf": 80}[race] - (8 if female else 0)
    low = {"human": 0, "goblin": 9, "hill_dwarf": 6}[race]
    torso(p, jac, top=68 + low * .6, width=wide, slope=10, key="jacket")
    shoulders_cloth(p, 7, .1)
    panel(p, [(31, 68 + low * .5), (42, 104), (53, 68 + low * .5)], sh, form=3, key="shirt")
    spec = {"human": dict(top=19, chin=61, w=30, jaw=.84, chinw=.42, neck=13), "goblin": dict(top=30, chin=68, w=34, jaw=.86, chinw=.30, cheek=1.1, neck=9),
            "hill_dwarf": dict(top=24, chin=68, w=36, jaw=1.0, chinw=.6, cheek=1.06, neck=20)}[race]
    if female:
        spec.update(jaw=spec["jaw"] - .08, chinw=spec["chinw"] - .12, neck=spec["neck"] - 2, w=spec["w"] - 1)
    f = Face(p, skin("d0a080", "3a1c34"), key="skin", ear=race != "goblin", neck_y=spec["chin"] + 12, **spec)
    for s in (-1, 1):
        p.part([(42 + s * 9, 61 + low), (42 + s * 17, 69 + low * .8), (42 + s * 12, 82), (42 + s * 5, 100, 0), (42 + s * 2, 100, 0), (42 + s * 7, 78)], acc, form=2, key="accent")
    if race == "goblin":
        for s, k in ((-1, 1.0), (1, .8)):
            x, y = f.at(s * .92, .46)
            o = f.d * s
            p.part([(x - o * 2, y - 3), (x + o * 9 * k, y - 9), (x + o * 21 * k, y - 15, 0), (x + o * 15 * k, y - 2), (x + o * 7 * k, y + 6), (x - o * 2, y + 6)], f.sk, form=3, base=.5, key="skin")
            p.part([(x + o, y - 1), (x + o * 9 * k, y - 6), (x + o * 17 * k, y - 11.6, 0), (x + o * 11 * k, y - 1), (x + o * 5 * k, y + 3)], ramp("905848", "3a1c34"), form=2, base=.32, cast=0, key="skin")
        if female:
            p.part(p.oval(*(f.at(-1.5, .6)), 1.8), GOLD, form=1, base=.6)
    f.nose(*{"human": (.98, .95, .9 if not female else .75), "goblin": (1.14, 1.15, 1.35), "hill_dwarf": (1.0, 1.3, 1.4 if not female else 1.1)}[race], hook=1.4 if race == "goblin" else .2)
    f.lines(1)
    hc = ramp("7a7a7a", "181020", "ffffff")
    hk = dict(form=4, base=.48, key="hair")
    if hat:  # nothing pokes out of the top of it
        p.window = p.yy > f.top + f.h * .12
    if race == "human" and not female:
        p.part([f.at(-.94, .56), f.at(-1.1, .38), f.at(-1.12, .08), f.at(-.8, -.1), f.at(-.2, -.18), f.at(.4, -.2), f.at(1.0, -.1), f.at(1.14, .1) + (0,), f.at(1.0, .3), f.at(.8, .2), f.at(.4, .24), f.at(.0, .17), f.at(-.5, .26), f.at(-.8, .34), f.at(-.84, .5)], hc, **hk)
        p.flow([f.at(-.9, .4), f.at(-.7, .08), f.at(.2, .0), f.at(1.0, .1)], [f.at(-1.0, .1), f.at(-.5, -.1), f.at(.3, -.16), f.at(1.0, -.02)], 8, .2)
    elif race == "human":
        p.part([f.at(-.9, .4), f.at(-1.2, .36), f.at(-1.5, .6), f.at(-1.76, .96), f.at(-1.5, 1.26) + (0,), f.at(-1.2, 1.0), f.at(-.98, .8)], hc, **hk)
        p.flow([f.at(-1.0, .4), f.at(-1.3, .7), f.at(-1.4, 1.1)], [f.at(-1.2, .42), f.at(-1.6, .8), f.at(-1.56, 1.14)], 5, .2)
        p.part([f.at(1.04, .52) + (0,), f.at(1.14, .26), f.at(.9, .0), f.at(.3, -.15), f.at(-.5, -.14), f.at(-1.1, .06), f.at(-1.2, .36), f.at(-1.0, .6), f.at(-.88, .44), f.at(-.5, .28), f.at(.2, .12), f.at(.6, .2), f.at(.88, .34)], hc, **hk)
        p.flow([f.at(.2, .1), f.at(-.5, .2), f.at(-.95, .5)], [f.at(.3, -.12), f.at(-.6, -.08), f.at(-1.14, .3)], 7, .2)
        p.flow([f.at(.2, .1), f.at(.7, .2), f.at(.98, .44)], [f.at(.3, -.12), f.at(.86, .04), f.at(1.08, .32)], 4, .2)
    elif race == "goblin" and not female:
        p.part([f.at(-.6, .14), f.at(-.7, -.06), f.at(-.4, -.34) + (0,), f.at(-.1, -.14), f.at(.2, -.4) + (0,), f.at(.4, -.1), f.at(.8, -.26) + (0,), f.at(.76, .1), f.at(.4, .16), f.at(.1, .1), f.at(-.3, .18)], hc, **hk)
        p.flow([f.at(-.4, .1), f.at(-.4, -.24)], [f.at(.6, .1), f.at(.6, -.2)], 7, .22)
    elif race == "goblin":
        p.part([f.at(1.0, .36), f.at(1.06, .1), f.at(.6, -.1), f.at(-.2, -.15), f.at(-.9, -.02), f.at(-1.08, .3), f.at(-.84, .32), f.at(-.4, .2), f.at(.3, .14), f.at(.8, .24)], hc, **hk)
        p.flow([f.at(.3, .1), f.at(-.4, .14), f.at(-.95, .28)], [f.at(.4, -.1), f.at(-.4, -.1), f.at(-1.0, .1)], 6, .2)
        x, y = f.at(-.3, -.2)
        p.part([(x - 5, y + 4), (x - 7, y - 5), (x - 2, y - 13, 0), (x + 1, y - 8), (x + 7, y - 12, 0), (x + 7, y - 2), (x + 5, y + 4)], hc, form=3, base=.5, key="hair")
        p.part(rect(x - 5, y + 2, x + 5, y + 5), acc, form=1, key="accent")
    else:
        p.part([f.at(-.94, .56), f.at(-1.12, .4), f.at(-1.12, .08), f.at(-.7, -.1), f.at(0, -.15), f.at(.7, -.09), f.at(1.06, .1), f.at(1.0, .36), f.at(.84, .22), f.at(.3, .14), f.at(-.3, .16), f.at(-.8, .3), f.at(-.86, .5)], hc, **hk)
        p.flow([f.at(.3, .1), f.at(-.4, .14), f.at(-.9, .4)], [f.at(.4, -.1), f.at(-.4, -.12), f.at(-1.06, .14)], 7, .2)
        if female:
            for s in (-1, 1):
                pts = [f.at(s * 1.04, .5), f.at(s * 1.2, .8), f.at(s * 1.05, 1.1), f.at(s * .86, 1.45)]
                for i in range(6):
                    k = i / 5 * 3
                    j = min(2, int(k))
                    x, y = (pts[j][q] + (pts[j + 1][q] - pts[j][q]) * (k - j) for q in (0, 1))
                    p.part(p.oval(x, y, 4.4 - i * .3, 4.6, .5 if i % 2 else -.5), hc, form=2, base=.5, key="hair")
                p.part(rect(x - 3, y + 2, x + 3, y + 5), GOLD, form=1, base=.6)
    if race == "hill_dwarf" and not female:
        p.part([f.at(.94, .5), f.at(1.08, .8), f.at(.9, 1.1), f.at(.56, 1.5) + (0,), f.at(.3, 1.3), f.at(.0, 1.66) + (0,), f.at(-.4, 1.34), f.at(-.7, 1.5) + (0,), f.at(-1.1, .94), f.at(-1.12, .46), f.at(-.92, .46), f.at(-.76, .7), f.at(-.4, .8), f.at(-.1, .745), f.at(.3, .735), f.at(.6, .78), f.at(.78, .7)], hc, form=5, base=.48, key="hair")
        p.flow([f.at(-1.0, .6), f.at(-.85, 1.0), f.at(-.6, 1.4)], [f.at(-.4, .82), f.at(-.2, 1.1), f.at(.0, 1.6)], 8, .2)
        p.flow([f.at(.95, .6), f.at(.8, 1.0), f.at(.5, 1.4)], [f.at(.4, .82), f.at(.2, 1.1), f.at(.0, 1.6)], 7, .2)
        x, y = f.fx + f.d * .6, f.ny + f.h * .055
        p.part([(x, y - 1.5), (x + 6, y - .5), (x + 13, y + 5), (x + 7, y + 5.6), (x, y + 2.4), (x - 7, y + 5.6), (x - 13, y + 5), (x - 6, y - .5)], hc, form=2, base=.54, key="hair")
    p.window = None
    if hat:
        _hat(p, f, hat)
    f.eyes({"human": "4a78a8", "goblin": "e0a020", "hill_dwarf": "5a8a58"}[race], 3, 0, lash=female, wide=1 if race == "goblin" else 0, white="f4efe4" if race != "goblin" else "f8f0b0")
    n = len(p.after)
    f.brows("5a5a5a", 2 if not female else 1, 1 if race != "human" else 0, 1)
    p.brow_px = {(a[0], a[1]) for a in p.after[n:]}
    if race == "hill_dwarf" and not female:
        f.mouth("flat", w=6, y=3)
    else:
        f.mouth({"human": "smirk", "goblin": "grin", "hill_dwarf": "smile"}[race], w=9, lip="a85048" if female else None)
        if race == "goblin":
            for t in (.34, -.12):
                x, y = f.at(t, .80)
                p.px(x, y - 1, "fff8dc")
                p.px(x, y, "fff8dc")


# --- sheets ------------------------------------------------------------------------------------------------
def everybody():
    return {n[2:]: fn for n, fn in sorted(globals().items()) if n.startswith("p_") and callable(fn)}


def paint(name, fn):
    p = Paint(sum(ord(c) * (i + 3) for i, c in enumerate(name)))
    fn(p)
    return p.render()


def paint_contestant(race, body, hat):
    """(picture, keys): red = which part (index in KEYS + 1, 0 = as painted), green = its tone 0-6."""
    p = Paint(7)
    contestant(p, race, body, hat)
    img, best, tone, _fig = p.render(True)
    key = np.zeros((H, W, 3), np.uint8)
    at = {m: KEYS.index(k) + 1 for m, k in p.keys.items()}
    for m, k in at.items():
        here = best == m
        key[here, 0] = k * 32
        key[here, 1] = tone[here] * 32
    drawn = {(a[0], a[1]) for a in p.after}
    for x, y in drawn:  # blended pixels keep the paint; brows are hair
        if 0 <= x < W and 0 <= y < H:
            key[y, x] = (KEYS.index("hair") * 32 + 32, 32, 0) if (x, y) in p.brow_px else (0, 0, 0)
    # The rim and the outline stay as painted.
    a = np.asarray(img).astype(int)
    plain = np.zeros((H, W, 3), int)
    for m in at:
        for t in range(TONES):
            here = (best == m) & (tone == t)
            plain[here] = p.mats[m - 1][t]
    off = (np.abs(a - plain).sum(2) > 0) & (key[:, :, 0] > 0)
    for x, y in p.brow_px:
        if 0 <= x < W and 0 <= y < H:
            off[y, x] = False
    key[off] = 0
    return img, Image.fromarray(key, "RGB")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    only = [w for a in sys.argv[1:] if a.startswith("--only=") for w in a[7:].split(",")]
    people = {n: f for n, f in everybody().items() if not only or n in only}
    pics = {n: paint(n, f) for n, f in people.items()}
    kits = [(r, b, h) for r in ("goblin", "hill_dwarf", "human") for b in ("female", "male") for h in [""] + HATS]
    kits = [k for k in kits if not only or "contestants" in only]
    you = {k: paint_contestant(*k) for k in kits}
    if args:
        shown = list(pics.items()) + [("%s %s %s" % k, v[0]) for k, v in you.items()]
        k = 3 if len(shown) > 12 else 5
        cols = min(len(shown), 8 if k == 3 else 4)
        sheet = Image.new("RGB", (cols * W * k, -(-len(shown) // cols) * H * k))
        for i, (_, im) in enumerate(shown):
            sheet.paste(im.resize((W * k, H * k), 0), (i % cols * W * k, i // cols * H * k))
        sheet.save(args[0])
    if only:
        return
    os.makedirs(OUT, exist_ok=True)
    sheet = Image.new("RGB", (COLS * W, -(-len(pics) // COLS) * H))
    rows = []
    for i, (n, im) in enumerate(pics.items()):
        at = (i % COLS * W, i // COLS * H)
        sheet.paste(im, at)
        rows.append('\t&"%s": Vector2i(%d, %d),' % (n, *at))
    sheet.save(os.path.join(OUT, "portraits.png"), optimize=True)
    cols = 1 + len(HATS)
    a, b = Image.new("RGB", (cols * W, 6 * H)), Image.new("RGB", (cols * W, 6 * H))
    crows = []
    for i, (k, (im, key)) in enumerate(you.items()):
        at = (i % cols * W, i // cols * H)
        a.paste(im, at)
        b.paste(key, at)
        crows.append('\t&"%s": Vector2i(%d, %d),' % ("_".join(x for x in k if x), *at))
    a.save(os.path.join(OUT, "contestants.png"), optimize=True)
    b.save(os.path.join(OUT, "contestant_keys.png"), optimize=True)
    with open(os.path.join(OUT, "portrait_art_meta.gd"), "w", newline="\n") as fh:
        fh.write("class_name PortraitArtMeta\nextends RefCounted\n## Written by art/portrait_art.py: where each painted portrait is on its sheet. Don't edit by hand.\n\n")
        fh.write('const PATH := "res://assets/portraits/portraits.png"\nconst CONTESTANTS := "res://assets/portraits/contestants.png"\n')
        fh.write('const CONTESTANT_KEYS := "res://assets/portraits/contestant_keys.png"\nconst SIZE := Vector2i(%d, %d)\n' % (W, H))
        fh.write("## Which part of a contestant a key pixel is (red / 32 - 1); green / 32 is its tone, 0 dark to %d light.\n" % (TONES - 1))
        fh.write("const KEYS: Array[StringName] = [%s]\nconst TONES := %d\n" % (", ".join('&"%s"' % k for k in KEYS), TONES))
        fh.write("const AT := {\n%s\n}\n## race_body, and race_body_hat.\nconst CONTESTANT_AT := {\n%s\n}\n" % ("\n".join(rows), "\n".join(crows)))
    print("%d portraits, %d contestant busts" % (len(pics), len(you)))


if __name__ == "__main__":
    main()
