"""The things bosses throw around in their signature attacks (BossSignature, BossPiece).

    python3 art/boss_fx_art.py

Output: game/assets/sprites/boss_fx.png, one row of FW x FH frames, feet at (FW/2, FH-4). The order
is BossPiece.FRAMES; keep the two in sync. Lit from the upper left, one dark outline, like the props.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sprites", "boss_fx.png")
FW, FH = 32, 40
CX, FEET = FW // 2, FH - 4
INK = (24, 20, 28, 255)


def outline(img: Image.Image, col=INK) -> Image.Image:
    src, out = img.load(), img.copy()
    px = out.load()
    for y in range(FH):
        for x in range(FW):
            if src[x, y][3]:
                continue
            if any(0 <= x + dx < FW and 0 <= y + dy < FH and src[x + dx, y + dy][3] > 200
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = col
    return out


def blank():
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def box(top, left, right, trim, height=15, tape=None):
    """An isometric crate: a lid, two faces, corner battens."""
    img, d = blank()
    w, y0 = 13, FEET - height - 12
    lid = [(CX, y0), (CX + w, y0 + 6), (CX, y0 + 12), (CX - w, y0 + 6)]
    d.polygon([(CX - w, y0 + 6), (CX, y0 + 12), (CX, FEET), (CX - w, FEET - 6)], fill=left)
    d.polygon([(CX, y0 + 12), (CX + w, y0 + 6), (CX + w, FEET - 6), (CX, FEET)], fill=right)
    d.polygon(lid, fill=top)
    if tape:
        d.line([(CX - w // 2, y0 + 3), (CX + w // 2, y0 + 9)], fill=tape, width=3)
        d.line([(CX + w // 2, y0 + 10), (CX + w // 2, y0 + 15)], fill=tape, width=3)
        d.rectangle([CX - 10, y0 + 14, CX - 6, y0 + 16], fill=tape)
    else:
        for k in (4, 9):                                                              # planks
            d.line([(CX - w, y0 + 6 + k), (CX, y0 + 12 + k)], fill=trim)
            d.line([(CX, y0 + 12 + k), (CX + w, y0 + 6 + k)], fill=trim)
        d.line([(CX - w + 1, y0 + 8), (CX - 1, FEET - 2)], fill=top, width=2)          # brace
        d.line([(CX - 5, y0 + 4), (CX + 7, y0 + 10)], fill=trim)
        d.line([(CX + 2, y0 + 2), (CX - 6, y0 + 9)], fill=trim)
    d.line([lid[3], lid[2], lid[1]], fill=tuple(min(255, c + 28) for c in top[:3]) + (255,))
    return outline(img)


def pen():
    """Lady Hollowmere's fountain pen, nib down, taller than you are."""
    img, d = blank()
    x, y = CX, FEET
    d.polygon([(x, y), (x - 3, y - 8), (x + 5, y - 9)], fill=(214, 178, 84, 255))
    d.polygon([(x, y), (x - 3, y - 8), (x, y - 9)], fill=(250, 226, 140, 255))
    d.line([(x, y - 1), (x + 1, y - 6)], fill=INK)
    d.polygon([(x - 3, y - 8), (x + 5, y - 9), (x + 10, y - 28), (x + 3, y - 30)], fill=(92, 22, 44, 255))
    d.line([(x - 1, y - 9), (x + 4, y - 29)], fill=(168, 58, 84, 255), width=2)
    d.line([(x, y - 17), (x + 8, y - 18)], fill=(226, 190, 92, 255), width=2)
    d.polygon([(x + 3, y - 30), (x + 10, y - 28), (x + 10, y - 32), (x + 5, y - 33)], fill=(226, 190, 92, 255))
    return outline(img)


def page(turn: int):
    img, d = blank()
    y = FEET - 4
    pts = [(CX - 7, y - 5), (CX + 4, y - 9), (CX + 7, y + 1), (CX - 4, y + 4)] if turn == 0 else \
        [(CX - 8, y - 2), (CX + 2, y - 5), (CX + 8, y - 2), (CX - 2, y + 2)]
    d.polygon(pts, fill=(240, 230, 200, 255))
    a, b, c, e = pts
    d.line([a, e, c], fill=(196, 180, 142, 255))
    for k in (0.3, 0.52, 0.74):
        p = (a[0] + (e[0] - a[0]) * k + 2, a[1] + (e[1] - a[1]) * k)
        q = (b[0] + (c[0] - b[0]) * k - 2, b[1] + (c[1] - b[1]) * k)
        d.line([p, q], fill=(110, 100, 112, 255))
    d.point((c[0] - 3, c[1] - 2), fill=(190, 40, 40, 255))
    return outline(img)


def thorns(seed: int, scale: float):
    """A clump of clipped yew with the points left on."""
    rng = random.Random(seed)
    img, d = blank()
    for k in range(7):
        a = -math.pi / 2 + (k - 3) * 0.32 + rng.uniform(-0.1, 0.1)
        n = rng.uniform(14, 22) * scale
        bx = CX + (k - 3) * 2.2 * scale
        tip = (bx + math.cos(a) * n, FEET + math.sin(a) * n)
        w = 2.4 * scale
        d.polygon([(bx - w, FEET), (bx + w, FEET), tip], fill=(44, 82, 44, 255))
        d.line([(bx - w * 0.4, FEET), tip], fill=(104, 148, 74, 255))
        d.point(tip, fill=(226, 232, 176, 255))
    for k in range(int(12 * scale)):
        x, y = CX + rng.randint(-8, 8) * scale, FEET - rng.randint(0, 6) * scale
        d.ellipse([x - 2, y - 1, x + 1, y + 1], fill=rng.choice([(34, 64, 38, 255), (62, 104, 52, 255), (82, 126, 62, 255)]))
    return outline(img)


def stamp():
    """The Great Stamp: a turned handle on a brass block."""
    img, d = blank()
    y = FEET
    d.polygon([(CX - 13, y - 9), (CX, y - 3), (CX, y), (CX - 13, y - 6)], fill=(150, 34, 34, 255))
    d.polygon([(CX, y - 3), (CX + 13, y - 9), (CX + 13, y - 6), (CX, y)], fill=(110, 22, 26, 255))
    d.polygon([(CX - 13, y - 14), (CX, y - 8), (CX, y - 3), (CX - 13, y - 9)], fill=(206, 168, 82, 255))
    d.polygon([(CX, y - 8), (CX + 13, y - 14), (CX + 13, y - 9), (CX, y - 3)], fill=(148, 112, 50, 255))
    d.polygon([(CX, y - 20), (CX + 13, y - 14), (CX, y - 8), (CX - 13, y - 14)], fill=(236, 204, 122, 255))
    d.rectangle([CX - 3, y - 27, CX + 3, y - 14], fill=(96, 56, 34, 255))
    d.rectangle([CX - 3, y - 27, CX - 2, y - 14], fill=(156, 100, 60, 255))
    d.ellipse([CX - 6, y - 35, CX + 6, y - 25], fill=(112, 64, 38, 255))
    d.ellipse([CX - 5, y - 34, CX, y - 29], fill=(182, 122, 76, 255))
    return outline(img)


def spout(seed: int):
    """Gravy going up."""
    rng = random.Random(seed)
    img, d = blank()
    dark, mid, lit = (74, 42, 20, 255), (122, 74, 34, 255), (190, 132, 70, 255)
    for k in range(9):
        a = -math.pi / 2 + (k - 4) * 0.27
        n = rng.uniform(16, 33) * (1.0 - abs(k - 4) * 0.1)
        bx = CX + (k - 4) * 1.6
        tx, ty = bx + math.cos(a) * n * 0.7, FEET + math.sin(a) * n
        d.polygon([(bx - 3, FEET), (bx + 3, FEET), (tx, ty)], fill=mid if k % 2 else dark)
        d.ellipse([tx - 2, ty - 2, tx + 2, ty + 2], fill=mid)
        d.point((tx - 1, ty - 1), fill=lit)
    d.ellipse([CX - 12, FEET - 5, CX + 12, FEET + 2], fill=dark)
    d.arc([CX - 11, FEET - 5, CX + 11, FEET + 1], 180, 300, fill=lit)
    return outline(img)


def reel(turn: int):
    """The Threshing Engine's flail reel: red bats round a steel hub, running along the ground."""
    img, d = blank()
    cy = FEET - 12
    for k in range(6):
        a = math.tau * (k + turn / 2) / 6
        x, y = CX + math.cos(a) * 13, cy + math.sin(a) * 11
        d.line([(CX, cy), (x, y)], fill=(150, 156, 164, 255), width=2)
        px, py = -math.sin(a) * 4, math.cos(a) * 4
        d.line([(x - px, y - py), (x + px, y + py)], fill=(206, 70, 46, 255) if k % 2 else (232, 122, 74, 255), width=3)
    d.ellipse([CX - 3, cy - 3, CX + 3, cy + 3], fill=(212, 216, 222, 255))
    d.point((CX - 1, cy - 1), fill=(255, 255, 255, 255))
    img = outline(img)
    d = ImageDraw.Draw(img)
    rnd = random.Random(turn)
    for _ in range(12):                                                                # chaff
        x, y = CX + rnd.randint(-14, 14), FEET - rnd.randint(0, 9)
        d.line([(x, y), (x + rnd.choice((-2, 2)), y - 2)], fill=(236, 204, 112, 255))
    return img


def joint(seed: int):
    """A pipe joint letting go: a broken flange and a column of water and steam."""
    img, d = blank()
    rnd = random.Random(seed)
    for k in range(26):                                                                # steam
        h = rnd.randint(4, 33)
        x = CX + rnd.randint(-3, 3) + int(math.sin(h * 0.3 + seed) * h * 0.18)
        r = 2 + h // 9
        c = 190 + rnd.randint(0, 40)
        d.ellipse([x - r, FEET - h - r, x + r, FEET - h + r], fill=(c - 24, c, min(255, c + 12), 150 + rnd.randint(0, 60)))
    d.polygon([(CX - 3, FEET - 4), (CX + 3, FEET - 4), (CX + 1, FEET - 30), (CX - 2, FEET - 28)], fill=(216, 240, 248, 255))
    for side in (-1, 1):                                                               # drops
        for k in range(4):
            x = CX + side * (5 + k * 3 - rnd.randint(0, 1))
            y = FEET - 24 + k * k * 2
            d.rectangle([x, y, x + 1, y + 2], fill=(150, 206, 226, 255))
    d.polygon([(CX - 9, FEET - 3), (CX, FEET - 7), (CX + 9, FEET - 3), (CX, FEET + 1)], fill=(96, 104, 112, 255), outline=INK)
    d.polygon([(CX - 4, FEET - 3), (CX, FEET - 5), (CX + 4, FEET - 3), (CX, FEET - 1)], fill=(26, 40, 52, 255))
    for x, y in ((CX - 6, FEET - 3), (CX + 6, FEET - 3), (CX, FEET)):
        d.point((x, y), fill=(206, 212, 218, 255))
    return img


def scissors(shut: bool):
    """The Founder's ribbon-cutting scissors, running along the ground on their points."""
    img, d = blank()
    steel, edge_, gold, gold_lo = (150, 156, 172, 255), (232, 238, 248, 255), (222, 170, 62, 255), (142, 96, 34, 255)
    gape = 3 if shut else 9
    for s in (-1, 1):
        d.polygon([(CX, FEET - 16), (CX + s * 3, FEET - 15), (CX + s * gape, FEET)], fill=steel)
        d.line([(CX, FEET - 16), (CX + s * gape, FEET)], fill=edge_, width=1)
        x = CX - s * (gape // 2 + 4)
        d.line([(CX, FEET - 16), (x, FEET - 24)], fill=gold_lo, width=3)
        d.ellipse([x - 5, FEET - 34, x + 5, FEET - 23], fill=gold, outline=gold_lo)
        d.ellipse([x - 2, FEET - 31, x + 2, FEET - 26], fill=(0, 0, 0, 0))
    d.ellipse([CX - 2, FEET - 18, CX + 2, FEET - 14], fill=(255, 220, 130, 255))
    return outline(img)


def to_let():
    """One of the Board's boards."""
    img, d = blank()
    d.rectangle([CX - 1, FEET - 30, CX + 1, FEET], fill=(118, 78, 46, 255))
    d.line([(CX - 1, FEET - 30), (CX - 1, FEET)], fill=(170, 122, 76, 255))
    d.rectangle([CX - 12, FEET - 33, CX + 12, FEET - 16], fill=(160, 36, 52, 255))
    d.rectangle([CX - 11, FEET - 32, CX + 11, FEET - 17], fill=(240, 232, 210, 255))
    ink = (120, 24, 40, 255)
    glyphs = {"T": ["111", "010", "010", "010", "010"], "O": ["111", "101", "101", "101", "111"], "L": ["100", "100", "100", "100", "111"],
              "E": ["111", "100", "110", "100", "111"]}
    for row, word in enumerate(("TO", "LET")):
        x0 = CX - (len(word) * 4 - 1) // 2
        for n, ch in enumerate(word):
            for gy, bits in enumerate(glyphs[ch]):
                for gx, b in enumerate(bits):
                    if b == "1":
                        d.point((x0 + n * 4 + gx, FEET - 31 + row * 7 + gy), fill=ink)
    return outline(img)


FRAMES = [
    ("crate", lambda: box((178, 132, 78, 255), (140, 96, 54, 255), (104, 68, 38, 255), (78, 50, 28, 255))),
    ("flat_pack", lambda: box((206, 176, 128, 255), (176, 144, 98, 255), (138, 108, 70, 255), None, 10, (62, 92, 150, 255))),
    ("pen", pen),
    ("page_a", lambda: page(0)),
    ("page_b", lambda: page(1)),
    ("thorns_a", lambda: thorns(3, 1.0)),
    ("thorns_b", lambda: thorns(11, 0.9)),
    ("thorns_c", lambda: thorns(5, 0.5)),
    ("stamp", stamp),
    ("spout_a", lambda: spout(2)),
    ("spout_b", lambda: spout(9)),
    ("reel_a", lambda: reel(0)),
    ("reel_b", lambda: reel(1)),
    ("joint_a", lambda: joint(3)),
    ("joint_b", lambda: joint(8)),
    ("scissors_a", lambda: scissors(False)),
    ("scissors_b", lambda: scissors(True)),
    ("to_let", to_let),
]

if __name__ == "__main__":
    sheet = Image.new("RGBA", (FW * len(FRAMES), FH), (0, 0, 0, 0))
    for i, (_, make) in enumerate(FRAMES):
        sheet.paste(make(), (i * FW, 0))
    sheet.save(OUT)
    print("wrote %s (%d frames)" % (OUT, len(FRAMES)))
