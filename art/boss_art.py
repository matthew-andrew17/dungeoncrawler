"""The bosses' sprite sheets (called by enemy_art.py, which holds the rig they are dressed on).

Every boss has two sheets: `<id>` and `<id>_2`, its look from half health on (`worn`), which the game
puts on when the second phase starts. Both have a pose per kind of attack (enemy_art.BOSS_POSES): a
rigged boss gets them from the rig, and one that is not a person (Gordon's truck, the Topiary Dragon,
the Gravy) reads `b.act`, `b.hit` and `b.step` and moves its own parts.

A boss should be told from its silhouette alone: no two carry the same thing or stand the same way.
"""
from __future__ import annotations

import copy
import math

import enemy_art as ea
from enemy_art import (GOLD, GOLD_LO, PAPER, PAPER_LO, STEEL, STEEL_HI, WHITE, YEW, YEW_HI, YEW_LO, coat, face,
                       held_line, hi, lo)
from make_slice import hexc

K = 14 / 6
RED, EMBER, FLAME = hexc("d8322a"), hexc("ff8a2a"), hexc("ffd860")
GHOST, GHOST_HI = hexc("6ad8c8"), hexc("d0fff4")


def both(*fns):
    """One part drawn after another."""
    fns = [fn for fn in fns if fn]

    def draw(c, b, f):
        for fn in fns:
            fn(c, b, f)
    return draw


def drops(c, x, y, pts, col, r=0.7):
    for dx, dy in pts:
        c.disc(x + dx, y + dy, r, col)


def sheet_of_paper(c, x, y, turn=0.0, w=3.0, h=3.8):
    ca, sa = math.cos(turn), math.sin(turn)
    at = lambda u, v: (x + u * ca - v * sa, y + u * sa + v * ca)
    c.poly([at(-w / 2, -h / 2), at(w / 2, -h / 2), at(w / 2, h / 2), at(-w / 2, h / 2)], PAPER)
    for v in (-1.0, 0.0, 1.0):
        c.line(at(-w / 2 + 0.6, v), at(w / 2 - 0.8, v), PAPER_LO, 0.35)


# --- Velocorp --------------------------------------------------------------------------------------

def regional_manager(worn=False):
    """Second phase: jacket off, tie round his head, sleeves rolled, and the waders have sprung a leak."""
    spec = dict(ea.regional_manager(), side=12, headroom=14, wide=3)
    if not worn:
        return spec
    shirt, tie, wet = hexc("ece8dc"), hexc("b82a2a"), hexc("8ac8d8")
    torso, head = spec["torso"], spec["head"]

    def shirtsleeves(c, b, f):
        c.rect(b.x0, b.y0, b.x1, b.y0 + 7, shirt)
        c.rect(b.x0, b.y0, b.x0 + 1, b.y0 + 7, lo(shirt, 0.8))
        for x in (b.x0 + 2, b.x1 - 3):
            c.rect(x, b.y0, x + 0.8, b.y0 + 7, hexc("3a4628"))
        for x in (b.x0 + 1, b.x1 - 2):
            c.disc(x, b.y0 + 3, 1.5, lo(shirt, 0.72), 2.0)                                   # sweat
        c.line((b.x0 + 4, b.y1 - 1), (b.x0 + 6, b.y1 - 4), hexc("20281a"), 0.7)             # the tear
        for i in range(3):
            c.disc(b.x0 + 3 - i * 1.5, b.y1 + i * 1.6, 0.7, wet)

    def headband(c, b, f):
        cx, cy = b.head
        c.rect(cx - 4.6, cy - 3, cx + 4.4, cy - 1.7, tie)
        c.poly([(cx - 4, cy - 2.6), (cx - 9, cy - 5), (cx - 8, cy - 1.8)], tie)
        c.poly([(cx - 4, cy - 2.2), (cx - 8, cy + 1.5), (cx - 6, cy + 2.2)], lo(tie))
        if f:
            c.disc(cx - 2.6, cy + 1.6, 1.0, hexc("e07060"), 0.7)
            c.disc(cx + 3.6, cy + 1.6, 0.8, hexc("e07060"), 0.7)
    return dict(spec, worn=True, sleeve=hexc("e2b090"), torso=both(torso, shirtsleeves), head=both(head, headband))


def vp_of_synergy(worn=False):
    """He carries the growth chart's red arrow like a halberd. Second phase: the arrow points the other
    way, and so does his hair."""
    spec = dict(ea.vp_of_synergy(), side=15, headroom=15)
    red, red_lo = hexc("e83a30"), hexc("9a1c1c")
    head, torso = spec["head"], spec["torso"]

    def prop(c, b, f):
        ax, ay = b.aim if b.aim != (1.0, 0.5) else (0.35, -1.0)
        n = math.hypot(ax, ay)
        ux, uy = ax / n, ay / n
        px, py = -uy, ux
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        at = lambda along, out: (hx + ux * along + px * out, hy + uy * along + py * out)
        way = -1 if b.worn else 1                                                                   # a bad quarter
        pts = [at(-7, -1.5), at(-2, 1.5), at(1.5, -1.8), at(6, 1.8), at(8, -1.0), at(11, 0)]
        for w, col in ((2.2, red_lo), (1.3, red)):
            for p, q in zip(pts, pts[1:]):
                c.line(p, q, col, w)
        end = 11 if way > 0 else -7
        c.poly([at(end - way * 1, -4), at(end + way * 5.5, 0), at(end - way * 1, 4)], red_lo)
        c.poly([at(end - way * 0.2, -2.7), at(end + way * 4, 0), at(end - way * 0.2, 2.7)], red)
        c.line(at(1.5, -1.6), at(5.6, 1.6), hi(red, 0.45), 0.4)

    spec.update(prop=prop)
    if not worn:
        return spec
    hair, skin = hexc("c8ccd4"), hexc("d9a074")

    def undone(c, b, f):
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 4, b.y0), (cx + 4, b.y0), (cx + 2, b.y1), (cx - 2, b.y1)], hexc("f4f2ec"))
            c.line((cx, b.y0 + 2), (cx + 4, b.y0 + 9), hexc("e0b830"), 1.3)                        # the tie, over a shoulder
        c.poly([(b.x0 - 1, b.y0 + 1), (b.x0 + 2, b.y0 + 1), (b.x0, b.y0 + 5)], hexc("f4f2ec"))   # a split seam

    def wild(c, b, f):
        cx, cy = b.head
        for i, (dx, dy) in enumerate(((-7, -4), (-5, -8), (-1, -9.5), (3, -8.5), (6, -6))):
            c.poly([(cx + dx * 0.4 - 1.6, cy - 3), (cx + dx, cy + dy), (cx + dx * 0.4 + 1.8, cy - 3)], hair if i % 2 else lo(hair, 0.85))
        if f:
            for ex in (cx, cx + 2):
                c.blk(ex - 0.4, cy - 0.3, 3, 3, WHITE)
                c.blk(ex + 0.2, cy, 1, 1, RED)
            c.blk(cx - 0.4, cy + 2.0, 8, 3, hexc("5a1a1a"))
            c.blk(cx - 0.2, cy + 2.0, 7, 1, WHITE)
    return dict(spec, worn=True, torso=both(torso, undone), head=both(head, wild))


def dock_master(worn=False):
    """The Docks' boss: a hobgoblin as wide as his bay doors, hi-vis stretched to splitting, with the
    freight scale's beam for a club and its iron pan still swinging off the end. Second phase: the coat
    has split, the cap is gone and he is stamped REJECTED."""
    skin, skin_lo, coat_c, coat_lo = hexc("6a7a4c"), hexc("4a5a34"), hexc("e8d030"), hexc("b0a820")
    iron, iron_hi, navy, tape = hexc("3a3c46"), hexc("7a7e8a"), hexc("2a3450"), hexc("d8dce0")

    def torso(c, b, f):
        coat(c, b, skin if worn else coat_c)
        cx = (b.x0 + b.x1) / 2 + 1
        c.disc(cx, b.y1 - 3, (b.x1 - b.x0) * 0.5, skin if worn else coat_c, 5.0)                      # the gut
        if worn:
            c.rect(b.x0 - 0.4, b.y0, b.x0 + 4, b.y1 - 1, coat_c)
            c.poly([(b.x1 - 3, b.y0), (b.x1, b.y0), (b.x1, b.y0 + 8), (b.x1 - 1.4, b.y0 + 5)], coat_lo)
            c.rect(b.x0, b.y0 + 5, b.x0 + 4, b.y0 + 6.2, tape)
            if f:
                c.line((cx - 3, b.y0 + 8.6), (cx + 5, b.y0 + 5.4), RED, 2.2)                             # REJECTED
                c.line((cx - 2, b.y0 + 8.6), (cx + 5, b.y0 + 5.8), hi(RED, 0.5), 0.5)
                c.disc(cx, b.y1 - 2.4, 0.6, skin_lo)
        else:
            c.rect(b.x0 - 1, b.y0 + 5, b.x1 + 1, b.y0 + 6.4, tape)
            c.rect(b.x0 - 1.6, b.y1 - 3, b.x1 + 1.6, b.y1 - 1.6, tape)
            if f:
                c.line((cx, b.y0), (cx, b.y1 + 1), coat_lo, 0.5)
                for y in (b.y0 + 3, b.y0 + 8, b.y1):
                    c.disc(cx, y, 0.6, navy)
        c.rect(b.x0, b.y1 + 1, b.x1, b.y1 + 2, hexc("3a2a1e"))
        if f:
            c.rect(cx - 6, b.y1 - 1, cx - 2.4, b.y1 + 4, hexc("a07a4a"))                                   # the clipboard
            c.rect(cx - 5.5, b.y1 - 0.2, cx - 2.9, b.y1 + 3.4, WHITE)

    def head(c, b, f):
        cx, cy = b.head
        cy += 2.5                                                                                         # no neck
        for s in (-1, 1):
            c.poly([(cx + s * 4, cy - 1.5), (cx + s * 10, cy - 4), (cx + s * 4.4, cy + 2)], skin_lo if s < 0 else skin)
        b2 = copy.copy(b)
        b2.head = (cx, cy)
        face(c, b2, skin, r=5.2, front=f, eyes=hexc("5a1010"), mouth=skin_lo)
        c.disc(cx + 0.6, cy + 3.2, 4.4, skin, 2.2)                                                         # the jaw
        if f:
            c.rect(cx - 2, cy + 2.8, cx + 4, cy + 3.4, hexc("2a3018"))
            for x in (-2, 3.4):
                c.poly([(cx + x, cy + 3.4), (cx + x + 1.6, cy + 3.4), (cx + x + 0.7, cy + 0.6)], hexc("f0e8d0"))   # tusks
        if worn:
            c.disc(cx - 1, cy - 4, 3.0, skin, 1.6)
            c.rect(cx - 5, cy - 3.6, cx + 5, cy - 2.2, tape)                                                   # a bandage
            c.disc(cx + 2.6, cy - 3, 1.0, RED)
        else:
            c.disc(cx, cy - 4, 5.2, navy, 2.4)
            c.rect(cx - 5, cy - 3.8, cx + 5, cy - 2.8, lo(navy, 0.7))
            if f:
                c.rect(cx + 1, cy - 3, cx + 7.4, cy - 2.2, hexc("141a28"))
                c.disc(cx + 1.6, cy - 4.8, 1.0, GOLD)

    def prop(c, b, f):
        tip = held_line(c, b, 13, iron, w=1.8)
        ax, ay = b.aim
        n = math.hypot(ax, ay)
        ux, uy = ax / n, ay / n
        c.line((b.hand[0] + 0.5 - ux * 4, b.hand[1] + 1 - uy * 4), (b.hand[0], b.hand[1] + 1), iron, 1.8)
        for i in range(2, 12, 2):
            c.px(b.hand[0] + 0.5 + ux * i, b.hand[1] + 1 + uy * i, GOLD)                                      # graduations
        c.disc(tip[0], tip[1], 2.4, iron)
        c.disc(tip[0] - 0.4, tip[1] - 0.4, 1.3, iron_hi)
        swing = -2.5 if b.hit else 1.5 * b.lean * -0.5
        px, py = tip[0] + swing, min(tip[1] + 6, 27)
        for s in (-3, 3):
            c.line(tip, (px + s, py), iron_hi, 0.4)
        c.disc(px, py + 0.4, 4.4, iron, 1.4)
        c.disc(px, py, 3.8, hexc("c87a2a") if worn else iron_hi, 0.8)

    rest = dict(hand=(24, 18), back_hand=(7, 20), aim=(0.7, -1.0))
    return dict(k=K, side=17, headroom=15, sleeve=skin if worn else coat_c, skin=skin, hand_col=skin_lo, arm_w=3.4,
                legs=("trousers", hexc("2a2a34")), shoes=hexc("1a1a1a"), wide=4, tall=3, head_scale=0.86,
                torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


def gordon_reach_truck(worn=False):
    """Gordon from Facilities, in the cab of the biggest reach truck in the warehouse: four wheels, a
    mast taller than the racking, and the boardroom table still on the forks. Second phase: the guard is
    crushed, the beacon is stuck on and the table has lost an end."""
    yellow, yellow_lo, black, grey = hexc("f0c020"), hexc("b08a10"), hexc("26242a"), hexc("5a5c66")
    skin, table, table_hi, vest = hexc("e8b898"), hexc("6a4024"), hexc("9a6238"), hexc("e8e030")

    def lift(b):
        """How high the forks are (units above the floor), and how far out they reach."""
        if b.act in ("", "slam"):
            return ((26, 0) if b.mood == "angry" and not b.hit else (5, 1) if b.hit else (9, 0))
        return {"charge": (2, 4 if b.hit else 0), "sweep": (12, 5 if b.hit else -1),
                "throw": (12 if b.hit else 22, 5 if b.hit else 0)}[b.act]

    def torso(c, b, f):
        dx, dy = b.lean * 0.7, b.bob * 0.5
        high, out = lift(b)
        # Straddle legs along the floor and the mast.
        c.rect(12 + dx, 25, 27 + dx, 27, grey)
        c.rect(12 + dx, 25, 27 + dx, 25.5, hi(grey))
        for x in (20, 23.4):
            c.rect(x + dx, -14, x + 1.2 + dx, 26, black)
            c.rect(x + dx, -14, x + 0.3 + dx, 26, grey)
        for y in (-14, -3, 8):
            c.rect(20 + dx, y, 24.6 + dx, y + 1.2, black)
        c.line((22.2 + dx, -13), (22.2 + dx, 26 - high), hexc("8a8e98"), 0.6)                                # the chain
        # The chassis: a counterweight with a hazard stripe.
        c.poly([(-4 + dx, 13 + dy), (17 + dx, 13 + dy), (19 + dx, 17 + dy), (19 + dx, 25), (-5 + dx, 25)], yellow_lo)
        c.poly([(-3 + dx, 13 + dy), (17 + dx, 13 + dy), (18.4 + dx, 17 + dy), (18.4 + dx, 23), (-4 + dx, 23)], yellow)
        for i in range(6):
            x = -4 + i * 4 + dx
            c.poly([(x, 25), (x + 2, 25), (x + 3.4, 22.6), (x + 1.4, 22.6)], black)
        if f:
            c.rect(3 + dx, 17 + dy, 11 + dx, 20 + dy, black)                                                      # GORDON
            for i in range(5):
                c.rect(4 + i * 1.4 + dx, 18 + dy, 4.7 + i * 1.4 + dx, 19 + dy, WHITE)
        # The cab, with Gordon in it.
        c.rect(-2 + dx, 3 + dy, 1 + dx, 14 + dy, hexc("3a3438"))                                                   # the seat
        c.rect(3 + dx, 5 + dy, 12 + dx, 13 + dy, vest)
        c.rect(3 + dx, 8.6 + dy, 12 + dx, 9.8 + dy, hexc("d8dce0"))
        if f:
            c.rect(8 + dx, 5 + dy, 9 + dx, 10 + dy, hexc("a02020"))
        up = b.mood == "angry"
        c.line((10 + dx, 6.5 + dy), (15 + dx, (3 if up else 9) + dy), vest, 1.8)
        c.disc(15.6 + dx, (2.6 if up else 9.4) + dy, 1.3, skin)
        c.line((16 + dx, 14 + dy), (17.4 + dx, 8 + dy), black, 0.9)                                              # the tiller
        # The wheels.
        for x, r in ((1, 4.4), (14, 3.4), (26, 2.2)):
            y = 28.4 - r
            c.disc(x + dx, y, r, black)
            c.disc(x + dx, y, r * 0.55, grey)
            a = b.hem * 0.8 + b.lean
            c.line((x + dx - math.cos(a) * r * 0.5, y - math.sin(a) * r * 0.5),
                   (x + dx + math.cos(a) * r * 0.5, y + math.sin(a) * r * 0.5), hi(grey, 0.5), 0.5)

    def head(c, b, f):
        dx, dy = b.lean * 0.7, b.bob * 0.5
        b2 = copy.copy(b)
        b2.head = (8 + dx, 0.5 + dy)
        cx, cy = b2.head
        face(c, b2, skin, r=4.4, front=f, mouth=hexc("8a4a3a"))
        c.disc(cx, cy - 3.8, 3.6, hexc("8a8a8a"), 1.0)                                                           # the comb-over
        if f:
            for x in (cx - 0.6, cx + 2.2):
                c.rect(x - 0.8, cy - 0.8, x + 1.4, cy + 1, black)                                                 # specs
                c.rect(x - 0.2, cy - 0.3, x + 0.8, cy + 0.5, hexc("ff7050") if b.mood == "angry" else hexc("bfe0f0"))

    def cage(c, b, f):
        """In front of Gordon: the overhead guard and the beacon, the forks and what is on them."""
        dx, dy = b.lean * 0.7, b.bob * 0.5
        high, out = lift(b)
        sag = 3.0 if worn else 0.0
        c.line((-2 + dx, 14 + dy), (-2 + dx, -7 + dy), black, 1.0)
        c.line((17 + dx, 14 + dy), (17 + dx - sag, -7 + dy + sag), black, 1.0)
        c.line((-3 + dx, -7.6 + dy), (18 + dx - sag * 0.5, -7.6 + dy + sag), black, 1.6)
        c.rect(4 + dx, -9.6 + dy, 9 + dx, -8 + dy, black)
        lit = worn or b.mood == "angry"
        if lit:
            c.disc(6.5 + dx, -11 + dy, 3.4, hexc("ffb040"), 2.6)
        c.disc(6.5 + dx, -11 + dy, 2.0, hexc("ff5020") if lit else hexc("ff8020"), 1.8)
        y = 26 - high
        x = 25 + dx + out
        c.rect(24 + dx, y - 5, 26 + dx + out, y + 1, grey)                                                         # the carriage
        c.rect(x, y, x + 15, y + 1.2, STEEL)
        c.rect(x, y + 1.2, x + 15, y + 1.6, lo(STEEL, 0.6))
        end = 9.5 if worn else 17
        if b.act == "throw" and b.hit:
            return                                                                                               # it has gone
        c.rect(x + 1, y - 4.6, x + end, y - 2.6, table)
        c.rect(x + 0.4, y - 5.2, x + end + 0.4, y - 4.4, table_hi)
        for lx in (2, 13):
            if lx < end:
                c.rect(x + lx, y - 2.6, x + lx + 1.4, y - 0.2, lo(table, 0.8))
        if worn:
            c.poly([(x + end, y - 5.2), (x + end + 3, y - 4), (x + end + 0.6, y - 3.4), (x + end + 2.4, y - 2.4), (x + end, y - 2.4)], table_hi)
        for i in range(2 if worn else 4):                                                                       # name plates
            c.rect(x + 2 + i * 3.6, y - 6.4, x + 4 + i * 3.6, y - 5.4, WHITE)

    def smoke(c, b, f):
        for i in range(3):
            c.disc(-6 - i * 2.4 + b.bob, 12 - i * 4, 1.6 + i * 0.6, hexc("4a464e") if i % 2 else hexc("6a666e"))
    return dict(k=K, side=18, headroom=18, leg=0, sleeve=vest, skin=skin, hand_col=skin, noarms=True, legs=("none",), shoes=None,
                head_scale=1.0, torso=both(torso, smoke) if worn else torso, head=head, grip=cage,
                attack="overhead")


# --- Gravemark -------------------------------------------------------------------------------------

def lady_hollowmere(worn=False):
    """Second phase: the hair is down, the pearls are off and she is no longer pretending to be alive."""
    spec = dict(ea.lady_hollowmere(), side=7, headroom=9, tall=2)
    if not worn:
        return spec
    hair, gown = hexc("1c1018"), hexc("5a1838")
    head, torso = spec["head"], spec["torso"]

    def haunted(c, b, f):
        for i, x in enumerate((-4, 0, 5, 9, 13)):                                                                  # cold light, coming up the hem
            c.poly([(b.x0 + x - 2.6, 28.6), (b.x0 + x + 2.6, 28.6), (b.x0 + x + 0.6 + b.hem, 21 + (i % 2) * 3)], GHOST if i % 2 else lo(GHOST, 0.7))
        for x in (b.x0 + 2, b.x1 - 3):
            c.line((x, b.y0 + 4), (x + 1, b.y1), GHOST, 0.5)

    def loose(c, b, f):
        cx, cy = b.head
        for x0, x1, y1 in ((-5, -2.6, 13), (3, 5.4, 11)):
            c.poly([(cx + x0 + 1, cy - 4), (cx + x1, cy - 3), (cx + x1 + 0.6, cy + y1), (cx + x0 - 1 + b.hem, cy + y1 - 2)], hair)
        if f:
            for ex in (cx, cx + 2):
                c.blk(ex - 0.4, cy - 0.3, 3, 3, GHOST)
                c.blk(ex, cy, 1, 1, GHOST_HI)
                c.line((ex, cy + 1), (ex - 0.2, cy + 3.6), hexc("2a1a30"), 0.4)                                       # run mascara
    return dict(spec, worn=True, skin=hexc("c8dcdc"), sleeve=hexc("c8dcdc"), hand_col=hexc("c8dcdc"), legs=("skirt", gown, 5),
                torso=both(torso, haunted), head=both(head, loose))


def ossuary_curator(worn=False):
    """He carries the long-case clock on his back and somebody's skull in his hand. Second phase: the
    clock's door hangs open, and so does his waistcoat, and there is one mechanism between them."""
    spec = dict(ea.ossuary_curator(), side=6, headroom=13)
    case, case_lo, dial = hexc("6a3e22"), hexc("442614"), hexc("f0e8cc")
    torso, head = spec["torso"], spec["head"]

    def clock(c, b, f):
        x, y = b.x0 - 5 + b.lean * 0.3, b.y0 - 13
        c.rect(x, y + 3, x + 8, b.y1 + 3, case_lo)
        c.rect(x + 0.6, y + 3, x + 7.4, b.y1 + 2.4, case)
        c.poly([(x - 1, y + 3), (x + 4, y - 2), (x + 9, y + 3)], case_lo)
        c.disc(x + 4, y - 1.6, 1.2, GOLD)
        c.disc(x + 4, y + 6.6, 3.5, GOLD_LO)
        c.disc(x + 4, y + 6.6, 2.9, GHOST_HI if worn else dial)
        a = {"slam": -90, "sweep": 0 if b.hit else 180}.get(b.act, -60) + b.step * 30
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        c.line((x + 4, y + 6.4), (x + 4 + ca * 2.2, y + 6.4 + sa * 2.2), hexc("201a1a"), 0.6)
        c.line((x + 4, y + 6.4), (x + 4, y + 4.8), hexc("201a1a"), 0.6)
        c.rect(x + 1.6, y + 12, x + 6.4, b.y1 + 1, hexc("20161a"))
        swing = {0: -1, 1: 1}[b.step % 2] if b.act else 0
        c.line((x + 4, y + 12), (x + 4 + swing, b.y1 - 2), GOLD, 0.5)
        c.disc(x + 4 + swing, b.y1 - 1.4, 1.5, GOLD)
        if worn:
            c.poly([(x - 3.5, y + 11), (x + 0.6, y + 12.4), (x + 0.6, b.y1 + 1), (x - 3.5, b.y1 + 3)], case)      # the door

    def works(c, b, f):
        if not f:
            clock(c, b, f)
            return
        if worn:
            cx = (b.x0 + b.x1) / 2 + 1
            c.rect(cx - 3, b.y0 + 2, cx + 3, b.y1 - 1, hexc("1c1418"))
            for y in range(4):
                c.line((cx - 3, b.y0 + 3 + y * 2), (cx + 3, b.y0 + 2.6 + y * 2), hexc("e8e0cc"), 0.5)                     # ribs
            for gx, gy, r in ((cx - 0.8, b.y0 + 5, 1.8), (cx + 1.6, b.y0 + 7.4, 1.4)):
                c.disc(gx, gy, r, GOLD)
                c.disc(gx, gy, r * 0.4, hexc("3a2a14"))

    def wound(c, b, f):
        if f:
            cx, cy = b.head
            c.disc(cx + 2, cy, 1.6, hexc("20161a"))                                                              # the monocle's gone
            c.disc(cx + 2, cy, 0.8, GHOST_HI)
            c.disc(cx - 0.2, cy + 0.2, 0.7, GHOST_HI)
    spec.update(torso=both(torso, works), back_prop=lambda c, b, f: clock(c, b, f) if f else None)
    # The strap that holds it on.
    spec["torso"] = both(spec["torso"], lambda c, b, f: c.line((b.x0 + 1, b.y0 + 1), (b.x1 - 2, b.y1 - 2), case_lo, 0.9) if f and not worn else None)
    if worn:
        spec.update(worn=True, head=both(head, wound))
    return spec


def topiary_dragon(worn=False):
    """The Groundskeeper's masterpiece, on four clipped legs: a neck like a gatepost, a crest of clipped
    cones, wings like hedge buttresses and a tail that ends in a finial. Second phase: it has been
    losing leaves, the wire shows and every berry on it is lit."""
    wire, berry, dead = hexc("8a8e98"), hexc("ff3a3a"), hexc("8a5a2a")
    leaf, leaf_lo, leaf_hi = (hexc("5e6a30"), hexc("3a4420"), hexc("a8883a")) if worn else (YEW, YEW_LO, YEW_HI)

    def ball(c, x, y, rx, ry=None, salt=0):
        ry = rx if ry is None else ry
        c.disc(x, y, rx, leaf_lo, ry)
        c.disc(x + 0.4, y - 0.4, rx - 0.6, leaf, ry - 0.6)
        for i in range(int(4 + rx)):
            a = (i * 97 + salt * 31) % 360
            r = 0.35 + 0.4 * ((i * 53 + salt) % 10) / 10
            px, py = x + math.cos(math.radians(a)) * rx * r, y + math.sin(math.radians(a)) * ry * r
            c.blk(px, py, 2, 1, leaf_hi if i % 3 else leaf_lo)

    def bare(c, x, y, r):
        """A patch with the leaves gone: the frame underneath."""
        c.disc(x, y, r, hexc("1c2014"))
        for d in (-0.5, 0.3):
            c.line((x - r * 0.8, y + r * d), (x + r * 0.8, y + r * d - 0.6), wire, 0.35)
            c.line((x + r * d, y - r * 0.8), (x + r * d + 0.4, y + r * 0.8), wire, 0.35)

    def stance(b):
        """(body dy, front dy, neck and head points, wing lift, tail points)."""
        tail = [(1, 18), (-4, 20), (-9, 19), (-12, 15), (-12, 10)]
        neck = [(21, 12), (24, 6), (25, 0), (27, -5)]
        wing = 0.35
        dy = b.bob * 0.6
        if b.act == "sweep":
            if b.hit:
                tail = [(2, 20), (-4, 24), (-9, 26), (-13, 26), (-16, 25)] if b.step else [(1, 16), (-6, 12), (-12, 12), (-15, 15), (-17, 19)]
                neck = [(21, 13), (25, 9), (28, 5), (31, 2)]
            else:
                tail = [(1, 14), (-3, 8), (-4, 1), (-1, -5), (4 + b.step, -9)]
                neck = [(20, 12), (22, 6), (21, 0), (22, -5)]
        elif b.act == "throw":
            neck = [(22, 13), (27, 10), (31, 8), (35, 8)] if b.hit else [(20, 11), (19, 4), (17, -1), (20, -6 - b.step)]
            wing = 0.1 if b.hit else 0.6
        elif b.act == "charge":
            neck = [(22, 14), (27, 12), (31, 9), (34, 6)] if b.hit else [(21, 16), (25, 13), (27, 9), (29, 5)]
            wing = 1.0 if b.hit else 0.0
            dy += -3 if b.hit else 3
            tail = [(1, 16), (-5, 14), (-10, 14), (-14, 13), (-16, 11)] if b.hit else tail
        elif b.mood == "angry":
            neck = [(22, 14), (27, 12), (30, 13), (33, 15)] if b.hit else [(20, 9), (22, 1), (24, -6), (27, -10)]
            wing = 0.2 if b.hit else 1.0
        return dy, neck, wing, tail

    def wings(c, dy, lift, near):
        x, y = (12, 11 + dy) if near else (15, 10 + dy)
        up = 6 + lift * 13
        span = [(x + 4, y), (x + 3, y - up * 0.7), (x - 2, y - up), (x - 9, y - up * 0.82), (x - 14, y - up * 0.45),
                (x - 10, y - up * 0.3), (x - 6, y - 1), (x - 3, y + 2)]
        c.poly(span, leaf_lo)
        if near:
            c.poly([(px + 0.5, py + 0.9) for px, py in span[:5]] + [(x - 6, y - 1), (x - 2, y + 1)], leaf)
        for px, py in span[1:5]:                                                                                # the ribs, clipped to points
            c.line((x, y), (px, py), wire if worn else leaf_hi, 0.45)
            c.disc(px, py, 1.4, leaf if near else leaf_lo)
        if worn and near:
            bare(c, x - 6, y - up * 0.55, 2.6)

    def torso(c, b, f):
        dy, neck, lift, tail = stance(b)
        fdx, fl, bdx, bl = b.legs
        wings(c, dy, lift, False)
        for x, dx, up, far in ((8, -bdx, bl, True), (21, bdx, bl, True), (3.5, fdx, fl, False), (17, -fdx, fl, False)):
            if b.act == "charge" and b.hit:
                dx += 4 if x > 10 else -4
            col = leaf_lo if far else leaf
            c.line((x + 0.5, 19 + dy), (x + dx, 26 - up), leaf_lo, 3.2)
            c.line((x + 0.7, 19 + dy), (x + 0.2 + dx, 26 - up), col, 2.2)
            c.disc(x + 1 + dx, 26.4 - up, 2.6, leaf_lo, 2.0)
            c.disc(x + 1.3 + dx, 26 - up, 2.0, col, 1.5)
        for i in reversed(range(len(tail) * 2 - 1)):                                                                # no gaps in it
            (x0, y0), (x1, y1) = tail[i // 2], tail[(i + 1) // 2]
            ball(c, (x0 + x1) / 2, (y0 + y1 + dy) / 2, 3.6 - i * 0.24, salt=i)
        tx, ty = tail[-1][0], tail[-1][1] + dy * 0.5
        c.poly([(tx - 3, ty), (tx, ty - 4.6), (tx + 3, ty), (tx, ty + 2.4)], leaf)                                      # the finial
        ball(c, 12, 16 + dy, 11.0, 6.4, 7)
        ball(c, 5, 17 + dy, 5.6, 5.4, 2)
        ball(c, 19, 15 + dy, 5.4, 5.8, 4)
        for i in range(5):                                                                                          # the crest
            x = 3 + i * 3.6
            c.poly([(x - 1.6, 11.5 + dy - (i > 0)), (x, 7 + dy - (i > 0)), (x + 1.6, 11.5 + dy - (i > 0))], leaf_lo if i % 2 else leaf_hi)
        for i, (x, y) in enumerate(neck[:-1]):
            ball(c, x, y + dy, 4.2 - i * 0.5, salt=i + 9)
            c.poly([(x - 4.4, y + 1 + dy), (x - 6.4, y - 3 + dy), (x - 2, y - 2 + dy)], leaf_hi if i % 2 else leaf_lo)
        wings(c, dy, lift, True)
        if worn:
            bare(c, 17, 17 + dy, 3.0)
            bare(c, 5, 15 + dy, 2.2)
            for x, y in ((-9, 28), (1, 28.4), (12, 28), (25, 28.4)):
                c.blk(x, y, 3, 1, dead)                                                                         # fallen leaves
        for x, y in ((9, 14), (14, 19), (2, 19), (21, 18)):
            c.disc(x, y + dy, 0.8 if worn else 0.5, berry if worn else hexc("b02a34"))

    def head(c, b, f):
        dy, neck, _, _ = stance(b)
        x, y = neck[-1][0], neck[-1][1] + dy
        open_ = b.mood == "angry" and (b.hit or b.act == "throw")
        jaw = 3.4 if open_ else 1.6
        c.poly([(x - 2, y - 3), (x - 9, y - 7), (x - 3, y)], leaf_lo)                                              # horns
        c.poly([(x, y - 3), (x - 5, y - 9), (x + 1.6, y - 3)], leaf_hi)
        c.poly([(x - 1, y + 1), (x + 8, y + jaw), (x + 7.4, y + jaw + 1.6), (x - 1, y + 3.6)], leaf_lo)               # the jaw
        if open_:
            c.poly([(x + 1, y + 1), (x + 8, y + 0.8), (x + 7.4, y + jaw)], hexc("ff7030") if worn else hexc("6a1420"))
        ball(c, x, y, 4.2, 3.6, 5)
        c.poly([(x + 1, y - 2), (x + 9, y - 0.6), (x + 9.4, y + 1), (x + 1, y + 2)], leaf)
        for i in range(3):
            c.poly([(x + 3.6 + i * 2, y + 0.9), (x + 4.6 + i * 2, y + 0.9), (x + 4.1 + i * 2, y + 2.4)], hexc("f0e8c8"))   # thorns
        if f and b.mood != "dead":
            c.disc(x + 1.4, y - 1.4, 1.3, hexc("40100c"))
            c.disc(x + 1.6, y - 1.4, 0.8, berry)
            c.px(x + 1.8, y - 1.8, hexc("ffd0c0"))

    return dict(k=K, side=20, headroom=17, leg=0, sleeve=leaf_lo, skin=leaf, hand_col=leaf_lo, noarms=True, legs=("none",),
                shoes=None, head_scale=1.0, torso=torso, head=head, attack="overhead")


def the_gravy(worn=False):
    """THE GRAVY: two hundred and twenty years of unwashed gravy, risen out of the great sink in one
    breaking wave, in Cousin Percival's hunting cap. A relative's hand still waves from inside it.
    Second phase: it has come to the boil, and there are more hands."""
    gravy, gravy_hi, gravy_lo, gravy_dk = hexc("7a4a22"), hexc("b0783e"), hexc("54300f"), hexc("341c08")
    if worn:
        gravy, gravy_hi, gravy_lo = hexc("94501c"), hexc("e09a48"), hexc("643410")
    tweed, skin = hexc("8a7a54"), hexc("e8bca0")

    def rise(b):
        """How tall the wave stands and how far its crest hangs over."""
        if b.act == "charge":
            return (-7, 9) if b.hit else (4, -3)
        if b.mood == "angry":
            return (-3, 7) if b.hit else (5, -2)
        return -b.bob, b.lean

    def hand(c, x, y, s=1):
        c.line((x, y + 3), (x, y), skin, 1.0)
        c.disc(x, y - 0.6, 1.3, skin)
        for d in (-1.2, 0, 1.2):
            c.line((x + d * 0.7, y - 1), (x + d * s, y - 3.4), skin, 0.5)

    def torso(c, b, f):
        up, over = rise(b)
        c.disc(16, 26, 17.0, gravy_dk, 3.6)                                                                     # the puddle it stands in
        c.disc(16.5, 25.4, 15.6, gravy_lo, 2.8)
        top = 0 - up
        c.poly([(3, 26), (4, 16), (7 + over * 0.3, top + 6), (13 + over * 0.7, top - 1), (21 + over, top), (25 + over, top + 6),
                (25 + over * 0.6, 13), (28, 20), (30, 26)], gravy_lo)
        c.disc(15.5 + over * 0.6, top + 7, 9.6, gravy_lo, 8.2)
        c.disc(16 + over * 0.6, top + 6.6, 8.6, gravy, 7.2)
        c.disc(16.5, 19, 11.4, gravy, 7.0)
        for i, (x0, w) in enumerate(((6, 2.2), (11, 1.6), (21, 2.0), (25, 1.4))):                                    # runnels
            c.line((x0 + over * 0.3, top + 9 + i), (x0 - 1 + i * 0.6, 25), gravy_lo if i % 2 else gravy_hi, w * 0.5)
        # The crest breaking over the top, with drips off the lip.
        c.disc(18 + over, top + 0.6, 7.6, gravy_hi, 2.6)
        c.disc(17 + over, top + 1.6, 7.0, gravy, 2.2)
        for i, d in enumerate((3, 5, 2)):
            c.line((22 + over + i * 1.7, top + 2), (22.4 + over + i * 1.7, top + 3 + d), gravy_hi, 0.9)
        if f:
            hand(c, 5.5, 13 + b.bob)
            if worn:
                hand(c, 26, 17 - b.bob, -1)
                hand(c, 10, 21, 1)
        if worn:
            for x, y, r in ((9, 24, 1.8), (14, 21, 1.2), (22, 23, 2.2), (27, 25, 1.4), (12, top + 10, 1.5), (3, 25, 1.2)):
                c.disc(x, y, r, gravy_hi)
                c.disc(x - 0.3, y - 0.3, r * 0.55, hexc("ffd89a"))

    def head(c, b, f):
        up, over = rise(b)
        cx, cy = 16 + over * 0.8, 7 - up
        if f:
            for ex, r in ((cx - 2.6, 2.2), (cx + 3.4, 2.6)):
                c.disc(ex, cy, r, gravy_dk)
                c.disc(ex, cy, r - 0.5, hexc("ffe9a8"))
                if b.mood == "dead":
                    c.line((ex - 1, cy), (ex + 1, cy), gravy_dk, 0.5)
                else:
                    c.disc(ex + 0.5, cy + 0.3, 0.9, RED if worn else gravy_dk)
            wide = 3.8 if b.mood == "angry" else 1.2
            c.disc(cx + 0.8, cy + 5.6, 4.6, gravy_dk, wide)
            if wide > 2:
                c.disc(cx + 0.8, cy + 6.8, 2.6, hexc("8a2a1a"), 1.4)
                for t in (-3, 0, 3):
                    c.line((cx + 0.8 + t, cy + 2.6), (cx + 1 + t, cy + 5), gravy_hi, 0.6)                             # strings
        # Percival's cap, riding the crest.
        hx, hy = 15 + over, -1.6 - up
        tilt = 2.0 if worn else 0
        c.disc(hx, hy, 5.0, tweed, 2.4)
        c.disc(hx - 1, hy - 0.8, 3.0, hi(tweed, 0.2), 1.2)
        c.poly([(hx + 2, hy + 0.4), (hx + 8.6, hy + 1 + tilt), (hx + 8, hy + 2.4 + tilt), (hx + 1, hy + 2)], lo(tweed))

    spec = dict(k=K, side=9, headroom=10, leg=0, wide=4, sleeve=gravy, skin=gravy_lo, hand_col=gravy, arm_w=4.6, legs=("none",), shoes=None,
                head_scale=1.0, torso=torso, head=head, attack="overhead", rest=dict(hand=(29, 20), back_hand=(3, 20)))
    return spec


# --- The Bureau ------------------------------------------------------------------------------------

def the_great_file(worn=False):
    """The Archive's guardian: a filing room that stood up. A steel cabinet for a chest, two more for
    fists, a card index for a head and one wax seal for an eye. Second phase: every drawer is open."""
    steel, steel_lo, steel_hi, dark = hexc("6e7a72"), hexc("48524c"), hexc("9aa89c"), hexc("22282a")
    card_c, card_lo, wax = hexc("d8c88a"), hexc("a8985a"), hexc("c02a28")

    def drawer(c, x0, y0, x1, y1, out=0.0):
        if out:
            c.rect(x0 + 0.4, y0, x1 - 0.4, y1, dark)
            for i in range(int((x1 - x0) / 2)):                                                                    # what is in it
                c.rect(x0 + 1 + i * 2, y0 - 1.6 - (i * 5 % 3) * 0.6, x0 + 2.4 + i * 2, y0 + 2, PAPER if i % 2 else card_c)
            y0, y1 = y0 + out, y1 + out
        c.rect(x0, y0, x1, y1, steel_lo)
        c.rect(x0 + 0.4, y0 + 0.4, x1 - 0.6, y1 - 0.6, steel)
        c.rect(x0 + 0.4, y0 + 0.4, x1 - 0.6, y0 + 0.8, steel_hi)
        mx = (x0 + x1) / 2
        c.rect(mx - 1.6, y0 + 1.1, mx + 1.6, y0 + 2.0, card_c)
        c.rect(mx - 1.6, y1 - 1.6, mx + 1.6, y1 - 1.1, dark)

    def torso(c, b, f):
        x0, x1, y0, y1 = b.x0 - 1, b.x1 + 1, b.y0 - 1, b.y1 + 2
        c.rect(x0, y0, x1, y1, steel_lo)
        c.rect(x0, y0, x1, y0 + 0.8, steel_hi)
        n = 3
        h = (y1 - y0 - 2) / n
        if not f:
            c.rect(x0 + 1, y0 + 2, x1 - 1, y1 - 1, steel)
            for i in range(3):
                c.rect(x0 + 4, y0 + 4 + i * 2, x1 - 4, y0 + 4.6 + i * 2, steel_lo)
        else:
            for i in reversed(range(n)):
                out = 0.0
                if worn or (b.mood == "angry" and i == (b.step + (1 if b.hit else 0)) % n):
                    out = 1.8 if i < n - 1 else 1.0
                drawer(c, x0 + 1, y0 + 1.6 + i * h, x1 - 1, y0 + 1.0 + (i + 1) * h, out)
        if worn:
            c.line((x0 - 1, y0 + 2), (x1 + 1, y1 - 3), hexc("b82a34"), 1.1)                                       # red tape, snapped
            c.line((x1 + 1, y1 - 3), (x1 + 4, y1 + 1 + b.bob), hexc("b82a34"), 0.9)
            for i, (dx, dy) in enumerate(((-6, 2), (-4, 13), (21, -4), (23, 9))):
                sheet_of_paper(c, x0 + dx, y0 + dy + b.bob, 0.5 * i - 0.6)

    def head(c, b, f):
        cx, cy = b.head
        cy += 1
        c.rect(cx - 6, cy - 4, cx + 6, cy + 4, card_lo)
        c.rect(cx - 5.4, cy - 3.4, cx + 6, cy + 3.4, card_c)
        for i in range(7):                                                                                      # index tabs
            c.rect(cx - 5.4 + i * 1.7, cy - 5.4 - (i * 3 % 2), cx - 4.4 + i * 1.7, cy - 3.6, (PAPER, card_c, hexc("d88a7a"), hexc("8ab0c0"))[i % 4])
        if f:
            c.rect(cx - 5.4, cy + 2.2, cx + 6, cy + 2.8, card_lo)
            c.disc(cx + 0.8, cy - 0.2, 3.0, lo(wax, 0.7))
            c.disc(cx + 0.8, cy - 0.4, 2.5, wax if b.mood != "dead" else lo(wax, 0.5))
            if b.mood != "dead":
                c.disc(cx + 1.2, cy - 0.4, 1.2, FLAME if worn or b.mood == "angry" else hexc("f08a7a"))
            if worn:
                c.line((cx - 1, cy - 2.6), (cx + 2.4, cy + 2.2), hexc("4a0c0c"), 0.5)
                c.line((cx + 0.6, cy - 0.4), (cx + 3.4, cy - 2), hexc("4a0c0c"), 0.4)

    def fist(near):
        def draw(c, b, f):
            x, y = b.hand if near else b.back_hand
            col = 0 if near else 1
            c.rect(x - 3, y - 1, x + 4, y + 7, steel_lo)
            drawer(c, x - 2.8, y - 0.8, x + 3.8, y + 2.8)
            drawer(c, x - 2.8, y + 3, x + 3.8, y + 6.8)
            if col:
                c.rect(x - 3, y - 1, x - 2, y + 7, lo(steel_lo))
        return draw
    rest = dict(hand=(28, 17), back_hand=(3, 17))
    return dict(k=13 / 6, side=9, headroom=15, tall=6, wide=2, leg=1, sleeve=card_lo, skin=card_c, hand_col=card_lo, arm_w=3.0,
                legs=("trousers", steel_lo), shoes=dark, head_scale=1.0, torso=torso, head=head, prop=None, grip=fist(True),
                back_prop=fist(False), attack="overhead", rest=rest)


def clerk_of_records(worn=False):
    """Second phase: the ink has come up through the robe, and the stamp only says one thing."""
    spec = dict(ea.clerk_of_records(), side=15, headroom=18, tall=3)
    ink, ink_hi, red, wood = hexc("1a1a30"), hexc("4a4a8a"), hexc("c02a30"), hexc("6a4a2e")
    torso, head = spec["torso"], spec["head"]

    def prop(c, b, f):
        """The stamp: a turned handle and a block the size of a door, square to the handle."""
        ax, ay = b.aim
        n = math.hypot(ax, ay)
        ux, uy = ax / n, ay / n
        px, py = -uy, ux
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        at = lambda along, out: (hx + ux * along + px * out, hy + uy * along + py * out)
        c.line(at(-6, 0), at(8, 0), lo(wood, 0.7), 1.9)
        c.line(at(-6, 0), at(8, 0), wood, 1.2)
        c.disc(*at(-6, 0), 1.8, wood)
        c.poly([at(7, -5.5), at(7, 5.5), at(11, 6.5), at(11, -6.5)], hexc("5a3a24"))
        c.poly([at(7.6, -4.8), at(7.6, 4.8), at(10, 5.6), at(10, -5.6)], hexc("8a5c38"))
        c.poly([at(11, -6.5), at(11, 6.5), at(13.4, 6.5), at(13.4, -6.5)], ink if worn else red)
        c.line(at(12.6, -5), at(12.6, 5), ink_hi if worn else hexc("f0c0c0"), 0.6)
        if worn:
            for i, o in enumerate((-4, 0, 4)):
                x, y = at(13, o)
                c.line((x, y), (x, y + 3 + i % 2 * 2), ink, 0.8)
                c.disc(x + 0.2, y + 4 + i % 2 * 2, 0.8, ink)
    spec.update(prop=prop, rest=dict(hand=(24, 17), back_hand=(9, 18), aim=(0.3, -1.0)))
    if not worn:
        return spec

    def soaked(c, b, f):
        for i, x in enumerate((0, 3, 6, 9, 12)):
            c.line((b.x0 + x, b.y0 + 7), (b.x0 + x - 0.4, b.y1 + 2 + (i * 5 % 4)), ink, 1.5)
            c.px(b.x0 + x + 0.6, b.y0 + 10, ink_hi)
        if f:
            c.line((b.x0 + 3, b.y0 + 1.5), (b.x0 + 8, b.y0 + 4), ink, 1.0)

    def weeping(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy - 4, 4.8, ink, 1.8)
        if f:
            for ex in (cx - 1.5, cx + 2.5):
                c.disc(ex, cy, 1.6, ink, 1.0)
                c.line((ex, cy), (ex - 0.2, cy + 5), ink, 0.9)
                c.disc(ex + 0.2, cy, 0.7, FLAME)
    return dict(spec, worn=True, torso=both(torso, soaked), head=both(head, weeping))


# --- The campaign ----------------------------------------------------------------------------------

def warden_ashby(worn=False):
    """Second phase: the hat has gone, the coat is torn and the staff has been put to the fire."""
    spec = dict(ea.warden_ashby(), headroom=17, side=15)
    spec["poses"] = {"sweep": "staff", "slam": "overhead"}
    if not worn:
        return spec
    torso, head, prop = spec["torso"], spec["head"], spec["prop"]
    grey, cloth = hexc("b8b4ac"), hexc("d8d0c0")

    def torn(c, b, f):
        for x, y in ((1, 5), (8, 9)):
            c.line((b.x0 + x, b.y0 + y), (b.x0 + x + 3, b.y0 + y + 3), hexc("7a1c1c"), 0.9)
        c.line((b.x0, b.y0 + 2), (b.x1, b.y0 + 7), cloth, 1.2)

    def hatless(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy - 3.4, 5.2, lo(grey, 0.8), 2.8)
        for dx, dy in ((-6, -5), (-3, -8), (1, -8.4), (5, -6)):
            c.poly([(cx + dx * 0.5 - 1.6, cy - 3), (cx + dx, cy + dy), (cx + dx * 0.5 + 1.6, cy - 3)], grey)
        c.rect(cx - 5, cy - 2.6, cx + 4.6, cy - 1.3, cloth)
        c.disc(cx + 2.6, cy - 2, 0.9, hexc("a02020"))

    def alight(c, b, f):
        prop(c, b, f)
        ax, ay = b.aim
        n = math.hypot(ax, ay)
        # The end of the staff: just past where the brass ball is painted.
        img = ea.Cv(c.k, c.top, c.side)
        prop(img, b, f)
        box = img.img.getbbox()
        ends = [(box[2 if ax >= 0 else 0] / c.k - c.side, box[1 if ay <= 0 else 3] / c.k - c.top)] if abs(ax) > 0.3 else [
            ((box[0] + box[2]) / 2 / c.k - c.side, box[1] / c.k - c.top + 1)]
        x, y = ends[0]
        x -= ax / n * 1.5
        for r, dy, col in ((3.0, 0, hexc("e0501e")), (2.1, -1, EMBER), (1.2, -0.6, FLAME)):
            c.disc(x, y + dy, r, col, r * 1.1)
        c.poly([(x - 2, y - 1), (x - 1 - b.step, y - 6), (x + 2, y - 1)], EMBER)
    return dict(spec, worn=True, torso=both(torso, torn), head=both(head, hatless), prop=alight)


def threshing_engine(worn=False):
    """Second phase: the boiler is past the red line, the stack is alight and it has got into the wheat."""
    spec = dict(ea.threshing_engine(), side=12, headroom=14)
    if not worn:
        return spec
    torso = spec["torso"]

    def overheated(c, b, f):
        y = b.y1
        sx = b.x1 - 0.2
        for dx, h, col in ((-2.4, 6, hexc("e0501e")), (0.4, 9, EMBER), (2.6, 5, hexc("e0501e")), (0.3, 5, FLAME)):
            c.poly([(sx + dx - 1.8, y - 21), (sx + dx - b.bob, y - 21 - h), (sx + dx + 1.8, y - 21)], col)
        for x0, x1 in ((b.x0 + 2, b.x0 + 5), (b.x0 + 10, b.x0 + 13)):                                               # glowing seams
            c.line((x0, y - 6), (x1, y - 1), hexc("e0501e"), 1.0)
            c.line((x0, y - 6), (x1, y - 1), FLAME, 0.4)
        c.disc(b.x0 + 7, y - 3.4, 3.0, hexc("e0501e"))
        c.disc(b.x0 + 7, y - 3.4, 2.2, FLAME)
        c.disc(b.x0 + 7, y - 3.2, 1.2, hexc("fff6d0"))
        for x in (-6, -3, 0):                                                                                      # the hopper's caught
            c.poly([(b.x0 + x - 1.6, y - 13), (b.x0 + x - b.bob * 0.6, y - 18 + (x % 2) * 2), (b.x0 + x + 1.6, y - 13)], EMBER)
            c.poly([(b.x0 + x - 0.8, y - 13), (b.x0 + x, y - 15.6), (b.x0 + x + 0.8, y - 13)], FLAME)
    return dict(spec, worn=True, torso=both(torso, overheated))


def mr_penstock(worn=False):
    """Second phase: the helmet has cracked and what comes out of it is under pressure."""
    spec = dict(ea.mr_penstock(), side=18, headroom=16, poses={"sweep": "staff"})
    if not worn:
        return spec
    torso, head = spec["torso"], spec["head"]
    water, foam = hexc("4ab0c8"), hexc("d0f4fa")

    def jet(c, x, y, dx, dy):
        for t in range(6):
            u = t / 5
            c.disc(x + dx * u, y + dy * u + 3 * u * u, 0.8 + u * 0.8, water)
        for t in range(6):
            u = t / 5
            c.disc(x + dx * u, y + dy * u + 3 * u * u - 0.3, 0.3 + u * 0.5, foam)

    def leaking(c, b, f):
        jet(c, b.x0, b.y0 + 2, -7, -3)
        jet(c, b.x0 + 3, b.y1 - 1, -6, 4)
        c.disc((b.x0 + b.x1) / 2 + 1, b.y0 + 6.2, 1.9, RED)

    def cracked(c, b, f):
        cx, cy = b.head
        jet(c, cx + 2, cy - 7, 5, -4)
        if f:
            c.disc(cx + 1.4, cy - 0.2, 2.8, water)
            c.disc(cx + 1.4, cy + 0.8, 2.4, hexc("2a7a90"), 1.6)
            for dx, dy in ((-2, -2.4), (2.6, -1.6), (-1, 2.6), (2, 2.2)):
                c.line((cx + 1.4, cy - 0.2), (cx + 1.4 + dx, cy - 0.2 + dy), foam, 0.35)
            for ex in (cx + 0.2, cx + 2.2):
                c.blk(ex, cy - 1.2, 2, 2, hexc("ff4a2a"))
            c.line((cx + 1, cy + 2.4), (cx + 1.6, cy + 7), water, 1.0)
    return dict(spec, worn=True, torso=both(torso, leaking), head=both(head, cracked))


def the_founder(worn=False):
    """Second phase: he has split along the casting seams, the hat is stove in and something under the square is alight in him."""
    spec = dict(ea.the_founder(), poses={"sweep": "cleave"})
    if not worn:
        return spec
    torso, head = spec["torso"], spec["head"]
    hot, core = hexc("ff6a2a"), hexc("ffd87a")

    def seam(c, pts):
        for a, b in zip(pts, pts[1:]):
            c.line(a, b, hexc("2a1410"), 1.3)
        for a, b in zip(pts, pts[1:]):
            c.line(a, b, hot, 0.8)
            c.line(a, b, core, 0.3)

    def split(c, b, f):
        seam(c, [(b.x0 + 2, b.y0), (b.x0 + 5, b.y0 + 4), (b.x0 + 3, b.y0 + 8), (b.x0 + 6, b.y1)])
        seam(c, [(b.x1 - 1, b.y0 + 3), (b.x1 - 4, b.y0 + 7), (b.x1 - 2, b.y1 + 2)])

    def stove_in(c, b, f):
        cx, cy = b.head
        c.poly([(cx - 1, cy - 14), (cx + 6, cy - 14), (cx + 5, cy - 8.6), (cx + 1.6, cy - 10)], hexc("241812"))
        seam(c, [(cx + 1.4, cy - 10.4), (cx - 1, cy - 7), (cx + 0.6, cy - 5)])
        if f:
            seam(c, [(cx + 3.6, cy - 3), (cx + 2.4, cy + 0.6), (cx + 3.8, cy + 3)])
            for ex in (cx - 0.6, cx + 2.2):
                c.blk(ex, cy - 0.6, 3, 2, core)
    return dict(spec, worn=True, torso=both(torso, split), head=both(head, stove_in))


def chair_calloway(worn=False):
    """Second phase: the pin is out, the hair is down, and the charter is out of her coat and open for everyone to see."""
    spec = dict(ea.chair_calloway(), poses={"sweep": "cleave"})
    if not worn:
        return spec
    torso, head = spec["torso"], spec["head"]
    silver, vellum, wax = hexc("d8dce6"), hexc("f0dca0"), hexc("c02438")

    def charter(c, b, f):
        x, y = b.x0 - 1, b.y0 + 5
        c.poly([(x - 5, y - 1), (x + 4, y - 3), (x + 5.4, y + 9), (x - 4, y + 10.4)], hexc("8a6a34"))
        c.poly([(x - 4.2, y - 0.4), (x + 3.4, y - 2.1), (x + 4.6, y + 8.3), (x - 3.2, y + 9.4)], vellum)
        for i in range(4):
            c.line((x - 3, y + 1.4 + i * 1.7), (x + 2.8 - (i % 2), y + 0.4 + i * 1.7), hexc("6a5030"), 0.35)
        c.disc(x + 2.2, y + 7.4, 1.6, wax)

    def loose(c, b, f):
        cx, cy = b.head
        for dx, tx, ty in ((-3.6, -6.6, 9), (-4.6, -9, 6), (3.4, 6, 8)):
            c.line((cx + dx, cy - 2), (cx + tx, cy + ty * 0.5), hexc("a8aebe"), 1.8)
            c.line((cx + dx, cy - 2), (cx + tx, cy + ty * 0.5), silver, 1.1)
            c.line((cx + tx, cy + ty * 0.5), (cx + tx - 1, cy + ty), silver, 0.7)
        if f:
            for ex in (cx - 0.6, cx + 2.2):
                c.blk(ex, cy - 0.6, 2, 2, hexc("ffcf5a"))
    return dict(spec, worn=True, torso=both(torso, charter), head=both(head, loose))


BOSSES = {
    "regional_manager": regional_manager, "vp_of_synergy": vp_of_synergy, "dock_master": dock_master,
    "gordon_reach_truck": gordon_reach_truck, "lady_hollowmere": lady_hollowmere, "ossuary_curator": ossuary_curator,
    "topiary_dragon": topiary_dragon, "the_gravy": the_gravy, "the_great_file": the_great_file,
    "clerk_of_records": clerk_of_records, "warden_ashby": warden_ashby, "threshing_engine": threshing_engine,
    "mr_penstock": mr_penstock, "the_founder": the_founder, "chair_calloway": chair_calloway,
}


def specs() -> dict[str, dict]:
    out = {}
    for name, make in BOSSES.items():
        out[name] = dict(make(False), boss=True)
        out[name + "_2"] = dict(make(True), boss=True, worn=True)
    return out
