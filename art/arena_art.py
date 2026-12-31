"""The middle of each boss's arena: one flat painted floor piece per boss (called by make_slice.py; run it
alone with `python3 art/arena_art.py`). Writes game/assets/sprites/arena_floors.png, one FRAME per row in
the order of ArenaFloor.ORDER.

Each is painted in plan at 2x (a circle is a circle), then squashed to the floor's 2:1. They lie under
warnings and blood, so they keep to the floor's own brightness: no bright whites, no reds.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sprites", "arena_floors.png")
W, H = 224, 112
S = 2                                             # plan pixels per floor pixel
C = W * S / 2


def col(h: str, a: int = 255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Plan:
    def __init__(self):
        self.img = Image.new("RGBA", (W * S, W * S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def ring(self, r, w, c):
        """Radii in floor pixels."""
        self.d.ellipse([C - r * S, C - r * S, C + r * S, C + r * S], outline=c, width=round(w * S))

    def disc(self, r, c, x=0.0, y=0.0):
        self.d.ellipse([C + (x - r) * S, C + (y - r) * S, C + (x + r) * S, C + (y + r) * S], fill=c)

    def at(self, r, a, x=0.0, y=0.0):
        return (C + (x + math.cos(a) * r) * S, C + (y + math.sin(a) * r) * S)

    def spoke(self, a, r0, r1, w, c):
        self.d.line([self.at(r0, a), self.at(r1, a)], fill=c, width=round(w * S))

    def line(self, pts, w, c):
        self.d.line([(C + x * S, C + y * S) for x, y in pts], fill=c, width=round(w * S), joint="curve")

    def poly(self, pts, c):
        self.d.polygon([(C + x * S, C + y * S) for x, y in pts], fill=c)

    def diamond(self, r, c, w=0.0):
        """A square lying along the floor's own axes."""
        pts = [(C, C - r * S), (C + r * S, C), (C, C + r * S), (C - r * S, C)]
        if w:
            self.d.line(pts + pts[:2], fill=c, width=round(w * S), joint="curve")
        else:
            self.d.polygon(pts, fill=c)

    def done(self, rng: random.Random, wear=0.10):
        out = self.img.resize((W, H), Image.BOX)
        px = out.load()
        for y in range(H):
            for x in range(W):
                r, g, b, a = px[x, y]
                if a and rng.random() < wear:      # trodden on
                    px[x, y] = (round(r * 0.86), round(g * 0.86), round(b * 0.86), round(a * 0.7))
        return out


def regional_manager(p, rng):                     # the main drain
    p.disc(92, col("1c2a26", 70))
    p.disc(74, col("2e3a36", 230))
    p.ring(74, 5, col("56625a"))
    p.ring(66, 2, col("1a2220"))
    for x in range(-54, 55, 12):
        h = math.sqrt(max(0, 60 ** 2 - x ** 2))
        p.line([(x, -h), (x, h)], 6, col("0e1414"))
        p.line([(x - 4, -h), (x - 4, h)], 1.4, col("6a766c"))
    p.line([(-62, 0), (62, 0)], 7, col("56625a"))
    for i in range(8):
        p.disc(3, col("7a867a"), *[math.cos(i * math.tau / 8 + .4) * 70, math.sin(i * math.tau / 8 + .4) * 70])


def vp_of_synergy(p, rng):                        # the company seal, woven in
    p.disc(94, col("26345a", 220))
    p.ring(94, 3, col("a08a3a"))
    p.ring(84, 1.5, col("a08a3a"))
    for i, h in enumerate((22, 34, 50, 72)):
        x = -46 + i * 24
        p.poly([(x, 40), (x + 16, 40), (x + 16, 40 - h), (x, 40 - h)], col("4a6090"))
    p.line([(-56, 26), (-24, 6), (-2, 14), (44, -48)], 6, col("a08a3a"))
    p.poly([(28, -52), (56, -62), (52, -30)], col("a08a3a"))


def _stripes(p, r0, r1):
    for k in range(4):
        a, b = k * math.pi / 2, (k + 1) * math.pi / 2
        n = 9
        for i in range(n):
            q = lambda r, t: (math.cos(a) * r * (1 - t) + math.cos(b) * r * t, math.sin(a) * r * (1 - t) + math.sin(b) * r * t)
            c = col("b8982c", 210) if i % 2 else col("26262a", 210)
            p.poly([q(r0, i / n), q(r0, (i + 1) / n), q(r1, (i + 1) / n), q(r1, i / n)], c)


def dock_master(p, rng):                          # the weighbridge
    _stripes(p, 106, 94)
    p.diamond(94, col("4a4e58", 240))
    for i in range(-8, 9):
        for j in range(-8, 9):
            x, y = (i + j) * 6.5, (i - j) * 6.5
            if abs(x) + abs(y) < 88:
                p.line([(x - 2, y - 1), (x + 2, y + 1)] if (i + j) % 2 else [(x - 2, y + 1), (x + 2, y - 1)], 1.6, col("6e727e"))
    p.disc(34, col("33363e"))
    p.ring(34, 3, col("7a7e8a"))
    for i in range(12):
        p.spoke(math.pi * (0.75 + 1.5 * i / 11), 24, 31, 1.6, col("a8a894"))
    p.spoke(-0.5, 0, 25, 3, col("b8982c"))
    p.disc(4, col("7a7e8a"))


def gordon_reach_truck(p, rng):                   # painted bay, and what he did to it
    p.diamond(104, col("b09a3a", 200), 5)
    for a0, r in ((0.2, 64), (2.3, 60), (4.4, 66)):   # three points, two tyres each
        for d in (0, 9):
            pts = [(math.cos(a0 + t * 0.12) * (r - d) + math.cos(a0) * 8, math.sin(a0 + t * 0.12) * (r - d)) for t in range(14)]
            p.line(pts, 4, col("17171b", 170))
            for q in pts[::1]:
                p.line([(q[0] - 1, q[1] - 1), (q[0] + 1, q[1] + 1)], 1, col("3a3a40", 200))
    p.disc(22, col("b09a3a", 210))
    p.disc(17, col("2a2a30", 220))
    p.poly([(-3, -12), (3, -12), (2, 4), (-2, 4)], col("b09a3a", 230))
    p.disc(2.6, col("b09a3a", 230), 0, 9)


def lady_hollowmere(p, rng):                      # the good rug
    p.disc(104, col("8a7440", 160))
    for i in range(72):
        p.spoke(i * math.tau / 72, 98, 106, 1.6, col("a89460", 220))
    p.disc(98, col("5a1626", 245))
    p.ring(92, 3, col("a08444"))
    p.disc(76, col("23203e", 245))
    p.ring(76, 2, col("a08444"))
    for i in range(16):
        x, y = math.cos(i * math.tau / 16) * 84, math.sin(i * math.tau / 16) * 84
        p.disc(4, col("a08444"), x, y)
        p.disc(2, col("23203e"), x, y)
    for i in range(8):
        a = i * math.tau / 8
        p.d.polygon([p.at(66, a), p.at(34, a - 0.24), p.at(18, a), p.at(34, a + 0.24)], fill=col("7a2438"))
        p.d.polygon([p.at(56, a), p.at(36, a - 0.12), p.at(26, a), p.at(36, a + 0.12)], fill=col("a08444"))
    p.disc(16, col("5a1626"))
    p.ring(16, 2, col("a08444"))


def ossuary_curator(p, rng):                      # a clock face let into the flags
    p.disc(104, col("3a3430", 235))
    p.ring(104, 5, col("8a7034"))
    p.disc(92, col("8f8878", 215))
    p.ring(92, 1.5, col("3a3430"))
    for i in range(60):
        p.spoke(i * math.tau / 60, 84, 90, 1.2, col("3a3430"))
    for i in range(12):
        a = i * math.tau / 12
        for d in (-0.05, 0.05) if i % 3 else (-0.09, 0, 0.09):
            p.d.line([p.at(66, a + d * 1.2), p.at(81, a + d)], fill=col("2c2622"), width=6)
    p.ring(58, 1.5, col("5a5244"))
    for a, r, w in ((-1.2, 74, 5), (2.3, 46, 7)):
        p.spoke(a, -12, r, w, col("221c1a"))
    p.disc(9, col("8a7034"))
    p.disc(4, col("221c1a"))


def topiary_dragon(p, rng):                       # a knot garden, cut flat
    p.disc(104, col("8a7f64", 190))
    for _ in range(900):
        a, r = rng.random() * math.tau, 102 * math.sqrt(rng.random())
        p.disc(1, col(rng.choice(("a2977a", "6e654e")), 200), math.cos(a) * r, math.sin(a) * r)
    for w, c in ((9, "1e3420"), (6, "36582e"), (2, "4c7440")):
        p.ring(96 + w / 2, w, col(c))
        for i in range(4):
            a = i * math.tau / 4 + math.pi / 4
            x, y = math.cos(a) * 36, math.sin(a) * 36
            r = 40 + w / 2
            p.d.ellipse([C + (x - r) * S, C + (y - r) * S, C + (x + r) * S, C + (y + r) * S], outline=col(c), width=w * S)
    p.disc(13, col("1e3420"))
    p.disc(10, col("36582e"))


def the_gravy(p, rng):                            # two centuries of spills, over the scullery's chequer
    for i in range(-5, 6):
        for j in range(-5, 6):
            x, y = (i + j) * 10, (i - j) * 10
            if abs(x) + abs(y) < 100:
                p.poly([(x, y - 10), (x + 10, y), (x, y + 10), (x - 10, y)], col("8a8270", 200) if (i + j) % 2 else col("3c3a40", 200))
    def blob(r, c, wob):
        pts = []
        for i in range(48):
            a = i * math.tau / 48
            q = r * (1 + wob * math.sin(a * 3 + 1) + wob * 0.8 * math.sin(a * 7 + 2))
            pts.append((math.cos(a) * q, math.sin(a) * q))
        p.poly(pts, c)
    blob(78, col("3a2210", 235), 0.12)
    blob(71, col("5a3618", 240), 0.13)
    blob(44, col("6e4622", 240), 0.16)
    for x, y, r in ((92, 20, 6), (-88, -34, 7), (-70, 62, 5), (60, -74, 6), (24, 88, 4)):
        p.disc(r, col("4a2c14", 235), x, y)
    p.disc(16, col("2a2c30"))
    p.ring(16, 3, col("6a6c70"))
    for i in range(6):
        p.disc(2, col("0e0e10"), math.cos(i * math.tau / 6) * 8, math.sin(i * math.tau / 6) * 8)


def the_great_file(p, rng):                       # everything ever filed here, in a ring
    for ring, n in ((92, 34), (72, 26), (52, 18)):
        for i in range(n):
            a = i * math.tau / n + rng.uniform(-0.05, 0.05)
            t = a + rng.uniform(-0.3, 0.3)
            x, y = math.cos(a) * ring, math.sin(a) * ring
            u, v = (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
            q = lambda s, r: (x + u[0] * s + v[0] * r, y + u[1] * s + v[1] * r)
            p.poly([q(-11, -8), q(11, -8), q(11, 8), q(-11, 8)], col("2a2620", 160))
            p.poly([q(-10, -7), q(10, -7), q(10, 7), q(-10, 7)], col(rng.choice(("8f8a78", "9a8a5c", "7e7a6c")), 235))
            for k in (-3, 0, 3):
                p.line([q(k - 1, -5), q(k - 1, 4)], 1, col("5c584c", 220))
    p.disc(38, col("33302c", 220))
    p.ring(38, 3, col("7a6a3c"))
    p.disc(18, col("6a2424"))
    p.disc(12, col("7e3030"))


def clerk_of_records(p, rng):                     # one very large stamp
    ink = col("34386a", 220)
    p.ring(102, 6, ink)
    p.ring(90, 2, ink)
    p.ring(56, 2, ink)
    for i in range(24):
        a = i * math.tau / 24
        if i % 6:
            p.d.line([p.at(63, a - 0.05), p.at(83, a - 0.05)], fill=ink, width=7)
            if i % 2:
                p.d.line([p.at(63, a + 0.05), p.at(83, a + 0.05)], fill=ink, width=7)
        else:
            p.disc(6, ink, math.cos(a) * 73, math.sin(a) * 73)
    p.line([(-40, 4), (-12, 32), (42, -34)], 12, ink)
    for x, y, r in ((98, 44, 5), (-60, 88, 4), (108, 20, 3)):
        p.disc(r, ink, x, y)


def warden_ashby(p, rng):                         # his camp: a trodden ring, a dead fire
    for _ in range(1500):
        a, r = rng.random() * math.tau, rng.gauss(74, 12)
        p.disc(1.6, col(rng.choice(("4a3c2a", "5c4a34", "3a3022")), 190), math.cos(a) * min(r, 108), math.sin(a) * min(r, 108))
    for i in range(26):                           # paw prints, all one way
        a = i * math.tau / 26
        r = 74 + (6 if i % 2 else -6)
        x, y = math.cos(a) * r, math.sin(a) * r
        p.disc(3, col("241c14", 230), x, y)
        for d in (-0.5, 0, 0.5):
            p.disc(1.2, col("241c14", 230), x + math.cos(a + math.pi / 2 + d) * 5, y + math.sin(a + math.pi / 2 + d) * 5)
    p.disc(30, col("26201c", 235))
    p.disc(22, col("15120f", 240))
    for i in range(12):
        a = i * math.tau / 12
        p.disc(6, col("4a4844"), math.cos(a) * 30, math.sin(a) * 30)
        p.disc(4, col("6a6860"), math.cos(a) * 30 - 1, math.sin(a) * 30 - 2)
    for a in (0.4, 1.5, 2.6):
        p.line([(-math.cos(a) * 17, -math.sin(a) * 17), (math.cos(a) * 17, math.sin(a) * 17)], 6, col("2e2018"))
    p.disc(5, col("7a3a18"))


def threshing_engine(p, rng):                     # the first cut
    for k in range(9):
        r = 100 - k * 11
        c = "9a7e38" if k % 2 else "6e5a2a"
        p.ring(r, 9, col(c, 200))
        n = int(r * 0.9)
        for i in range(n):
            a = i * math.tau / n
            p.d.line([p.at(r - 1, a), p.at(r - 8, a + 6 / r)], fill=col("b8984a" if (i + k) % 3 else "4e4020", 220), width=2)
    p.disc(9, col("4e4020", 230))


def mr_penstock(p, rng):                          # where the pipes meet
    for i in range(6):
        a = i * math.tau / 6 + math.pi / 6
        p.spoke(a, 30, 108, 15, col("1e2426"))
        p.spoke(a, 30, 108, 11, col("6a4a30"))
        p.spoke(a - 0.03, 32, 107, 3, col("946a44"))
        for r in (56, 84):
            p.spoke(a, r, r + 7, 18, col("3c4044"))
    p.disc(46, col("262c30"))
    p.ring(46, 4, col("5a6266"))
    p.disc(36, col("3a4246"))
    for i in range(6):
        p.disc(3, col("7a8286"), math.cos(i * math.tau / 6) * 41, math.sin(i * math.tau / 6) * 41)
    p.ring(26, 6, col("7a3426"))
    for i in range(3):
        a = i * math.tau / 6
        p.line([(-math.cos(a) * 22, -math.sin(a) * 22), (math.cos(a) * 22, math.sin(a) * 22)], 4, col("7a3426"))
    p.disc(6, col("8a7034"))


def the_founder(p, rng):                          # Founder's Square: setts laid in a sunburst round where he used to stand
    for i in range(32):
        a = i * math.tau / 32
        p.spoke(a, 40, 106, 9 if i % 2 else 7, col("4a4c5a" if i % 2 else "3c3e4a"))
    for r in (54, 70, 88, 106):
        p.ring(r, 2, col("2a2c36"))
    p.ring(44, 5, col("5e6070"))
    p.diamond(36, col("6a6c7a"))
    p.diamond(36, col("34363f"), 3)
    p.diamond(26, col("555763"))
    for x, y in ((-7, 4), (7, -2)):                                                # the plinth's bolts, and where two feet were
        p.disc(6, col("4a7a6a"), x, y)
        p.disc(4, col("35463f"), x, y)
    for i in range(4):
        a = i * math.tau / 4
        p.disc(2.5, col("8a7034"), math.cos(a) * 28, math.sin(a) * 28)


def chair_calloway(p, rng):                       # the boardroom carpet: crimson, a gold border, the Board's crest
    p.disc(104, col("3a1a24"))
    p.ring(104, 5, col("7a5c2c"))
    p.ring(94, 2, col("7a5c2c"))
    for i in range(24):
        a = i * math.tau / 24
        p.disc(3.5, col("5a2632"), math.cos(a) * 84, math.sin(a) * 84)
        p.disc(1.6, col("8a6a34"), math.cos(a) * 84, math.sin(a) * 84)
    p.ring(74, 2, col("5a2632"))
    p.disc(40, col("2a1420"))
    p.ring(40, 3, col("8a6a34"))
    p.poly([(-16, -20), (16, -20), (16, 4), (0, 24), (-16, 4)], col("7a5c2c"))      # a shield with a door in it
    p.poly([(-13, -17), (13, -17), (13, 3), (0, 20), (-13, 3)], col("4a1a28"))
    p.poly([(-5, 8), (-5, -8), (0, -12), (5, -8), (5, 8)], col("8a6a34"))
    p.poly([(-3, 8), (-3, -7), (0, -10), (3, -7), (3, 8)], col("1c1018"))


FLOORS = [regional_manager, vp_of_synergy, dock_master, gordon_reach_truck, lady_hollowmere, ossuary_curator, topiary_dragon,
          the_gravy, the_great_file, clerk_of_records, warden_ashby, threshing_engine, mr_penstock, the_founder, chair_calloway]


def build() -> None:
    sheet = Image.new("RGBA", (W, H * len(FLOORS)), (0, 0, 0, 0))
    for i, paint in enumerate(FLOORS):
        p, rng = Plan(), random.Random(paint.__name__)
        paint(p, rng)
        sheet.paste(p.done(rng), (0, i * H))
    sheet.save(OUT)


if __name__ == "__main__":
    build()
