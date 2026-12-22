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
]

if __name__ == "__main__":
    sheet = Image.new("RGBA", (FW * len(FRAMES), FH), (0, 0, 0, 0))
    for i, (_, make) in enumerate(FRAMES):
        sheet.paste(make(), (i * FW, 0))
    sheet.save(OUT)
    print("wrote %s (%d frames)" % (OUT, len(FRAMES)))
