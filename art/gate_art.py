"""The campaign hubs' gates (entities/props/campaign_gate.gd): one arch per place it can lead to, with a glimpse of
that place through it when it's open and its own kind of door across it when it isn't.

    python3 art/gate_art.py [preview.png]

Output: game/assets/sprites/gates.png, a column per STYLES entry; rows: open, shut, then both again mirrored, for a wall
that runs along the grid's y axis (ANCHOR mirrors with them, writing doesn't). Each gate is
painted flat (u along the wall, v up), given some depth, then slanted onto the 2:1 floor along the grid's x axis.
In a frame the middle of the gate's front edge touches the ground at ANCHOR. Keep W, H, ANCHOR, LAMPS and STYLES in step with CampaignGate and CampaignMap.GATE_STYLES.
"""
import os
import sys

from PIL import Image

import make_slice as ms
from biome_art import h32, scale

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "sprites", "gates.png")
STYLES = ["estate", "wood", "deep_wood", "hill", "lab", "farm", "mill", "drawer", "sluice", "road",
          "city", "quay", "market", "records", "boards", "icehouse"]
# The gate at the end of each outdoor level (ExitGate.STYLES, exit_gates.png): its own arch, and what's seen through it
# is the hub it leads home to.
EXITS = [("wood", "road"), ("deep_wood", "road"), ("farm", "village"), ("mill", "village"),
         ("drawer", "village"), ("quay", "city"), ("market", "city")]
UW, VH, DEPTH, CREST_DEPTH = 80, 92, 10, 3  # the flat picture, and how thick the gate and its ornament are
W, H = 96, 144                          # one frame
ANCHOR = (43, 122)
L, R, TOP = 18, 61, 50                  # the way through: u from L to R, straight sides up to v = TOP - 12
LAMPS = ((8, 40), (71, 40))             # (u, v) of the lamp on each post


def c(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


INK = c("14121a")
GOLD, GOLD_HI, GOLD_LO = c("d0a040"), c("f8dc84"), c("8a6424")
IRON, IRON_HI, IRON_LO = c("3a3e48"), c("6a7080"), c("22242c")


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


class Flat:
    """The gate seen square on. (0, 0) is the bottom left; v runs up."""

    def __init__(self):
        self.img = Image.new("RGBA", (UW, VH), (0, 0, 0, 0))
        self.px = self.img.load()

    def dot(self, u, v, col):
        u, v = int(u), int(v)
        if 0 <= u < UW and 0 <= v < VH:
            self.px[u, VH - 1 - v] = col + (255,)

    def clear(self, u, v):
        if 0 <= u < UW and 0 <= v < VH:
            self.px[u, VH - 1 - v] = (0, 0, 0, 0)

    def rect(self, u0, v0, u1, v1, col):
        """Inclusive; col is a colour or a function of (u, v)."""
        for v in range(int(v0), int(v1) + 1):
            for u in range(int(u0), int(u1) + 1):
                self.dot(u, v, col(u, v) if callable(col) else col)

    def disc(self, cu, cv, r, col, hi=None, squash=1.0):
        for v in range(int(cv - r) - 1, int(cv + r) + 2):
            for u in range(int(cu - r) - 1, int(cu + r) + 2):
                if (u - cu) ** 2 + ((v - cv) / squash) ** 2 <= r * r + 0.5:
                    lit = hi and (u - cu) - (v - cv) < -r * 0.45
                    self.dot(u, v, hi if lit else col)

    def line(self, u0, v0, u1, v1, col, width=1):
        n = int(max(abs(u1 - u0), abs(v1 - v0), 1))
        for i in range(n + 1):
            u, v = u0 + (u1 - u0) * i / n, v0 + (v1 - v0) * i / n
            for k in range(width):
                if abs(u1 - u0) > abs(v1 - v0):
                    self.dot(round(u), round(v) + k, col)
                else:
                    self.dot(round(u) + k, round(v), col)

    def paste(self, other):
        self.img.alpha_composite(other.img)
        self.px = self.img.load()


def arch(u, flat=False):
    """How high the way through is above u."""
    if flat:
        return TOP
    mid, half = (L + R) / 2, (R - L) / 2 + 0.5
    return TOP - 12 + 12 * max(0.0, 1 - ((u - mid) / half) ** 2) ** 0.5


def blocks(tone, lo, hi, salt, bw=9, bh=6):
    """Coursed masonry, each block its own shade, lit along its top and left."""
    def at(u, v):
        row = v // bh
        off = (row % 2) * (bw // 2)
        col = (u + off) // bw
        x, y = (u + off) % bw, v % bh
        if y == 0 or x == 0:
            return lo
        base = scale(tone, 0.9 + 0.2 * ((h32(salt, row, col) % 100) / 100))
        return mix(base, hi, 0.55) if y == bh - 1 or x == 1 else base
    return at


def planks(tone, lo, salt, w=5):
    def at(u, v):
        if u % w == 0:
            return lo
        base = scale(tone, 0.86 + 0.24 * ((h32(salt, u // w) % 100) / 100))
        return mix(base, lo, 0.4) if h32(salt, u, v // 5) % 6 == 0 else base
    return at


def post_shade(u0, u1, tone, hi, lo):
    """A squared or round timber: light on its left, dark on its right, a little grain."""
    def at(u, v):
        t = (u - u0) / max(1, u1 - u0)
        base = hi if t < 0.25 else tone if t < 0.7 else lo
        return mix(base, lo, 0.35) if h32(u, v // 4, 9) % 5 == 0 else base
    return at


# --- What you see through it --------------------------------------------------------------------

def sky(f, top, bottom, flat=False, steps=7):
    for u in range(L, R + 1):
        for v in range(int(arch(u, flat)) + 1):
            t = int(v / TOP * steps + (0.5 if (u + v) % 2 else 0)) / steps
            f.dot(u, v, mix(bottom, top, t))


def road(f, tone, hi, horizon, spread=15):
    mid = (L + R) // 2
    for v in range(horizon):
        t = 1 - v / horizon
        half = 2 + spread * t * t
        for u in range(int(mid - half), int(mid + half) + 1):
            if L <= u <= R:
                f.dot(u, v, hi if h32(u, v, 3) % 7 == 0 else tone)


def trunks(f, tones, salt, flat=False):
    for layer, tone in enumerate(tones):
        for i in range(5 - layer):
            u0 = L + (h32(salt, layer, i) % (R - L))
            wide = 1 + layer * 2
            for u in range(u0, u0 + wide + 1):
                if L <= u <= R and not (layer == len(tones) - 1 and abs(u - (L + R) // 2) < 10):
                    for v in range(10 - layer * 4, int(arch(u, flat)) + 1):
                        f.dot(u, v, tone)


def vista(f, style):
    mid = (L + R) // 2
    if style == "icehouse":                                                 # blue dark, stacked ice, one candle a long way in
        sky(f, c("0c1828"), c("2c5a7a"))
        f.rect(L, 0, R, 9, lambda u, v: c("6aa4c0") if (u // 5 + v // 3) % 2 else c("44789a"))
        for u0, top in ((L, 30), (L + 9, 21), (R - 8, 33), (R - 17, 19)):
            for v0 in range(6, top, 8):
                f.rect(u0, v0, u0 + 8, v0 + 7, c("8cc6de"))
                f.rect(u0, v0 + 7, u0 + 8, v0 + 7, c("e0f6fc"))
                f.rect(u0 + 8, v0, u0 + 8, v0 + 7, c("4a8aae"))
        f.disc(mid + 1, 20, 6, c("3a6a86"))
        f.disc(mid + 1, 20, 3, c("c89a5a"))
        f.rect(mid, 13, mid + 1, 18, c("f0e6cc"))
        f.rect(mid, 19, mid + 1, 21, c("fff0b0"))
        for i in range(7):                                                   # icicles along the arch
            u = L + 4 + i * 6
            f.rect(u, int(arch(u)) - 4 - h32(i, 9) % 5, u, int(arch(u)), c("d8f2fa"))
        for v in range(0, 48):                                               # the door, standing open against the wall
            for u in range(L, L + 7):
                if v < arch(u) - 1:
                    f.dot(u, v, c("35606a") if (u - L) % 3 else c("234650"))
    elif style == "estate":
        sky(f, c("2c3458"), c("d08a6a"))
        f.disc(mid + 11, 40, 3, c("f4e8c8"))
        house = c("2a2438")
        f.rect(mid - 13, 14, mid + 13, 27, house)
        f.rect(mid - 4, 14, mid + 4, 33, house)
        for u0 in (mid - 11, mid + 9):
            f.rect(u0, 27, u0 + 2, 32, house)
        for i in range(5):
            f.rect(mid - 4 + i, 34 + i, mid + 4 - i, 34 + i, house)
        for u in (mid - 10, mid - 6, mid - 1, mid + 6, mid + 10):
            f.rect(u, 19, u + 1, 22, c("ffd070"))
        f.rect(L, 0, R, 13, lambda u, v: c("33502f") if h32(u, v, 1) % 5 else c("47683a"))
        road(f, c("8a7e68"), c("a89a80"), 14)
        for s in (-1, 1):
            f.disc(mid + s * 15, 12, 4, c("1e3a22"), c("2f5a32"))
    elif style == "wood":
        sky(f, c("5a8a4a"), c("d8e08a"))
        trunks(f, [c("7a9a52"), c("4a6a3a"), c("3a3a26")], 4)
        f.rect(L, 0, R, 9, lambda u, v: c("4a6a30") if h32(u, v, 2) % 4 else c("7a9a3e"))
        road(f, c("8a6a42"), c("a88656"), 11)
        for i in range(3):
            f.line(mid - 14 + i * 9, 46, mid - 8 + i * 11, 10, c("eef0b0"))
    elif style == "deep_wood":
        sky(f, c("141a34"), c("46608a"))
        trunks(f, [c("36486e"), c("222c4a"), c("12162a")], 11)
        f.rect(L, 0, R, 8, lambda u, v: c("1c2a3a") if h32(u, v, 2) % 4 else c("2c4250"))
        road(f, c("3a4a5e"), c("4e6276"), 10)
        for u, v in ((L + 7, 25), (R - 9, 19), (mid + 6, 33)):
            f.dot(u, v, c("ffb84a"))
            f.dot(u + 3, v, c("ffb84a"))
    elif style == "hill":
        sky(f, c("1a1418"), c("4a3428"), True)
        for i in range(8):                                                   # steps going down into the light
            inset = i * 2
            tone = mix(c("6a5e50"), c("ffb060"), i / 9)
            f.rect(L + inset, i * 3, R - inset, i * 3 + 2, tone)
            f.rect(L + inset, i * 3 + 2, R - inset, i * 3 + 2, mix(tone, c("fff0c0"), 0.35))
        f.rect(L + 16, 24, R - 16, 36, c("ffc878"))
        f.rect(L + 18, 24, R - 18, 34, c("fff0c0"))
        for u in (L + 8, R - 8):
            f.rect(u, 22, u, 28, c("5a4028"))
            f.disc(u, 31, 2, c("ff8a30"), c("ffe080"))
    elif style == "lab":
        sky(f, c("0e2a34"), c("1c5a64"), True)
        for u in range(L, R + 1):
            for v in range(TOP + 1):
                du, dv = abs(u - mid) / 22, abs(v - 24) / 26
                d = max(du, dv)
                ring = int(d * 6)
                tone = mix(c("d8fff8"), c("1a4a54"), d)
                if d * 6 - ring < 0.16:
                    tone = mix(tone, INK, 0.45)
                elif dv > du and v > 24 and abs(u - mid) < 3 + 6 * d:
                    tone = c("f4fffc")
                f.dot(u, v, tone)
        f.rect(mid - 3, 20, mid + 3, 30, c("f4fffc"))
    elif style in ("farm", "mill"):
        sky(f, c("5aa0d8"), c("f8e8b0"))
        f.disc(mid - 12 if style == "farm" else mid - 13, 36, 4, c("fff4c0"))
        for u in range(L, R + 1):
            h = 17 + int(3 * (1 - ((u - mid - 6) / 24) ** 2) * (3 if style == "mill" else 1))
            f.rect(u, 0, u, max(h, 12), c("7ea04a"))
        f.rect(L, 0, R, 14, lambda u, v: c("e8c058") if (u * 2 + v) % 5 < 3 else c("b88a38"))
        for u in range(L, R + 1):
            if h32(u, 3) % 3:
                f.dot(u, 15, c("4a7030"))
        road(f, c("9a7448"), c("b89060"), 15)
        if style == "farm":
            f.rect(mid + 8, 17, mid + 17, 23, c("a84a34"))
            for i in range(5):
                f.rect(mid + 7 + i, 24 + i, mid + 18 - i, 24 + i, c("5a4038"))
            f.rect(mid + 11, 17, mid + 13, 21, c("4a2820"))
        else:
            for v in range(24, 37):
                half = 3 - (v - 24) // 6
                f.rect(mid + 6 - half, v, mid + 6 + half, v, c("f0e8d8"))
            for a, b in ((7, 7), (-7, 7), (7, -7), (-7, -7)):
                f.line(mid + 6, 36, mid + 6 + a, 36 + b, c("5a4028"))
    elif style == "village":                                                 # Lowfield: its green, thatch and a chapel
        sky(f, c("6ab0dc"), c("f4ecc4"))
        for u in range(L, R + 1):
            f.rect(u, 0, u, 17 + h32(u // 3, 2) % 3, c("3c6a30"))
        f.rect(L, 0, R, 13, lambda u, v: c("7ea84a") if h32(u, v, 1) % 5 else c("98c05c"))
        f.rect(mid + 9, 13, mid + 13, 29, c("b0a890"))
        for i in range(8):
            f.rect(mid + 9 + i // 3, 30 + i, mid + 13 - i // 3, 30 + i, c("5c6270"))
        for u0, w in ((mid - 19, 15), (mid + 1, 11)):
            f.rect(u0 + 1, 8, u0 + w - 1, 15, c("d8ccb0"))
            for i in range(6):
                f.rect(u0 + i // 2, 15 + i, u0 + w - i // 2, 15 + i, c("c09a4c") if i % 2 else c("a88038"))
            f.rect(u0 + 3, 10, u0 + 5, 12, c("ffd878"))
            f.rect(u0 + w - 5, 8, u0 + w - 4, 13, c("6a4428"))
        road(f, c("9a7448"), c("b89060"), 12)
    elif style == "drawer":
        sky(f, c("14100e"), c("2e2420"), True)
        for u in range(L, R + 1):                                            # filing drawers either side, a lamp at the end
            d = abs(u - mid) / 22
            h = int(12 + 38 * d)
            if d > 0.28:
                for v in range(25 - h // 2, 25 + h // 2):
                    cell = (v - 25) * 10 // max(1, h)
                    edge = (v - 25) * 10 % max(1, h) < 10 or (u % 5 == 0)
                    f.dot(u, v, scale(c("5a7060") if not edge else c("26302a"), 0.5 + 0.7 * d))
                    if u % 5 == 2 and cell % 2 == 0 and not edge:
                        f.dot(u, v, c("c89a40"))
        road(f, c("8a2f2f"), c("b04a40"), 20)
        f.disc(mid, 27, 4, c("ffd070"), c("fff4c8"))
    elif style == "sluice":
        sky(f, c("1a3038"), c("3a6a70"))
        for u in range(L, R + 1):
            for v in range(int(arch(u)) + 1):
                if ((u - mid) / 15) ** 2 + ((v - 20) / 21) ** 2 > 1:
                    f.dot(u, v, blocks(c("6a4a3e"), c("38261f"), c("8a6454"), 5, 7, 4)(u, v))
        for u in range(mid - 9, mid + 10):
            for v in range(9, 34):
                if ((u - mid) / 10) ** 2 + ((v - 20) / 15) ** 2 <= 1:
                    f.dot(u, v, c("d8f4f0") if h32(u, v // 7) % 3 == 0 else c("62b4b8") if h32(u, 1) % 2 else c("3f8c98"))
        f.rect(L, 0, R, 8, lambda u, v: c("a8e0dc") if h32(u // 3, v) % 5 == 0 else c("2f7480"))
    elif style in ("city", "quay", "market"):
        sky(f, c("141c38"), c("6a4a5a"))
        f.disc(mid + 12, 42, 3, c("f4ecd0"))
        for k, (u0, w, h) in enumerate(((L, 8, 33), (L + 8, 7, 27), (L + 15, 5, 22), (mid + 5, 6, 24), (mid + 11, 6, 30), (mid + 17, 6, 35))):   # rooftops
            wall = c("3a2c3c") if k % 2 else c("2c2636")
            f.rect(u0, 8, u0 + w - 1, h, wall)
            for i in range(w // 2):
                f.rect(u0 + i, h + i, u0 + w - 1 - i, h + i, c("1e2030"))
            f.rect(u0 + 1, h, u0 + 2, h + 5, c("2a2230"))
            for v in range(12, h - 2, 6):
                for u in range(u0 + 1, u0 + w - 1, 3):
                    if h32(u, v, k) % 3:
                        f.rect(u, v, u, v + 2, c("ffcf7a"))
        if style == "quay":
            f.rect(L, 0, R, 13, lambda u, v: c("e8b060") if h32(u, v, 3) % 13 == 0 else c("3a5f86") if (u // 3 + v) % 5 == 0 else c("16263a"))
            f.rect(mid - 13, 5, mid + 9, 9, c("7a4a34"))                         # a barge, afloat
            f.rect(mid - 15, 9, mid + 11, 10, c("d85c4c"))
            f.rect(mid - 9, 11, mid + 1, 15, c("2f6a5a"))
            f.rect(mid - 7, 12, mid - 5, 13, c("ffe8a0"))
            f.rect(mid + 5, 11, mid + 5, 20, c("8a6a44"))
        else:
            f.rect(L, 0, R, 11, lambda u, v: c("4a4c5c") if (u + v * 2) % 5 else c("30323f"))
            road(f, c("666a7c"), c("848898"), 11)
            if style == "market":
                for u0, a in ((mid - 17, c("c04038")), (mid + 6, c("3a6ea0"))):
                    f.rect(u0 + 1, 4, u0 + 10, 9, c("7a5636"))
                    for u in range(u0, u0 + 12):
                        f.rect(u, 15, u, 18, a if (u // 2) % 2 else c("ece2c8"))
                    f.rect(u0 + 1, 9, u0 + 1, 15, c("543a26"))
                    f.rect(u0 + 10, 9, u0 + 10, 15, c("543a26"))
                    for u in range(u0 + 2, u0 + 10, 2):
                        f.dot(u, 10, c("f0a030"))
            else:
                for u0 in (mid - 9, mid + 9):
                    f.rect(u0, 5, u0, 20, c("14141c"))
                    f.disc(u0, 22, 2, c("ffbf5a"), c("fff4c0"))
    elif style == "records":
        sky(f, c("1c1a1c"), c("4a3a26"), True)
        for u in range(L, R + 1):                                            # shelves to the ceiling, a reading lamp at the end
            d = abs(u - mid) / 22
            if d > 0.24:
                half = 6 + 22 * d
                for v in range(TOP + 1):
                    if abs(v - 25) < half:
                        shelf = (v - 25) * 9 / half % 3 < 0.7
                        spine = (c("8a3a34"), c("3a5a7a"), c("4a6a44"), c("b08a4a"))[h32(u // 2, int((v - 25) * 3 / half), 7) % 4]
                        f.dot(u, v, scale(c("4a3220") if shelf or u % 4 == 0 else spine, 0.45 + 0.75 * d))
        road(f, c("8a6a44"), c("a88658"), 20)
        f.rect(mid - 5, 18, mid + 5, 22, c("5a3a24"))
        f.disc(mid, 27, 4, c("58a070"), c("a0e0a8"))
        f.rect(mid - 3, 23, mid + 3, 24, c("fff4c0"))
    elif style == "boards":
        sky(f, c("1a1022"), c("5a2434"), True)
        for u in range(L, R + 1):                                            # a lift, waiting, very well lit
            for v in range(TOP + 1):
                du, dv = abs(u - mid) / 22, abs(v - 24) / 26
                d = max(du, dv)
                tone = c("3a1a26") if int(d * 7) % 2 else c("4a2430")
                if dv > du:
                    tone = c("7a2438") if v < 24 and abs(u - mid) < 4 + 18 * d else scale(tone, 0.7)
                f.dot(u, v, tone)
        f.rect(mid - 9, 12, mid + 9, 36, GOLD_LO)
        f.rect(mid - 8, 13, mid + 8, 35, GOLD)
        f.rect(mid - 7, 14, mid + 7, 34, c("fff0c0"))
        f.rect(mid, 14, mid, 34, GOLD_LO)
        for i in range(9):
            f.dot(mid - 4 + i, 39 + int(3 * (1 - ((i - 4) / 4.5) ** 2)), GOLD_HI)
    else:                                                                    # road: the camp, at night, with the fire lit
        sky(f, c("1a2040"), c("5a4a68"))
        for i in range(9):
            f.dot(L + 3 + h32(i, 1) % 38, 26 + h32(i, 2) % 16, c("f0f0ff"))
        f.rect(L, 0, R, 13, lambda u, v: c("2c4630") if h32(u, v, 1) % 5 else c("3e5e3a"))
        road(f, c("7a6448"), c("967c58"), 12)
        for at, size in ((mid - 12, 13), (mid + 13, 11)):
            for v in range(size):
                half = (size - v) * 0.62
                f.rect(at - half, 11 + v, at + half, 11 + v, c("d8c08a"))
                f.rect(at + half * 0.3, 11 + v, at + half, 11 + v, c("a08858"))
            f.rect(at - 1, 11, at, 17, c("3a2a1c"))
        f.disc(mid, 14, 4, c("ff8a30"), c("ffe080"))
        f.dot(mid, 20, c("ffd060"))


# --- What it's built of -------------------------------------------------------------------------

def ring(f, tone, hi, lo, thick, flat=False, salt=0):
    """The arch itself: wedge-shaped stones round the top of the way through."""
    mid = (L + R) / 2
    for u in range(L - 1, R + 2):
        a = arch(max(L, min(R, u)), flat)
        for v in range(int(a) + 1, int(a) + 1 + thick):
            k = int((u - L) // 6)
            col = lo if (u - L) % 6 == 0 else hi if v == int(a) + thick else scale(tone, 0.9 + 0.2 * (h32(salt, k) % 100) / 100)
            f.dot(u, v, col)
    return mid


def lamp(f, lit, u, v, frame=IRON):
    f.rect(u - 2, v - 4, u + 2, v + 3, frame)
    f.rect(u - 1, v - 3, u + 1, v + 2, c("ffd878") if lit else c("4a4640"))
    if lit:
        f.rect(u, v - 2, u, v + 1, c("fffbe0"))
    f.rect(u - 1, v + 4, u + 1, v + 4, frame)


def leaves(f, u, v, r, tones, salt, n=14):
    for i in range(n):
        a = h32(salt, i, 1) % 100 / 100 * 2 - 1
        b = h32(salt, i, 2) % 100 / 100 * 2 - 1
        f.disc(u + a * r, v + b * r * 0.6, 2 + h32(salt, i, 3) % 3, tones[1 + i % 2], tones[2] if i % 3 else tones[0])


def shield(f, u, v, field):
    for y in range(13):
        half = 6 if y > 5 else 1 + y
        f.rect(u - half, v + y, u + half, v + y, GOLD_LO if y == 0 else GOLD)
        if y > 0:
            f.rect(u - half + 1, v + y, u + half - 1, v + min(y, 11), field)


def frame(style, lit, mirrored=False):
    """What the gate is built of, and (thinner, on its front edge) the ornament that says where it leads."""
    f, crest = Flat(), Flat()
    mid = (L + R) // 2
    if style == "estate":
        stone = blocks(c("a8a496"), c("6a675c"), c("d4d0c0"), 1)
        for u0 in (1, 64):
            f.rect(u0, 0, u0 + 14, 5, blocks(c("8e8a7e"), c("5a574e"), c("b8b4a4"), 2, 15, 6))
            f.rect(u0 + 1, 6, u0 + 13, 58, stone)
            f.rect(u0 - 1, 59, u0 + 15, 61, c("c8c4b4"))
            f.rect(u0, 62, u0 + 14, 63, c("8e8a7e"))
            f.rect(u0 + 5, 64, u0 + 9, 65, c("8e8a7e"))
            f.disc(u0 + 7, 70, 5, c("a8a496"), c("dcd8c8"))
        for u in range(16, 64):                                              # the iron overthrow and its scrolls
            h = 54 + 13 * max(0, 1 - ((u - mid) / 24) ** 2) ** 0.5
            f.rect(u, h, u, h + 1, IRON_HI if u < mid else IRON)
            f.rect(u, 51, u, 52, IRON)
            if u % 5 == 0:
                f.line(u, 53, u, h, IRON)
        for s in (-1, 1):
            for r in (6, 3):
                for i in range(20):
                    a = i / 20 * 6.283
                    f.dot(mid + s * 13 + r * ms.math.cos(a), 57 + r * 0.7 * ms.math.sin(a), GOLD if r == 3 else IRON_HI)
        shield(crest, mid, 56, c("6a2438"))
        crest.line(mid - 3, 63, mid + 3, 63, GOLD_HI)
        crest.line(mid, 59, mid, 67, GOLD_HI)
        crest.rect(mid - 1, 69, mid + 1, 73, GOLD)
        crest.dot(mid, 75, GOLD_HI)
    elif style in ("wood", "deep_wood"):
        dark = style == "deep_wood"
        bark, hi, lo = (c("4a4458"), c("6e6880"), c("282436")) if dark else (c("6a4c30"), c("94704a"), c("402c1c"))
        for s in (-1, 1):
            for v in range(0, 72):                                           # a trunk each side, leaning in to meet
                t = v / 71
                lean = 34 * max(0.0, (t - 0.55) / 0.45) ** 1.7
                centre = mid + s * (31 - lean) + 1.5 * ms.math.sin(v * 0.22 + s)
                half = 7.5 - 4 * t + 4 * max(0, 1 - v / 7) ** 2
                for u in range(int(centre - half), int(centre + half) + 1):
                    k = (u - centre + half) / (2 * half + 0.01)
                    col = hi if k < 0.25 else bark if k < 0.68 else lo
                    if (u + int(2 * ms.math.sin(v * 0.4))) % 4 == 0:
                        col = mix(col, lo, 0.5)
                    f.dot(u, v, col)
        if dark:
            for s in (-1, 1):                                                # bare branches and thorns
                crest.line(mid + s * 30, 48, mid + s * 38, 66, bark, 2)
                crest.line(mid + s * 35, 58, mid + s * 29, 76, bark)
                crest.line(mid + s * 12, 68, mid + s * 19, 84, bark, 2)
                crest.line(mid + s * 16, 77, mid + s * 25, 82, bark)
                crest.line(mid + s * 4, 70, mid + s * 7, 88, bark)
                for i in range(6):
                    crest.dot(mid + s * (31 + i), 50 + i * 3, hi)
            crest.disc(mid, 63, 5, c("d8d2bc"), c("f4f0dc"))                     # a stag's skull, eye to eye with you
            crest.rect(mid - 2, 54, mid + 2, 59, c("d8d2bc"))
            for s in (-1, 1):
                crest.rect(mid + s * 3 - 1, 62, mid + s * 3, 64, INK)
                crest.line(mid + s * 3, 68, mid + s * 10, 78, c("d8d2bc"))
                crest.line(mid + s * 7, 73, mid + s * 13, 74, c("d8d2bc"))
        else:
            greens = [c("9ac24e"), c("4a7a30"), c("6a9a3c")]
            leaves(crest, mid - 20, 68, 13, greens, 3, 18)
            leaves(crest, mid + 20, 68, 13, greens, 4, 18)
            leaves(crest, mid, 76, 15, greens, 5, 22)
            for i in range(12):
                crest.dot(mid - 28 + h32(i, 5) % 56, 62 + h32(i, 6) % 20, c("f8f0d8") if i % 2 else c("e86a5a"))
            crest.rect(mid - 9, 53, mid + 9, 61, c("a07c4c"))                    # a carved board, an axe on it
            crest.rect(mid - 9, 53, mid + 9, 53, c("5a4028"))
            crest.line(mid - 4, 55, mid + 3, 59, c("4a3020"))
            crest.rect(mid + 2, 57, mid + 5, 60, c("d0d4d8"))
    elif style == "hill":
        for u0, u1, h in ((0, 16, 53), (63, 78, 51)):
            for u in range(u0, u1 + 1):
                top = h - (2 if u in (u0, u1) else 0)
                for v in range(top + 1):
                    k = (u - u0) / (u1 - u0)
                    col = mix(c("a09c90"), c("5e5a52"), k)
                    if h32(u // 3, v // 4, u0) % 6 == 0:
                        col = scale(col, 0.85)
                    if v < 10 + h32(u, 7) % 5 or h32(u // 2, v // 3, 8) % 13 == 0:
                        col = c("5a7238") if (u + v) % 3 else c("7a9448")
                    f.dot(u, v, col)
        for u in range(0, 80):                                               # the capstone, and the hill on top of it
            sag = int(1.5 * ms.math.sin(u * 0.13))
            f.rect(u, 52 + sag, u, 63 + sag, lambda x, y: c("c0bcae") if y > 61 + sag else c("8a867a") if h32(x // 4, y // 3, 5) % 5 else c("76726a"))
            turf = 65 + 11 * max(0, 1 - ((u - mid) / 42) ** 2)
            f.rect(u, 64 + sag, u, turf, lambda x, y: c("8ab04a") if y > turf - 2 else c("5a7a34") if h32(x, y, 4) % 4 else c("466228"))
        for i in range(46):                                                  # a spiral cut by somebody a long time ago
            r, a = i * 0.11, i * 0.42
            f.dot(mid + r * ms.math.cos(a), 57.5 + r * ms.math.sin(a), c("f0b868") if lit else c("4a463e"))
        for u in (14, 27, 55, 66):
            crest.dot(u, 74, c("f8f0d8"))
            crest.dot(u, 72, c("e8c040"))
    elif style == "lab":
        for u0 in (1, 64):
            f.rect(u0, 0, u0 + 14, 66, lambda u, v, a=u0: c("c4ced8") if u - a < 3 else c("6a7684") if u - a > 11 else c("98a4b2"))
            for v in range(10, 66, 14):
                f.rect(u0, v, u0 + 14, v, c("4e5864"))
                f.dot(u0 + 2, v + 2, c("eaf2f8"))
                f.dot(u0 + 12, v + 2, c("eaf2f8"))
            f.rect(u0, 0, u0 + 14, 8, lambda u, v: c("f0b830") if (u + v) % 8 < 4 else c("22242c"))
            f.rect(u0 + 6, 12, u0 + 8, 30, c("8af0e0") if lit else c("a03028"))
            f.rect(u0 + 6, 12, u0 + 6, 30, c("f0fffc") if lit else c("ff6a50"))
        f.rect(1, 51, 78, 66, lambda u, v: c("c4ced8") if v > 63 else c("6a7684") if v < 53 else c("98a4b2"))
        f.rect(20, 55, 59, 62, c("10242c"))
        f.rect(20, 55, 59, 55, c("4e5864"))
        for i, u in enumerate(range(23, 57, 3)):                             # a trace that says whether anyone's in
            f.line(u, 58, u + 3, 58 if i not in (4, 5) else 61 if i == 4 else 57, c("63f08a") if lit else c("ff5a4f"))
        f.rect(4, 67, 75, 69, c("5a6470"))
        for u in (12, 67):
            f.rect(u - 2, 70, u + 2, 74, c("ffb43a") if lit else c("7a4a20"))
            f.rect(u - 3, 70, u + 3, 70, IRON_LO)
        crest.disc(mid, 74, 7, c("2f8a8a"), c("8af0e0"))
        crest.rect(mid - 7, 67, mid + 7, 70, c("5a6470"))
    elif style in ("farm", "mill"):
        wood = (c("8a6440"), c("b48a5a"), c("563c24"))
        for u0 in (3, 65):
            f.rect(u0, 0, u0 + 11, 66, post_shade(u0, u0 + 11, *wood))
            f.rect(u0 - 1, 0, u0 + 12, 6, blocks(c("a09a88"), c("645e52"), c("c8c2b0"), 3, 7, 3))
        f.rect(0, 55, 79, 63, lambda u, v: wood[1] if v > 61 else wood[2] if v < 57 or h32(u // 9, v) % 7 == 0 else wood[0])
        for s in (-1, 1):                                                    # braces
            f.line(mid + s * 25, 42, mid + s * 14, 54, wood[2], 3)
        for u in (0, 79):
            f.rect(u, 55, u, 63, wood[2])
        for u0 in (9, 71):                                                   # a sheaf on each post
            for i in range(-7, 8):
                crest.line(u0 + i * 0.4, 64, u0 + i, 80 - abs(i) // 2, c("e8c058") if i % 3 else c("a87c30"))
                crest.dot(u0 + i, 81 - abs(i) // 2, c("fff0a0"))
            crest.rect(u0 - 3, 69, u0 + 3, 70, c("b03a30"))
        if style == "farm":
            crest.disc(mid, 71, 7, c("f0e0b8"), c("fff8e0"))                     # the farm's sign: a cow, more or less
            crest.rect(mid - 4, 69, mid + 3, 73, c("4a3628"))
            crest.rect(mid + 3, 72, mid + 5, 75, c("4a3628"))
            for u in (mid - 4, mid - 2, mid + 1, mid + 3):
                crest.rect(u, 66, u, 68, c("4a3628"))
            crest.rect(mid - 2, 71, mid, 73, c("f0e0b8"))
        else:
            for a, b in ((10, 10), (-10, 10), (10, -10), (-10, -10)):         # a mill's sails
                crest.line(mid, 75, mid + a, 75 + b, wood[2], 2)
                crest.line(mid + (2 if a > 0 else -2), 75 + b * 0.1, mid + a, 75 + b * 0.7, c("f0e8d0"), 3)
            crest.disc(mid, 75, 2, c("d0a040"), GOLD_HI)
    elif style == "drawer":
        dark = blocks(c("4a4650"), c("26232c"), c("6e6876"), 6, 11, 7)
        f.rect(0, 0, 16, 70, dark)
        f.rect(63, 0, 79, 70, dark)
        f.rect(0, 51, 79, 72, dark)
        f.rect(0, 73, 79, 75, c("6e6876"))
        for u0 in (0, 12, 25, 48, 61, 73):
            f.rect(u0, 76, u0 + 6, 82, dark)
        f.rect(mid - 14, 55, mid + 14, 69, GOLD_LO)                          # a label holder, as on any drawer
        f.rect(mid - 13, 56, mid + 13, 68, GOLD)
        f.rect(mid - 11, 58, mid + 11, 66, c("f0e8cc"))
        for i, rows in enumerate((("111", "001", "111", "001", "111"), ("010", "110", "010", "010", "111"))):
            for y, row in enumerate(rows):
                row = row[::-1] if mirrored else row
                for x, bit in enumerate(row):
                    if bit == "1":
                        f.dot(mid - 4 + (1 - i if mirrored else i) * 5 + x, 64 - y, c("7a1c1c"))
        for u in (mid - 12, mid + 12):
            f.dot(u, 62, GOLD_HI)
    elif style == "sluice":
        brick = blocks(c("9a5a46"), c("52302a"), c("c07c62"), 7, 8, 4)
        for u0 in (1, 64):
            f.rect(u0, 0, u0 + 14, 62, brick)
            f.rect(u0 - 1, 0, u0 + 15, 5, blocks(c("8a8c88"), c("52544f"), c("b4b6b0"), 8, 8, 6))
            f.rect(u0 - 1, 60, u0 + 15, 63, c("b4b6b0"))
        f.rect(16, 51, 63, 60, brick)
        f.rect(1, 61, 78, 63, c("8a8c88"))
        ring(f, c("a8aaa4"), c("d0d2cc"), c("5a5c58"), 4, False, 3)
        for i in range(60):                                                  # the wheel that lets the river in
            a = i / 60 * 6.283
            for r in (10, 11):
                crest.dot(mid + r * ms.math.cos(a), 76 + r * ms.math.sin(a), c("d04a34") if ms.math.sin(a) > -0.2 else c("8a2c20"))
        for i in range(6):
            a = i / 6 * 6.283
            crest.line(mid, 76, mid + 9 * ms.math.cos(a), 76 + 9 * ms.math.sin(a), c("b03a28"))
        crest.disc(mid, 76, 2, c("d8b040"), GOLD_HI)
        crest.rect(mid - 2, 63, mid + 2, 66, IRON)
        for v in (20, 45):
            f.rect(1, v, 15, v + 1, IRON)
            f.rect(64, v, 78, v + 1, IRON)
    elif style in ("city", "quay", "market"):
        brick = blocks(c("8a4e40"), c("4a2a28"), c("aa6a54"), 7, 8, 4)
        stone = (c("a4a6b2"), c("62646f"), c("d0d2da"))
        for u0 in (1, 64):
            f.rect(u0, 0, u0 + 14, 62, brick)
            f.rect(u0 - 1, 0, u0 + 15, 6, blocks(*stone, 8, 8, 7))
            for v in range(12, 58, 12):                                        # quoins
                f.rect(u0, v, u0 + 5, v + 4, stone[0])
                f.rect(u0 + 9, v + 6, u0 + 14, v + 10, stone[0])
        f.rect(1, 51, 78, 62, brick)
        ring(f, *(stone[0], stone[2], stone[1]), 4, False, 5)
        f.rect(0, 63, 79, 65, stone[2])
        f.rect(0, 63, 79, 63, stone[1])
        if style == "city":
            for u0 in (2, 65):                                                  # a slate cap and a chimney on each post
                for i in range(7):
                    f.rect(u0 - 1 + i, 66 + i, u0 + 13 - i, 66 + i, c("5b6176") if i % 3 else c("333746"))
            f.rect(mid - 12, 66, mid + 12, 80, stone[0])                        # the town clock, stopped
            f.rect(mid - 13, 81, mid + 13, 82, stone[2])
            for i in range(6):
                f.rect(mid - 11 + 2 * i, 83 + i, mid + 11 - 2 * i, 83 + i, c("454a5c"))
            crest.disc(mid, 73, 6, c("f4ecd0") if lit else c("8a8878"), c("fffbe8") if lit else None)
            crest.line(mid, 73, mid, 77, INK)
            crest.line(mid, 73, mid + (-3 if mirrored else 3), 74, INK)
        elif style == "quay":
            crest.rect(mid - 1, 66, mid + 1, 85, IRON_HI)                        # an anchor
            crest.rect(mid - 5, 80, mid + 5, 81, IRON_HI)
            crest.disc(mid, 87, 2, IRON_HI)
            for i in range(-9, 10):
                v = 67 + (i / 9) ** 2 * 7
                crest.rect(mid + i, v, mid + i, v + 2, IRON_HI if i < 3 else IRON)
            for s in (-1, 1):
                crest.line(mid + s * 9, 76, mid + s * 6, 73, IRON_HI)
                for v in range(14):
                    crest.dot(mid + s * (27 + (v % 3)), 66 + v // 2, c("c0a878"))
                crest.disc(mid + s * 30, 70, 4, c("e8e4d8"), c("fffdf2"))            # lifebelts
                crest.disc(mid + s * 30, 70, 1, c("8a4e40"))
                for a in (-3, 3):
                    crest.rect(mid + s * 30 + a, 69, mid + s * 30 + a, 71, c("d04a34"))
        else:
            for u in range(4, 76):                                              # an awning the width of the street
                col = c("c04038") if (u // 6) % 2 else c("f0e6cc")
                top = 80 - abs(u - mid) // 5
                crest.rect(u, 66, u, top, col)
                crest.dot(u, 65, scale(col, 0.7) if u % 6 not in (0, 5) else INK)
                crest.dot(u, top, scale(col, 1.15))
            crest.disc(mid, 74, 6, c("e88a2c"), c("ffc060"))                      # a very large orange
            crest.rect(mid, 80, mid + 1, 82, c("4a7a34"))
            crest.rect(mid + 2, 81, mid + 5, 82, c("6aa048"))
    elif style == "icehouse":                                               # a brick arch in a turfed bank
        brick = blocks(c("9a6450"), c("5a382e"), c("c08a70"), 23, 6, 4)
        f.rect(3, 0, 76, 56, brick)
        for u in range(0, 80):                                               # the turf over it, thickest in the middle
            hump = 57 + 20 * max(0.0, 1 - ((u - mid) / 43) ** 2) ** 0.6
            f.rect(u, 54 + h32(u // 2, 3) % 4, u, hump, lambda x, y, t=hump: c("9ac058") if y > t - 2 else c("5c7e3a") if h32(x, y, 12) % 4 else c("42602e"))
        for s in (-1, 1):                                                    # and down either side
            for v in range(0, 56):
                w = 3 + int(5 * (1 - v / 56)) + h32(v // 2, s + 2) % 3
                f.rect(mid + s * 40 - (0 if s < 0 else w), v, mid + s * 40 + (w if s < 0 else 0), v, lambda x, y: c("5c7e3a") if h32(x, y, 13) % 4 else c("7a9c48"))
        for u in range(L, R + 1):
            for v in range(0, int(arch(u)) + 1):
                f.clear(u, v)
        for i in range(-22, 23):                                             # a ring of pale stone round the door
            for k in range(4):
                u = mid + i
                f.dot(u, arch(u) + 1 + k, c("d8d0bc") if (i // 5) % 2 else c("b4ac98"))
        for u0 in (L - 4, R + 1):
            f.rect(u0, 0, u0 + 3, 38, blocks(c("c8c0ac"), c("8e8676"), c("e8e2d0"), 24, 9, 7))
        crest.rect(mid - 8, 56, mid + 8, 63, c("e8e2d0"))                     # the date it was built, and never mind by whom
        for u, v in ((-6, 58), (-6, 61), (-3, 58), (-3, 61), (-4, 60), (1, 58), (1, 61), (2, 60), (5, 58), (5, 59), (5, 61)):
            crest.dot(mid + u, v, c("6a6456"))
        for i in range(30):                                                  # rime creeping out from under the door
            u = L - 12 + h32(i, 31) % 68
            f.dot(u, h32(i, 32) % 5, c("e4f6fc"))
            f.dot(u + 1, h32(i, 33) % 3, c("b0d8e8"))
    elif style == "records":
        stone = blocks(c("b8b2a0"), c("747060"), c("dcd6c4"), 9, 15, 7)
        for u0 in (1, 64):                                                       # columns
            f.rect(u0 - 1, 0, u0 + 15, 5, c("c8c2b0"))
            for u in range(u0 + 1, u0 + 14):
                f.rect(u, 6, u, 54, c("e0dac8") if (u - u0) % 4 == 1 else c("8a8474") if (u - u0) % 4 == 0 else c("b8b2a0"))
            f.rect(u0 - 1, 55, u0 + 15, 58, c("dcd6c4"))
        f.rect(0, 51, 79, 58, lambda u, v: stone(u, v) if 15 < u < 64 else c("dcd6c4"))
        f.rect(0, 59, 79, 66, stone)
        f.rect(0, 66, 79, 66, c("f0ead8"))
        for i in range(15):                                                      # a pediment, with a book in it
            f.rect(2 + i * 2.6, 67 + i, 77 - i * 2.6, 67 + i, c("e8e2d0") if i in (0, 14) else c("a8a290"))
        crest.rect(mid - 8, 69, mid - 1, 75, c("f4ecd0"))
        crest.rect(mid + 1, 69, mid + 8, 75, c("f4ecd0"))
        crest.rect(mid - 9, 68, mid + 9, 68, c("8a3a34"))
        for v in (70, 72, 74):
            crest.rect(mid - 7, v, mid - 2, v, c("7a6a58"))
            crest.rect(mid + 2, v, mid + 7, v, c("7a6a58"))
    elif style == "boards":
        dark = lambda u, v: c("4a4654") if u % 5 == 0 else c("2a2834") if u % 5 == 4 else c("36333f")
        for u0 in (1, 64):
            f.rect(u0, 0, u0 + 14, 72, dark)
            f.rect(u0 - 1, 0, u0 + 15, 5, c("1c1a24"))
            f.rect(u0 + 6, 8, u0 + 8, 66, GOLD_LO)
            f.rect(u0 + 7, 8, u0 + 7, 66, GOLD)
            for i in range(4):                                                   # stepped, the way towers were
                f.rect(u0 + i * 2, 73 + i * 3, u0 + 14 - i * 2, 75 + i * 3, dark)
                f.rect(u0 + i * 2, 75 + i * 3, u0 + 14 - i * 2, 75 + i * 3, GOLD)
        f.rect(1, 51, 78, 66, dark)
        f.rect(1, 51, 78, 52, GOLD_LO)
        f.rect(1, 65, 78, 66, GOLD)
        for i in range(-6, 7):                                                   # a sunburst: it's what they had instead of taste
            crest.line(mid, 66, mid + i * 4.2, 66 + 20 - abs(i) * 1.6, GOLD if i % 2 else GOLD_HI)
        crest.disc(mid, 67, 6, c("7a2438"), c("a83a50"))
        crest.rect(mid - 2, 64, mid + 2, 70, GOLD)
        crest.rect(mid - 1, 64, mid + 1, 69, c("2a1018"))
    else:                                                                    # road: posts, lanterns and bunting
        wood = (c("7a5c40"), c("a48460"), c("4a3626"))
        for u0 in (3, 65):
            f.rect(u0, 0, u0 + 11, 70, post_shade(u0, u0 + 11, *wood))
            f.rect(u0 - 2, 0, u0 + 13, 5, blocks(c("8a887e"), c("55534b"), c("b0aea2"), 4, 6, 3))
            f.rect(u0 - 1, 71, u0 + 12, 73, wood[2])
        f.rect(8, 57, 71, 68, planks(c("a07c50"), c("5a4028"), 3, 16))
        f.rect(8, 57, 71, 57, c("4a3626"))
        f.rect(8, 68, 71, 68, c("c8a878"))
        for v in range(8):                                                   # a tent, painted on the board
            f.rect(mid - (7 - v), 59 + v, mid + (7 - v), 59 + v, c("f0e0b8"))
        f.rect(mid - 1, 59, mid, 62, c("4a3626"))
        for i, u in enumerate(range(18, 62, 6)):
            drop = 55 - int(4 * (1 - ((u - mid) / 24) ** 2))
            col = (c("d04a40"), c("e8c058"), c("4a8ac0"))[i % 3]
            for v in range(4):
                f.rect(u + v // 2, drop - v, u + 4 - (v + 1) // 2, drop - v, col)
    for u, v in LAMPS:
        lamp(f, lit, u, v, c("5a6470") if style == "lab" else IRON)
    return f, crest


def shut(style, chained=True):
    """What stands across the way when it's closed; `chained` is a hub gate's padlock (a winched one has none)."""
    f = Flat()
    mid = (L + R) // 2
    flat = style in ("hill", "lab", "drawer", "records", "boards")
    dim = {"wood": c("1c2a18"), "deep_wood": c("0e1020"), "estate": c("1a1c28"), "icehouse": c("0c1828"), "road": c("16182a"), "sluice": c("12242a")}
    for u in range(L, R + 1):
        f.rect(u, 0, u, arch(u, flat), dim.get(style, c("14121a")))
    if style == "estate":
        for u in range(L + 1, R, 4):
            top = int(arch(u)) - 4
            f.rect(u, 2, u, top, IRON_HI if (u - L) % 8 == 1 else IRON)
            f.rect(u - 1, top - 1, u + 1, top, GOLD)
            f.dot(u, top + 2, GOLD_HI)
        for v in (4, 5, 22, 23, 34):
            f.rect(L, v, R, v, IRON if v % 2 else IRON_HI)
        f.rect(mid - 1, 0, mid + 1, 44, IRON)
    elif style in ("wood", "deep_wood"):
        a, b = (c("4c4660"), c("2a2638")) if style == "deep_wood" else (c("8a6a42"), c("52381f"))
        for v in range(1, 40):                                               # a wattle hurdle
            for u in range(L, R + 1):
                over = ((u // 7) + (v // 3)) % 2
                f.dot(u, v, b if v % 3 == 0 else scale(a, 1.05 if over else 0.8))
        for u in range(L + 2, R, 7):
            f.rect(u, 0, u + 1, 43, b)
            f.dot(u, 44, a)
        if style == "deep_wood":
            for i in range(26):
                u = L + 2 + h32(i, 3) % 40
                f.line(u, 6 + h32(i, 4) % 30, u + 5, 9 + h32(i, 4) % 30, c("7a3048") if i % 3 else c("1a1826"))
    elif style == "hill":
        f.rect(L, 0, R, TOP, lambda u, v: scale(c("6a665c"), 0.75))
        for u in range(L, R + 1):
            for v in range(TOP + 1):
                d = ((u - mid) ** 2 + (v - 24) ** 2) ** 0.5
                if d < 22:
                    f.dot(u, v, IRON if d > 20 else planks(c("7a5636"), c("3e2a1a"), 4, 6)(u, v))
        for v in (14, 34):
            f.rect(mid - 17, v, mid + 17, v + 1, IRON_HI)
    elif style == "lab":
        for v in range(TOP + 1):
            tone = c("7a8694") if v % 7 > 1 else c("4a5460") if v % 7 else c("a8b4c0")
            f.rect(L, v, R, v, tone)
        f.rect(mid, 0, mid, TOP, c("2a3038"))
        f.rect(L, 22, R, 27, lambda u, v: c("f0b830") if (u + v) % 10 < 5 else c("22242c"))
    elif style in ("farm", "mill"):
        f.rect(L, 0, R, 11, lambda u, v: c("4a5a28"))
        for v in (6, 13, 20, 27, 34):                                        # a five-bar gate
            f.rect(L, v, R, v + 3, lambda u, y, b=v: c("d8b888") if y == b + 3 else c("7a5c3a") if y == b else c("b08e60"))
        for u in (L, mid, R - 3):
            f.rect(u, 2, u + 3, 41, c("a07c50"))
            f.rect(u + 3, 2, u + 3, 41, c("5e4428"))
        f.line(L + 2, 8, mid, 35, c("7a5c3a"), 3)
        f.line(mid + 2, 8, R - 2, 35, c("7a5c3a"), 3)
    elif style in ("drawer", "sluice"):
        for u in range(L + 1, R, 6):                                         # a portcullis, or a sluice's grating
            f.rect(u, 1, u + 2, arch(u, flat), IRON)
            f.rect(u, 1, u, arch(u, flat), IRON_HI)
            f.rect(u, 0, u + 1, 0, IRON_HI)
        for v in range(8, 48, 9):
            f.rect(L, v, R, v + 1, IRON_LO if style == "drawer" else c("6a4a3a"))
    elif style in ("city", "market"):                                       # iron gates, with the Board's stripes across them
        for u in range(L + 1, R, 5):
            f.rect(u, 1, u + 1, arch(u) - 3, IRON)
            f.rect(u, 1, u, arch(u) - 3, IRON_HI)
        for v in (3, 24, 36):
            f.rect(L, v, R, v + 1, IRON_HI)
        f.rect(L, 9, R, 14, lambda u, v: c("d8d0bc") if (u + v) % 10 < 5 else c("b03a34"))
    elif style == "quay":                                                    # lock gates, mitred, weeping
        f.rect(L, 0, R, 42, lambda u, v: planks(c("5a4a3a"), c("2c2420"), 8, 6)(u, v) if v > 14 else planks(c("34483c"), c("1c2822"), 8, 6)(u, v))
        for v in (6, 20, 34):
            f.rect(L, v, R, v + 2, c("7a6650"))
        f.rect(mid, 0, mid + 1, 42, INK)
        for u in (L + 9, R - 7):
            f.rect(u, 2, u, 16, c("8ac0d8"))
    elif style in ("records", "boards"):
        a, b, trim = (c("6a4428"), c("3a2416"), c("b08a4a")) if style == "records" else (c("5a1c2c"), c("30101a"), GOLD)
        f.rect(L, 0, R, TOP, planks(a, b, 5, 11))
        for u0 in (L + 2, mid + 2):
            for v0 in (4, 28):
                f.rect(u0, v0, u0 + 17, v0 + 18, trim)
                f.rect(u0 + 1, v0 + 1, u0 + 16, v0 + 17, scale(a, 0.8))
        f.rect(mid, 0, mid, TOP, INK)
    else:
        f.rect(L, 0, R, 40, planks(c("8a6a48"), c("4e3826"), 6, 5))
        for v in (8, 30):
            f.rect(L, v, R, v + 3, c("6a4e34"))
    if not chained:
        return f
    # A chain and a padlock: nobody has to walk up to it to see that it's locked.
    for i, u in enumerate(range(L + 1, R)):
        for s, v in ((1, 18 + (u - L) * 0.32), (-1, 32 - (u - L) * 0.32)):
            f.dot(u, v, c("b0b6c2") if (i // 2) % 2 else c("565c68"))
            f.dot(u, v - 1, c("30343c"))
    f.rect(mid - 4, 18, mid + 4, 25, GOLD)
    f.rect(mid - 4, 25, mid + 4, 25, GOLD_HI)
    f.rect(mid + 3, 18, mid + 4, 24, GOLD_LO)
    f.rect(mid - 3, 26, mid + 3, 30, c("9aa0ac"))
    f.rect(mid - 1, 26, mid + 1, 28, c("30343c"))
    f.rect(mid, 20, mid, 23, INK)
    return f


def slant(img, out, back, fill=False):
    """Lays a flat picture onto the wall plane, `back` pixels behind its front. `fill` doubles each pixel downward, so
    a stack of them leaves no pinholes where the 2:1 steps meet."""
    src, dst = img.load(), out.load()
    for u in range(UW):
        x, y0 = ANCHOR[0] - UW // 2 + u + back, ANCHOR[1] + (u - UW // 2) // 2 - back // 2
        for v in range(VH):
            p = src[u, VH - 1 - v]
            if p[3] and 0 <= x < W and 0 <= y0 - v < H:
                dst[x, y0 - v] = p
                if fill and y0 - v + 1 < H:
                    dst[x, y0 - v + 1] = p


def sides(img):
    """The gate's thickness: the same shape, lit where it faces up and dark where it faces away."""
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    src, dst = img.load(), out.load()
    for y in range(VH):
        for x in range(UW):
            if src[x, y][3]:
                up = y == 0 or src[x, y - 1][3] == 0
                dst[x, y] = scale(src[x, y][:3], 1.12 if up else 0.5) + (255,)
    return out


def front(out, body, crest):
    """The arch itself and its ornament, each with its thickness."""
    edge = sides(body.img)
    for back in range(DEPTH, 0, -1):
        slant(edge, out, back, True)
    slant(body.img, out, 0)
    edge = sides(crest.img)
    for back in range(CREST_DEPTH, 0, -1):
        slant(edge, out, back, True)
    slant(crest.img, out, 0)


def gate(style, is_open, mirrored=False, view_of=None):
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    body, crest = frame(style, is_open, mirrored)
    if is_open:
        view = Flat()
        vista(view, view_of or style)
        slant(view.img, out, DEPTH)
    else:
        door = shut(style)
        slant(door.img, out, DEPTH // 2 + 1)
    front(out, body, crest)
    out = ms.outline(out)
    return out.transpose(Image.FLIP_LEFT_RIGHT) if mirrored else out


def build():
    sheets = []
    for columns, path in (([(s, s) for s in STYLES], OUT), (EXITS, OUT.replace("gates.png", "exit_gates.png"))):
        sheet = Image.new("RGBA", (W * len(columns), H * 4), (0, 0, 0, 0))
        for i, (style, view_of) in enumerate(columns):
            for row, (is_open, mirrored) in enumerate(((True, False), (False, False), (True, True), (False, True))):
                sheet.paste(gate(style, is_open, mirrored, view_of), (i * W, row * H))
        sheet.save(path)
        sheets.append(sheet)
    return sheets[0]


if __name__ == "__main__":
    made = build()
    if len(sys.argv) > 1:
        half = made.width // 2
        page = Image.new("RGBA", (half, H * 4), c("2b412a") + (255,))
        page.alpha_composite(made.crop((0, 0, half, H * 2)), (0, 0))
        page.alpha_composite(made.crop((half, H * 2, made.width, H * 4)), (0, H * 2))
        page.resize((page.width * 3, page.height * 3), Image.NEAREST).save(sys.argv[1])
