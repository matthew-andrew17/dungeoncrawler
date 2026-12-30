"""The biome weapons (AGENTS.md "New biome weapon"): each one's 32x32 icon (i_<id>) and, for everything but bows,
the small picture a contestant holds (h_<id>). Imported by item_art.py, which writes both sheets.

A held picture is painted lying along +x on its own 32x32 canvas: the hand is at GRIP and the business end points
right. Bows are drawn in code (WeaponArt.BOWS), because they bend.
"""
from __future__ import annotations

from item_art import (BLACK, GOLD, GOLD_D, IRON, LEATH, STEEL, STEEL_D, WHITE, WOOD, WOOD_D, WOOD_L, along, arc_pts,
                      bow_frame)

GRIP = (2, 16)


# --- the Sewers -----------------------------------------------------------------------------------
def i_golden_plunger(c):
    c.stick((4, 28), (18, 14), 3.4, 3.4, WOOD)
    c.line((5, 27), (17, 15), WOOD_L)
    c.poly([(13, 11), (21, 19), (28, 16), (30, 11), (21, 2), (16, 4)], GOLD)
    c.stick((21, 3), (29, 11), 3, 3, GOLD_D)
    c.line((17, 8), (20, 5), "fff3b8", 2)


def h_golden_plunger(c):
    c.stick((3, 16), (15, 16), 2, 2, WOOD)
    c.poly([(14, 13), (14, 19), (19, 22), (22, 22), (22, 10), (19, 10)], GOLD)
    c.rect(21, 10, 22, 22, GOLD_D)
    c.line((16, 13), (19, 11), "fff3b8")


def i_toadstool_staff(c):
    c.stick((4, 29), (18, 14), 3, 3, "8a7a5a")
    c.line((5, 28), (17, 15), "b8a67c")
    c.stick((17, 15), (21, 10), 4, 4, "f0e6cf")
    c.fill(lambda d: d.pieslice([10, 1, 30, 19], 170, 370, fill=255), "d6403a")
    for x, y in ((14, 6), (19, 4), (24, 7), (18, 8)):
        c.rect(x, y, x + 1, y + 1, "fff3e6", False)
    c.ell(6, 20, 11, 25, "e07a5a")
    c.px(8, 22, "fff3e6")


def h_toadstool_staff(c):
    c.stick((3, 16), (19, 16), 2, 2, "8a7a5a")
    c.rect(18, 14, 20, 17, "f0e6cf")
    c.poly([(20, 9), (24, 11), (26, 16), (24, 21), (20, 23)], "d6403a")
    for x, y in ((21, 12), (23, 15), (21, 19)):
        c.px(x, y, "fff3e6")


def i_rat_traps(c):
    for ox, oy in ((2, 12), (13, 3)):
        c.rect(ox, oy, ox + 16, oy + 13, WOOD_L)
        c.hline(ox + 2, ox + 14, oy + 4, WOOD)
        c.hline(ox + 1, ox + 12, oy + 9, WOOD)
        c.rect(ox + 2, oy + 1, ox + 14, oy + 2, STEEL)
        c.line((ox + 2, oy + 2), (ox + 5, oy + 11), STEEL_D)
        c.line((ox + 14, oy + 2), (ox + 11, oy + 11), STEEL_D)
        c.rect(ox + 7, oy + 6, ox + 9, oy + 8, "f2cf4a")


def h_rat_traps(c):
    c.rect(4, 12, 11, 20, WOOD_L)
    c.vline(10, 13, 19, STEEL)
    c.vline(6, 13, 19, STEEL_D)
    c.rect(7, 15, 8, 17, "f2cf4a", False)


# --- the Cubicle Farm -------------------------------------------------------------------------------
def i_rubber_band_bow(c):
    pts = bow_frame(c, "5a6470", 4, BLACK, 0.95, "e07b5a")
    for i, col in ((2, "e0503c"), (4, "f2cf4a"), (10, "4aa86a"), (12, "4a86c8")):
        x, y = pts[i]
        c.rect(round(x) - 3, round(y) - 1, round(x) + 3, round(y) + 1, col)
    c.line((pts[0][0], pts[0][1] + 2), (pts[-1][0], 14), "ff9a78", over=True)
    c.line((pts[0][0], 18), (pts[-1][0], pts[-1][1] - 2), "ff9a78", over=True)


def i_staple_remover(c):
    for s in (1, -1):
        c.poly([(5, 16 + 4 * s), (17, 16 + 9 * s), (26, 16 + 7 * s), (29, 16 + 2 * s), (24, 16 + 4 * s), (10, 16 + 1 * s)], STEEL)
        c.poly([(3, 16 + 2 * s), (6, 16 + 8 * s), (17, 16 + 12 * s), (18, 16 + 8 * s), (8, 16 + 3 * s)], BLACK)
    c.ell(2, 13, 8, 19, IRON)
    c.px(4, 15, "ffffff")


def h_staple_remover(c):
    c.rect(3, 13, 9, 19, BLACK)
    c.hline(4, 8, 14, "6a6878")
    for s in (1, -1):
        c.poly([(9, 16 + 3 * s), (14, 16 + 4 * s), (16, 16 + 1 * s), (13, 16 + 2 * s), (9, 16 + 1 * s)], STEEL)


def i_conference_phone(c):
    c.poly([(16, 3), (29, 25), (24, 29), (8, 29), (3, 25)], "3a3844")
    c.ell(10, 12, 22, 24, BLACK)
    for y in range(14, 23, 2):
        c.hline(12, 20, y, "6a6878")
    c.rect(12, 25, 20, 27, "7fd6c0")
    for x, y in ((16, 6), (6, 25), (26, 25)):
        c.rect(x - 1, y, x, y + 1, "d6403a", False)


def h_conference_phone(c):
    c.stick((3, 16), (8, 16), 2, 2, BLACK)
    c.poly([(7, 13), (7, 19), (18, 23), (20, 21), (20, 11), (18, 9)], "4a4856")
    c.ell(11, 12, 18, 20, BLACK)
    c.vline(14, 14, 18, "8a88a0")
    c.vline(16, 14, 18, "8a88a0")
    c.rect(19, 15, 19, 17, "d6403a", False)


# --- the Loading Docks ------------------------------------------------------------------------------
def i_pallet_truck_handle(c):
    c.stick((3, 29), (19, 13), 3.6, 3.6, "d6403a")
    c.line((4, 28), (18, 14), "ff8a78")
    c.poly([(15, 13), (17, 7), (26, 3), (29, 6), (25, 15), (19, 17)], "d6403a")
    c.poly([(19, 12), (20, 9), (25, 7), (23, 12), (20, 13)], BLACK, False)
    c.stick((18, 5), (22, 2), 3, 3, BLACK)
    c.stick((27, 14), (30, 10), 3, 3, BLACK)
    c.stick((2, 27), (6, 31), 3, 3, IRON)


def h_pallet_truck_handle(c):
    c.stick((3, 16), (18, 16), 2.4, 2.4, "d6403a")
    c.poly([(17, 15), (19, 11), (26, 11), (26, 21), (19, 21), (17, 17)], "d6403a")
    c.rect(20, 14, 23, 18, BLACK, False)
    c.rect(25, 9, 26, 23, BLACK)


def i_barcode_wand(c):
    c.stick((5, 29), (15, 17), 5, 5, "e8c93a")
    c.poly([(11, 16), (18, 22), (24, 17), (27, 8), (20, 4), (14, 8)], "3a3844")
    c.stick((20, 3), (28, 10), 3, 3, "d6403a")
    for i, k in enumerate((24, 26, 28, 30)):
        c.line((k - 3, 2 + i), (k, 0 + i), "ff6a5a", over=True)
    c.line((15, 10), (18, 7), "8a88a0")
    c.px(15, 18, "7fe08a")


def h_barcode_wand(c):
    c.stick((3, 16), (12, 16), 3, 3, "e8c93a")
    c.poly([(11, 13), (11, 19), (18, 21), (21, 19), (21, 13), (18, 11)], "3a3844")
    c.rect(20, 12, 21, 20, "ff5a4a", False)
    c.px(14, 14, "7fe08a")


def i_strapping_gun(c):
    c.rect(3, 13, 22, 19, "e8c93a")
    c.rect(4, 18, 9, 27, BLACK)
    c.stick((12, 19), (18, 26), 2.4, 2.4, IRON)
    c.ringshape(15, 9, 7, 3, "2f6fae")
    c.rect(21, 11, 25, 21, IRON)
    c.line((25, 14), (31, 14), "5aa2e0", 2, over=True)
    c.hline(5, 18, 15, "fff0a0")


# --- the Showroom -----------------------------------------------------------------------------------
def i_hex_key(c):
    c.curve([(5, 28), (22, 11), (27, 16)], 5, "b9c2cf")
    c.line((6, 26), (21, 11), "ffffff")
    c.stick((25, 14), (29, 18), 5, 5, STEEL_D)
    c.stick((3, 30), (10, 23), 5.5, 5.5, "f2cf4a")


def h_hex_key(c):
    c.rect(3, 15, 7, 17, "f2cf4a")
    c.rect(7, 15, 16, 17, "b9c2cf")
    c.rect(14, 11, 16, 16, "b9c2cf")


def i_flat_pack_ukulele(c):
    c.stick((15, 17), (26, 6), 3.4, 3.4, "f0dcae")
    c.poly([(23, 4), (27, 1), (31, 5), (28, 9)], "e3c08a")
    c.poly([(4, 20), (11, 13), (19, 21), (12, 28)], "e3c08a")
    c.poly([(3, 25), (7, 21), (12, 26), (8, 30)], "e3c08a")
    c.ell(9, 18, 14, 23, "5a4326")
    c.line((9, 24), (27, 6), WHITE)
    for x, y in ((6, 20), (11, 15), (16, 21), (12, 26)):
        c.px(x, y, STEEL_D)
    c.stick((21, 26), (25, 22), 2.4, 2.4, "f0dcae")
    c.stick((26, 28), (29, 25), 2.4, 2.4, "f0dcae")


def h_flat_pack_ukulele(c):
    c.rect(11, 15, 20, 16, "f0dcae")
    c.rect(20, 14, 22, 17, WOOD)
    c.rect(2, 12, 11, 20, "e3c08a")
    c.rect(6, 14, 8, 17, "5a4326", False)
    c.hline(4, 20, 16, WHITE)


def i_throw_cushions(c):
    c.poly([(2, 13), (10, 15), (18, 12), (17, 20), (19, 29), (10, 27), (3, 29), (4, 21)], "5aa6a0")
    c.poly([(13, 4), (21, 6), (30, 3), (28, 11), (30, 20), (21, 18), (14, 20), (16, 12)], "e0895a")
    c.line((6, 17), (14, 25), "a6dcd6")
    c.line((14, 17), (7, 25), "a6dcd6")
    for y in (8, 12, 16):
        c.hline(17, 27, y, "f7c79a")
    c.px(21, 12, WHITE)


def h_throw_cushions(c):
    c.poly([(3, 11), (8, 12), (13, 11), (12, 16), (13, 21), (8, 20), (3, 21), (4, 16)], "5aa6a0")
    c.line((6, 14), (10, 18), "a6dcd6")
    c.line((10, 14), (6, 18), "a6dcd6")


# --- Hollowmere Manor -------------------------------------------------------------------------------
def i_fireplace_sabre(c):
    c.curve([(10, 22), (18, 15), (24, 9), (27, 3)], 4, STEEL)
    c.line((12, 20), (24, 8), "ffffff")
    c.stick((5, 28), (10, 22), 3.4, 3.4, BLACK)
    c.curve([(12, 24), (12, 29), (6, 30), (4, 28)], 2, GOLD)
    c.stick((7, 18), (13, 24), 2.6, 2.6, GOLD)
    c.px(4, 29, "b32d2d")


def h_fireplace_sabre(c):
    c.rect(3, 15, 7, 17, BLACK)
    c.curve([(4, 18), (6, 20), (8, 18)], 1, GOLD)
    c.rect(8, 12, 9, 19, GOLD)
    c.curve([(10, 16), (18, 16), (23, 14), (27, 11)], 2, STEEL)
    c.line((11, 15), (18, 15), "ffffff")


def _flame(c, x, y):
    c.poly([(x - 1, y), (x, y - 4), (x + 2, y)], "ff9a3a", False)
    c.dot(x, y - 1, "ffe89a")


def i_candelabra(c):
    c.stick((5, 30), (16, 17), 3.4, 3.4, GOLD_D)
    c.curve([(7, 11), (9, 17), (16, 18), (23, 17), (25, 11)], 3, GOLD)
    c.stick((16, 18), (16, 9), 3, 3, GOLD)
    for x, y in ((7, 7), (16, 5), (25, 7)):
        c.rect(x - 1, y, x + 1, y + 5, WHITE)
        _flame(c, x, y - 1)


def h_candelabra(c):
    c.stick((3, 16), (17, 16), 2, 2, GOLD_D)
    c.curve([(21, 9), (17, 10), (16, 16), (17, 22), (21, 23)], 2, GOLD)
    for y in (9, 16, 23):
        c.rect(19, y - 1, 23, y, WHITE)
        c.rect(24, y - 1, 26, y, "ff9a3a", False)
        c.dot(24, y - 1, "ffe89a")


def i_family_silver(c):
    # A fork and a knife, laid as they would be on the table.
    c.stick((4, 22), (14, 12), 3, 2.6, STEEL)
    c.stick((12, 9), (17, 14), 3, 3, STEEL)
    for k in (0, 2.5, 5):
        c.line((12 + k, 9 + k), (17 + k, 4 + k), STEEL, 1, over=True)
    c.stick((10, 29), (18, 21), 3.6, 2.8, "e6ebf2")
    c.poly([(16, 19), (24, 11), (29, 8), (28, 14), (20, 23)], "e6ebf2")
    c.line((18, 19), (27, 10), "ffffff")
    c.px(11, 27, "6fa8d8")
    c.px(5, 20, "6fa8d8")


def h_family_silver(c):
    c.rect(2, 15, 8, 17, "e6ebf2")
    c.px(4, 16, "6fa8d8")
    c.poly([(8, 14), (13, 13), (17, 16), (13, 18), (8, 18)], "e6ebf2")
    c.line((9, 15), (14, 15), "ffffff")


# --- the Ossuary -------------------------------------------------------------------------------------
BONE = "e8e0c8"


def i_rib_bow(c):
    pts = bow_frame(c, BONE, 3, "8a3a3a", 1.05, "c9b88a")
    for i in (0, 14):
        x, y = pts[i]
        c.ell(round(x) - 3, round(y) - 2, round(x) + 2, round(y) + 3, BONE)
    for i in (3, 5, 9, 11):
        x, y = pts[i]
        c.line((x, y), (x + 5, y + (-2 if i < 7 else 2)), BONE, 2, over=True)
    c.line((pts[0][0], pts[0][1] + 2), (pts[-1][0], 14), "c9b88a", over=True)
    c.line((pts[0][0], 18), (pts[-1][0], pts[-1][1] - 2), "c9b88a", over=True)


def i_coffin_fiddle(c):
    c.stick((16, 16), (27, 5), 3, 3, BLACK)
    c.ell(25, 1, 30, 6, BONE)
    c.px(27, 3, BLACK)
    c.px(29, 3, BLACK)
    c.poly([(3, 23), (5, 17), (12, 11), (21, 20), (15, 27), (9, 29)], "6b3f2a")
    c.line((8, 19), (13, 24), GOLD, 1)
    c.line((8, 24), (13, 19), GOLD, 1)
    c.line((8, 24), (26, 6), "f3e9d0")


def h_coffin_fiddle(c):
    c.rect(12, 15, 21, 16, BLACK)
    c.rect(21, 14, 23, 17, BONE)
    c.poly([(2, 14), (8, 11), (12, 13), (12, 19), (8, 21), (2, 18)], "6b3f2a")
    c.hline(4, 9, 16, GOLD)
    c.vline(7, 14, 18, GOLD)


def i_knucklebones(c):
    c.stick((4, 24), (28, 24), 6, 6, "8a3a3a")
    for i, x in enumerate((6, 13, 20, 27)):
        y = 12 - (2 if i in (1, 2) else 0)
        c.stick((x, 23), (x, y + 4), 3.4, 3.4, BONE)
        c.ell(x - 4, y - 1, x, y + 4, BONE)
        c.ell(x - 1, y - 1, x + 3, y + 4, BONE)


def h_knucklebones(c):
    c.rect(3, 12, 8, 20, "8a3a3a")
    for y in (11, 14, 17, 20):
        c.rect(8, y, 12, y + 1, BONE)
        c.px(12, y, "ffffff")


# --- the Kitchens ------------------------------------------------------------------------------------
def i_family_cleaver(c):
    c.stick((4, 29), (12, 21), 4, 4, WOOD_D)
    c.poly([(9, 17), (22, 3), (30, 11), (17, 25)], "b9c2cf")
    c.line((18, 24), (29, 12), "ffffff")
    c.ell(21, 6, 24, 9, BLACK, False)
    c.pts([(14, 18), (15, 19), (17, 20), (16, 17), (20, 19)], "9a3a34")
    c.px(6, 27, GOLD)
    c.px(9, 24, GOLD)


def h_family_cleaver(c):
    c.rect(2, 15, 8, 17, WOOD_D)
    c.rect(9, 12, 22, 20, "b9c2cf")
    c.hline(10, 21, 19, "ffffff")
    c.rect(19, 13, 20, 14, BLACK, False)
    c.pts([(12, 17), (13, 18), (15, 17)], "9a3a34")


def i_toasting_fork(c):
    c.stick((3, 30), (19, 14), 2.6, 2.6, IRON)
    c.stick((3, 30), (8, 25), 4.4, 4.4, WOOD_D)
    c.curve([(16, 9), (17, 15), (23, 16)], 2, IRON)
    c.line((16, 9), (24, 2), "ff7a3a", 2, over=True)
    c.line((22, 16), (30, 8), "ff7a3a", 2, over=True)
    c.poly([(18, 8), (24, 3), (29, 8), (23, 14)], "d99a4a")
    c.poly([(20, 8), (24, 5), (27, 8), (23, 12)], "f2cf8a", False)


def h_toasting_fork(c):
    c.rect(2, 15, 6, 17, WOOD_D)
    c.rect(7, 16, 19, 16, IRON)
    c.rect(19, 12, 20, 20, IRON)
    c.rect(20, 12, 26, 13, "ff7a3a")
    c.rect(20, 19, 26, 20, "ff7a3a")
    c.dot(26, 12, "ffe89a")
    c.dot(26, 19, "ffe89a")


def i_boning_knife(c):
    c.poly([(12, 19), (20, 8), (29, 2), (25, 11), (16, 22)], "dfe5ea")
    c.line((14, 19), (27, 4), "ffffff")
    c.stick((13, 20), (4, 29), 4.6, 4.6, WHITE)
    c.stick((11, 18), (16, 23), 2.6, 2.6, STEEL_D)
    c.px(8, 25, STEEL_D)
    c.px(22, 11, "b3363a")
    c.px(23, 12, "b3363a")


def h_boning_knife(c):
    c.rect(2, 15, 7, 17, WHITE)
    c.curve([(8, 16), (13, 16), (18, 14)], 2, "dfe5ea")
    c.line((8, 15), (14, 15), "ffffff")
    c.px(15, 16, "b3363a")


# --- the Grounds -------------------------------------------------------------------------------------
def i_espalier_bow(c):
    pts = bow_frame(c, "7a5a34", 3, "4a3a22", 1.05, "c8d8a0")
    for i, d in ((1, 1), (4, -1), (6, 1), (10, 1), (13, -1)):
        x, y = pts[i]
        c.ell(round(x) + (1 if d > 0 else -4), round(y) - 2, round(x) + (5 if d > 0 else 0), round(y) + 1, "6b9f3a")
    c.ell(13, 23, 18, 28, "d6403a")
    c.px(14, 24, "ffd0c0")
    c.line((pts[0][0], pts[0][1] + 2), (pts[-1][0], 14), "c8d8a0", over=True)
    c.line((pts[0][0], 18), (pts[-1][0], pts[-1][1] - 2), "c8d8a0", over=True)


def i_chapel_handbell(c):
    c.stick((3, 29), (12, 20), 4, 4, WOOD_D)
    c.poly([(9, 18), (14, 23), (23, 24), (30, 17), (17, 3), (9, 10)], GOLD)
    c.stick((17, 3), (30, 17), 3, 3, GOLD_D)
    c.line((12, 13), (17, 7), "fff3b8", 2)
    c.ell(24, 5, 29, 10, IRON)


def h_chapel_handbell(c):
    c.rect(2, 15, 7, 17, WOOD_D)
    c.poly([(8, 13), (8, 19), (14, 20), (18, 23), (18, 9), (14, 12)], GOLD)
    c.rect(18, 9, 19, 23, GOLD_D)
    c.rect(20, 15, 21, 17, IRON)
    c.line((10, 13), (14, 12), "fff3b8")


def i_rose_gauntlets(c):
    c.poly([(8, 30), (7, 17), (12, 10), (22, 10), (26, 17), (24, 30)], "4a7a3a")
    for x0, y0, x1, y1 in ((8, 27), (15, 14), (24, 20), (12, 26)), ((24, 28), (18, 20), (10, 18), (14, 11)):
        c.curve([x0, y0, x1, y1], 2, "2f5226")
    for x, y in ((6, 20), (26, 21), (7, 26), (25, 27)):
        c.dot(x, y, "b8c890")
    for x, y in ((9, 7), (17, 5), (24, 9)):
        c.ell(x - 4, y - 4, x + 4, y + 4, "c2304a")
        c.px(x, y, "7a1a2c")
        c.px(x - 1, y - 1, "ff9aa8")


def h_rose_gauntlets(c):
    c.rect(2, 12, 7, 20, "4a7a3a")
    for y in (12, 16, 20):
        c.ell(7, y - 2, 11, y + 2, "c2304a")
        c.px(9, y, "7a1a2c")
        c.px(8, y - 1, "ff9aa8")


# --- the Archive ---------------------------------------------------------------------------------------
def i_requisition_stamp(c):
    c.ell(2, 23, 9, 30, WOOD_D)
    c.stick((7, 25), (18, 14), 4, 4, WOOD)
    c.line((8, 24), (17, 15), WOOD_L)
    c.poly([(12, 10), (22, 20), (26, 16), (16, 6)], WOOD_D)
    c.poly([(16, 6), (26, 16), (29, 13), (19, 3)], "8e3b46")
    c.line((20, 4), (29, 12), "e0505a")


def h_requisition_stamp(c):
    c.ell(1, 14, 5, 18, WOOD_D)
    c.rect(5, 15, 18, 17, WOOD)
    c.rect(18, 10, 21, 22, WOOD_D)
    c.rect(22, 10, 24, 22, "8e3b46")


def i_index_spike(c):
    c.ell(2, 21, 14, 30, IRON)
    c.stick((8, 25), (28, 4), 2.6, 1.6, STEEL)
    for t, col, w in ((0.3, "f3ead0", 6), (0.45, "e8d29a", 5), (0.58, "f3ead0", 6)):
        x, y = along((8, 25), (28, 4), t)
        c.poly([(x - w, y - w + 2), (x + w - 2, y + w), (x + w, y + w - 2), (x - w + 2, y - w)], col)
    c.line((23, 9), (28, 4), "ffffff")


def h_index_spike(c):
    c.rect(2, 13, 4, 19, IRON)
    c.rect(5, 16, 18, 16, STEEL)
    c.rect(7, 13, 8, 19, "f3ead0")
    c.rect(10, 14, 11, 19, "e8d29a")


def i_brass_bookends(c):
    for ox, oy in ((0, 9), (14, 1)):
        c.rect(ox + 2, oy + 17, ox + 16, oy + 20, WOOD_D)
        c.rect(ox + 13, oy + 3, ox + 16, oy + 18, WOOD_D)
        c.poly([(ox + 4, oy + 17), (ox + 4, oy + 13), (ox + 7, oy + 9), (ox + 12, oy + 10), (ox + 12, oy + 17)], "c9a24a")
        c.ell(ox + 1, oy + 3, ox + 10, oy + 11, GOLD_D)
        c.ell(ox + 2, oy + 5, ox + 7, oy + 10, "ecc86a")
        c.px(ox + 3, oy + 7, BLACK)


def h_brass_bookends(c):
    c.rect(2, 11, 4, 21, WOOD_D)
    c.ell(4, 11, 12, 20, GOLD_D)
    c.ell(7, 13, 12, 18, "ecc86a")
    c.px(10, 14, BLACK)
    c.px(10, 17, BLACK)


# --- the Condemned Wing --------------------------------------------------------------------------------
def i_wrecking_bar(c):
    c.stick((5, 28), (22, 11), 3.6, 3.6, "3f7fb8")
    c.line((6, 26), (21, 11), "8ac0ea")
    c.curve([(21, 12), (26, 7), (24, 3), (19, 4)], 4, "3f7fb8")
    c.poly([(20, 2), (14, 5), (20, 7)], STEEL)
    c.poly([(3, 26), (7, 30), (2, 31)], STEEL)


def h_wrecking_bar(c):
    c.stick((3, 16), (19, 16), 2.4, 2.4, "3f7fb8")
    c.hline(4, 18, 15, "8ac0ea")
    c.curve([(19, 16), (22, 15), (22, 11)], 2, "3f7fb8")
    c.rect(18, 9, 22, 10, STEEL)
    c.rect(2, 15, 3, 17, STEEL)


def i_nail_gun(c):
    c.rect(4, 8, 24, 16, "e8a13a")
    c.stick((9, 16), (6, 28), 5.4, 5.4, BLACK)
    c.poly([(13, 17), (21, 17), (25, 29), (20, 29)], IRON)
    for y in (20, 23, 26):
        c.hline(16, 23, y, STEEL)
    c.rect(24, 10, 28, 14, IRON)
    c.line((28, 12), (31, 12), "ffffff", 1, over=True)
    c.hline(6, 20, 10, "ffe0a0")
    for x in (6, 9, 12):
        c.px(x, 14, BLACK)


def i_musical_saw(c):
    c.poly([(10, 16), (27, 2), (30, 5), (16, 25)], "b9c2cf")
    for t in (0.1, 0.28, 0.46, 0.64, 0.82):
        x, y = along((17, 24), (30, 6), t)
        c.poly([(x, y), (x + 3, y - 1), (x + 1, y - 3)], STEEL_D, False)
    c.poly([(2, 24), (8, 16), (17, 25), (10, 31)], "c07a3a")
    c.ell(6, 21, 11, 26, BLACK, False)
    c.line((13, 15), (26, 4), "ffffff")
    c.rect(4, 5, 5, 11, "c77dff")
    c.rect(5, 5, 8, 6, "c77dff")
    c.ell(1, 9, 5, 12, "c77dff", False)


def h_musical_saw(c):
    c.poly([(8, 12), (24, 14), (24, 17), (8, 20)], "b9c2cf")
    for x in range(9, 24, 3):
        c.dot(x, 20 - (x - 8) * 3 // 16, STEEL_D)
        c.dot(x + 1, 20 - (x - 8) * 3 // 16, STEEL_D)
    c.rect(2, 12, 8, 20, "c07a3a")
    c.rect(4, 14, 6, 18, BLACK, False)


# --- Wychwood ------------------------------------------------------------------------------------------
def i_hedgers_billhook(c):
    c.stick((4, 29), (13, 20), 4, 4, WOOD)
    c.poly([(10, 17), (20, 7), (22, 2), (29, 3), (29, 9), (26, 7), (26, 13), (15, 23)], STEEL_D)
    c.line((16, 22), (26, 12), "ffffff")
    c.line((26, 8), (28, 9), "ffffff")
    c.stick((10, 18), (15, 23), 3, 3, IRON)
    c.px(24, 17, "6b9f3a")


def h_hedgers_billhook(c):
    c.rect(2, 15, 8, 17, WOOD)
    c.poly([(9, 14), (19, 14), (21, 17), (23, 21), (20, 22), (18, 19), (9, 18)], STEEL_D)
    c.poly([(19, 14), (25, 15), (25, 21), (22, 22), (22, 18), (18, 18)], STEEL_D)
    c.hline(10, 17, 18, "ffffff")


def i_yew_longbow(c):
    pts = arc_pts(6, 16, 12, 15, -78, 78, 14)
    c.curve(pts, 3, "9a4a2c")
    c.curve([(x - 1, y) for x, y in pts[2:-2]], 1, "e8c890", False)
    c.line(pts[0], pts[-1], "f2f2f2")
    c.rect(16, 13, 19, 19, LEATH)
    c.stick((9, 16), (30, 16), 1.6, 1.6, "d9c9a0")
    c.poly([(31, 16), (27, 13), (27, 19)], "dfe5ec")
    c.poly([(8, 16), (4, 13), (6, 16), (4, 19)], "6b9f3a")
    c.line((pts[0][0], pts[0][1] + 2), (pts[-1][0], 14), "f2f2f2", over=True)
    c.line((pts[0][0], 18), (pts[-1][0], pts[-1][1] - 2), "f2f2f2", over=True)


def i_wasp_staff(c):
    c.stick((3, 30), (17, 15), 3, 3, WOOD_D)
    c.line((12, 20), (9, 16), WOOD_D, 2, over=True)
    c.ell(13, 3, 27, 19, "d9b45a")
    for y in (7, 10, 13, 16):
        c.hline(13, 27, y, "a8803a")
    c.ell(18, 9, 22, 13, BLACK, False)
    for x, y in ((8, 7), (29, 5), (28, 20)):
        c.rect(x - 1, y, x + 1, y + 1, "f2cf4a", False)
        c.dot(x, y, BLACK)
        c.dot(x, y - 1, "e8f0ff")


def h_wasp_staff(c):
    c.stick((3, 16), (16, 16), 2, 2, WOOD_D)
    c.ell(15, 10, 25, 22, "d9b45a")
    for x in (17, 20, 23):
        c.vline(x, 11, 21, "a8803a")
    c.rect(20, 15, 21, 17, BLACK, False)
    c.dot(27, 12, "f2cf4a")
    c.dot(28, 20, "f2cf4a")


# --- Lowfield ------------------------------------------------------------------------------------------
def i_sheep_shears(c):
    c.poly([(12, 17), (20, 4), (24, 2), (19, 18)], STEEL)
    c.poly([(15, 20), (28, 12), (30, 8), (15, 13)], STEEL)
    c.curve([(13, 17), (4, 20), (3, 28), (11, 29), (16, 19)], 3, IRON)
    c.line((14, 16), (22, 4), "ffffff")
    for x, y in ((22, 24), (26, 22), (25, 27)):
        c.ell(x - 3, y - 2, x + 3, y + 3, WHITE)


def h_sheep_shears(c):
    c.curve([(9, 14), (4, 13), (2, 16), (4, 19), (9, 18)], 2, IRON)
    c.poly([(8, 13), (18, 12), (16, 15), (8, 15)], STEEL)
    c.poly([(8, 17), (16, 17), (18, 20), (8, 19)], STEEL)
    c.hline(9, 16, 13, "ffffff")


def i_cowbell(c):
    c.curve([(9, 9), (9, 3), (22, 3), (22, 9)], 3, LEATH)
    c.poly([(9, 8), (22, 8), (27, 26), (4, 26)], "b8851f")
    c.line((11, 11), (8, 23), "f2cf6a", 2)
    c.rect(3, 25, 28, 27, "8a5f14")
    c.ell(13, 26, 18, 31, IRON)
    c.vline(18, 10, 24, "8a5f14")


def h_cowbell(c):
    c.rect(2, 14, 6, 18, LEATH)
    c.poly([(7, 13), (7, 19), (18, 22), (18, 10)], "b8851f")
    c.line((9, 13), (17, 11), "f2cf6a")
    c.rect(18, 10, 19, 22, "8a5f14")
    c.rect(20, 15, 21, 17, IRON)


def i_baling_twine(c):
    c.ell(3, 6, 28, 28, "e07b2a")
    for k in range(-2, 3):
        c.curve(arc_pts(15.5, 17 + k * 4, 12, 5, 200, 340, 10), 1, "ffb060", False)
    for k in (0, 1, 2):
        c.line((9 + k * 4, 8), (6 + k * 5, 26), "a8501a")
    c.curve([(24, 24), (30, 25), (29, 30)], 2, "e07b2a")
    c.line((13, 3), (15, 8), "e8d27a", 1, over=True)
    c.line((19, 2), (17, 8), "e8d27a", 1, over=True)


def h_baling_twine(c):
    c.ell(3, 12, 11, 20, "e07b2a")
    c.line((5, 12), (5, 20), "ffb060")
    c.line((8, 12), (8, 20), "ffb060")
    c.line((4, 17), (11, 14), "a8501a")
    c.rect(2, 20, 4, 22, "e07b2a", False)
