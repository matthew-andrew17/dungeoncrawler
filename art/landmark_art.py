"""Landmarks: buildings too big for the 48x64 prop sheet, one file each (entities/props/landmark.gd draws them).

    python3 art/landmark_art.py

Output: game/assets/sprites/windmill.png, a 96x128 frame with the foot of the tower at (48, 112). The sails turn, so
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


def build():
    windmill().save(OUT)


if __name__ == "__main__":
    build()
