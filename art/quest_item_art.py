#!/usr/bin/env python3
"""Quest item icons: one hand-built 24x24 pixel icon for everything a quest puts in your hands (a step's
`icon`, docs/QUEST_PLAN.md "Quest items"), every kind of story document and the Tavern's side finds. Runs
alone (needs Pillow only):

    python3 art/quest_item_art.py [preview.png]      # from the repo root

Writes game/assets/items/quest_items.png (a grid sheet, 8 per row, ids sorted) and
game/assets/items/quest_item_art_meta.gd (QuestItemArtMeta: PATH, SIZE and RECTS, id -> Rect2i); with a
path, also a labelled 4x contact sheet to look at. Then `dev.gd -- setup` to import.

Same look and tools as art/item_art.py (automatic bevel, dark outline), on a smaller canvas because the same
picture lies on the dungeon floor at 1:1. So: one bold silhouette per item, no two alike (a thing is told by
its shape before its colour), and keep a 1px margin for the outline. A new item is an `i_<id>` function here.
"""
from __future__ import annotations

import os
import sys

from PIL import Image, ImageDraw

from item_art import GOLD, GOLD_D, IRON, LEATH, OUT, RED, STEEL, STEEL_D, WHITE, WOOD, WOOD_D, WOOD_L, Canvas, arc_pts

S = 24
COLS = 8
BRASS, BRASS_D = "d6a848", "94702a"
PAPER, OLD_PAPER, INK = "f2eee2", "e6d3a6", "5a5870"
BLUE = "3f78c4"


def lines(c, x0, x1, y0, n, step=2, color=INK, last=None):
    """Rows of writing; the last is short."""
    for i in range(n):
        c.hline(x0, (last if last is not None else x1 - 3) if i == n - 1 else x1, y0 + i * step, color)


def page(c, x0=5, y0=2, x1=18, y1=21, color=PAPER, fold=4):
    """A sheet with its top right corner folded."""
    c.poly([(x0, y0), (x1 - fold, y0), (x1, y0 + fold), (x1, y1), (x0, y1)], color)
    if fold:
        c.poly([(x1 - fold, y0), (x1 - fold, y0 + fold), (x1, y0 + fold)], "c9c2ae", bevel=False)


# --- keys: no two alike -------------------------------------------------------------------------
def i_study_key(c):
    # A tall house key with a trefoil bow, on its chatelaine chain.
    for x, y in ((8, 2), (4, 6), (12, 6)):
        c.ringshape(x, y + 1, 3, 1, BRASS)
    c.rect(7, 9, 9, 20, BRASS)
    c.rect(10, 15, 13, 16, BRASS_D)
    c.rect(10, 18, 14, 20, BRASS_D)
    c.vline(8, 10, 18, "ffe6a0")
    for x, y in ((15, 7), (17, 9), (18, 12), (18, 15), (17, 18)):
        c.ell(x, y, x + 2, y + 2, STEEL)
    c.ell(16, 19, 20, 22, STEEL_D)


def i_boathouse_key(c):
    # A steel key tied to a cork float, so it can be dropped in the lake.
    c.ringshape(6, 6, 4, 2, STEEL)
    c.stick((8, 8), (14, 14), 2.6, 2.6, STEEL)
    c.poly([(11, 14), (13, 12), (16, 15), (14, 17)], STEEL_D)
    c.line((4, 9), (4, 15), "d8c79a", over=True)
    c.line((4, 15), (8, 18), "d8c79a", over=True)
    c.ell(8, 13, 21, 22, "c98d52")
    c.rect(12, 14, 14, 21, RED)
    c.rect(17, 15, 18, 20, WHITE)
    c.px(10, 16, "f0c48c")


def i_deedbox_key(c):
    # A tiny gilt key with a heart bow and a paper tag.
    c.ell(3, 3, 9, 9, GOLD)
    c.ell(9, 3, 15, 9, GOLD)
    c.poly([(3, 7), (15, 7), (9, 14)], GOLD)
    c.rect(8, 6, 10, 8, "3a2a18", bevel=False)
    c.rect(8, 13, 10, 21, GOLD)
    c.rect(11, 17, 13, 18, GOLD_D)
    c.rect(11, 20, 12, 21, GOLD_D)
    c.line((14, 8), (17, 11), "b04a3a", over=True)
    c.poly([(15, 13), (18, 10), (22, 14), (22, 20), (15, 20)], PAPER)
    c.hline(17, 20, 15, INK)
    c.hline(17, 20, 17, INK)


def i_scullery_key(c):
    # A great black iron key on a loop of kitchen string with a wooden spoon.
    c.stick((18, 9), (14, 21), 2.2, 2.2, WOOD_L)
    c.ell(15, 2, 21, 10, WOOD)
    c.ringshape(7, 6, 5, 2, "5c6270")
    c.rect(6, 11, 8, 21, "5c6270")
    c.rect(2, 15, 5, 17, "4a4f5c")
    c.rect(2, 19, 5, 21, "4a4f5c")
    c.pts([(5, 2), (6, 2), (7, 12), (7, 13)], "aab2c2")


def i_winding_key(c):
    # Clockwork: butterfly wings on a square socket.
    c.ell(1, 2, 11, 11, BRASS)
    c.ell(12, 2, 22, 11, BRASS)
    c.ell(4, 5, 8, 8, "3a2a18", bevel=False)
    c.ell(15, 5, 19, 8, "3a2a18", bevel=False)
    c.rect(10, 4, 13, 18, BRASS)
    c.rect(8, 17, 15, 21, BRASS_D)
    c.rect(11, 19, 12, 21, "3a2a18", bevel=False)
    c.vline(11, 5, 15, "ffe6a0")


def i_hex_key(c):
    # The flat-pack kind: one bend, no charm.
    c.curve([(4, 7), (6, 4), (18, 4)], 4, STEEL)
    c.curve([(5, 5), (5, 20)], 4, STEEL)
    c.vline(4, 7, 18, "ffffff")
    c.rect(11, 11, 20, 20, "e8b03a")
    c.hline(13, 18, 13, "7a4a1a")
    c.hline(13, 18, 15, "7a4a1a")
    c.hline(13, 16, 17, "7a4a1a")


def i_keycard(c):
    # Facilities: a striped swipe card, clip on top.
    c.rect(10, 1, 13, 5, STEEL_D)
    c.poly([(2, 7), (21, 5), (22, 18), (3, 20)], "3c8f8a")
    c.poly([(2, 9), (21, 7), (21, 10), (2, 12)], "20242e", bevel=False)
    c.rect(5, 13, 9, 17, "f0d8a8")
    c.hline(12, 19, 13, WHITE)
    c.hline(12, 17, 15, WHITE)


# --- passes, tickets, papers you carry ----------------------------------------------------------
def i_visitor_pass(c):
    # Harold's: laminated, a photo and a red stamp, on a clip.
    c.rect(9, 1, 14, 4, STEEL)
    c.rect(4, 4, 19, 21, WHITE)
    c.rect(4, 4, 19, 7, BLUE)
    c.rect(6, 9, 12, 16, "a8c4dc")
    c.ell(7, 10, 11, 14, "e8b890")
    c.hline(7, 11, 10, "5a4030")
    c.hline(7, 11, 15, "46505e")
    lines(c, 14, 17, 10, 3, last=16)
    c.line((8, 19), (17, 17), RED)
    c.line((8, 20), (17, 18), RED)


def i_visitor_badge(c):
    # The VP's: round-cornered, never worn, on a green ribbon.
    c.poly([(5, 1), (9, 1), (13, 9), (10, 9)], "3aa065")
    c.poly([(18, 1), (14, 1), (10, 9), (13, 9)], "2d8453")
    c.rect(2, 9, 21, 20, WHITE)
    c.rect(2, 9, 21, 12, "3aa065")
    c.hline(5, 18, 15, "20242e")
    c.hline(5, 18, 16, "20242e")
    for x in (7, 10, 13, 16):
        c.px(x, 15, WHITE)
    c.hline(8, 15, 18, INK)


def i_lanyard(c):
    # Chad's: a loop of orange strap and a card that is mostly his face.
    c.curve(arc_pts(11.5, 8, 8, 6, 180, 360) + [(12, 14)], 3, "d05f14")
    c.curve([(3.5, 8), (12, 14)], 3, "f07a24")
    c.rect(10, 12, 13, 14, STEEL)
    c.rect(6, 14, 17, 22, WHITE)
    c.ell(9, 15, 14, 20, "e8b890")
    c.hline(9, 14, 15, "e8c04a")
    c.hline(10, 13, 19, "ffffff")


def i_queue_ticket(c):
    # Off a roll: perforated edges, NUMBER in the red band, 1712.
    c.rect(1, 4, 22, 19, "ffe6e0")
    c.rect(1, 4, 22, 8, RED, bevel=False)
    c.hline(4, 19, 6, WHITE)
    for y in range(5, 19, 3):
        c.dot(1, y, (0, 0, 0, 0))
        c.dot(22, y, (0, 0, 0, 0))
    digits = {"1": (" #", "##", " #", " #", " #"), "7": ("###", "  #", " # ", " # ", " # "),
              "2": ("###", "  #", "###", "#  ", "###")}
    x = 4
    for d in "1712":
        for j, row in enumerate(digits[d]):
            for i, ch in enumerate(row):
                if ch == "#":
                    c.px(x + i, 11 + j, "20242e")
        x += len(digits[d][0]) + 2


def i_delivery_note(c):
    # A carbon-copy pad: white over pink over yellow, a drawing of a brick, and a line to sign.
    c.rect(7, 5, 20, 22, "f0dc78")
    c.rect(5, 3, 18, 20, "f0a8b4")
    c.rect(3, 1, 16, 18, WHITE)
    c.rect(5, 4, 10, 7, "b8583c")
    lines(c, 5, 14, 10, 2, last=14)
    c.hline(5, 7, 16, RED)
    c.hline(9, 14, 16, INK)


def i_index_card(c):
    c.rect(4, 2, 12, 6, "e8b03a")
    c.rect(1, 6, 22, 19, "f7f0d8")
    c.hline(2, 21, 9, RED)
    for y in (12, 14, 16):
        c.hline(3, 20, y, "8ab0d4")
    c.hline(4, 11, 11, "20242e")
    c.hline(6, 10, 4, "20242e")
    c.ell(10, 16, 12, 18, "3a3440", bevel=False)


def i_deed_page(c):
    # One leaf torn out of the deed: ragged down the left, one line underlined twice.
    c.poly([(5, 2), (19, 2), (19, 21), (6, 21), (3, 18), (6, 15), (3, 12), (6, 9), (3, 6)], OLD_PAPER)
    lines(c, 8, 16, 5, 2, last=16)
    c.hline(8, 16, 11, "20242e")
    c.hline(8, 16, 13, RED)
    c.hline(8, 16, 15, RED)
    c.ell(14, 17, 17, 20, RED)


def i_funeral_programme(c):
    # A folded order of service, black-edged, with an urn.
    c.poly([(12, 3), (21, 1), (21, 19), (12, 22)], "d8d2c4")
    c.poly([(2, 1), (12, 3), (12, 22), (2, 19)], "3a3644")
    c.poly([(4, 4), (11, 5), (11, 19), (4, 17)], "ece6d6", bevel=False)
    c.ell(6, 8, 9, 13, "4a4656", bevel=False)
    c.hline(5, 10, 8, "4a4656")
    c.hline(6, 9, 14, "4a4656")
    lines(c, 14, 19, 7, 4, step=3)


def i_receipt(c):
    # A long curl of paper with a torn foot.
    c.poly([(7, 1), (17, 1), (17, 21), (15, 19), (13, 22), (11, 19), (9, 22), (7, 19)], PAPER)
    c.ell(5, 1, 10, 5, "d8d2c0")
    lines(c, 11, 15, 3, 1, last=15)
    for y in (7, 9, 11):
        c.hline(8, 11, y, INK)
        c.hline(14, 15, y, INK)
    c.hline(8, 15, 13, "20242e")
    c.hline(12, 15, 15, RED)
    c.hline(12, 15, 16, RED)


# --- things -------------------------------------------------------------------------------------
def i_packed_lunch(c):
    # A cheese and pickle sandwich in its wrapper, crusts off.
    c.poly([(2, 17), (12, 4), (22, 17)], "f0d9a8")
    c.poly([(2, 17), (22, 17), (22, 19), (2, 19)], "f3c63a")
    c.hline(4, 20, 19, "7a9a3a")
    c.poly([(2, 19), (22, 19), (21, 22), (3, 22)], "e0c48c")
    c.poly([(13, 4), (22, 13), (22, 22), (15, 22)], "c4dcea")
    c.line((15, 9), (18, 20), "ffffff")
    c.line((18, 11), (20, 19), "ffffff")


def i_foreman_mug(c):
    c.ringshape(17, 13, 5, 3, "f4d03a")
    c.rect(3, 7, 16, 21, "f4d03a")
    c.ell(3, 5, 16, 9, "6b4426")
    c.hline(5, 14, 12, "20242e")
    c.hline(6, 13, 14, "20242e")
    c.px(9, 17, "20242e")
    c.hline(8, 11, 18, "20242e")
    for x, y in ((6, 3), (7, 2), (7, 1), (12, 3), (11, 2), (12, 1)):
        c.dot(x, y, "dfe6ee")


def i_solvent(c):
    # A square glass bottle, corked, skull label, a rag round its neck.
    c.rect(9, 1, 13, 4, WOOD_L)
    c.rect(8, 4, 14, 8, "6fa05c")
    c.rect(4, 8, 18, 21, "6fa05c")
    c.vline(6, 10, 19, "c4e8ac")
    c.rect(8, 11, 16, 18, PAPER)
    c.ell(10, 12, 14, 15, "20242e", bevel=False)
    c.px(11, 13, WHITE)
    c.px(13, 13, WHITE)
    c.hline(11, 13, 16, "20242e")
    c.poly([(14, 5), (21, 7), (20, 12), (15, 8)], "c65a4a")


def i_wages_tin(c):
    # A dented cash tin with a slot; the button on top is the wages.
    c.poly([(3, 9), (7, 5), (21, 5), (19, 9)], "8fa0b4")
    c.rect(3, 9, 19, 20, "6d7f96")
    c.poly([(19, 9), (22, 6), (22, 17), (19, 20)], "55657a")
    c.hline(9, 15, 7, "20242e")
    c.rect(5, 12, 17, 17, PAPER)
    lines(c, 7, 15, 14, 2, last=12)
    c.ell(1, 16, 8, 22, "c84a4a")
    c.pts([(4, 18), (5, 20), (4, 20), (5, 18)], "3a1a20")


def umbrella(c):
    # Open, black and respectable: panels, points and a hooked wooden handle.
    c.rect(11, 0, 12, 3, STEEL)
    c.curve([(12, 11), (12, 20), (10, 22), (7, 21), (7, 19)], 2, WOOD_L)
    c.poly([(1, 12), (3, 7), (8, 3), (15, 3), (20, 7), (22, 12), (18, 11), (15, 13), (12, 11), (8, 13), (5, 11)], "3f4462")
    c.line((11, 3), (8, 12), "6d749a")
    c.line((12, 3), (15, 12), "262a3e")
    c.line((9, 4), (4, 10), "6d749a")


def i_umbrella(c):
    umbrella(c)


def i_umbrella_labelled(c):
    umbrella(c)
    c.line((13, 14), (15, 16), "d8c79a", over=True)
    c.poly([(13, 18), (15, 15), (22, 15), (22, 22), (13, 22)], PAPER)
    c.hline(16, 20, 17, "20242e")
    c.hline(15, 20, 19, "20242e")


def i_lantern(c):
    c.curve(arc_pts(12, 7, 5, 5, 180, 360), 2, IRON)
    c.poly([(7, 7), (10, 4), (13, 4), (17, 7)], "6a7080")
    c.rect(6, 7, 17, 9, "5a6070")
    c.rect(7, 9, 16, 18, "ffcf5a")
    c.ell(9, 10, 14, 17, "fff2b0", bevel=False)
    c.poly([(11, 16), (12, 11), (13, 16)], "f07a24", bevel=False)
    c.rect(6, 9, 7, 18, "5a6070")
    c.rect(16, 9, 17, 18, "5a6070")
    c.rect(5, 18, 18, 21, "5a6070")


def i_tape_measure(c):
    # A leather drum with a brass crank, tape run out.
    c.poly([(13, 17), (22, 17), (22, 21), (10, 21)], "f3d24a")
    for x in range(13, 22, 2):
        c.vline(x, 19, 20, "20242e")
    c.ell(2, 3, 18, 19, LEATH)
    c.ell(5, 6, 15, 16, "9a6a3c")
    c.ell(8, 9, 12, 13, BRASS)
    c.stick((10, 11), (15, 6), 2, 2, BRASS)
    c.ell(14, 3, 18, 7, GOLD)


def i_soap(c):
    # A carbolic bar: red, stamped, wrapper half off, bubbles.
    c.poly([(2, 11), (8, 7), (21, 9), (21, 15), (15, 20), (2, 17)], "d4574a")
    c.poly([(2, 11), (8, 7), (21, 9), (15, 13)], "ee8272")
    c.line((7, 10), (15, 11), "b03a34")
    c.poly([(2, 11), (8, 12), (8, 19), (2, 17)], OLD_PAPER)
    c.hline(3, 6, 14, INK)
    for x, y, r in ((14, 3, 2), (19, 4, 1), (9, 3, 1)):
        c.ell(x - r, y - r, x + r, y + r, "cfeaf6")


def i_warming_pan(c):
    # A copper pan with a pierced lid on a long handle.
    c.stick((14, 9), (21, 2), 2.6, 2.6, WOOD)
    c.ell(1, 6, 17, 22, "c87440")
    c.ell(3, 8, 15, 20, "e08e54")
    for x, y in ((9, 11), (6, 14), (12, 14), (9, 17), (7, 12), (11, 12), (7, 16), (11, 16)):
        c.px(x, y, "4a2416")
    c.ell(8, 13, 10, 15, GOLD)


def i_barcode_scanner(c):
    # A pistol-grip scanner, its red line out in front.
    c.poly([(9, 3), (20, 3), (22, 6), (21, 10), (9, 11)], "e8b03a")
    c.rect(7, 3, 10, 11, "2f3440")
    c.poly([(14, 10), (19, 10), (21, 21), (16, 21)], "2f3440")
    c.rect(13, 11, 14, 14, RED)
    c.hline(12, 18, 5, "fff0b0")
    for y in (3, 5, 7, 9, 11):
        c.dot(5, y, "ff5a4a")
    for y in range(1, 14):
        c.dot(3, y, "ff5a4a")
    c.hline(17, 19, 15, "5a6070")


def i_beanbag(c):
    # A slumped sack of a chair, sat in for years, with a carrying loop.
    c.poly([(8, 5), (12, 3), (16, 6), (18, 11), (22, 14), (22, 20), (18, 22), (5, 22), (1, 19), (2, 13), (5, 10)], "d8503f")
    c.ell(5, 11, 18, 18, "a83434")
    c.ell(6, 13, 17, 19, "ee8068")
    c.line((11, 5), (8, 11), "a83434")
    c.line((13, 5), (15, 11), "a83434")
    c.line((4, 19), (3, 15), "a83434")
    c.line((19, 19), (20, 15), "a83434")
    c.curve([(9, 5), (10, 1), (14, 1), (14, 5)], 2, "f3d24a")


def i_cowbell(c):
    # Brass, engraved, on its leather strap.
    c.curve(arc_pts(12, 7, 6, 5, 180, 360), 3, LEATH)
    c.rect(9, 5, 14, 8, BRASS_D)
    c.poly([(7, 8), (16, 8), (20, 19), (3, 19)], BRASS)
    c.line((8, 10), (6, 17), "ffeeb0")
    c.hline(8, 15, 14, "6a4a18")
    c.hline(9, 14, 16, "6a4a18")
    c.ell(9, 18, 14, 22, "6a4a18")


# --- the campaign -------------------------------------------------------------------------------
def i_windlass_handle(c):
    # An iron crank off the woods gate: square socket, arm, wooden grip.
    c.rect(1, 14, 8, 21, "5c6270")
    c.rect(3, 16, 6, 19, "20242e", bevel=False)
    c.stick((7, 16), (16, 8), 3.2, 3.2, "6d7484")
    c.rect(14, 5, 18, 10, "5c6270")
    c.rect(15, 1, 22, 6, WOOD_L)
    c.vline(18, 2, 5, WOOD_D)


def i_tinderbox(c):
    # A little tin, lid up: flint, steel and a spark.
    c.poly([(3, 9), (5, 2), (20, 2), (18, 9)], "b08a4a")
    c.rect(3, 10, 18, 21, "c89a50")
    c.rect(4, 10, 17, 13, "3a2a18", bevel=False)
    c.ell(5, 9, 10, 13, "5a6070")
    c.rect(12, 9, 16, 12, STEEL)
    c.rect(8, 16, 13, 19, "8a6428")
    c.sparkle(20, 11, "ffb040")
    c.dot(20, 11, "fff6c0")


def i_cart_wheel(c):
    # A handcart wheel with a bite out of the rim and a snapped spoke.
    for a, b in (((11, 11), (11, 3)), ((11, 11), (3, 11)), ((11, 11), (5, 18)), ((11, 11), (18, 5)), ((11, 11), (15, 15))):
        c.stick(a, b, 2, 2, WOOD_L)
    c.ringshape(11, 11, 10, 7, WOOD)
    c.fill(lambda d: d.polygon([(18, 11), (23, 9), (23, 20), (15, 23), (13, 18)], fill=255), (0, 0, 0, 0), bevel=False)
    c.ell(8, 8, 14, 14, IRON)
    c.stick((18, 21), (22, 15), 2.4, 2.4, WOOD)


def i_hunting_horn(c):
    # A curled horn, silver at both ends, on a red cord.
    c.line((5, 8), (12, 2), RED, over=True)
    c.line((12, 2), (19, 8), RED, over=True)
    c.poly([(2, 7), (5, 7), (8, 14), (14, 14), (15, 8), (22, 8), (21, 17), (14, 21), (7, 19), (3, 13)], "d8b888")
    c.poly([(14, 6), (23, 6), (22, 10), (15, 10)], STEEL)
    c.rect(1, 5, 5, 8, STEEL)
    c.line((8, 17), (15, 18), "9a7448")


def i_cured_ham(c):
    # On the bone, netted.
    c.stick((16, 8), (21, 3), 3, 3, WHITE)
    c.ell(18, 1, 21, 4, WHITE)
    c.ell(20, 3, 22, 6, WHITE)
    c.poly([(12, 5), (18, 11), (16, 18), (10, 22), (4, 21), (1, 15), (4, 9)], "b8483c")
    c.ell(2, 11, 11, 20, "e88a78")
    c.ell(5, 14, 8, 17, WHITE)
    c.line((10, 7), (16, 13), "f0d0a0")
    c.line((13, 6), (12, 19), "f0d0a0")


def i_ceramic_fuse(c):
    # A fat white cartridge fuse, copper caps, a scorched window.
    c.stick((6, 17), (17, 6), 9, 9, "ece8dc")
    c.stick((2, 21), (6, 17), 9, 9, "c87440")
    c.stick((17, 6), (21, 2), 9, 9, "c87440")
    c.stick((9, 14), (14, 9), 3, 3, "3a3440", bevel=False)
    c.line((10, 13), (13, 10), "ffb040")


def i_cough_mixture(c):
    # A round brown medicine bottle with a spoon over the neck.
    c.rect(9, 1, 14, 5, "20242e")
    c.rect(10, 5, 13, 8, "8a4a20")
    c.ell(4, 6, 19, 14, "8a4a20")
    c.rect(4, 10, 19, 22, "8a4a20")
    c.rect(6, 12, 17, 19, OLD_PAPER)
    c.rect(11, 13, 12, 18, RED, bevel=False)
    c.rect(9, 15, 14, 16, RED, bevel=False)
    c.vline(5, 11, 20, "d89050")


def i_board_keycard(c):
    # The Board's own: black, gold edge, gold chip.
    c.poly([(1, 7), (20, 3), (22, 16), (3, 20)], GOLD_D)
    c.poly([(2, 8), (19, 4), (21, 15), (4, 19)], "23222e")
    c.rect(5, 10, 9, 13, GOLD)
    c.line((12, 9), (18, 8), "ecbd3e")
    c.line((7, 17), (18, 14), "6a6680")
    c.line((13, 12), (17, 11), "6a6680")


def i_gel_flask(c):
    # A round flask of bio-gel, bubbling green.
    c.rect(9, 1, 14, 3, WOOD_L)
    c.rect(10, 3, 13, 9, "cfe4ee")
    c.ell(3, 7, 20, 22, "cfe4ee")
    c.fill(lambda d: d.chord([4, 8, 19, 21], 0, 180, fill=255), "4ad86a")
    c.hline(5, 18, 14, "b0ffbc")
    c.ell(8, 16, 10, 18, "b0ffbc")
    c.ell(13, 17, 14, 18, "b0ffbc")
    c.dot(12, 11, "8affa0")
    c.vline(6, 10, 13, "ffffff")


def i_pump_handle(c):
    # The long curved arm of a village pump, painted green, pivot at the end.
    c.curve([(4, 5), (9, 7), (14, 12), (17, 21)], 4, "3f8a58")
    c.ell(1, 1, 8, 8, "3f8a58")
    c.ell(3, 3, 6, 6, "20242e", bevel=False)
    c.ell(14, 18, 20, 23, "c84a3a")
    c.line((9, 6), (14, 11), "8fd0a0")


def i_seed_ledger(c):
    # A farm's account book: green cloth, an ear of wheat, string round it.
    c.rect(4, 3, 21, 22, "f0e6cc")
    c.rect(2, 1, 19, 20, "5c7a3a")
    c.rect(2, 1, 4, 20, "3f5626")
    c.vline(11, 5, 17, "f3d24a")
    for y in (5, 8, 11):
        c.line((8, y), (10, y + 2), "f3d24a")
        c.line((14, y), (12, y + 2), "f3d24a")
    c.hline(2, 19, 15, "e0cfa0")


def i_sail_pin(c):
    # A long iron pin: ring head, tapered, a split at the point.
    c.ringshape(18, 5, 4, 2, IRON)
    c.poly([(13, 7), (16, 10), (4, 22), (1, 22), (1, 19)], "7b8493")
    c.line((13, 9), (3, 19), "dfe5ec")
    c.poly([(11, 5), (18, 12), (16, 13), (10, 7)], "5c6270")
    c.px(6, 18, "20242e")
    c.px(7, 17, "20242e")


def i_millers_brake(c):
    # A curved wooden brake shoe, worn black along the rim, iron strapped.
    c.poly([(2, 16), (4, 8), (10, 3), (18, 2), (21, 9), (14, 10), (10, 14), (9, 20)], WOOD_L)
    c.poly([(9, 20), (10, 14), (14, 10), (21, 9), (22, 12), (16, 13), (13, 16), (12, 21)], "2f2a30")
    c.stick((5, 7), (11, 13), 2.6, 2.6, IRON)
    c.stick((15, 2), (16, 9), 2.6, 2.6, IRON)
    c.px(7, 9, "20242e")
    c.px(15, 5, "20242e")


def i_lamp_oil(c):
    # A long-spouted oil can and a drip.
    c.poly([(8, 11), (18, 11), (21, 21), (5, 21)], "c84a3a")
    c.poly([(10, 11), (12, 6), (14, 6), (16, 11)], "a83a30")
    c.stick((9, 13), (2, 4), 2.6, 1.6, STEEL)
    c.curve([(17, 12), (22, 10), (22, 16), (20, 18)], 2, STEEL_D)
    c.poly([(13, 13), (15, 17), (13, 19), (11, 17)], "ffcf5a", bevel=False)
    c.dot(1, 7, "ffcf5a")
    c.dot(1, 8, "ffcf5a")


def i_valve_key(c):
    # A waterworks key: a great T of iron with a square cup at its foot.
    c.rect(1, 1, 22, 5, "3f78a4")
    c.rect(1, 1, 4, 5, "20242e")
    c.rect(19, 1, 22, 5, "20242e")
    c.rect(10, 5, 13, 17, "3f78a4")
    c.rect(8, 16, 15, 22, IRON)
    c.rect(10, 19, 13, 22, "20242e", bevel=False)


def i_grease_tin(c):
    # A flat round tin, lid off, yellow grease with a finger's worth gone.
    c.ell(10, 1, 22, 9, "8fa0b4")
    c.rect(2, 12, 19, 19, "5a7a4a")
    c.ell(2, 15, 19, 22, "5a7a4a")
    c.ell(2, 7, 19, 15, "8fa0b4")
    c.ell(4, 8, 17, 14, "e8b83a")
    c.ell(8, 9, 12, 12, "a87a1c")
    c.hline(6, 15, 18, WHITE)


# --- the Tavern's side finds (VaskParts, ContinuitySecrets) --------------------------------------
def i_gel_regulator(c):
    c.rect(1, 13, 22, 18, BRASS)
    c.rect(1, 11, 4, 20, BRASS_D)
    c.rect(19, 11, 22, 20, BRASS_D)
    c.ell(7, 10, 16, 21, BRASS)
    c.ell(9, 12, 14, 18, "6af08c")
    c.rect(11, 6, 12, 10, STEEL)
    c.rect(5, 3, 18, 6, RED)


def i_continuity_coil(c):
    c.rect(10, 1, 13, 22, "4a4f5c")
    for i in range(5):
        c.stick((4, 6 + i * 3), (19, 4 + i * 3), 2.6, 2.6, "d8803c")
    c.rect(6, 19, 17, 22, "4a4f5c")
    c.rect(8, 9, 15, 13, "e8e2a0")
    c.hline(9, 14, 11, INK)
    c.sparkle(12, 1, "8affb0")


def i_memory_spool(c):
    c.poly([(15, 17), (22, 17), (22, 21), (9, 21)], "6a4632")
    c.ell(1, 1, 20, 20, "a8b2c0")
    c.ell(4, 4, 17, 17, "6a4632")
    c.ell(8, 8, 13, 13, STEEL)
    for x, y in ((10, 3), (4, 13), (16, 13)):
        c.ell(x - 1, y - 1, x + 2, y + 2, "3a3f4c", bevel=False)


def i_secret_folder(c):
    c.poly([(2, 5), (9, 5), (11, 7), (21, 7), (21, 20), (2, 20)], "d9b25e")
    c.rect(6, 3, 18, 9, WHITE)
    c.rect(2, 9, 21, 20, "ecc878")
    c.rect(2, 13, 21, 16, "c8322e", bevel=False)
    for x in range(5, 19, 2):
        c.px(x, 14, WHITE)
    c.rect(15, 7, 18, 11, "cfeee6")


# --- documents: each kind of paper has its own shape --------------------------------------------
def i_doc_memo(c):
    page(c, color=WHITE)
    c.rect(5, 6, 18, 8, RED, bevel=False)
    lines(c, 7, 16, 11, 5)
    c.curve([(8, 5), (8, 1), (10, 1), (10, 6)], 1, STEEL_D, bevel=False)


def i_doc_script(c):
    # Three brass pins down the side of a yellow stack.
    c.rect(6, 4, 20, 22, "c8b04e")
    c.rect(4, 2, 18, 20, "f3e288")
    for y in (5, 11, 17):
        c.ell(5, y - 1, 7, y + 1, BRASS_D)
    c.hline(10, 15, 5, "20242e")
    for y in (8, 12, 16):
        c.hline(11, 14, y, INK)
        c.hline(9, 16, y + 2, INK)


def i_doc_letter(c):
    # Out of its envelope, wax seal broken.
    c.rect(4, 1, 19, 14, PAPER)
    lines(c, 6, 17, 4, 4)
    c.rect(1, 10, 22, 21, OLD_PAPER)
    c.line((1, 21), (10, 15), "a88f5c")
    c.line((22, 21), (13, 15), "a88f5c")
    c.poly([(1, 10), (22, 10), (12, 17)], "f0e0b8")
    c.ell(9, 13, 14, 18, "b0222a")
    c.px(11, 15, "f07a70")


def i_doc_report(c):
    # A bound report: blue cover, a white window, a chart.
    c.rect(6, 3, 20, 22, "e4e8ee")
    c.rect(3, 1, 17, 20, BLUE)
    c.rect(3, 1, 5, 20, "2a5490")
    c.rect(8, 4, 15, 10, WHITE)
    c.hline(9, 14, 6, INK)
    c.hline(9, 12, 8, INK)
    for x, h in ((9, 2), (11, 4), (13, 5)):
        c.vline(x, 17 - h, 17, WHITE)
        c.vline(x + 1, 17 - h, 17, WHITE)


def i_doc_ledger(c):
    # A fat leather book, brass corners, a ribbon.
    c.rect(4, 3, 20, 21, "f0e6cc")
    c.rect(2, 1, 18, 19, "8a4e2c")
    c.rect(2, 1, 5, 19, "643620")
    c.rect(15, 1, 18, 4, GOLD)
    c.rect(15, 16, 18, 19, GOLD)
    c.rect(7, 6, 14, 10, GOLD)
    c.hline(8, 13, 8, "6a4a18")
    c.vline(12, 19, 22, RED)
    c.dot(12, 22, RED)


def i_doc_slide(c):
    # Landscape: a pie chart and a bullet list, projected blue.
    c.rect(1, 4, 22, 19, "dcecff")
    c.rect(1, 4, 22, 7, "2f7fe0", bevel=False)
    c.ell(3, 9, 11, 17, "2f7fe0")
    c.poly([(7, 13), (7, 9), (11, 12)], "f07a24", bevel=False)
    for y in (10, 13, 16):
        c.px(13, y, "f07a24")
        c.hline(15, 20, y, INK)


def i_doc_timesheet(c):
    # A punched card with a clock in the corner.
    c.poly([(4, 1), (15, 1), (19, 5), (19, 22), (4, 22)], "f4ecc8")
    for y in range(11, 21, 3):
        c.hline(6, 17, y, "8aa06a")
        c.vline(9, y, y + 2, "8aa06a")
        c.vline(13, y, y + 2, "8aa06a")
    for x, y in ((7, 12), (11, 15), (15, 15), (7, 18)):
        c.px(x, y, RED)
        c.px(x + 1, y, RED)
    c.ell(5, 2, 12, 9, WHITE)
    c.vline(8, 4, 6, "20242e")
    c.hline(8, 10, 6, "20242e")


def i_doc_deed(c):
    # A scroll, ribbon and seal.
    c.rect(4, 4, 18, 19, OLD_PAPER)
    c.rect(2, 1, 20, 5, "f0e0b8")
    c.rect(2, 18, 20, 22, "d0b880")
    c.hline(7, 15, 8, "20242e")
    lines(c, 6, 16, 11, 2, last=14)
    c.poly([(13, 16), (16, 16), (17, 22), (14, 20)], RED)
    c.ell(12, 12, 18, 18, "b0222a")
    c.px(14, 14, "f07a70")


def i_clipboard(c):
    # Harold's.
    c.rect(3, 3, 20, 22, WOOD)
    c.rect(5, 6, 18, 20, WHITE)
    c.rect(8, 1, 15, 6, STEEL)
    c.rect(10, 3, 13, 4, "4a4f5c", bevel=False)
    for y in (9, 12, 15):
        c.px(7, y, "3aa065")
        c.px(8, y, "3aa065")
        c.hline(10, 16, y, INK)
    c.line((7, 17), (10, 19), RED)
    c.line((7, 19), (10, 17), RED)


def i_personnel_file(c):
    # A manila folder with a photo clipped on.
    c.poly([(2, 4), (10, 4), (12, 6), (21, 6), (21, 21), (2, 21)], "d9a860")
    c.rect(4, 7, 21, 21, "eec684")
    c.rect(6, 9, 13, 18, WHITE)
    c.rect(7, 10, 12, 16, "a8c4dc", bevel=False)
    c.ell(8, 11, 11, 14, "e8b890", bevel=False)
    c.hline(8, 11, 11, "5a4030")
    c.hline(8, 11, 16, "46505e")
    lines(c, 15, 19, 11, 3, step=3, last=18)
    c.vline(9, 6, 10, STEEL_D)


def i_pallet_label(c):
    # All barcode, peeling at the corner.
    c.poly([(2, 4), (21, 4), (21, 16), (17, 20), (2, 20)], WHITE)
    c.poly([(21, 16), (17, 16), (17, 20)], "e8b03a")
    for x, w in ((4, 1), (6, 2), (9, 1), (11, 1), (13, 2), (16, 1), (18, 1)):
        c.rect(x, 6, x + w - 1, 13, "20242e", bevel=False)
    c.hline(4, 14, 16, "20242e")
    c.hline(4, 10, 18, RED)


def i_price_list(c):
    # A sale tag on a string.
    c.curve([(12, 5), (9, 2), (15, 1)], 1, "d8c79a", bevel=False)
    c.poly([(12, 3), (20, 9), (20, 22), (4, 22), (4, 9)], "f3d24a")
    c.ell(10, 5, 14, 9, "3a2a18", bevel=False)
    c.line((8, 19), (16, 11), RED)
    c.line((9, 19), (17, 11), RED)
    c.ell(7, 11, 10, 14, RED)
    c.ell(14, 17, 17, 20, RED)


def i_assembly_sheet(c):
    # Unfolded instructions: a table in lines, and the man crying.
    c.poly([(1, 4), (8, 2), (8, 20), (1, 22)], "e8e6dc")
    c.poly([(8, 2), (15, 4), (15, 22), (8, 20)], "d6d2c4")
    c.poly([(15, 4), (22, 2), (22, 20), (15, 22)], "f4f2ea")
    c.hline(2, 6, 10, "20242e")
    c.vline(2, 10, 14, "20242e")
    c.vline(6, 10, 14, "20242e")
    c.ell(9, 7, 13, 11, "20242e", bevel=False)
    c.pts([(10, 9), (12, 9)], WHITE)
    c.vline(11, 11, 15, "20242e")
    c.px(13, 12, BLUE)
    c.px(13, 13, BLUE)
    c.hline(17, 20, 8, RED)
    c.line((17, 12), (20, 16), RED)
    c.line((17, 16), (20, 12), RED)


def i_survey_plan(c):
    # A blueprint half unrolled, holes marked in a line.
    c.rect(4, 3, 20, 20, "3568b0")
    c.ell(1, 1, 6, 22, "6f9ad6")
    c.ell(2, 3, 5, 8, "24487e", bevel=False)
    for x in (10, 15):
        c.vline(x, 4, 18, "5a88c8")
    for y in (8, 13):
        c.hline(7, 19, y, "5a88c8")
    for x, y in ((9, 16), (12, 12), (15, 9)):
        c.ringshape(x, y, 1.5, 0, WHITE, bevel=False)
    c.line((17, 4), (19, 6), RED)
    c.line((19, 4), (17, 6), RED)


def i_will(c):
    # Folded in black-edged thirds, tied and sealed in black.
    c.poly([(3, 3), (20, 3), (20, 21), (3, 21)], "3a3644")
    c.rect(5, 5, 18, 19, OLD_PAPER)
    c.hline(8, 15, 7, "20242e")
    lines(c, 7, 16, 15, 2, last=12)
    c.rect(3, 11, 20, 12, "6a2a6a", bevel=False)
    c.vline(11, 4, 20, "6a2a6a")
    c.ell(8, 8, 15, 15, "4a3e5c")
    c.px(10, 10, "a894c8")


def i_pinned_note(c):
    # A scrap on a hat pin.
    c.poly([(3, 7), (19, 4), (21, 18), (14, 20), (13, 17), (5, 20)], "eee2bc")
    c.line((7, 10), (17, 8), INK)
    c.line((7, 13), (17, 11), INK)
    c.line((8, 16), (14, 14), INK)
    c.stick((12, 8), (17, 2), 1.4, 1.4, STEEL)
    c.ell(15, 1, 20, 5, "8a3ab0")


# --- Ashgate ------------------------------------------------------------------------------------
def i_lock_key(c):
    # A lock-keeper's windlass: a bent iron arm, a square eye, a grip worn bright.
    c.stick((5, 5), (15, 9), 3.4, 3, IRON)
    c.stick((15, 9), (13, 20), 3, 3, IRON)
    c.rect(2, 2, 8, 8, "5c6270")
    c.rect(4, 4, 6, 6, "20242e", bevel=False)
    c.stick((12, 20), (20, 22), 3.4, 3.4, "c84a3a")


def i_lamp_mantles(c):
    # A card box of gas mantles, one out and glowing.
    c.poly([(2, 11), (15, 11), (15, 22), (2, 22)], "3a5a8a")
    c.poly([(2, 11), (5, 7), (18, 7), (15, 11)], "5a80b4")
    c.poly([(15, 11), (18, 7), (18, 18), (15, 22)], "2a4068")
    c.rect(4, 14, 13, 19, "f0e6cc")
    c.hline(6, 11, 16, "c84a3a")
    c.poly([(17, 2), (21, 2), (23, 9), (19, 12), (15, 9)], "fff0b0")
    c.px(19, 6, "ffffff")


def i_wagon_docket(c):
    # A pink carbon with a wheel on it, spiked through the corner.
    c.poly([(5, 2), (20, 4), (18, 22), (3, 20)], "f0a8a8")
    c.ringshape(11, 9, 4, 1, "8a3a4a", bevel=False)
    c.line((11, 5), (11, 13), "8a3a4a")
    c.line((7, 9), (15, 9), "8a3a4a")
    c.line((6, 16), (15, 17), INK)
    c.line((6, 18), (12, 19), INK)
    c.ell(17, 5, 19, 7, "2c2a33", bevel=False)


def i_knitted_rabbit(c):
    # Grey wool, one ear, a button eye and a label on a string.
    c.ell(6, 11, 17, 22, "a8a4b4")
    c.ell(7, 5, 16, 14, "b8b4c4")
    c.stick((9, 6), (7, 0), 3, 3, "b8b4c4")
    c.poly([(13, 6), (16, 4), (16, 7)], "8a8698", bevel=False)
    c.px(10, 9, "2c2a33")
    c.px(14, 9, "c84a3a")
    c.hline(11, 13, 11, "6a6678")
    c.rect(16, 15, 22, 19, "f0e6cc")
    c.line((14, 14), (17, 16), "c84a3a", over=True)


def i_exchange_key(c):
    # Heavy, square and civic: a key with a tower for a bow.
    c.rect(1, 6, 9, 17, BRASS)
    c.rect(1, 4, 2, 6, BRASS)
    c.rect(4, 4, 6, 6, BRASS)
    c.rect(8, 4, 9, 6, BRASS)
    c.rect(4, 10, 6, 14, "20242e", bevel=False)
    c.rect(9, 11, 22, 13, BRASS)
    c.rect(17, 13, 18, 18, BRASS_D)
    c.rect(20, 13, 22, 19, BRASS_D)


def _register(c, cloth, dark, mark):
    c.rect(4, 3, 21, 22, "f0e6cc")
    c.rect(2, 1, 19, 20, cloth)
    c.rect(2, 1, 4, 20, dark)
    c.rect(7, 4, 17, 8, "f0e6cc")
    c.hline(8, 15, 6, INK)
    mark()


def i_quay_register(c):
    # Blue, warped by damp: an anchor on the board.
    def mark():
        c.vline(12, 10, 17, "f3d24a")
        c.hline(10, 14, 12, "f3d24a")
        c.curve([(8, 14), (10, 17), (12, 18), (14, 17), (16, 14)], 1, "f3d24a", bevel=False)
    _register(c, "2f5a8a", "1c3a5c", mark)


def i_market_register(c):
    # Red, with somebody's tea on it: a pair of scales.
    def mark():
        c.vline(12, 10, 18, "f3d24a")
        c.hline(8, 16, 11, "f3d24a")
        c.hline(7, 9, 14, "f3d24a")
        c.hline(15, 17, 14, "f3d24a")
        c.ringshape(15, 16, 3, 2, "7a1c22", bevel=False)
    _register(c, "a8343a", "6a1c24", mark)


def i_quarter_register(c):
    # Green, the thickest: a lamp.
    def mark():
        c.poly([(10, 10), (14, 10), (15, 14), (9, 14)], "f3d24a", bevel=False)
        c.vline(12, 15, 18, "f3d24a")
        c.rect(15, 18, 17, 24 - 1, "c84a3a", bevel=False)
    _register(c, "3a6a44", "22442c", mark)


def i_lift_pass(c):
    # Brass, oval, punched: a director's lift token.
    c.ell(2, 4, 21, 20, BRASS)
    c.ell(5, 7, 18, 17, BRASS_D)
    c.poly([(11, 8), (15, 12), (8, 12)], "ffeeb0", bevel=False)
    c.poly([(11, 17), (15, 13), (8, 13)], "ffeeb0", bevel=False)
    c.ell(10, 3, 13, 6, "20242e", bevel=False)


def i_lift_fuse(c):
    # China body, brass caps, and a wire you could hang a picture off.
    c.rect(5, 7, 18, 16, WHITE)
    c.rect(1, 8, 5, 15, BRASS)
    c.rect(18, 8, 22, 15, BRASS)
    c.curve([(6, 11), (9, 9), (12, 13), (15, 9), (17, 11)], 1, "c84a3a", bevel=False)
    c.hline(7, 16, 15, "b8b4c0")


def i_founding_charter(c):
    # Vellum, a red ribbon, a black seal the size of a saucer: it looks heavier than it is.
    c.poly([(4, 3), (19, 3), (19, 17), (4, 17)], "f4e8c4")
    c.rect(2, 1, 21, 4, "d8c490")
    c.rect(2, 16, 21, 19, "d8c490")
    c.rect(6, 6, 9, 9, "a8343a", bevel=False)
    c.hline(11, 17, 7, INK)
    c.hline(6, 17, 11, INK)
    c.hline(6, 15, 13, INK)
    c.poly([(11, 17), (13, 23), (15, 20), (17, 23), (17, 17)], "a8343a")
    c.ell(10, 13, 18, 21, "2c2438")
    c.px(12, 15, "a894c8")


ICONS = {name[2:]: fn for name, fn in list(globals().items()) if name.startswith("i_") and callable(fn)}


def build(preview=None):
    order = sorted(ICONS)
    rows = (len(order) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * S, rows * S), (0, 0, 0, 0))
    meta = [
        "class_name QuestItemArtMeta",
        "## GENERATED by art/quest_item_art.py: do not edit by hand. Quest item and story document icons: the",
        "## sheet, the icon size and each id's rect in it. Drawn by QuestIcon.",
        "",
        'const PATH := "res://assets/items/quest_items.png"',
        "const SIZE := %d" % S,
        "const RECTS := {",
    ]
    for n, iid in enumerate(order):
        c = Canvas(S)
        ICONS[iid](c)
        x, y = (n % COLS) * S, (n // COLS) * S
        sheet.alpha_composite(c.finish(), (x, y))
        meta.append('\t&"%s": Rect2i(%d, %d, %d, %d),' % (iid, x, y, S, S))
    meta.append("}")
    sheet.save(os.path.join(OUT, "quest_items.png"))
    with open(os.path.join(OUT, "quest_item_art_meta.gd"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(meta) + "\n")
    if preview:
        cell_w, cell_h = S * 4 + 24, S * 4 + 22
        out = Image.new("RGB", (cell_w * COLS, cell_h * rows), (44, 42, 54))
        d = ImageDraw.Draw(out)
        for n, iid in enumerate(order):
            x, y = (n % COLS) * cell_w + 12, (n // COLS) * cell_h + 4
            icon = sheet.crop(((n % COLS) * S, (n // COLS) * S, (n % COLS + 1) * S, (n // COLS + 1) * S))
            icon = icon.resize((S * 4, S * 4), Image.NEAREST)
            out.paste(icon, (x, y), icon)
            d.text((x, y + S * 4 + 2), iid, fill=(210, 206, 190))
        out.save(preview)
    print("ok: %d quest item icons" % len(order))


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else None)
