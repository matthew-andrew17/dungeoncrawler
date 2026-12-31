"""Trees for the outdoor maps (entities/props/map_trees.gd): too tall for the 48x64 prop sheet, so they have their own.

    python3 art/tree_art.py [preview.png]

Output: game/assets/sprites/trees.png, one 72x96 frame per entry of TREES, side by side, the foot of the trunk at
(36, 86). CampaignMap.TREE_KINDS lists the same names in the same order; test_campaign_map checks the width.
"""
import math
import os
import random
import sys

from PIL import Image

import make_slice as ms
from biome_art import A, AG, GR, LO, WW, h32, scale

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sprites", "trees.png")
W, H, CX, FOOT = 72, 96, 36, 86


def leaves(base, hi, lo, dk, berry=None):
    return {"base": base, "hi": hi, "lo": lo, "dk": dk, "berry": berry}


OAK = leaves(WW["leaf_hi"], (74, 104, 52), WW["leaf"], WW["leaf_lo"])
OAK_AU = leaves((106, 78, 34), (146, 106, 44), (78, 56, 28), (48, 36, 22))
PINE = leaves((34, 58, 44), (50, 80, 56), (24, 42, 34), (14, 26, 22))
FIELD = leaves(LO["hedge"], (112, 152, 66), LO["hedge_lo"], LO["hedge_dk"])
APPLE = leaves((78, 122, 50), (122, 162, 74), LO["hedge"], LO["hedge_lo"], LO["red_hi"])
LIME = leaves(GR["leaf_hi"], (68, 108, 62), GR["leaf"], GR["leaf_lo"])
YEW = leaves((28, 60, 44), (44, 84, 58), (20, 42, 32), (12, 26, 20))


def trunk(px, top, half, bark, hi, lo, lean=0.0, flare=3):
    for y in range(top, FOOT + 3):
        t = (y - top) / max(1, FOOT - top)
        w = half + (flare * max(0.0, t - 0.75) * 4)
        c = CX + lean * (1 - t)
        for x in range(int(c - w), int(c + w) + 1):
            if y > FOOT and abs(x - c) > w * (1 - (y - FOOT) / 4):
                continue
            d = (x - c) / max(w, 1)
            col = hi if d < -0.35 else (lo if d > 0.4 else bark)
            if h32(x, y // 3, 9) % 5 == 0:
                col = lo
            px[x, y] = A(col)


def crown(px, balls, pal, seed):
    """A canopy of overlapping balls, each lit from the upper left; the leaf clumps break the edges up."""
    for i, (bx, by, r) in enumerate(balls):
        for y in range(int(by - r) - 1, int(by + r) + 2):
            for x in range(int(bx - r) - 1, int(bx + r) + 2):
                if not (0 <= x < W and 0 <= y < H):
                    continue
                dx, dy = (x + 0.5 - bx) / r, (y + 0.5 - by) / (r * 0.86)
                n = (h32(x // 2, y // 2, seed + i) % 100) / 100.0
                if dx * dx + dy * dy > 0.82 + n * 0.3:
                    continue
                light = -dx * 0.55 - dy * 0.85 + (n - 0.5) * 0.55
                c = pal["hi"] if light > 0.55 else pal["base"] if light > 0.0 else pal["lo"] if light > -0.55 else pal["dk"]
                if pal["berry"] and h32(x // 3, y // 3, seed + 77) % 17 == 0 and light > -0.4:
                    c = pal["berry"]
                px[x, y] = A(c)


def new():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return img, img.load()


def broadleaf(pal, bark, seed, spread=15, top=24, low=48, half=3.4, count=9):
    img, px = new()
    trunk(px, low - 6, half, *bark)
    rng = random.Random(seed)
    balls = []
    for i in range(count):
        a = i / count
        y = low - (low - top) * a
        reach = spread * (1 - abs(a - 0.35) * 1.05)
        balls.append((CX + rng.uniform(-reach, reach), y + rng.uniform(-2, 2), rng.uniform(10, 13.5)))
    balls.sort(key=lambda b: -b[1])
    crown(px, balls, pal, seed)
    return ms.outline(img)


def conifer(pal, bark, seed, width=17, top=6, tiers=6):
    img, px = new()
    trunk(px, 60, 2.6, *bark)
    for t in range(tiers):
        k = (tiers - 1 - t) / (tiers - 1)                                     # lowest skirt first
        y0 = top + (70 - top) * k * 0.86
        w = 5 + width * k
        for y in range(int(y0), int(y0) + 19):
            f = (y - y0) / 18
            half = w * f + 1
            for x in range(int(CX - half), int(CX + half) + 1):
                n = h32(x // 2, y // 2, seed + t) % 100
                if f > 0.8 and n < (f - 0.8) * 320:
                    continue
                d = (x - CX) / max(half, 1)
                light = 0.5 - f * 0.7 - d * 0.6 + (n - 50) / 160
                px[x, y] = A(pal["hi"] if light > 0.45 else pal["base"] if light > 0 else pal["lo"] if light > -0.4 else pal["dk"])
    return ms.outline(img)


def column(pal, bark, seed, half=8, top=10, low=74, point=0.5):
    """A clipped cypress or a poplar: one tall flame of leaves."""
    img, px = new()
    trunk(px, low - 4, 2.2, *bark)
    for y in range(top, low):
        t = (y - top) / (low - top)
        w = half * min(1.0, (t * 2.2) ** point) * (1.0 if t < 0.85 else 1 - (t - 0.85) * 2.4)
        for x in range(int(CX - w - 1), int(CX + w + 2)):
            n = h32(x // 2, y // 2, seed) % 100
            d = (x + 0.5 - CX) / max(w, 1)
            if abs(d) > 0.9 + n / 500:
                continue
            light = -d * 0.8 + (n - 50) / 110
            px[x, y] = A(pal["hi"] if light > 0.5 else pal["base"] if light > 0 else pal["lo"] if light > -0.5 else pal["dk"])
    return ms.outline(img)


def dead(bark, seed):
    img, px = new()
    trunk(px, 40, 3.2, *bark, lean=2)
    rng = random.Random(seed)

    def limb(x, y, dx, dy, n, w):
        for i in range(n):
            for k in range(w):
                if 0 <= int(x) + k < W and 0 <= int(y) < H:
                    px[int(x) + k, int(y)] = A(bark[1] if k == 0 else bark[0])
            x += dx + rng.uniform(-0.3, 0.3)
            y += dy
            if n > 9 and i == n // 2:
                limb(x, y, -dx * 0.8, dy, n // 2, 1)
    limb(37, 44, 0.2, -1, 26, 3)
    limb(37, 48, 0.9, -0.8, 20, 2)
    limb(35, 54, -0.9, -0.7, 20, 2)
    limb(38, 36, 0.7, -0.9, 14, 2)
    limb(35, 38, -0.8, -0.8, 13, 2)
    return ms.outline(img)


WB = (WW["bark"], WW["bark_hi"], WW["bark_lo"])
LB = (LO["bark"], LO["bark_hi"], LO["bark_lo"])
GB = (GR["bark"], scale(GR["bark"], 1.3), GR["bark_lo"])
def rooftop(kind, seed):
    """What grows on the roofs of Ashgate: chimneys, dormers and a water butt. They stand where a wood's trees would."""
    im, px = new()
    rng = random.Random(seed)

    def brick(x0, x1, y0, y1):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                c = AG["mortar"] if y % 3 == 0 or (x + (y // 3 % 2) * 2) % 5 == 0 else (AG["brick_hi"] if x < x0 + 3 else AG["brick"])
                px[x, y] = A(scale(c, 0.68) if x > x0 + (x1 - x0) * 0.62 else c)

    def slab(x0, x1, y0, y1, hi, lo):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = A(hi if y == y0 or x < x0 + 2 else lo)

    def pots(x0, n, y, tall):
        for i in range(n):
            x = x0 + i * 6
            h = tall - rng.randrange(3)
            slab(x, x + 3, y - h, y, AG["brick_hi"], AG["brick"])
            slab(x - 1, x + 4, y - h - 1, y - h, AG["stone_hi"], AG["stone_lo"])

    if kind == "stack":
        brick(27, 45, 58, FOOT)
        slab(25, 47, 55, 57, AG["stone_hi"], AG["stone_lo"])
        pots(28, 3, 54, 9)
    elif kind == "tall":
        brick(31, 41, 38, FOOT)
        slab(29, 43, 35, 37, AG["stone_hi"], AG["stone_lo"])
        pots(31, 2, 34, 8)
        for k in range(14):                                                    # still warm
            x, y, r = 36 + int(4 * math.sin(k * 0.7)) + k // 3, 24 - k * 1.6, 2 + k // 5
            for j in range(-r, r + 1):
                for i in range(-r, r + 1):
                    if i * i + j * j <= r * r and (i + j + k) % 2 == 0 and 0 <= y + j:
                        px[int(x + i), int(y + j)] = A(AG["stone_hi"], 90)
    elif kind == "dormer":
        for y in range(60, FOOT + 1):
            for x in range(24, 49):
                px[x, y] = A(AG["cream_lo"] if x < 38 else AG["stone_lo"])
        for i in range(16):
            for x in range(21 + i, 52 - i):
                px[x, 60 - i] = A(AG["roof_hi"] if (x + i) % 6 == 0 or i % 4 == 0 else AG["roof"])
        slab(29, 41, 64, 80, AG["sill"], AG["sill"])
        for y in range(66, 79):
            for x in range(31, 40):
                px[x, y] = A(AG["iron_hi"] if x == 35 or y == 72 else (AG["window_hi"] if y < 71 else AG["window"]))
    else:                                                                       # a tank on legs
        for x in (27, 35, 43):
            slab(x, x + 1, 66, FOOT, AG["iron_hi"], AG["iron"])
        for y in range(48, 68):
            for x in range(24, 48):
                px[x, y] = A(AG["iron_hi"] if y in (51, 63) else scale(AG["wood_hi"] if x < 31 else (AG["wood"] if x < 40 else AG["wood_lo"]), 0.7 if x % 4 == 0 else 1))
        for i in range(8):
            for x in range(22 + i * 2, 50 - i * 2):
                px[x, 47 - i] = A(AG["roof_hi"] if i % 3 == 0 else AG["roof"])
    return ms.outline(im)


TREES = {
    "oak": lambda: broadleaf(OAK, WB, 3, spread=17, top=22, half=4.2, count=11),
    "oak_wide": lambda: broadleaf(OAK, WB, 11, spread=20, top=28, low=50, half=4.8, count=12),
    "oak_autumn": lambda: broadleaf(OAK_AU, WB, 7, spread=15, top=26, half=3.6),
    "pine": lambda: conifer(PINE, WB, 5),
    "pine_tall": lambda: conifer(PINE, WB, 21, width=13, top=2, tiers=7),
    "dead": lambda: dead(WB, 4),
    "ash": lambda: broadleaf(FIELD, LB, 13, spread=14, top=22, half=3.2, count=10),
    "ash_wide": lambda: broadleaf(FIELD, LB, 29, spread=19, top=30, low=52, half=4.0, count=11),
    "apple": lambda: broadleaf(APPLE, LB, 17, spread=10, top=42, low=58, half=2.6, count=7),
    "poplar": lambda: column(FIELD, LB, 19),
    "lime": lambda: broadleaf(LIME, GB, 23, spread=14, top=24, half=3.2, count=10),
    "yew": lambda: broadleaf(YEW, GB, 31, spread=15, top=34, low=60, half=3.8, count=10),
    "cypress": lambda: column(YEW, GB, 37, half=7, top=18),
    "chimney": lambda: rooftop("stack", 3),
    "chimney_tall": lambda: rooftop("tall", 5),
    "dormer": lambda: rooftop("dormer", 7),
    "roof_tank": lambda: rooftop("tank", 9),
}


def main():
    sheet = Image.new("RGBA", (W * len(TREES), H), (0, 0, 0, 0))
    for i, make in enumerate(TREES.values()):
        sheet.paste(make(), (i * W, 0))
    sheet.save(OUT)
    if len(sys.argv) > 1:
        bg = Image.new("RGBA", sheet.size, LO["grass"] + (255,))
        bg.alpha_composite(sheet)
        bg.resize((sheet.width * 2, sheet.height * 2), 0).save(sys.argv[1])


if __name__ == "__main__":
    main()
