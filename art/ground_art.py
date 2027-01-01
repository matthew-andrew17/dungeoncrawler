"""What the ground is made of on campaign maps (world/ground_cover.gd): ploughed earth, crops, yards, leaf litter.

    python3 art/ground_art.py [preview.png]

Output: game/assets/tiles/ground_cover.png, one 32x16 diamond per column, one row per variant. CampaignMap.GROUND
lists the same kinds in the same order; test_campaign_map checks the sheet's width. Kinds with bare gaps (meadow,
litter, straw) let the set's own floor show through, so a patch of them has no hard edge.
"""
import os
import random
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "tiles", "ground_cover.png")
W, H, VARIANTS = 32, 16, 3


def cell(px, py):
    """Pixel to grid position inside the diamond: u along the map's x, v along its y, both -0.5..0.5."""
    a, b = (px + 0.5 - W / 2) / (W / 2), (py + 0.5 - H / 2) / (H / 2)
    return (a + b) / 2, (b - a) / 2


def inside(px, py):
    u, v = cell(px, py)
    return abs(u) <= 0.5 and abs(v) <= 0.5


def rows(lines, along_x, gap=0.0, speck=None):
    """Two furrows a cell. `lines` are the colours across one furrow."""
    def paint(im, rng):
        for y in range(H):
            for x in range(W):
                if not inside(x, y):
                    continue
                u, v = cell(x, y)
                t = ((v if along_x else u) + 0.5) * 2 % 1.0
                c = lines[min(len(lines) - 1, int(t * len(lines)))]
                if c is None or rng.random() < gap:
                    continue
                if speck and rng.random() < 0.08:
                    c = speck
                im.putpixel((x, y), c + (255,))
    return paint


def flat(base, spots, chance=0.16, fill=1.0):
    def paint(im, rng):
        for y in range(H):
            for x in range(W):
                if inside(x, y) and rng.random() < fill:
                    im.putpixel((x, y), (rng.choice(spots) if rng.random() < chance else base) + (255,))
    return paint


def scatter(marks, count):
    """Little marks on bare ground: [(dx, dy, colour), ...] each."""
    def paint(im, rng):
        for _ in range(count):
            x, y = rng.randrange(3, W - 3), rng.randrange(2, H - 2)
            for dx, dy, c in rng.choice(marks):
                if 0 <= x + dx < W and 0 <= y + dy < H and inside(x + dx, y + dy):
                    im.putpixel((x + dx, y + dy), c + (255,))
    return paint


def cobbles(im, rng):
    """Brown setts, laid across the street's own: the way through can be read off the ground."""
    for y in range(H):
        for x in range(W):
            if not inside(x, y):
                continue
            u, v = cell(x, y)
            col = int((u + 0.5) * 4)
            a, b = ((v + 0.5) * 3 + col * 0.5) % 1.0, ((u + 0.5) * 4) % 1.0
            edge = a < 0.14 or b < 0.17
            im.putpixel((x, y), ((84, 74, 74) if edge else rng.choice([(112, 100, 96), (116, 104, 99), (108, 96, 93)])) + (255,))


def flags(im, rng):
    """York stone: one worn slab to a cell and a half joint, pale against the setts."""
    tone = [rng.choice([(134, 135, 144), (139, 140, 149), (129, 130, 140)]) for _ in range(2)]
    for y in range(H):
        for x in range(W):
            if inside(x, y):
                u, v = cell(x, y)
                a, b = u + 0.5, (v + 0.5) * 2
                edge = b % 1.0 < 0.12 or (a + 0.5 * int(b)) % 1.0 < 0.06
                c = tone[int(b) % 2]
                im.putpixel((x, y), ((106, 107, 119) if edge else c if rng.random() > 0.03 else (120, 121, 132)) + (255,))


def carpet(im, rng):
    """The Board's carpet: crimson, with a small gold figure at every crossing."""
    for y in range(H):
        for x in range(W):
            if inside(x, y):
                u, v = cell(x, y)
                a, b = abs(((u + 0.5) * 2) % 1.0 - 0.5), abs(((v + 0.5) * 2) % 1.0 - 0.5)
                c = (150, 112, 52) if a + b < 0.17 else (92, 28, 42) if abs(a + b - 0.42) < 0.06 else (112, 36, 50)
                im.putpixel((x, y), c + (255,))


EARTH = [(58, 40, 26), (78, 56, 36), (96, 70, 44), (74, 52, 34)]
CROP = [(66, 46, 30), (56, 92, 40), (92, 132, 54), (62, 98, 42)]
KALE = [(62, 46, 32), (52, 96, 78), (94, 142, 108), (54, 88, 70)]
STUBBLE = [(120, 98, 54), (176, 146, 78), (146, 120, 64)]
FLOWERS = [[(0, 0, (232, 220, 120))], [(0, 0, (214, 84, 74))], [(0, 0, (226, 226, 218))], [(0, 0, (150, 130, 206))],
           [(0, 0, (92, 132, 58)), (0, -1, (110, 150, 66))], [(0, 0, (92, 132, 58)), (1, -1, (110, 150, 66))]]
LEAVES = [[(0, 0, (112, 80, 40)), (1, 0, (88, 60, 32))], [(0, 0, (134, 96, 44))], [(0, 0, (74, 54, 34)), (1, 0, (94, 68, 38))],
          [(0, 0, (60, 66, 36))]]
STRAW = [[(0, 0, (212, 182, 98)), (1, 0, (190, 158, 80))], [(0, 0, (226, 198, 116)), (1, -1, (200, 170, 90))], [(0, 0, (168, 138, 70))]]
MOSS = [[(0, 0, (58, 92, 52)), (1, 0, (70, 108, 58)), (0, 1, (46, 74, 44))], [(0, 0, (76, 116, 64)), (1, 0, (58, 92, 52))]]
KINDS = {
    "plough_x": rows(EARTH, True, speck=(112, 84, 56)),
    "plough_y": rows(EARTH, False, speck=(112, 84, 56)),
    "crop_x": rows(CROP, True, speck=(116, 156, 66)),
    "crop_y": rows(CROP, False, speck=(116, 156, 66)),
    "kale_x": rows(KALE, True, speck=(120, 166, 128)),
    "kale_y": rows(KALE, False, speck=(120, 166, 128)),
    "stubble_x": rows(STUBBLE, True, gap=0.12, speck=(204, 176, 104)),
    "stubble_y": rows(STUBBLE, False, gap=0.12, speck=(204, 176, 104)),
    "yard": flat((104, 82, 56), [(90, 70, 46), (118, 94, 66), (84, 64, 44)], 0.3),
    "cobbles": cobbles,
    "meadow": scatter(FLOWERS, 9),
    "litter": scatter(LEAVES, 16),
    "straw": scatter(STRAW, 14),
    "moss": scatter(MOSS, 12),
    "mud": flat((62, 50, 38), [(52, 42, 32), (76, 62, 46), (70, 74, 70)], 0.3, 0.94),
    "ash": flat((58, 54, 52), [(44, 40, 40), (78, 74, 70), (96, 60, 38)], 0.3, 0.86),
    "flags": flags,
    "carpet": carpet,
}


def main():
    sheet = Image.new("RGBA", (W * len(KINDS), H * VARIANTS), (0, 0, 0, 0))
    for i, (name, paint) in enumerate(KINDS.items()):
        for k in range(VARIANTS):
            tile = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            paint(tile, random.Random("%s:%d" % (name, k)))
            sheet.paste(tile, (i * W, k * H))
    sheet.save(OUT)
    if len(sys.argv) > 1:
        # Each kind as a 5x5 patch on grass.
        im = Image.new("RGBA", (180 * 8, 100 * 2), (48, 66, 38, 255))
        for i in range(len(KINDS)):
            for a in range(5):
                for b in range(5):
                    at = (90 - 16 + (i % 8) * 180 + (a - b) * 16, 8 + (i // 8) * 100 + (a + b) * 8)
                    k = (a * 7 + b * 5) % VARIANTS
                    im.alpha_composite(sheet.crop((i * W, k * H, i * W + W, k * H + H)), at)
        im.resize((im.width * 1, im.height * 1), 0).save(sys.argv[1])


if __name__ == "__main__":
    main()
