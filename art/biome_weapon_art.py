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


# ==================================================================================================
# One for every class (Matt, 2026-12-30): the other three of each set, in the same order.
# ==================================================================================================

def _strings(c, pts, colour):
    """A bow's string again, over whatever was hung on its limbs."""
    c.line((pts[0][0], pts[0][1] + 2), (pts[-1][0], 14), colour, over=True)
    c.line((pts[0][0], 18), (pts[-1][0], pts[-1][1] - 2), colour, over=True)


# --- the Sewers -----------------------------------------------------------------------------------
def i_drain_bow(c):
    pts = bow_frame(c, "9fb0bc", 5, "5a6670", 1.0, "c8d0d8")
    for i in (0, 4, 10, 14):
        x, y = round(pts[i][0]), round(pts[i][1])
        c.rect(x - 3, y - 2, x + 3, y + 1, "e8eef2" if i in (4, 10) else "5a6670")
    c.rect(4, 18, 9, 21, BLACK)
    _strings(c, pts, "c8d0d8")


def i_sharpened_toothbrush(c):
    c.stick((12, 20), (3, 29), 3.4, 1.0, "bfe6ee")
    c.stick((11, 21), (27, 5), 4, 4, "3f9fc0")
    c.line((12, 19), (26, 5), "a8e4f4")
    c.poly([(16, 9), (23, 2), (26, 5), (19, 12)], WHITE)
    for k in range(4):
        c.line((16 + 2 * k, 9 - 2 * k), (18 + 2 * k, 11 - 2 * k), "e0503c" if k % 2 else "8fd0e0")
    c.px(4, 28, "ffffff")


def h_sharpened_toothbrush(c):
    # Held by the brush: the filed end is the business end.
    c.rect(2, 15, 11, 17, "3f9fc0")
    c.rect(2, 12, 6, 14, WHITE)
    c.vline(4, 12, 14, "e0503c")
    c.poly([(11, 15), (18, 16), (11, 18)], "d8f4fa")
    c.hline(3, 10, 15, "a8e4f4")


def i_drainpipe_didgeridoo(c):
    c.stick((4, 28), (23, 9), 5, 7, "8a5a3a")
    c.line((5, 26), (21, 9), "c8926a")
    c.stick((20, 5), (28, 13), 4, 4, "a8714a")
    c.ell(22, 3, 29, 10, BLACK, False)
    for t, col in ((0.2, "e8d29a"), (0.45, "4aa86a"), (0.7, "e8d29a")):
        x, y = along((4, 28), (23, 9), t)
        c.stick((x - 3, y - 3), (x + 3, y + 3), 2, 2, col)


def h_drainpipe_didgeridoo(c):
    c.poly([(2, 14), (20, 12), (20, 20), (2, 18)], "8a5a3a")
    c.hline(3, 18, 14, "c8926a")
    c.rect(20, 11, 22, 21, "a8714a")
    c.vline(22, 13, 19, BLACK)
    for x, col in ((7, "e8d29a"), (12, "4aa86a"), (16, "e8d29a")):
        c.vline(x, 12, 20, col)


# --- the Cubicle Farm -------------------------------------------------------------------------------
def i_full_size_keyboard(c):
    c.stick((5, 27), (26, 6), 11, 11, "d8d4c4")
    for r in (-3, 0, 3):
        for k in range(9):
            x, y = along((6.5, 25.5), (24.5, 7.5), k / 8)
            c.stick((x + r * 0.7 - 0.5, y + r * 0.7), (x + r * 0.7 + 0.5, y + r * 0.7), 1.4, 1.4,
                    "d6403a" if (r, k) == (-3, 8) else "8f8a7a", False)
    c.curve([(4, 26), (2, 28), (3, 31), (8, 30)], 1, BLACK)


def h_full_size_keyboard(c):
    c.rect(3, 12, 25, 20, "d8d4c4")
    for y in (14, 16, 18):
        for x in range(5, 24, 2):
            c.px(x, y, "8f8a7a")
    c.px(23, 14, "d6403a")
    c.rect(1, 15, 2, 16, BLACK, False)


def i_laser_pointer(c):
    c.stick((3, 29), (15, 17), 5, 5, "3a3844")
    c.line((4, 27), (14, 17), "8a88a0")
    c.stick((14, 18), (17, 15), 6, 6, STEEL)
    c.line((18, 14), (30, 2), "ff3a3a", 2, over=True)
    c.line((18, 13), (29, 2), "ffc0b8", over=True)
    c.sparkle(29, 3, "ff8a7a")
    c.rect(8, 21, 10, 23, "d6403a")


def h_laser_pointer(c):
    c.rect(3, 14, 13, 18, "3a3844")
    c.hline(4, 12, 15, "8a88a0")
    c.rect(14, 13, 16, 19, STEEL)
    c.rect(7, 14, 8, 15, "d6403a", False)
    for x in range(17, 24):
        c.dot(x, 16, "ff4a42" if x < 22 else "ffb0a8")


def i_stress_balls(c):
    c.ell(2, 11, 18, 27, "f2c33a")
    c.ell(15, 4, 30, 19, "4aa8d8")
    for x, y in ((7, 17), (12, 17)):
        c.rect(x, y, x + 1, y + 1, BLACK, False)
    c.hline(7, 13, 22, BLACK)
    c.px(6, 21, BLACK)
    c.px(14, 21, BLACK)
    # The other one has been squeezed out of shape.
    c.line((19, 8), (21, 10), BLACK)
    c.line((26, 8), (24, 10), BLACK)
    c.curve([(19, 15), (22, 13), (26, 15)], 1, BLACK, False)


def h_stress_balls(c):
    c.ell(3, 11, 13, 21, "f2c33a")
    c.px(9, 14, BLACK)
    c.px(9, 18, BLACK)
    c.vline(11, 14, 18, BLACK)


# --- the Loading Docks ------------------------------------------------------------------------------
def i_box_cutter(c):
    c.poly([(18, 9), (27, 2), (29, 4), (22, 13)], "e6ebf2")
    c.line((20, 11), (28, 4), "ffffff")
    c.line((23, 6), (25, 8), STEEL_D)
    c.stick((5, 27), (20, 12), 7, 6, "e07b2a")
    c.line((5, 24), (17, 12), "ffc08a")
    c.stick((11, 20), (16, 15), 2, 2, BLACK)
    c.stick((4, 28), (8, 24), 7, 7, BLACK)


def h_box_cutter(c):
    c.rect(2, 14, 11, 18, "e07b2a")
    c.rect(2, 14, 4, 18, BLACK)
    c.hline(6, 9, 16, BLACK)
    c.poly([(12, 14), (17, 14), (15, 18), (12, 18)], "e6ebf2")


def i_reversing_alarm(c):
    c.rect(2, 13, 9, 22, BLACK)
    c.poly([(9, 14), (20, 6), (20, 29), (9, 21)], "e8a13a")
    for y0 in (9, 16, 23):
        c.line((13, y0 + 3), (18, y0 - 1), BLACK, 2)
    c.rect(20, 5, 22, 30, STEEL_D)
    for r, col in ((4, "ffe08a"), (8, "ffc04a")):
        c.curve([(23 + r // 2, 17 - r), (24 + r, 17), (23 + r // 2, 17 + r)], 1, col, False)
    c.ell(3, 8, 8, 13, "ff5a4a")


def h_reversing_alarm(c):
    c.rect(2, 14, 7, 18, BLACK)
    c.poly([(8, 13), (17, 9), (17, 23), (8, 19)], "e8a13a")
    c.line((11, 18), (14, 12), BLACK)
    c.line((14, 20), (17, 14), BLACK)
    c.rect(18, 8, 19, 24, STEEL_D)
    c.rect(4, 12, 6, 13, "ff5a4a", False)


def i_cargo_hooks(c):
    for ox, oy, wood in ((0, 0, "c08b52"), (14, 6, "9a6a3c")):
        c.curve([(ox + 8, oy + 8), (ox + 9, oy + 15), (ox + 14, oy + 18), (ox + 12, oy + 23), (ox + 6, oy + 23), (ox + 4, oy + 19)],
                3, STEEL)
        c.poly([(ox + 3, oy + 21), (ox + 3, oy + 16), (ox + 7, oy + 20)], "e6ebf2")
        c.stick((ox + 2, oy + 7), (ox + 14, oy + 7), 4.4, 4.4, wood)


def h_cargo_hooks(c):
    c.rect(3, 11, 6, 21, "c08b52")
    c.curve([(6, 16), (11, 16), (15, 13), (14, 9), (10, 9)], 2, STEEL)
    c.dot(9, 10, "ffffff")


# --- the Showroom -----------------------------------------------------------------------------------
def i_table_leg(c):
    c.stick((5, 28), (15, 18), 3.6, 5, "c08a52")
    c.ell(12, 12, 20, 20, "d8a46a")
    c.stick((17, 15), (24, 8), 5, 6, "c08a52")
    c.poly([(19, 7), (25, 1), (31, 7), (25, 13)], "d8a46a")
    c.stick((26, 4), (29, 1), 1.6, 1.6, STEEL)
    c.ell(2, 26, 8, 31, BLACK)
    c.line((8, 23), (13, 18), "f2d0a0")


def h_table_leg(c):
    c.rect(1, 14, 3, 18, BLACK)
    c.poly([(4, 15), (13, 14), (13, 18), (4, 17)], "c08a52")
    c.ell(12, 12, 17, 20, "d8a46a")
    c.rect(17, 13, 20, 19, "c08a52")
    c.rect(20, 12, 25, 20, "d8a46a")
    c.rect(26, 15, 27, 16, STEEL, False)


def i_standard_lamp(c):
    c.stick((4, 29), (17, 14), 2.6, 2.6, GOLD_D)
    c.ell(1, 26, 9, 31, IRON)
    c.poly([(9, 13), (18, 20), (28, 13), (22, 2), (16, 1)], "f4dfa0")
    c.line((10, 13), (18, 19), "ffffff", 2)
    c.line((19, 19), (27, 13), "e0a84a", 2)
    c.curve([(6, 28), (12, 30), (18, 27), (24, 29)], 1, BLACK)
    c.rect(25, 27, 28, 30, BLACK)


def h_standard_lamp(c):
    c.rect(2, 15, 16, 17, GOLD_D)
    c.poly([(17, 9), (24, 12), (24, 20), (17, 23)], "f4dfa0")
    c.vline(17, 10, 22, "ffffff")
    c.vline(18, 10, 22, "ffffff")
    c.rect(24, 13, 25, 19, "e0a84a", False)


def i_coat_hanger_bow(c):
    # Shoulders to the right, the hook where a quiver-hand would never want it.
    c.poly([(9, 1), (13, 1), (24, 13), (24, 19), (13, 31), (9, 31), (18, 16)], "d29a5a")
    c.line((12, 2), (23, 13), "f4d0a0")
    c.curve([(24, 16), (28, 16), (30, 13), (28, 10), (26, 11)], 2, STEEL)
    c.line((10, 2), (10, 30), "f2ead8", over=True)
    c.stick((5, 16), (22, 16), 1.6, 1.6, "d9c9a0")
    c.poly([(5, 16), (2, 13), (4, 16), (2, 19)], "4aa8a0")


# --- Hollowmere Manor -------------------------------------------------------------------------------
def i_antler_bow(c):
    pts = bow_frame(c, "c8aa78", 3, "6b4426", 0.72, "efe4c8")
    for i, dx, dy in ((2, 11, -2), (5, 9, -5), (9, 9, 5), (12, 11, 2)):
        x, y = pts[i]
        c.stick((x, y), (x + dx, y + dy), 3, 1.4, "c8aa78")
        c.line((x + dx - 1, y + dy), (x + dx, y + dy), "fff4d8", over=True)
    _strings(c, pts, "efe4c8")


def i_dinner_gong(c):
    c.ell(3, 3, 25, 25, "c98f2a")
    c.ell(7, 7, 21, 21, "e0ac42")
    c.ell(11, 11, 17, 17, "f6d67a")
    c.line((7, 3), (4, 0), "8a2a3a", 1, over=True)
    c.line((21, 3), (24, 0), "8a2a3a", 1, over=True)
    c.stick((29, 30), (22, 21), 2.4, 2.4, WOOD)
    c.ell(17, 16, 24, 23, "b32d3d")


def h_dinner_gong(c):
    c.rect(2, 15, 7, 17, WOOD_D)
    c.ell(7, 9, 21, 23, "c98f2a")
    c.ell(10, 12, 18, 20, "e0ac42")
    c.rect(13, 15, 15, 17, "f6d67a", False)


def i_hall_gauntlets(c):
    # A pair, palms out: flared cuff, plated hand, four jointed fingers and a thumb.
    for ox, oy, side in ((1, 8, 1), (15, 1, 0)):
        c.poly([(ox + 1, oy + 22), (ox + 4, oy + 14), (ox + 11, oy + 14), (ox + 14, oy + 22)], "7f8a9a")
        c.rect(ox + 3, oy + 7, ox + 12, oy + 15, "aab4c2")
        for k in range(4):
            c.rect(ox + 3 + k * 5 // 2, oy + (1 if k in (1, 2) else 2), ox + 4 + k * 5 // 2, oy + 7, "c9d1dc")
        thumb = ox + (0 if side else 13)
        c.rect(thumb, oy + 7, thumb + 1, oy + 12, "c9d1dc")
        c.hline(ox + 4, ox + 11, oy + 10, "5f6878")
        c.hline(ox + 4, ox + 11, oy + 13, "5f6878")
        c.hline(ox + 3, ox + 12, oy + 19, GOLD)


def h_hall_gauntlets(c):
    c.poly([(1, 11), (6, 13), (6, 19), (1, 21)], "7f8a9a")
    c.vline(5, 13, 19, GOLD)
    c.rect(7, 12, 13, 20, "aab4c2")
    for y in (14, 16, 18):
        c.hline(9, 13, y, "5f6878")


# --- the Ossuary -------------------------------------------------------------------------------------
def i_burial_sword(c):
    c.stick((10, 22), (28, 4), 5, 4, "8fae9c")
    c.poly([(26, 3), (31, 1), (29, 6)], "8fae9c")
    c.line((12, 20), (27, 5), "3f5f54")
    c.pts([(15, 15), (19, 13), (22, 8), (17, 19), (25, 9)], "b8583a")
    c.stick((6, 18), (14, 26), 3.4, 3.4, GOLD_D)
    c.stick((3, 29), (9, 23), 3.4, 3.4, "6a4a6a")
    c.ell(1, 26, 6, 31, GOLD_D)
    c.px(3, 28, "d6403a")


def h_burial_sword(c):
    c.rect(2, 15, 7, 17, "6a4a6a")
    c.rect(0, 14, 2, 18, GOLD_D)
    c.rect(8, 11, 9, 21, GOLD_D)
    c.poly([(10, 14), (23, 14), (26, 16), (23, 18), (10, 18)], "8fae9c")
    c.hline(11, 22, 16, "3f5f54")
    c.pts([(14, 17), (18, 15), (21, 17)], "b8583a")


def i_grandmothers_skull(c):
    c.stick((3, 30), (15, 18), 3, 3, WOOD_D)
    c.ell(9, 2, 27, 18, "ece6d2")
    c.rect(13, 15, 23, 22, "ece6d2")
    c.ell(12, 9, 17, 14, BLACK, False)
    c.ell(20, 9, 25, 14, BLACK, False)
    c.px(14, 11, "8affc0")
    c.px(22, 11, "8affc0")
    for x in (15, 18, 21):
        c.vline(x, 18, 21, "8a8068")
    # Her lace cap, with a bow.
    c.poly([(8, 7), (12, 1), (24, 1), (28, 7)], "b8a0c8")
    for x in range(9, 28, 3):
        c.dot(x, 7, "f4ecff")
    c.poly([(9, 20), (15, 23), (21, 20), (21, 26), (15, 23), (9, 26)], "8e3b6a")


def h_grandmothers_skull(c):
    c.rect(2, 15, 14, 17, WOOD_D)
    c.rect(14, 12, 18, 20, "ece6d2")
    c.ell(16, 9, 26, 22, "ece6d2")
    c.rect(20, 11, 21, 13, BLACK, False)
    c.rect(20, 18, 21, 20, BLACK, False)
    c.vline(24, 10, 21, "b8a0c8")
    c.vline(25, 11, 20, "b8a0c8")


def i_coffin_nail(c):
    c.stick((9, 23), (29, 3), 5, 1.4, "6f7682")
    c.line((11, 20), (27, 4), "c0c8d4")
    c.poly([(3, 20), (6, 17), (15, 26), (12, 29)], "4a505c")
    c.line((5, 18), (13, 27), "8d97a6")
    c.pts([(15, 18), (19, 14), (13, 21)], "a8583a")


def h_coffin_nail(c):
    c.rect(1, 12, 3, 20, "4a505c")
    c.poly([(4, 14), (10, 14), (19, 16), (10, 18), (4, 18)], "6f7682")
    c.hline(5, 14, 15, "c0c8d4")
    c.px(9, 17, "a8583a")


# --- the Kitchens ------------------------------------------------------------------------------------
def i_roasting_spit(c):
    c.stick((3, 27), (14, 18), 5, 4, WOOD_D)
    c.curve([(9, 6), (17, 8), (22, 14), (24, 22), (25, 25)], 3, IRON)
    c.line((9, 7), (8, 22), "d8d0c0", 1, over=True)
    c.line((8, 22), (24, 25), "d8d0c0", 1, over=True)
    c.stick((8, 22), (25, 6), 2, 2, STEEL_D)
    c.line((25, 6), (30, 1), "ff7a3a", 2, over=True)
    c.dot(30, 1, "ffe89a")
    c.ell(14, 10, 21, 17, "a85a32")
    c.px(16, 12, "e0a070")
    c.ell(20, 6, 25, 11, "d6403a")


def i_frying_pan_banjo(c):
    c.stick((16, 16), (28, 4), 3.4, 3.4, "5a4030")
    c.stick((26, 2), (30, 6), 3, 3, WOOD)
    c.ell(2, 11, 21, 30, "3a3f4a")
    c.ell(5, 14, 18, 27, "565c6a")
    # An egg, still cooking.
    c.ell(6, 18, 14, 25, WHITE, False)
    c.ell(8, 20, 11, 23, "f2b83a", False)
    c.line((8, 24), (28, 4), "f3e9d0")
    c.line((10, 26), (29, 6), "f3e9d0")
    for x, y in ((4, 31), (12, 31), (19, 30)):
        c.dot(x, y, "ff9a3a")
        c.dot(x, y - 1, "ff7a3a")


def h_frying_pan_banjo(c):
    c.rect(13, 15, 22, 17, "5a4030")
    c.rect(22, 14, 24, 18, WOOD)
    c.ell(2, 10, 14, 22, "3a3f4a")
    c.ell(5, 13, 11, 19, WHITE, False)
    c.rect(7, 15, 9, 17, "f2b83a", False)
    c.hline(10, 23, 16, "f3e9d0")
    c.hline(4, 11, 22, "ff7a3a")


def i_waffle_irons(c):
    for ox, oy in ((1, 11), (14, 2)):
        c.rect(ox, oy, ox + 14, oy + 13, "4a4650")
        c.rect(ox + 2, oy + 2, ox + 12, oy + 11, "e0a04a")
        for k in (4, 7, 10):
            c.vline(ox + k, oy + 2, oy + 11, "a8642a")
        for k in (4, 7, 9):
            c.hline(ox + 2, ox + 12, oy + k, "a8642a")
        c.rect(ox + 5, oy + 14, ox + 9, oy + 17, WOOD_D)
    c.dot(6, 8, "e8e8f0")
    c.dot(7, 7, "c0c0d0")
    c.dot(6, 6, "e8e8f0")


def h_waffle_irons(c):
    c.rect(1, 15, 3, 17, WOOD_D)
    c.rect(4, 11, 13, 21, "4a4650")
    c.rect(6, 12, 12, 20, "e0a04a", False)
    for y in (14, 16, 18):
        c.hline(6, 12, y, "a8642a")
    c.vline(9, 12, 20, "a8642a")


# --- the Grounds -------------------------------------------------------------------------------------
def i_croquet_mallet(c):
    c.stick((3, 30), (19, 12), 2.8, 2.8, WOOD_L)
    c.stick((12, 4), (28, 18), 8, 8, "b8763a")
    c.stick((14, 6), (16, 7.8), 8, 8, "d6403a", False)
    c.stick((24, 14.5), (26, 16.2), 8, 8, "d6403a", False)
    c.line((15, 3), (29, 15), "f0c080")
    c.ell(22, 22, 30, 30, "4a86c8")
    c.px(24, 24, "ffffff")


def h_croquet_mallet(c):
    c.rect(2, 15, 18, 17, WOOD_L)
    c.rect(18, 8, 24, 24, "b8763a")
    c.rect(18, 10, 24, 11, "d6403a", False)
    c.rect(18, 21, 24, 22, "d6403a", False)
    c.vline(18, 9, 23, "f0c080")


def i_garden_sprayer(c):
    c.stick((4, 28), (19, 13), 7, 7, "d0a84a")
    c.line((4, 25), (17, 12), "fbe6a0")
    c.stick((2, 25), (7, 30), 3, 3, WOOD_D)
    c.stick((19, 13), (23, 9), 3, 3, GOLD_D)
    c.stick((21, 7), (25, 11), 3, 3, GOLD_D)
    c.ell(14, 19, 22, 27, "4f8f5a")
    for x, y in ((27, 6), (29, 3), (25, 3), (30, 7), (28, 9), (31, 1), (27, 1)):
        c.dot(x, y, "a8f0c0")


def h_garden_sprayer(c):
    c.rect(1, 13, 2, 19, WOOD_D)
    c.rect(3, 13, 15, 19, "d0a84a")
    c.hline(4, 14, 14, "fbe6a0")
    c.rect(9, 19, 13, 23, "4f8f5a")
    c.rect(16, 15, 19, 17, GOLD_D)
    c.rect(20, 13, 21, 19, GOLD_D)
    for x, y in ((23, 13), (24, 16), (23, 19)):
        c.dot(x, y, "a8f0c0")


def i_secateurs(c):
    c.curve([(5, 29), (6, 21), (14, 16)], 4, "3f8f5a")
    c.curve([(13, 30), (18, 25), (17, 17)], 4, "d6403a")
    c.poly([(13, 17), (17, 6), (25, 1), (23, 11), (18, 18)], STEEL)
    c.poly([(17, 19), (25, 16), (29, 9), (30, 15), (24, 21)], STEEL_D)
    c.line((16, 13), (23, 3), "ffffff")
    c.ell(13, 14, 19, 20, IRON)
    c.px(15, 16, "ffffff")


def h_secateurs(c):
    c.curve([(2, 13), (6, 13), (9, 16)], 2, "3f8f5a")
    c.curve([(2, 19), (6, 19), (9, 16)], 2, "d6403a")
    c.ell(8, 14, 11, 18, IRON)
    c.poly([(11, 15), (14, 11), (19, 11), (16, 15)], STEEL)
    c.poly([(11, 17), (17, 17), (19, 14), (18, 19), (12, 19)], STEEL_D)


# --- the Archive ---------------------------------------------------------------------------------------
def i_guillotine_arm(c):
    c.stick((3, 29), (10, 22), 5, 5, BLACK)
    c.poly([(8, 20), (25, 3), (30, 2), (30, 8), (13, 25)], "8a9ab0")
    c.line((13, 24), (30, 7), "ffffff")
    c.line((9, 19), (25, 3), "4f5f74", 2)
    c.ell(25, 2, 29, 6, BLACK, False)
    c.poly([(18, 24), (24, 18), (29, 22), (23, 29)], "f3ead0")
    c.line((21, 24), (25, 20), "b8a888")
    c.line((23, 26), (27, 22), "b8a888")


def h_guillotine_arm(c):
    c.rect(1, 14, 7, 18, BLACK)
    c.poly([(8, 13), (26, 13), (26, 16), (22, 19), (8, 19)], "8a9ab0")
    c.hline(9, 25, 13, "4f5f74")
    c.hline(9, 21, 19, "ffffff")
    c.rect(23, 14, 24, 15, BLACK, False)


def i_red_tape_bow(c):
    pts = bow_frame(c, "d84e4e", 4, "f3ead0", 1.0, "ff9a94")
    for i in (1, 3, 5, 9, 11, 13):
        x, y = pts[i]
        c.line((x - 3, y - 2), (x + 3, y + 1), "ffb4ae")
    c.curve([(pts[-1][0], pts[-1][1]), (14, 27), (19, 30), (25, 27)], 2, "d84e4e")
    c.ell(9, 0, 14, 5, "8e2a34")
    _strings(c, pts, "ff9a94")


def i_concertina_file(c):
    c.poly([(2, 10), (8, 7), (11, 27), (5, 30)], "2f5672")
    c.poly([(23, 5), (29, 2), (31, 22), (26, 25)], "2f5672")
    for k in range(6):
        x = 9 + k * 2.6
        c.poly([(x, 9 - k * 0.7), (x + 2.4, 6 - k * 0.7), (x + 4.4, 25 - k * 0.7), (x + 2, 28 - k * 0.7)],
               "e8cfa0" if k % 2 else "c8a870")
    for k, col in enumerate(("d6403a", "f2cf4a", "4aa86a", "4a86c8")):
        c.rect(11 + k * 3, 3 - k // 2, 13 + k * 3, 6 - k // 2, col)
    c.ell(5, 16, 8, 19, GOLD)
    c.ell(26, 12, 29, 15, GOLD)


def h_concertina_file(c):
    c.rect(2, 11, 5, 21, "2f5672")
    for k in range(6):
        c.rect(6 + k * 2, 12 - k % 2, 7 + k * 2, 20 + k % 2, "e8cfa0" if k % 2 else "c8a870")
    c.rect(18, 10, 21, 22, "2f5672")
    for x, col in ((8, "d6403a"), (12, "f2cf4a"), (16, "4aa86a")):
        c.rect(x, 9, x + 1, 10, col, False)


# --- the Condemned Wing --------------------------------------------------------------------------------
def i_live_cable(c):
    c.stick((3, 30), (15, 18), 4, 4, WOOD)
    c.curve([(7, 30), (13, 26), (9, 20), (16, 17), (13, 11), (20, 9)], 3, BLACK)
    for x, y, col in ((24, 9, "e07b2a"), (24, 6, "e07b2a"), (21, 4, "e07b2a")):
        c.line((20, 9), (x, y), col, 1, over=True)
    c.line((22, 7), (27, 7), "f2ec5a", 2, over=True)
    c.line((27, 7), (25, 3), "f2ec5a", 2, over=True)
    c.line((25, 3), (31, 1), "f2ec5a", 2, over=True)
    c.line((23, 11), (27, 14), "f2ec5a", over=True)
    c.line((27, 14), (30, 12), "f2ec5a", over=True)
    c.dot(25, 5, "ffffff")
    c.dot(28, 2, "ffffff")


def h_live_cable(c):
    c.rect(2, 15, 14, 17, WOOD)
    for x in (4, 7, 10, 13):
        c.vline(x, 15, 17, BLACK)
    c.curve([(13, 16), (16, 13), (19, 15)], 2, BLACK)
    for x, y in ((20, 14), (21, 13), (20, 16), (21, 17)):
        c.dot(x, y, "e07b2a")
    for x, y in ((22, 12), (23, 13), (24, 11), (25, 12), (22, 18), (23, 17), (24, 19)):
        c.dot(x, y, "f2ec5a")
    c.dot(24, 12, "ffffff")


def i_putty_knife(c):
    c.stick((3, 29), (13, 19), 5, 5, "c23a3a")
    c.line((3, 27), (11, 19), "ff9a8a")
    c.stick((12, 20), (15, 17), 4, 4, STEEL_D)
    c.poly([(13, 15), (22, 2), (30, 10), (17, 19)], STEEL)
    c.poly([(20, 4), (22, 1), (31, 10), (28, 13), (25, 10), (23, 12), (21, 8)], "e8dfc8")
    c.ell(24, 13, 28, 18, "e8dfc8")
    c.px(5, 27, BLACK)


def h_putty_knife(c):
    c.rect(2, 15, 8, 17, "c23a3a")
    c.poly([(9, 15), (16, 11), (16, 21), (9, 17)], STEEL)
    c.rect(16, 11, 18, 21, "e8dfc8")
    c.dot(18, 22, "e8dfc8")
    c.dot(18, 23, "e8dfc8")


def i_half_bricks(c):
    c.poly([(2, 14), (13, 14), (16, 17), (13, 20), (17, 23), (14, 27), (2, 27)], "b5563a")
    c.poly([(30, 4), (19, 4), (16, 7), (20, 10), (15, 13), (18, 17), (30, 17)], "c8674a")
    c.hline(3, 12, 25, "d8cbb8")
    c.hline(19, 29, 15, "d8cbb8")
    for x, y in ((5, 17), (9, 21), (23, 8), (27, 12), (21, 13), (6, 23)):
        c.px(x, y, "7a3424")
    for x, y in ((17, 20), (19, 25), (13, 9), (12, 5)):
        c.dot(x, y, "c8674a")


def h_half_bricks(c):
    c.poly([(3, 11), (12, 11), (13, 14), (11, 16), (13, 19), (12, 21), (3, 21)], "b5563a")
    c.vline(4, 12, 20, "d8cbb8")
    c.pts([(7, 14), (9, 18), (6, 19)], "7a3424")


# --- Wychwood ------------------------------------------------------------------------------------------
def i_blackthorn_spike(c):
    c.poly([(3, 26), (8, 31), (20, 17), (31, 1), (15, 12)], "4f4a62")
    c.line((9, 22), (28, 4), "a8a0c8")
    c.stick((12, 14), (7, 9), 3, 1, "4f4a62")
    c.stick((20, 18), (26, 20), 3, 1, "4f4a62")
    for k in (0, 3, 6):
        c.line((5 + k, 23 - k), (10 + k, 28 - k), "8a6a4a", 2)
    c.pts([(29, 3), (28, 4), (27, 6), (26, 6)], "e0405a")
    c.ell(22, 24, 27, 29, "4a5aa8")
    c.px(24, 25, "c0d0ff")


def h_blackthorn_spike(c):
    c.rect(2, 14, 7, 18, "8a6a4a")
    c.vline(4, 14, 18, "5a4030")
    c.poly([(8, 13), (18, 16), (8, 18)], "4f4a62")
    c.hline(9, 14, 15, "a8a0c8")
    c.dot(11, 12, "4f4a62")
    c.dot(10, 11, "4f4a62")
    c.dot(18, 16, "e0405a")
    c.dot(17, 16, "e0405a")


def i_fairy_harp(c):
    c.curve([(6, 28), (5, 14), (9, 5), (16, 4), (22, 8), (28, 5)], 4, "7a5a34")
    c.stick((6, 28), (27, 7), 4.4, 3, "8f6c40")
    for k in range(5):
        x, y = along((9, 24), (23, 10), k / 4)
        c.line((x, y), (8 + k * 3.4, 8 - (1 if k in (1, 2) else -1)), "f4f0c8", over=True)
    for x, y, col in ((5, 19, "6fae3c"), (9, 3, "6fae3c"), (25, 3, "6fae3c")):
        c.ell(x - 2, y - 1, x + 2, y + 2, col)
    for x, y in ((15, 27), (22, 25), (28, 28)):
        c.rect(x - 1, y, x, y + 3, "f0e6cf")
        c.fill(lambda d, x=x, y=y: d.pieslice([x - 4, y - 4, x + 3, y + 4], 180, 360, fill=255), "d6403a")


def h_fairy_harp(c):
    c.poly([(2, 15), (18, 19), (20, 22), (2, 18)], "8f6c40")
    c.curve([(3, 16), (5, 9), (11, 9), (15, 11), (20, 8)], 2, "7a5a34")
    c.curve([(20, 9), (20, 20)], 2, "7a5a34")
    for x in (8, 11, 14, 17):
        c.line((x, 11), (x, 16 + (x - 8) // 4), "f4f0c8", over=True)
    c.rect(4, 8, 6, 9, "6fae3c")
    c.rect(19, 6, 22, 8, "d6403a")


def i_badger_mitts(c):
    for ox, oy in ((1, 10), (15, 2)):
        c.poly([(ox + 2, oy + 19), (ox + 1, oy + 8), (ox + 5, oy + 3), (ox + 11, oy + 3), (ox + 15, oy + 8), (ox + 13, oy + 19)],
               "4a4a54")
        c.poly([(ox + 6, oy + 3), (ox + 10, oy + 3), (ox + 9, oy + 15), (ox + 7, oy + 15)], WHITE)
        c.rect(ox + 2, oy + 16, ox + 13, oy + 19, "8a8a94")
        for k in (2, 6, 10, 14):
            c.line((ox + k, oy + 3), (ox + k + 1, oy - 1), "f4ecd8", 1, over=True)


def h_badger_mitts(c):
    c.rect(2, 12, 5, 20, "8a8a94")
    c.poly([(5, 11), (11, 12), (12, 16), (11, 20), (5, 21)], "4a4a54")
    c.rect(5, 15, 11, 17, WHITE, False)
    for y in (12, 15, 17, 20):
        c.dot(13, y, "f4ecd8")
        c.dot(14, y, "f4ecd8")


# --- Lowfield ------------------------------------------------------------------------------------------
def i_pitchfork(c):
    c.stick((3, 30), (18, 14), 3, 3, WOOD_L)
    c.curve([(11, 9), (14, 16), (17, 15), (18, 18), (24, 20)], 3, IRON)
    for x0, y0, x1, y1 in ((11, 9, 19, 1), (17, 14, 27, 4), (23, 19, 31, 11)):
        c.line((x0, y0), (x1, y1), STEEL_D, 2, over=True)
        c.line((x0 + 1, y0 - 1), (x1, y1), "f0f4f8", 1, over=True)
    for x, y in ((21, 9), (23, 11), (20, 6), (14, 11)):
        c.line((x, y), (x + 4, y + 1), "f2cf5a", over=True)


def h_pitchfork(c):
    c.rect(1, 15, 16, 17, WOOD_L)
    c.rect(16, 10, 18, 22, IRON)
    for y in (10, 16, 22):
        c.hline(18, 18, y, IRON)
        for x in range(19, 28):
            c.dot(x, y, STEEL if x < 26 else "ffffff")
            if x < 25:
                c.dot(x, y - 1 if y > 16 else y + 1, STEEL_D)
    c.dot(21, 13, "f2cf5a")
    c.dot(22, 13, "f2cf5a")


def i_weathervane(c):
    c.stick((3, 30), (14, 18), 3, 3, IRON)
    c.stick((7, 15), (23, 21), 2, 2, IRON)
    c.poly([(22, 18), (28, 23), (20, 24)], GOLD)
    c.ell(5, 12, 9, 16, GOLD)
    # The cockerel.
    c.poly([(12, 8), (17, 12), (21, 11), (24, 5), (27, 6), (26, 13), (21, 18), (15, 17), (11, 13)], "4a4f5a")
    c.poly([(12, 8), (8, 5), (7, 10), (11, 14)], "4a4f5a")
    c.ell(22, 2, 28, 8, "4a4f5a")
    c.poly([(22, 3), (23, 0), (25, 2), (27, 0), (28, 3)], "d6403a")
    c.poly([(28, 4), (31, 6), (28, 7)], GOLD)
    c.px(26, 4, "ffffff")
    c.line((14, 11), (20, 14), "9aa2b0")


def h_weathervane(c):
    c.rect(2, 15, 17, 17, IRON)
    c.rect(14, 10, 15, 22, GOLD_D)
    c.poly([(17, 12), (21, 14), (25, 11), (27, 13), (25, 18), (21, 21), (17, 20)], "4a4f5a")
    c.rect(26, 10, 28, 12, "d6403a", False)
    c.dot(28, 13, GOLD)
    c.dot(29, 13, GOLD)
    c.px(25, 13, "ffffff")


def i_barbed_wire_bow(c):
    pts = bow_frame(c, "9a744c", 5, "5a4030", 1.0, "b4bcc6")
    for i in (2, 5, 9, 12):
        x, y = round(pts[i][0]), round(pts[i][1])
        c.line((x - 3, y - 2), (x + 3, y + 1), "dfe5ec")
        c.line((x + 3, y - 3), (x + 5, y - 4), "dfe5ec", over=True)
        c.line((x + 3, y + 3), (x + 5, y + 4), "dfe5ec", over=True)
    _strings(c, pts, "b4bcc6")


# --- Ashgate ----------------------------------------------------------------------------------------
def i_paviours_rammer(c):
    c.stick((16, 2), (16, 18), 3, 3, WOOD_L)
    c.stick((9, 4), (23, 4), 3, 3, WOOD)
    c.poly([(10, 15), (22, 15), (24, 27), (8, 27)], WOOD)
    c.rect(7, 26, 25, 30, IRON)
    c.rect(9, 18, 23, 20, STEEL_D)
    c.line((12, 16), (11, 25), WOOD_L)
    c.hline(8, 24, 27, "c8ced8")


def h_paviours_rammer(c):
    c.rect(3, 15, 16, 17, WOOD_L)
    c.rect(3, 11, 5, 21, WOOD)
    c.poly([(15, 12), (24, 10), (24, 22), (15, 20)], WOOD)
    c.rect(18, 11, 19, 21, STEEL_D)
    c.rect(25, 9, 28, 23, IRON)
    c.vline(28, 10, 22, "c8ced8")


def i_lamplighters_pole(c):
    c.stick((3, 30), (20, 12), 2.6, 2.6, WOOD_D)
    c.line((4, 29), (19, 13), WOOD_L)
    c.curve([(19, 13), (25, 13), (27, 9)], 2, GOLD_D)
    c.stick((20, 12), (23, 8), 3, 3, GOLD)
    c.poly([(22, 9), (20, 5), (24, 0), (28, 5), (26, 9)], "ff9a2c")
    c.poly([(23, 8), (22, 5), (24, 2), (26, 5), (25, 8)], "fff0b0", False)
    for x, y in ((15, 4), (30, 13), (17, 8)):
        c.dot(x, y, "ffcf6a")


def h_lamplighters_pole(c):
    c.rect(1, 15, 19, 17, WOOD_D)
    c.hline(3, 18, 15, WOOD_L)
    c.rect(19, 14, 21, 18, GOLD)
    c.curve([(20, 19), (23, 21), (26, 20)], 1, GOLD_D)
    c.poly([(22, 13), (26, 12), (30, 16), (26, 20), (22, 19)], "ff9a2c")
    c.poly([(22, 15), (25, 14), (28, 16), (25, 18), (22, 17)], "fff0b0", False)


def i_door_knockers(c):
    for ox, oy in ((9, 9), (22, 18)):
        c.ell(ox - 7, oy - 7, ox + 7, oy + 7, GOLD_D)
        c.ell(ox - 5, oy - 6, ox + 5, oy + 3, GOLD)                                   # a lion, and he knows
        c.px(ox - 2, oy - 2, BLACK)
        c.px(ox + 2, oy - 2, BLACK)
        c.hline(ox - 1, ox + 1, oy + 1, BLACK)
        c.curve(arc_pts(ox, oy + 3, 6, 7, 0, 180, 9), 2, GOLD)
        c.ell(ox - 2, oy + 8, ox + 2, oy + 12, "ffe48a")


def h_door_knockers(c):
    c.ell(3, 11, 12, 21, GOLD_D)
    c.ell(4, 12, 10, 19, GOLD)
    c.px(8, 14, BLACK)
    c.px(8, 17, BLACK)
    c.curve([(9, 11), (15, 13), (15, 19), (9, 21)], 2, GOLD)
    c.rect(15, 15, 17, 17, "ffe48a", False)


def i_street_organ(c):
    c.rect(4, 9, 25, 25, "8a2f3a")
    c.rect(4, 7, 25, 9, GOLD)
    c.rect(4, 24, 25, 26, GOLD_D)
    for k, h in enumerate((6, 8, 10, 8, 6)):
        c.rect(7 + k * 3, 22 - h, 8 + k * 3, 21, "ffe48a")
        c.px(7 + k * 3, 21 - h + 2, BLACK)
    c.stick((26, 17), (30, 17), 2, 2, IRON)
    c.stick((30, 17), (30, 11), 2, 2, IRON)
    c.ell(28, 8, 31, 12, WOOD_L)
    c.ell(6, 26, 11, 31, WOOD_D)
    c.ell(18, 26, 23, 31, WOOD_D)
    c.curve([(5, 8), (12, 2), (19, 2), (25, 8)], 2, LEATH)


def h_street_organ(c):
    c.rect(2, 15, 6, 17, LEATH)
    c.rect(6, 9, 21, 22, "8a2f3a")
    c.vline(6, 9, 22, GOLD_D)
    c.vline(21, 9, 22, GOLD)
    for k, h in enumerate((3, 5, 6, 5, 3)):
        c.rect(10, 10 + k * 2, 10 + h, 10 + k * 2, "ffe48a", False)
    c.rect(22, 15, 24, 16, IRON)
    c.rect(24, 12, 25, 16, IRON)
    c.dot(24, 11, WOOD_L)


def i_umbrella_bow(c):
    pts = bow_frame(c, "2f3550", 4, "1c2036", 1.05, "c8ced8")
    for i in range(1, 14, 3):                                                          # the ribs, and what's left of the silk
        x, y = pts[i]
        c.line((x, y), (x + 6, y + (i - 7) * 0.7), "c8ced8", over=True)
        if i < 11:
            nx, ny = pts[i + 3]
            c.poly([(x, y), (x + 5, y + (i - 7) * 0.7), (nx + 3, ny + (i - 4) * 0.6), (nx, ny)], "46527c")
    c.curve([(4, 18), (2, 22), (5, 25), (8, 23)], 2, WOOD_L)
    _strings(c, pts, "c8ced8")


def i_hatpin(c):
    c.stick((5, 28), (23, 9), 1.6, 1.6, STEEL)
    c.line((6, 27), (22, 10), "ffffff")
    c.ell(18, 1, 30, 13, "8a4a9a")
    c.ell(21, 3, 26, 8, "c88ad8")
    c.px(22, 4, "ffffff")
    c.curve(arc_pts(24, 7, 7, 7, 40, 160, 7), 1, GOLD)
    c.poly([(16, 9), (12, 3), (18, 4)], "3a6a8a")                                       # a small feather
    c.line((13, 4), (17, 9), "8ac0d8")


def h_hatpin(c):
    c.ell(0, 12, 8, 20, "8a4a9a")
    c.ell(2, 13, 5, 16, "c88ad8")
    c.rect(8, 15, 10, 17, GOLD)
    c.rect(11, 15, 24, 16, STEEL)
    c.hline(12, 26, 15, "ffffff")
    c.dot(25, 15, "ffffff")
    c.dot(26, 15, "ffffff")
