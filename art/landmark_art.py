"""Landmarks: buildings too big for the 48x64 prop sheet, one file each (entities/props/landmark.gd draws them).

    python3 art/landmark_art.py

Output: clock_tower.png (Ashgate's town clock, 112x208, foot at (56, 192)) and game/assets/sprites/windmill.png, a 96x128 frame with the foot of the tower at (48, 112). The sails turn, so
the game draws them itself round the hub at (48, 34).
"""
import os

from PIL import Image

import make_slice as ms
from biome_art import A, LO, h32, scale

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sprites", "windmill.png")
W, H, CX, FOOT = 96, 128, 48, 112


def windmill():
    """A tarred cap on a whitewashed brick tower, tapering, lit from the upper left."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    for y in range(40, FOOT + 9):
        t = (y - 40) / (FOOT - 40)
        half = 14 + 14 * min(t, 1.0)
        for x in range(W):
            d = (x + 0.5 - CX) / half
            if abs(d) >= 1.0 or y > FOOT + 8 * (1 - d * d) ** 0.5:
                continue
            course, off = y // 4, (y // 4 % 2) * 4
            c = LO["lime"] if d < 0.25 else LO["lime_lo"]
            if d > 0.65:
                c = scale(LO["lime_lo"], 0.78)
            if h32(course, (x + off) // 8, 5) % 7 == 0:                      # the wash has come off here and there
                c = LO["stone_lo"] if y % 4 == 0 or (x + off) % 8 == 0 else scale((168, 104, 78), 1.0 if d < 0.25 else 0.8)
            elif y % 4 == 0:
                c = scale(c, 0.94)
            px[x, y] = A(c)
    def rect(x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = A(c)
    rect(35, 88, 47, 114, LO["wood_lo"])                                     # the door
    rect(37, 90, 46, 114, LO["wood"])
    rect(41, 90, 41, 114, LO["wood_lo"])
    rect(44, 102, 45, 103, LO["wheat_hi"])
    for x, y in ((44, 68), (56, 80)):                                        # windows
        rect(x, y, x + 6, y + 8, LO["wood_lo"])
        rect(x + 1, y + 1, x + 5, y + 7, LO["pit_soil"])
        rect(x + 1, y + 1, x + 2, y + 3, LO["wheat_hi"])
    for y in range(18, 44):                                                  # the cap, a boat upside down
        half = 19 * (1 - ((y - 44) / 27) ** 2) ** 0.5
        for x in range(W):
            d = (x + 0.5 - CX) / half
            if abs(d) < 1:
                c = LO["iron_hi"] if d < -0.35 and y % 3 else LO["iron"]
                px[x, y] = A(scale(c, 0.72) if d > 0.45 or y % 5 == 0 else c)
    rect(30, 43, 66, 45, LO["wood_lo"])
    return ms.outline(img)


CLOCK_OUT = os.path.join(os.path.dirname(OUT), "clock_tower.png")
CW, CH, CFOOT, CC = 112, 208, 192, 56


def clock_tower():
    """Ashgate's town clock, four floors of brick and stone with a lamp behind its dials: the thing you steer home by."""
    img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    px = img.load()
    stone, stone_hi, stone_lo = (158, 152, 146), (196, 190, 178), (106, 102, 104)
    brick, brick_hi, brick_lo, mortar = (140, 74, 58), (162, 92, 70), (116, 60, 50), (84, 46, 42)
    lit, lit_hi, ink, gold, slate = (255, 206, 118), (255, 240, 190), (40, 36, 48), (232, 188, 84), (78, 86, 110)

    def face(half, z0, z1, paint):
        """Both near sides of a square tower `half` px wide each, from z0 to z1 above the ground."""
        for x in range(CC - half, CC + half):
            left = x < CC
            u = x - (CC - half) if left else x - CC
            edge = CFOOT - (abs(x + 0.5 - CC) / 2)
            for z in range(z0, z1):
                c = paint(u, z, half)
                y = int(edge - z)
                if c is not None and 0 <= y < CH:
                    px[x, y] = A(c if left else scale(c, 0.72))

    def bricks(u, z, half):
        if u < 3 or u >= half - 3:                                                  # quoins
            return stone_lo if z % 6 == 0 else stone_hi if (z // 6) % 2 else stone
        row = z // 3
        if z % 3 == 0 or (u + row % 2 * 3) % 6 == 0:
            return mortar
        return (brick, brick, brick_hi, brick_lo)[h32((u + row % 2 * 3) // 6, row, 9) % 4]

    def base(u, z, half):
        m = abs(u + 0.5 - half / 2)
        side = min(abs(u + 0.5 - half * 0.17), abs(u + 0.5 - half * 0.83))
        if side < 4 and 9 <= z < 22:                                                # a window either side of the door
            return stone_hi if side > 3 or z in (9, 21) else stone if side < 0.6 else lit_hi if z > 16 else lit
        if m < 7 and z < 20 or m < 7 and (m ** 2 + (z - 19) ** 2) < 49:
            if m > 5.5 or z > 24:
                return stone_hi
            return ink if m < 0.6 else (74, 52, 40) if u % 3 else (54, 38, 32)
        return stone_lo if z % 8 == 0 or (u + z // 8 % 2 * 6) % 12 == 0 else stone

    def shaft(u, z, half):
        m = abs(u + 0.5 - half / 2)
        for foot in (44, 68):
            if m < 4.5 and foot <= z < foot + 15:
                if m > 3.4 or z in (foot, foot + 14):
                    return stone_hi
                return stone if m < 0.6 or z == foot + 7 else lit_hi if z > foot + 9 else lit
        return bricks(u, z, half)

    def dial(u, z, half):
        a, b = u + 0.5 - half / 2, z - 109.5
        r = (a * a + b * b) ** 0.5
        if r < 12.4:
            if r > 11:
                return gold
            if r > 9.6:
                return ink
            if r > 7.4 and min(abs(a), abs(b)) < 0.9:
                return ink
            if abs(a) < 0.9 and 0 <= b < 7.5 or abs(b - a * 0.5) < 0.9 and 0 <= a < 5:    # ten past twelve
                return ink
            return lit_hi if r < 6 else lit
        return stone_lo if (z - 96) % 9 == 0 else stone

    def belfry(u, z, half):
        m = (u % 9) - 4
        if 130 <= z < 143 and 1 <= u < half - 1 and abs(m) < 3 and not (z > 140 and abs(m) > 1):
            return (30, 28, 42) if z < 138 or abs(m) else gold
        return stone_hi if z % 6 else stone

    face(48, 0, 4, lambda u, z, h: stone_lo if z < 3 else stone_hi)
    face(46, 4, 27, base)
    face(48, 27, 30, lambda u, z, h: stone_hi if z == 29 else stone)
    for k in range(20):                                                             # the skirt roof, up to the shaft
        face(47 - k, 30 + k // 2, 31 + k // 2, lambda u, z, h, k=k: scale(slate, 0.65 if k % 4 == 0 else 1.0))
    face(27, 40, 92, shaft)
    face(30, 92, 96, lambda u, z, h: stone_hi if z == 95 else stone_lo if u % 4 == 0 else stone)
    face(28, 96, 124, dial)
    face(31, 124, 128, lambda u, z, h: stone_hi if z == 127 else stone_lo if u % 4 == 0 else stone)
    face(25, 128, 146, belfry)
    face(28, 146, 149, lambda u, z, h: stone_hi)
    for z in range(149, 180):                                                       # the spire
        half = int(28 * (1 - (z - 149) / 31.0) ** 1.15)
        for x in range(CC - half, CC + half):
            y = int(CFOOT - abs(x + 0.5 - CC) / 2 - z)
            if 0 <= y:
                c = scale(slate, 0.62 if z % 4 == 0 else 1.12 if h32(x // 4, z // 4, 3) % 5 == 0 else 1.0)
                px[x, y] = A(c if x < CC else scale(c, 0.68))
    for y in range(1, 9):
        px[CC, y] = A(gold)
        px[CC - 1, y] = A(scale(gold, 0.7))
    for x in range(CC - 3, CC + 3):
        px[x, 4] = A(gold)
    return ms.outline(img)


def build():
    windmill().save(OUT)
    clock_tower().save(CLOCK_OUT)


if __name__ == "__main__":
    build()
