"""What ties a way through to the place it stands in, in every set's own materials:

    python3 art/gatehouse_art.py [preview.png]

boss_gates.png   the boss arena's gatehouse (BossGate): a column per SETS entry; a row per width (1 to 5 cells), then the
                 same rows mirrored. The portcullis itself is drawn by the game, behind the picture.
exits.png        a floor's way out (Stairs): a doorway built into the wall, a column per SETS entry; a row per WAYS
                 entry, then the same mirrored. The last column is the grille that shuts one.
gate_wings.png   the wall that runs from a road gate (CampaignGate, ExitGate, WinchGate) into the hedge or the houses
                 either side of it: a column per WINGS entry; row two is mirrored.
gate_aprons.png  the trodden or paved ground at its foot, the same columns and rows.

Everything is painted flat (u along the wall, v up) and slanted onto the 2:1 floor, as in gate_art.py. Keep the sizes
in step with BossGate, Stairs and GateWings, and SETS with GateWings.SETS.
"""
import os
import sys

from PIL import Image

import make_slice as ms
from biome_art import h32, scale
from gate_art import GOLD, GOLD_HI, GOLD_LO, INK, IRON, IRON_HI, IRON_LO, Flat, blocks, c, mix, planks

SPRITES = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "assets", "sprites")
SETS = ["sewers", "cubicle_farm", "hollowmere_manor", "ossuary_set", "kitchens", "loading_docks", "showroom",
        "condemned_wing", "archive", "grounds", "wychwood", "lowfield", "ashgate"]
WAYS = ["stairs_down", "stairs_up", "ladder_down", "ladder_up", "door"]
WINGS = ["grounds", "wychwood", "lowfield", "ashgate", "drawer"]


class Pic(Flat):
    """A Flat of any size."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.img.load()

    def dot(self, u, v, col):
        u, v = int(u), int(v)
        if 0 <= u < self.w and 0 <= v < self.h:
            self.px[u, self.h - 1 - v] = tuple(col[:3]) + (255,)


def slant(pic, out, anchor, back, fill=False, dark=None):
    """Onto the wall plane, `back` pixels behind the front; the picture's bottom middle goes to `anchor`."""
    dst = out.load()
    for u in range(pic.w):
        x, y0 = anchor[0] - pic.w // 2 + u + back, anchor[1] + (u - pic.w // 2) // 2 - back // 2
        for v in range(pic.h):
            p = pic.px[u, pic.h - 1 - v]
            if not p[3]:
                continue
            if dark is not None:
                up = v == pic.h - 1 or not pic.px[u, pic.h - 2 - v][3]
                p = scale(p[:3], 0.92 if up else dark) + (255,)
            for dy in ((0, 1) if fill else (0,)):
                if 0 <= x < out.width and 0 <= y0 - v + dy < out.height:
                    dst[x, y0 - v + dy] = p


def solid(pic, out, anchor, depth, dark=0.5):
    for back in range(depth, 0, -1):
        slant(pic, out, anchor, back, True, dark)
    slant(pic, out, anchor, 0)


# --- What each set is built of ------------------------------------------------------------------

def logs(tone, hi, lo, w=5):
    def at(u, v):
        k = u % w
        base = hi if k == 1 else lo if k == 0 else tone
        return mix(base, lo, 0.4) if h32(u // w, v // 3, 4) % 5 == 0 else base
    return at


def panel(tone, hi, lo, w, h, bolt=None):
    def at(u, v):
        x, y = u % w, v % h
        if x == 0 or y == 0:
            return lo
        if x == 1 or y == h - 1:
            return hi
        if bolt and x in (3, w - 2) and y in (2, h - 3):
            return bolt
        return tone
    return at


def shelves(u, v):
    if v % 9 < 2:
        return c("7a4a26") if v % 9 else c("2e1a0e")
    if u % 11 == 0:
        return c("4a2c18")
    return (c("8a3a34"), c("c8b48a"), c("4a6a44"), c("b08a4a"), c("d8c8a0"))[h32(u // 2, v // 9, 3) % 5] if u % 2 else c("5a3820")


def bones(u, v):
    if h32(u // 5, v // 5, 2) % 4 == 0 and u % 5 in (1, 2, 3) and v % 5 in (1, 2, 3):
        return c("14100e") if v % 5 == 2 and u % 5 != 2 else c("cfc6ae")
    return blocks(c("5c5750"), c("2c2a27"), c("7e786e"), 2, 9, 6)(u, v)


def mossy(tex, green, hi):
    def at(u, v):
        return (hi if h32(u, v, 5) % 3 == 0 else green) if v < 4 + h32(u // 2, 6) % 5 or h32(u // 3, v // 3, 8) % 11 == 0 else tex(u, v)
    return at


S = {  # face, trim (tone, light, dark), the iron of its bars, the light in it
    "sewers": (mossy(blocks(c("6a5648"), c("33281f"), c("8a7460"), 3, 8, 4), c("3f6a34"), c("6c9a3e")), (c("7c8886"), c("a8b4b0"), c("48524f")), c("7a5238"), c("9af070")),
    "cubicle_farm": (panel(c("7a8798"), c("a8b4c4"), c("4c5666"), 17, 13), (c("c4ccd6"), c("eef2f6"), c("78828e")), c("8892a0"), c("bfe4ff")),
    "hollowmere_manor": (panel(c("5e3422"), c("84502f"), c("2e170e"), 8, 14), (c("7c4c2c"), c("c09a48"), c("3c2010")), c("4a4438"), c("ffc860")),
    "ossuary_set": (bones, (c("8c857a"), c("c4bcaa"), c("4c4842")), c("5a5650"), c("ff9a50")),
    "kitchens": (blocks(c("d8d8d0"), c("94948c"), c("f4f4ee"), 4, 5, 4), (c("98a0a6"), c("ccd4d8"), c("5c646a")), c("a0a8ae"), c("ffb060")),
    "loading_docks": (blocks(c("84847c"), c("50504a"), c("a4a49a"), 5, 10, 6), (c("4a5c84"), c("7c90b8"), c("283450")), c("8a8a86"), c("ffd850")),
    "showroom": (blocks(c("e0e2e4"), c("b4b8bc"), c("f8f8f8"), 6, 12, 8), (c("2454a0"), c("4c84d8"), c("143468")), c("9098a4"), c("fff0b0")),
    "condemned_wing": (blocks(c("9a6250"), c("5a3a30"), c("b87c66"), 7, 8, 4), (c("b8b0a0"), c("dcd4c4"), c("7a7264")), c("8c8478"), c("ffd070")),
    "archive": (shelves, (c("8a5a30"), c("b88448"), c("4a2c16")), c("7c6440"), c("ffd078")),
    "grounds": (mossy(blocks(c("a29e90"), c("646056"), c("ccc8b8"), 1, 9, 6), c("2f5a32"), c("4c7c40")), (c("bab6a8"), c("e0dccc"), c("78746a")), c("3e424c"), c("ffc870")),
    "wychwood": (logs(c("5c4630"), c("86684a"), c("30241a")), (c("6e5438"), c("9a7850"), c("3c2c1c")), c("4c4a48"), c("ffb050")),
    "lowfield": (mossy(blocks(c("a49a82"), c("665e4c"), c("ccc2a6"), 9, 7, 5), c("5c8234"), c("88ae48")), (c("8a6440"), c("b88c5c"), c("523a22")), c("5a5448"), c("ffd880")),
    "ashgate": (blocks(c("8a4e40"), c("4a2a28"), c("aa6a54"), 7, 8, 4), (c("a4a6b2"), c("d0d2da"), c("62646f")), c("363a46"), c("ffbf5a")),
}


def skull(f, mid, v, tone, lo):
    """Eye to eye with whoever comes in: it has to say `boss` from across the room."""
    f.disc(mid, v + 6, 5, tone, c("fff8e4"))
    f.rect(mid - 3, v, mid + 3, v + 3, tone)
    for s in (-1, 1):
        f.rect(mid + s * 2 - 1, v + 5, mid + s * 2 + (1 if s > 0 else 0), v + 7, INK)
        f.rect(mid + s * 5, v + 8, mid + s * 7, v + 9, lo)                     # short horns, curling up
        f.rect(min(mid + s * 7, mid + s * 8), v + 9, max(mid + s * 7, mid + s * 8), v + 13, lo)
        f.dot(mid + s * 8, v + 14, tone)
    f.dot(mid, v + 3, INK)
    for u in (-2, 0, 2):
        f.dot(mid + u, v, lo)


# --- The boss arena's gatehouse -----------------------------------------------------------------

PIER, SPRING, BG_DEPTH = 17, 40, 15     # how wide a pier is, how high the way through, how thick it all is
LAP = 13                                # how much of a pier stands on the wall beside the gate (the rest is in the way)
BG_W, BG_H = 136, 148
BG_ANCHOR = (60, 112)
TOP_V = 74


def pier(f, u0, face, trim, style):
    t, hi, lo = trim
    u1 = u0 + PIER - 1
    f.rect(u0, 0, u1, 51, lambda u, v: face(u - u0 + 20, v))
    for v in range(8, 51):                                                   # lit edge, dark edge
        f.dot(u0, v, mix(face(20, v), c("ffffff"), 0.2))
        f.dot(u1, v, scale(face(u1 - u0 + 20, v), 0.7))
    f.rect(u0 - 1, 0, u1 + 1, 6, lambda u, v: hi if v == 6 else lo if v == 0 else t)
    f.rect(u0 - 1, 46, u1 + 1, 51, lambda u, v: hi if v == 51 else lo if v == 46 else t)
    if style == "loading_docks":
        f.rect(u0, 7, u1, 15, lambda u, v: c("f0b830") if (u + v) % 8 < 4 else INK)
    elif style == "condemned_wing":
        f.rect(u0, 28, u1, 31, lambda u, v: c("f0c030") if (u + v) % 6 < 3 else INK)
    elif style == "cubicle_farm":
        f.rect(u0 + 5, 14, u0 + 11, 38, c("2c4a64"))
        f.rect(u0 + 6, 15, u0 + 7, 37, c("a8d4f0"))
    elif style == "showroom":
        f.rect(u0, 20, u1, 26, c("f4c430"))
    elif style == "ashgate":
        for v in range(8, 44, 12):
            f.rect(u0, v, u0 + 5, v + 4, t)
            f.rect(u1 - 5, v + 6, u1, v + 10, t)
    else:                                                                    # iron straps
        for v in (17, 35):
            f.rect(u0, v, u1, v + 1, IRON)
            f.dot(u0 + 2, v + 1, IRON_HI)
            f.dot(u1 - 2, v + 1, IRON_HI)


def boss_gate(style, cells, mirrored):
    face, trim, _bars, _light = S[style]
    t, hi, lo = trim
    span = cells * 16
    w = span + LAP * 2
    f = Pic(w + 4, TOP_V)
    a, b = 2 + PIER, 1 + w - PIER                                             # the way through, first and last u
    mid = (a + b) // 2
    for u in range(a - 1, b + 2):                                              # a shallow arch under a stepped head
        k = (u - mid) / max(1, (b - a) / 2)
        under = SPRING - 6 + int(5 * max(0.0, 1 - k * k) ** 0.5)
        for v in range(under, 51):
            edge = v < under + 3
            f.dot(u, v, lo if v == under else (hi if v == under + 2 else t) if edge else face(u + 3, v + 2))
        f.rect(u, 48, u, 50, lambda _u, v: hi if v == 50 else lo if v == 48 else t)
    f.rect(mid - 11, 51, mid + 11, 61, lambda u, v: hi if v == 61 or u == mid - 11 else lo if v == 51 or u == mid + 11 else t)   # the block the skull hangs on
    pier(f, 2, face, trim, style)
    pier(f, w + 2 - PIER, face, trim, style)
    badge = Pic(w + 4, TOP_V)
    skull(badge, mid, 47, c("e0d8c0"), c("8c8470"))
    out = Image.new("RGBA", (BG_W, BG_H), (0, 0, 0, 0))
    solid(f, out, BG_ANCHOR, BG_DEPTH)
    bowls = Pic(w + 4, TOP_V)                                                 # what the fires burn in (the flames are the game's)
    for u in (2 + PIER // 2, w + 1 - PIER // 2):
        bowls.rect(u - 2, 52, u + 2, 53, IRON_LO)
        bowls.rect(u - 5, 54, u + 5, 56, lambda _u, v: IRON_HI if v == 56 else IRON)
    solid(bowls, out, (BG_ANCHOR[0] + 4, BG_ANCHOR[1] - 2), 7)
    solid(badge, out, BG_ANCHOR, 2)
    slant(badge, out, (BG_ANCHOR[0] - 1, BG_ANCHOR[1] + 0), 0)
    out = ms.outline(out)
    return out.transpose(Image.FLIP_LEFT_RIGHT) if mirrored else out


# --- The way out of a floor ---------------------------------------------------------------------

EX_W, EX_H, EX_ANCHOR, EX_DEPTH = 72, 104, (31, 84), 9
EX_FLAT, EL, ER, ETOP = 50, 12, 37, 37   # the doorway's flat width, and the way through: u from EL to ER, v up to ETOP


def steps_down(f, style, light):
    t, hi, lo = S[style][1]
    mid = (EL + ER) // 2
    f.rect(EL, 0, ER, ETOP, lambda u, v: scale(S[style][0](u, v), 0.34))
    for i in range(7):                                                        # each step lower, narrower and darker
        k = 1 - i / 7.5
        half = 12 - i
        v = i * 3
        f.rect(mid - half, v, mid + half + 1, v + 2, scale(t, 0.25 + 0.75 * k))
        f.rect(mid - half, v + 2, mid + half + 1, v + 2, scale(hi, 0.25 + 0.75 * k))
    f.rect(mid - 5, 21, mid + 6, 31, c("08070c"))
    f.disc(mid, 31, 5, c("08070c"))


def steps_up(f, style, light):
    t, hi, lo = S[style][1]
    mid = (EL + ER) // 2
    f.rect(EL, 0, ER, ETOP, lambda u, v: mix(scale(S[style][0](u, v), 0.5), light, 0.12 + v / ETOP * 0.3))
    for i in range(8):
        half = 12 - i * 0.8
        v = i * 3
        f.rect(mid - half, v, mid + half + 1, v + 2, mix(scale(t, 0.62), light, i / 11))
        f.rect(mid - half, v + 2, mid + half + 1, v + 2, mix(hi, c("ffffff"), i / 11))
        f.rect(mid - half, v, mid + half + 1, v, mix(lo, light, i / 14))
    f.rect(mid - 6, 24, mid + 7, 36, mix(light, c("ffffff"), 0.35))


def ladder(f, style, light, up):
    mid = (EL + ER) // 2 + 3
    for u in range(EL, ER + 1):
        for v in range(ETOP + 1):
            k = v / ETOP if up else 0.25
            f.dot(u, v, mix(scale(S[style][0](u, v), 0.32 + 0.1 * (not up)), light, 0.55 * k * k if up else 0.0))
    if up:
        f.rect(mid - 9, ETOP - 3, mid + 10, ETOP, mix(light, c("ffffff"), 0.5))
    else:
        f.disc(mid, 4, 11, c("08070c"), None, 0.42)
        for u in range(mid - 11, mid + 12):
            if abs(u - mid) > 3:
                f.dot(u, 4 + int(4.6 * max(0, 1 - ((u - mid) / 11.5) ** 2) ** 0.5), S[style][1][1])
    rail, rung = c("d0a860"), c("9a7840")
    for v in range(5 if not up else 0, ETOP + 1 if up else 26):
        for s in (-4, 4):
            f.dot(mid + s, v, rail)
            f.dot(mid + s + 1, v, scale(rail, 0.6))
        if v % 5 == 2:
            f.rect(mid - 3, v, mid + 3, v, rung)


def leaf(f, style, light):
    t, hi, lo = S[style][1]
    mid = (EL + ER) // 2
    f.rect(EL, 0, ER, ETOP, lambda u, v: lo)
    for u0, u1 in ((EL + 1, mid), (mid + 1, ER - 1)):
        f.rect(u0, 0, u1, ETOP - 1, t)
        for v0, v1 in ((3, 15), (19, 33)):
            f.rect(u0 + 2, v0, u1 - 2, v1, scale(t, 0.7))
            f.rect(u0 + 2, v0, u1 - 2, v0, hi)
    f.rect(mid, 0, mid, ETOP, INK)
    for u in (mid - 2, mid + 2):
        f.rect(u, 15, u, 18, GOLD_HI)
    f.rect(EL + 3, 21, mid - 3, 31, mix(light, t, 0.3))
    f.rect(mid + 3, 21, ER - 3, 31, mix(light, t, 0.3))


def exit_way(style, way, mirrored):
    face, trim, _bars, light = S[style]
    t, hi, lo = trim
    f = Pic(EX_FLAT, 60)
    mid = (EL + ER) // 2
    for u0 in (0, ER + 1):                                                    # jambs, head, a hood over it
        f.rect(u0, 0, u0 + 11, 43, lambda u, v: face(u - u0 + 20, v))
        f.rect(u0, 0, u0 + 11, 4, lambda u, v: hi if v == 4 else t)
    f.rect(0, ETOP + 1, EX_FLAT - 1, 45, lambda u, v: face(u, v))
    for v in range(0, ETOP + 1):
        f.rect(EL - 2, v, EL - 1, v, hi if v % 7 else lo)
        f.rect(ER + 1, v, ER + 2, v, t if v % 7 else lo)
    f.rect(EL - 2, ETOP + 1, ER + 2, ETOP + 3, lambda u, v: hi if v == ETOP + 3 else t)
    f.rect(0, 46, EX_FLAT - 1, 49, lambda u, v: hi if v == 49 else lo if v == 46 else t)
    f.rect(mid - 9, 50, mid + 10, 53, lambda u, v: hi if v == 53 else t)
    view = Pic(EX_FLAT, 60)
    if way == "door":
        leaf(view, style, light)
    elif way == "stairs_down":
        steps_down(view, style, light)
    elif way == "stairs_up":
        steps_up(view, style, light)
    else:
        ladder(view, style, light, way == "ladder_up")
    out = Image.new("RGBA", (EX_W, EX_H), (0, 0, 0, 0))
    slant(view, out, EX_ANCHOR, 4 if way == "door" else EX_DEPTH)
    solid(f, out, EX_ANCHOR, EX_DEPTH)
    # The lit plate over the door: its arrow says which way it goes (the game lights it red or green).
    plate = Pic(EX_FLAT, 60)
    plate.rect(mid - 6, 39, mid + 7, 47, INK)
    for i in range(4):
        half = 3 - i if way.endswith("up") else i
        if way == "door":
            plate.rect(mid - 1 + i, 43 - (3 - i), mid - 1 + i, 43 + (3 - i), c("ffffff"))
        else:
            plate.rect(mid - half, 42 + i - (1 if way.endswith("up") else 0), mid + half + 1, 42 + i - (1 if way.endswith("up") else 0), c("ffffff"))
    slant(plate, out, EX_ANCHOR, 0)
    out = ms.outline(out)
    return out.transpose(Image.FLIP_LEFT_RIGHT) if mirrored else out


def grille(mirrored):
    f = Pic(EX_FLAT, 60)
    for u in range(EL + 1, ER, 4):
        f.rect(u, 0, u + 1, ETOP, lambda x, v: IRON_HI if x == u else IRON)
    for v in (6, 20, 33):
        f.rect(EL, v, ER, v + 1, lambda u, y: IRON_HI if y == v + 1 else IRON_LO)
    mid = (EL + ER) // 2
    f.rect(mid - 3, 14, mid + 4, 20, GOLD)
    f.rect(mid - 3, 20, mid + 4, 20, GOLD_HI)
    f.rect(mid, 15, mid + 1, 18, INK)
    out = Image.new("RGBA", (EX_W, EX_H), (0, 0, 0, 0))
    slant(f, out, EX_ANCHOR, 2)
    return out.transpose(Image.FLIP_LEFT_RIGHT) if mirrored else out


# --- The wall either side of a road gate --------------------------------------------------------

WING, GAP = 33, 78                       # how long each is, and the gate between them
WG_W, WG_H, WG_ANCHOR, WG_DEPTH = 164, 148, (76, 104), 9


def wings(kind, mirrored):
    if kind == "drawer":
        face, (t, hi, lo) = blocks(c("4a4650"), c("26232c"), c("6e6876"), 6, 11, 7), (c("6e6876"), c("8e889a"), c("3a3642"))
    else:
        face, (t, hi, lo) = S[kind][0], S[kind][1]
    w = WING * 2 + GAP
    f = Pic(w, 62)
    top = Pic(w, 62)
    for side in (0, 1):
        for i in range(WING):                                                 # i: out from the gate
            u = WING - 1 - i if side == 0 else WING + GAP + i
            if kind == "wychwood":                                              # a palisade, its points at all heights
                h = 47 - i * 0.55 + h32(u // 5, side) % 5 - abs(u % 5 - 2) * 1.2
                f.rect(u, 0, u, h, face)
                continue
            # A wall that sweeps down from the arch to the height of what it runs into, and ends in a pier.
            end = i >= WING - 9
            h = 33 if end else 31 + 15 * max(0.0, 1 - i / (WING - 9)) ** 2
            if kind == "lowfield" and not end:
                h += h32(u // 4, 3) % 3 - 1
            f.rect(u, 0, u, h, lambda x, v: lo if end and i == WING - 9 else face(x, v))
            f.rect(u, h - 2, u, h, lambda x, v: hi if v >= h - 1 else t)
            f.rect(u, 0, u, 3, lambda x, v: t if v < 3 else hi) if kind != "lowfield" else None
        out_u = 0 if side == 0 else WING + GAP
        if kind in ("grounds", "drawer", "ashgate"):                          # a cap on the pier
            u0 = out_u if side == 0 else w - 9
            f.rect(u0, 33, u0 + 8, 35, hi)
            f.rect(u0 + 2, 36, u0 + 6, 38, t)
        if kind == "wychwood":
            for v in (12, 30):
                f.rect(out_u, v, out_u + WING - 1, v + 2, lambda x, y: hi if y == v + 2 else lo)
        # What grows over it: the place takes it back from the far end in.
        greens = {"grounds": ("1e3a22", "2f5a32", "4c7c40"), "wychwood": ("20341e", "35522a", "5a7c38"),
                  "lowfield": ("2f5a24", "4c7c30", "7ca644")}.get(kind)
        if greens:
            dark, mid_g, light = (c(g) for g in greens)
            for n in range(26):
                i = WING - 1 - (h32(n, side, 11) % WING) * (h32(n, 5) % 100) / 100
                u = WING - 1 - i if side == 0 else WING + GAP + i
                v = (24 + h32(n, side, 12) % 14) if n % 2 else h32(n, side, 13) % 9
                top.disc(u, v, 2 + h32(n, 14) % 2, mid_g if n % 3 else dark, light)
            if kind != "wychwood":
                for n in range(7):
                    top.dot(out_u + h32(n, side, 15) % WING, 20 + h32(n, 16) % 18, c("f4ecd8") if n % 2 else c("e0685c"))
    out = Image.new("RGBA", (WG_W, WG_H), (0, 0, 0, 0))
    solid(f, out, WG_ANCHOR, WG_DEPTH)
    slant(top, out, (WG_ANCHOR[0] - 1, WG_ANCHOR[1]), 0)
    out = ms.outline(out)
    return out.transpose(Image.FLIP_LEFT_RIGHT) if mirrored else out


def apron(kind, mirrored):
    """Worn ground from under the arch out to the road: full at the threshold, breaking up towards its edge."""
    out = Image.new("RGBA", (WG_W, WG_H), (0, 0, 0, 0))
    px = out.load()
    stone = {"grounds": ("8a8678", "5c5a50", "a8a494"), "wychwood": ("6a5238", "4a3826", "846a48"), "lowfield": ("8e8670", "5e563e", "aca48a"),
             "ashgate": ("74788a", "464a5a", "989cae"), "drawer": ("6a6674", "3c3946", "868092")}[kind]
    tone, lo, hi = (c(s) for s in stone)
    earth = {"grounds": c("564a38"), "wychwood": c("4e3a28"), "lowfield": c("54402a"), "ashgate": c("3c3f4e"), "drawer": c("46424e")}[kind]
    for y in range(WG_H):
        for x in range(WG_W):
            dx, dy = x - WG_ANCHOR[0], y - WG_ANCHOR[1]
            a, b = (dx + 2 * dy) / 2, (2 * dy - dx) / 2                         # along the wall, out from it
            if not -4 <= b < 46 or abs(a) > 46:
                continue
            reach = ((a / 40) ** 2 + (max(0, b) / 40) ** 2) ** 0.5
            row = int(b // 7)
            col = int((a + (row % 2) * 5 + 90) // 10)
            worn = h32(row, col, 21) % 100 / 100
            if reach + worn * 0.42 < 1.05:
                joint = b % 7 < 1 or (a + (row % 2) * 5 + 90) % 10 < 1
                shade = scale(tone, 0.88 + 0.24 * (h32(row, col, 22) % 100) / 100)
                if kind == "wychwood":                                          # logs laid across the mud
                    joint = b % 7 < 2
                px[x, y] = (lo if joint else hi if b % 7 < 2 and worn < 0.6 else shade) + (255,)
            elif reach + (h32(x // 2, y, 23) % 100) / 100 * 0.25 < 1.08:
                px[x, y] = earth + (255,)
    return out.transpose(Image.FLIP_LEFT_RIGHT) if mirrored else out


def sheet(name, w, h, columns):
    """columns: lists of pictures, top to bottom."""
    out = Image.new("RGBA", (w * len(columns), h * max(len(col) for col in columns)), (0, 0, 0, 0))
    for i, col in enumerate(columns):
        for j, pic in enumerate(col):
            out.paste(pic, (i * w, j * h))
    out.save(os.path.join(SPRITES, name))
    return out


def build():
    both = (False, True)
    return [
        sheet("boss_gates.png", BG_W, BG_H, [[boss_gate(s, n, m) for m in both for n in range(1, 6)] for s in SETS]),
        sheet("exits.png", EX_W, EX_H, [[exit_way(s, way, m) for m in both for way in WAYS] for s in SETS] + [[grille(m) for m in both]]),
        sheet("gate_wings.png", WG_W, WG_H, [[wings(k, m) for m in both] for k in WINGS]),
        sheet("gate_aprons.png", WG_W, WG_H, [[apron(k, m) for m in both] for k in WINGS]),
    ]


if __name__ == "__main__":
    made = build()
    if len(sys.argv) > 1:
        bosses, exits, wing, floor = made
        rows = [bosses.crop((0, BG_H * 2, bosses.width, BG_H * 3)), exits.crop((0, 0, exits.width, EX_H * 5))]
        under = floor.crop((0, 0, floor.width, WG_H))
        under.alpha_composite(wing.crop((0, 0, wing.width, WG_H)))
        rows.append(under)
        page = Image.new("RGBA", (max(r.width for r in rows), sum(r.height for r in rows)), c("3a4a3a") + (255,))
        y = 0
        for r in rows:
            page.alpha_composite(r, (0, y))
            y += r.height
        page.resize((page.width * 2, page.height * 2), Image.NEAREST).save(sys.argv[1])
