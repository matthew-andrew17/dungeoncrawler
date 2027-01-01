"""Enemy sprite sheets for the later biomes (docs/ART_DIRECTION.md "Enemies"), called by make_slice.py.

One parametric humanoid rig, dressed per enemy: a costume (torso, head, legs or skirt, props) and an
attack style that picks the wind-up and strike poses. Everything is drawn in "units" of the 32 px
contestant frame and rendered at the enemy's own size, k = body_radius / 6, so a Middle Manager (radius
8) is painted natively at 43 px and a boss (radius 14) at 75 px, never scaled up in game. Bosses get
finer detail by drawing at fractions of a unit.

Each sheet has the animations EnemyBase plays: idle, run, windup, attack, recover (and the _alt ones), hurt, death; front and back
views facing right (the game mirrors them).
"""
from __future__ import annotations

import math
import os
import re

from PIL import Image, ImageDraw

import make_slice as ms
from make_slice import hexc, mix, scale

UNIT = 32
EYE = hexc("1d1626")
WHITE = hexc("f4f2ec")
GOLD, GOLD_LO = hexc("d4af37"), hexc("9c7c22")
PAPER, PAPER_LO = hexc("f2f0e8"), hexc("c9c4b6")
STEEL, STEEL_HI = hexc("b8bec8"), hexc("eef0f4")


def lo(c, k=0.72):
    return scale(c, k)


def hi(c, t=0.3):
    return mix(c, (255, 255, 255), t)


# --- Canvas in units -------------------------------------------------------------------------------

class Cv:
    """A frame drawn in 32-unit coordinates and rendered at k pixels per unit."""

    def __init__(self, k: float, top: float = 0.0, side: float = 0.0):
        """top: headroom in units above unit 0 (tall bosses), which makes the frame taller.
        side: extra units on both sides (long weapons), which makes it wider."""
        self.k = k
        self.top = top
        self.side = side
        self.size = math.ceil((UNIT + 2 * side) * k - 1e-6)
        self.h = math.ceil((UNIT + top) * k - 1e-6)
        self.img = Image.new("RGBA", (self.size, self.h), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.img)

    def p(self, x: float, y: float) -> tuple[float, float]:
        return ((x + self.side + 0.5) * self.k - 0.5, (y + self.top + 0.5) * self.k - 0.5)

    def anchor(self, x: float, y: float) -> tuple[int, int]:
        """The pixel at the lower right of unit (x, y): hand anchors."""
        return (round((x + self.side + 1) * self.k), round((y + self.top + 1) * self.k))

    def rect(self, x0, y0, x1, y1, col):
        k = self.k
        x0, x1 = x0 + self.side, x1 + self.side
        y0, y1 = y0 + self.top, y1 + self.top
        a, b = math.floor(x0 * k + 1e-6), math.floor(y0 * k + 1e-6)
        c, d = math.ceil((x1 + 1) * k - 1e-6) - 1, math.ceil((y1 + 1) * k - 1e-6) - 1
        if c >= a and d >= b:
            self.draw.rectangle([a, b, c, d], fill=col + (255,))

    def dot(self, x, y, col):
        self.rect(x, y, x, y, col)

    def px(self, x, y, col):
        """One real pixel at a unit position: fine detail on big sprites."""
        X, Y = math.floor((x + self.side) * self.k + 1e-6), math.floor((y + self.top) * self.k + 1e-6)
        if 0 <= X < self.size and 0 <= Y < self.h:
            self.img.putpixel((X, Y), col + (255,))

    def disc(self, cx, cy, r, col, ry=None):
        ry = r if ry is None else ry
        pcx, pcy = self.p(cx, cy)
        rx, rry = r * self.k, ry * self.k
        for y in range(int(pcy - rry - 2), int(pcy + rry + 3)):
            for x in range(int(pcx - rx - 2), int(pcx + rx + 3)):
                if ((x - pcx) / max(rx, 0.01)) ** 2 + ((y - pcy) / max(rry, 0.01)) ** 2 <= 1.0:
                    if 0 <= x < self.size and 0 <= y < self.h:
                        self.img.putpixel((x, y), col + (255,))

    def blk(self, x, y, w: int, h: int, col):
        """A block of w x h real pixels at a unit position (faces stay crisp at every size)."""
        X, Y = math.floor((x + self.side) * self.k + 1e-6), math.floor((y + self.top) * self.k + 1e-6)
        self.draw.rectangle([X, Y, X + w - 1, Y + h - 1], fill=col + (255,))

    def poly(self, pts, col):
        self.draw.polygon([self.p(x, y) for x, y in pts], fill=col + (255,))

    def line(self, p0, p1, col, w: float = 2.0):
        (x0, y0), (x1, y1) = self.p(*p0), self.p(*p1)
        bw = max(1, round(w * self.k))
        steps = max(int(max(abs(x1 - x0), abs(y1 - y0))), 1)
        for i in range(steps + 1):
            x = round(x0 + (x1 - x0) * i / steps)
            y = round(y0 + (y1 - y0) * i / steps)
            self.draw.rectangle([x, y, x + bw - 1, y + bw - 1], fill=col + (255,))


# --- The rig ---------------------------------------------------------------------------------------

class Body:
    """Where the parts of one pose sit, in units (facing right, feet at y 28)."""

    def __init__(self, spec: dict, pose: dict):
        self.bob = pose.get("bob", 0)
        self.lean = pose.get("lean", 0)
        self.bow = pose.get("bow", 0)
        tall = spec.get("tall", 0)
        wide = spec.get("wide", 0)
        # Longer legs: everything above the hips moves up (bosses: see the volume pass).
        leg = spec.get("leg", 2 if spec["k"] >= 2 else 0)
        self.bob -= leg
        self.hip = 22 + self.bob
        shift = self.lean + self.bow // 2
        self.x0, self.x1 = 10 - wide + shift, 21 + wide + shift
        self.y0 = 12 + self.bob - tall + self.bow // 2
        self.y1 = 21 + self.bob
        self.head = (16 + self.lean + pose.get("head_dx", 0) + int(self.bow * 1.5),
                     7 + self.bob - tall + self.bow + pose.get("head_dy", 0))
        self.sh_front = (self.x1 - 1, self.y0 + 1)
        self.sh_back = (self.x0 + 0.5, self.y0 + 1)
        h = pose.get("hand", (22, 19))
        b = pose.get("back_hand", (9, 19))
        self.hand = (h[0] + self.lean, h[1] + self.bob + leg // 2)
        self.back_hand = (b[0] + self.lean, b[1] + self.bob + leg // 2)
        if leg and wide:
            # Bosses hold a hand that would hang inside a wide body clear of it, so the arms read.
            hx, hy = self.hand
            if self.x1 - wide - 1 <= hx < self.x1 + 1 and hy > self.y0 + 3:
                self.hand = (self.x1 + 1, hy)
            bx, by = self.back_hand
            if self.x0 - 1 < bx <= self.x0 + wide + 1 and by > self.y0 + 3:
                self.back_hand = (self.x0 - 1, by)
        self.legs = pose.get("legs", (0, 0, 0, 0))
        self.aim = pose.get("aim", (1.0, 0.5))
        self.hem = pose.get("hem", 0)
        self.mood = pose.get("mood", "")
        # Bosses: which of its poses this is (BOSS_POSES), whether the blow is landing, which frame of
        # it, and whether this is the half-health sheet.
        self.act = pose.get("act", "")
        self.hit = pose.get("hit", False)
        self.step = pose.get("step", 0)
        self.worn = spec.get("worn", False)


def figure(spec: dict, view: str, pose: dict) -> tuple[Image.Image, tuple[int, int]]:
    c = Cv(spec["k"], headroom(spec), spec.get("side", 0))
    b = Body(spec, pose)
    front = view == "front"
    sleeve = spec["sleeve"]
    skin = spec.get("hand_col", spec["skin"])
    arm_w = spec.get("arm_w", 2.0)

    volume = spec.get("volume", spec["k"] >= 2)

    def arm(sh, hd, col, hand_col):
        def draw(cv):
            if volume:
                # A sleeve with a seam line round it, so it reads against a jacket of the same cloth,
                # and a rounded hand with a thumb instead of a block.
                cv.line((sh[0] - 0.3, sh[1] - 0.3), (hd[0] - 0.3, hd[1] - 0.3), lo(col, 0.55), arm_w + 0.6)
                cv.line(sh, hd, col, arm_w)
                cv.disc(hd[0] + 0.6, hd[1] + 1.6, 1.25, lo(hand_col, 0.8))
                cv.disc(hd[0] + 0.4, hd[1] + 1.4, 1.0, hand_col)
                cv.disc(hd[0] + 1.6, hd[1] + 0.9, 0.5, hand_col)
            else:
                cv.line(sh, hd, col, arm_w)
                cv.rect(hd[0], hd[1] + 1, hd[0] + 1, hd[1] + 2, hand_col)
        return draw

    def part(key):
        fn = spec.get(key)
        return (lambda cv: fn(cv, b, front)) if fn else None

    # The parts back to front: (kind, draw). Kinds matter only to the volume pass below.
    if front:
        steps = [("arm", arm(b.sh_back, b.back_hand, lo(sleeve), lo(skin, 0.85))), ("prop", part("back_prop")),
                 ("legs", lambda cv: legs(cv, spec, b)), ("torso", part("torso")), ("head", part("head")),
                 ("prop", part("prop")), ("arm", arm(b.sh_front, b.hand, sleeve, skin)), ("prop", part("grip"))]
    else:
        steps = [("prop", part("prop")), ("arm", arm(b.sh_front, b.hand, lo(sleeve), lo(skin, 0.85))),
                 ("prop", part("back_prop")), ("arm", arm(b.sh_back, b.back_hand, lo(sleeve), lo(skin, 0.85))),
                 ("legs", lambda cv: legs(cv, spec, b)), ("torso", part("torso")), ("head", part("head"))]
    steps = [(kind, fn) for kind, fn in steps if fn and not (kind == "arm" and spec.get("noarms"))]
    if volume:
        volume_figure(c, b, steps, spec.get("head_scale", HEAD_SCALE), spec["legs"][0] == "trousers")
    else:
        for _, fn in steps:
            fn(c)
    return c.img, c.anchor(*b.hand)


# --- The volume pass (bosses) ----------------------------------------------------------------------
# Flat cut-out shapes read as paper dolls at boss size. Bosses paint each part on its own layer and
# light it from the upper left: a rim light on the lit edges, a core shadow and a darker band on the
# far edges (from a blurred silhouette's slope), so heads read round and sleeves read as tubes. Each
# part casts a soft contact shadow onto the parts behind it, and the head is drawn smaller than the
# rig's default (HEAD_SCALE), on the neck, so a boss is about 3.5 heads tall instead of 2.8.

HEAD_SCALE = 0.84
LIGHT = (-0.55, -0.83)


def volume_figure(c: Cv, b: Body, steps, head_scale: float, taper: bool):
    k = c.k
    for kind, fn in steps:
        layer = Cv(k, c.top, c.side)
        if kind == "head":
            # Drawn at a smaller scale and pinned at the chin, so the neck and collar stay put.
            small = Cv(k * head_scale, c.top / head_scale + 2, c.side / head_scale)
            fn(small)
            ax, ay = b.head[0], b.head[1] + 4
            fx, fy = layer.p(ax, ay)
            sx, sy = small.p(ax, ay)
            layer.img.alpha_composite(small.img, (round(fx - sx), round(fy - sy)))
        else:
            fn(layer)
        if layer.img.getbbox() is None:
            continue
        if kind == "torso":
            round_shoulders(layer.img, k, taper)
        if kind != "head" or k >= 2:
            # (Small heads keep flat faces: at 1 px per unit the slope shading muddies the features.)
            shade_layer(layer.img, k, soft=kind == "prop")
        cast_shadow(c.img, layer.img, k)
        c.img.alpha_composite(layer.img)


def round_shoulders(img: Image.Image, k: float, taper: bool):
    """Clips the torso layer's two top corners to a curve: shoulders, not a box. With taper, the
    sides also narrow towards the waist."""
    x0, y0, x1, y1 = img.getbbox()
    r = max(2, round(1.6 * k))
    px = img.load()
    if taper:
        start = y0 + (y1 - y0) * 0.45
        for y in range(int(start), y1):
            cut = round((y - start) / max(1.0, y1 - start) * 0.9 * k)
            for i in range(cut):
                px[x0 + i, y] = (0, 0, 0, 0)
                px[x1 - 1 - i, y] = (0, 0, 0, 0)
    for dy in range(r):
        for dx in range(r):
            if (r - dx - 0.5) ** 2 + (r - dy - 0.5) ** 2 > r * r:
                for x in (x0 + dx, x1 - 1 - dx):
                    px[x, y0 + dy] = (0, 0, 0, 0)


def shade_layer(img: Image.Image, k: float, soft: bool = False):
    from PIL import ImageFilter
    w, h = img.size
    alpha = img.getchannel("A")
    radius = max(1.5, 1.25 * k)
    blur = alpha.filter(ImageFilter.GaussianBlur(radius))
    a, bl = alpha.tobytes(), blur.tobytes()
    px = img.load()
    norm = 255.0 / (2.2 * radius)
    lx, ly = LIGHT
    for y in range(h):
        row = y * w
        for x in range(w):
            if a[row + x] < 128:
                continue
            gx = (bl[row + min(x + 1, w - 1)] - bl[row + max(x - 1, 0)]) * 0.5
            gy = (bl[min(y + 1, h - 1) * w + x] - bl[max(y - 1, 0) * w + x]) * 0.5
            t = -(gx * lx + gy * ly) / norm      # > 0: the surface faces the light
            r, g, bb, al = px[x, y]
            if soft:
                t *= 0.6
            if t < -0.42:
                f = 0.72
            elif t < -0.14:
                f = 0.86
            elif t > 0.34:
                f = -0.16
            else:
                continue
            if f > 0:
                # Shadows lean cool, so dark cloth doesn't go muddy.
                px[x, y] = (round(r * f * 0.97), round(g * f * 0.98), min(255, round(bb * f * 1.04 + 2)), al)
            else:
                px[x, y] = (round(r + (255 - r) * -f), round(g + (250 - g) * -f), round(bb + (235 - bb) * -f), al)


def cast_shadow(under: Image.Image, layer: Image.Image, k: float):
    """Darkens what is already painted just below and right of the new layer's silhouette."""
    from PIL import ImageChops
    d = max(1, round(0.45 * k))
    shifted = ImageChops.offset(layer.getchannel("A"), d, d)
    mask = ImageChops.darker(shifted, under.getchannel("A")).point(lambda v: v * 0.32)
    shadow = Image.new("RGBA", under.size, (20, 14, 34, 0))
    shadow.putalpha(mask)
    under.alpha_composite(shadow)


def legs(c: Cv, spec: dict, b: Body):
    kind = spec["legs"][0]
    fdx, flift, bdx, blift = b.legs
    if kind == "none":  # wheels, wings or a heap: the torso draws whatever it stands on
        return
    if kind == "trousers":
        col, shoe = spec["legs"][1], spec["shoes"]
        for (lx, dx, lift, shade) in ((12, bdx, blift, 0.75), (17, fdx, flift, 1.0)):
            x = lx + dx
            c.rect(x, b.hip, x + 2, 27 - lift, scale(col, shade))
            c.rect(x, b.hip, x, 27 - lift, scale(col, shade * 0.8))
            c.rect(x, 28 - lift, x + 3, 28 - lift, scale(shoe, shade))
            if spec.get("shoe_glint"):
                c.dot(x + 2, 28 - lift, spec["shoe_glint"])
    elif kind == "rider":  # both feet planted on something that does the moving
        col, shoe = spec["legs"][1], spec["shoes"]
        for (x, shade) in ((12, 0.75), (17, 1.0)):
            c.rect(x, b.hip, x + 2, 24, scale(col, shade))
            c.rect(x, b.hip, x, 24, scale(col, shade * 0.8))
            c.rect(x, 25, x + 3, 25, scale(shoe, shade))
    elif kind == "greatcoat":  # boots under a long coat, split up the front and swinging as it walks
        col, boot = spec["legs"][1], spec["shoes"]
        for (lx, dx, lift, shade) in ((12, bdx, blift, 0.75), (17, fdx, flift, 1.0)):
            x = lx + dx
            c.rect(x, 23, x + 2, 27 - lift, scale(boot, shade))
            c.rect(x, 28 - lift, x + 3.4, 28 - lift, scale(boot, shade * 0.7))
        top, sway = b.y1 - 1, b.hem
        x0, x1 = b.x0 + 1, b.x1 - 1
        hem = min(25.5 + b.bob * 0.3, 27)
        c.poly([(x0, top), (x1, top), (x1 + 2 + sway + fdx * 0.4, hem), (x0 - 2 + sway + bdx * 0.4, hem)], col)
        for t in (0.25, 0.78):                                                                            # folds
            x = x0 + (x1 - x0) * t
            c.line((x, top + 2), (x + (t - 0.5) * 4 + sway, hem - 0.6), lo(col, 0.8), 0.5)
        c.line((x0 - 2 + sway + bdx * 0.4, hem - 0.4), (x1 + 2 + sway + fdx * 0.4, hem - 0.4), lo(col, 0.62), 0.5)
        mid = (x0 + x1) / 2 + 1.5
        c.poly([(mid, top + 2), (mid + 1.4 + sway + abs(fdx) * 0.6, hem + 1), (mid - 0.8 + sway, hem + 1)], lo(col, 0.42))
    else:  # a skirt or robe down to the floor; the hem sways when walking
        col = spec["legs"][1]
        flare = spec["legs"][2] if len(spec["legs"]) > 2 else 2
        top = b.hip - 3
        sway = b.hem
        x0, x1 = b.x0 + 1, b.x1 - 1
        c.poly([(x0, top), (x1, top), (x1 + flare + sway, 28), (x0 - flare + sway, 28)], col)
        c.poly([(x1 - 3, top), (x1, top), (x1 + flare + sway, 28), (x1 - 2 + sway, 28)], lo(col, 0.78))
        c.line((x0 + 2, top + 3), (x0 + 1 + sway, 27), lo(col, 0.85), 1)
        c.rect(x0 - flare + sway, 28, x1 + flare + sway, 28, lo(col, 0.6))
        if spec.get("shoes"):
            for dx in (fdx, bdx):
                if dx > 0:
                    c.rect(18 + dx + sway, 28, 20 + dx + sway, 28, spec["shoes"])


# --- Poses -----------------------------------------------------------------------------------------

RUN = [(2, 0, -2, 0, 0), (1, 0, -1, 1, 1), (0, 0, 0, 2, 0), (-2, 0, 2, 0, 0), (-1, 1, 1, 0, 1), (0, 2, 0, 0, 0)]

WINDUP = {
    # Slam: the prop goes up over the head.
    "overhead": [dict(bob=1, legs=(1, 0, -1, 0), hand=(19, 2), back_hand=(13, 4), aim=(0.2, -1.0), mood="angry"),
                 dict(bob=1, legs=(1, 0, -1, 0), hand=(18, 1), back_hand=(12, 3), aim=(0.1, -1.0), head_dx=-1, mood="angry")],
    # Lunge: crouched and coiled.
    "lunge": [dict(bob=2, lean=-2, legs=(2, 0, -2, 0), hand=(17, 18), back_hand=(7, 16), aim=(1.0, 0.1), mood="angry"),
              dict(bob=2, lean=-3, legs=(2, 0, -2, 0), hand=(16, 18), back_hand=(6, 16), aim=(1.0, 0.1), mood="angry")],
    # Ride: leaning back on the handlebar, then flat out over it.
    "ride": [dict(bob=1, lean=-2, hand=(23, 13), back_hand=(8, 14), mood="angry"),
             dict(bob=1, lean=-3, hand=(24, 13), back_hand=(7, 12), mood="angry")],
    # Cleave: drawn back over the rear shoulder.
    "cleave": [dict(lean=-1, legs=(2, 0, -2, 0), hand=(7, 9), back_hand=(10, 17), aim=(-0.6, -1.0), mood="angry"),
               dict(lean=-2, bob=1, legs=(2, 0, -2, 0), hand=(6, 8), back_hand=(10, 17), aim=(-0.7, -1.0), mood="angry")],
    # Throw: arm cocked back, the other hand pointing.
    "throw": [dict(lean=-1, legs=(2, 0, -2, 0), hand=(8, 9), back_hand=(23, 15), aim=(0.0, -1.0), mood="angry"),
              dict(lean=-2, legs=(2, 0, -2, 0), hand=(7, 8), back_hand=(23, 14), aim=(0.0, -1.0), mood="angry")],
    # A polite bow, blade held low behind.
    "bow": [dict(bow=2, legs=(1, 0, -1, 0), hand=(13, 21), back_hand=(10, 20), aim=(-1.0, 0.2), mood="calm"),
            dict(bow=3, legs=(1, 0, -1, 0), hand=(13, 22), back_hand=(10, 21), aim=(-1.0, 0.2), mood="calm")],
    # Spit: rears back and swells, cheeks full.
    "spit": [dict(lean=-1, head_dx=-1, head_dy=-1, hand=(19, 17), back_hand=(8, 17), mood="swell"),
             dict(lean=-2, head_dx=-2, head_dy=-1, bob=-1, hand=(18, 16), back_hand=(7, 16), mood="swell")],
    # A long staff in both hands: swung back over the shoulder, then through at waist height.
    "staff": [dict(lean=-1, legs=(2, 0, -2, 0), hand=(14, 12), back_hand=(6, 9), aim=(-1.0, -0.45), mood="angry"),
              dict(lean=-2, bob=1, legs=(2, 0, -2, 0), hand=(13, 11), back_hand=(5, 7), aim=(-1.0, -0.6), mood="angry")],
}
ATTACK = {
    "ride": [dict(lean=3, hand=(20, 13), back_hand=(5, 11), mood="angry"),
             dict(lean=3, bob=1, hand=(20, 13), back_hand=(4, 13), mood="angry")],
    "overhead": [dict(lean=1, legs=(2, 0, -2, 0), hand=(24, 10), back_hand=(20, 11), aim=(1.0, -0.4), mood="angry"),
                 dict(lean=2, bob=1, legs=(2, 0, -2, 1), hand=(25, 20), back_hand=(21, 20), aim=(1.0, 0.6), mood="angry")],
    "lunge": [dict(lean=3, legs=(3, 0, -3, 1), hand=(26, 16), back_hand=(14, 17), aim=(1.0, 0.0), mood="angry"),
              dict(lean=3, bob=1, legs=(3, 0, -3, 1), hand=(26, 17), back_hand=(14, 18), aim=(1.0, 0.1), mood="angry")],
    "cleave": [dict(lean=1, legs=(2, 0, -2, 0), hand=(24, 11), back_hand=(10, 18), aim=(1.0, -0.6), mood="angry"),
               dict(lean=2, legs=(2, 0, -2, 0), hand=(26, 17), back_hand=(11, 19), aim=(1.0, 0.2), mood="angry"),
               dict(lean=1, bob=1, legs=(2, 0, -2, 0), hand=(19, 22), back_hand=(10, 19), aim=(0.3, 1.0), mood="angry")],
    "throw": [dict(lean=1, legs=(2, 0, -2, 0), hand=(25, 12), back_hand=(10, 19), aim=(1.0, -0.2), mood="angry", thrown=True),
              dict(lean=1, legs=(2, 0, -2, 1), hand=(26, 17), back_hand=(10, 20), aim=(1.0, 0.3), mood="angry", thrown=True)],
    "bow": [dict(lean=3, legs=(3, 0, -3, 1), hand=(27, 14), back_hand=(8, 12), aim=(1.0, -0.1), mood="angry"),
            dict(lean=3, bob=1, legs=(3, 0, -3, 1), hand=(27, 15), back_hand=(8, 13), aim=(1.0, 0.0), mood="angry")],
    "spit": [dict(lean=2, head_dx=2, bob=1, hand=(22, 19), back_hand=(10, 19), mood="spit"),
             dict(lean=1, head_dx=1, hand=(22, 19), back_hand=(9, 19), mood="spit")],
    "staff": [dict(lean=1, legs=(2, 0, -2, 0), hand=(24, 13), back_hand=(17, 16), aim=(1.0, -0.35), mood="angry"),
              dict(lean=2, bob=1, legs=(3, 0, -2, 1), hand=(24, 17), back_hand=(16, 16), aim=(1.0, 0.12), mood="angry"),
              dict(lean=1, bob=1, legs=(2, 0, -2, 0), hand=(22, 19), back_hand=(14, 17), aim=(1.0, 0.45), mood="angry")],
}


# A boss has a pose for each kind of attack (BossMoves "pose"): `windup_slam`, `attack_throw`... A spec
# can swap a rig pose for another (`poses={"sweep": "staff"}`).
BOSS_POSES = {"slam": "overhead", "charge": "lunge", "sweep": "cleave", "throw": "throw"}


# --- Mob motions (attack review, second pass, 2026-12-23) ------------------------------------------
# What the body does for each attack style (EnemyDefinition.MELEE_STYLES / RANGED_STYLES): `windup` runs from rest
# to fully coiled over the telegraph, `attack` over the blow (or once per blow), `recover` is where it leaves them:
# the opening, so it has to look like one. A mob gets the motions of its data's attack_style and alt_style, so
# changing how one fights and repainting changes how it moves. Bosses keep WINDUP / ATTACK above.

def _p(hand, back, aim=(1.0, 0.0), legs=(2, 0, -2, 0), mood="angry", **more) -> dict:
    return dict(hand=hand, back_hand=back, aim=aim, legs=legs, mood=mood, **more)


SPENT = [_p((22, 22), (12, 22), (0.6, 1.0), (1, 0, -1, 0), "", lean=1, bob=1, bow=1),
         _p((22, 23), (12, 23), (0.6, 1.0), (1, 0, -1, 0), "", lean=1, bob=2, bow=1)]
STUCK = [_p((25, 22), (21, 22), (0.7, 1.0), (2, 0, -2, 0), "", lean=2, bob=2), _p((25, 22), (21, 22), (0.7, 1.0), (2, 0, -2, 0), "", lean=3, bob=3)]

MOTIONS = {
    # One dash: coil, then everything forward.
    "lunge": dict(windup=[_p((20, 18), (8, 17), lean=-1, bob=1), _p((17, 18), (7, 16), lean=-2, bob=2), _p((15, 18), (5, 15), lean=-3, bob=2)],
                  attack=[_p((26, 16), (14, 17), legs=(3, 0, -3, 1), lean=3), _p((27, 16), (13, 18), legs=(4, 0, -4, 1), lean=3, bob=1)], recover=SPENT),
    # Two in a row, sideways on: out, back, out lower.
    "double": dict(windup=[_p((22, 15), (8, 12), (1.0, -0.2), lean=-1), _p((20, 14), (6, 9), (1.0, -0.2), lean=-2, bob=1), _p((19, 14), (5, 8), (1.0, -0.2), lean=-3, bob=1)],
                   attack=[_p((28, 14), (8, 13), (1.0, -0.1), (4, 0, -3, 0), lean=3), _p((20, 15), (7, 10), (1.0, -0.2), (1, 0, -1, 1), lean=0, bob=1),
                           _p((28, 17), (9, 14), (1.0, 0.1), (5, 0, -4, 1), lean=4, bob=2), _p((27, 17), (9, 15), (1.0, 0.1), (5, 0, -4, 1), lean=4, bob=2)], recover=SPENT),
    # Down on its haunches, stretched out in the air, down on all fours.
    "pounce": dict(windup=[_p((21, 21), (10, 21), lean=-1, bob=2), _p((20, 20), (9, 20), legs=(2, 0, -3, 0), lean=-2, bob=4), _p((19, 19), (8, 19), legs=(2, 0, -3, 0), lean=-3, bob=4)],
                   attack=[_p((26, 9), (21, 8), (1.0, -0.4), (-2, 3, -4, 2), lean=2, bob=-2), _p((28, 12), (24, 12), (1.0, 0.0), (-2, 4, -5, 4), lean=3, bob=-1),
                           _p((27, 19), (22, 20), (1.0, 0.6), (3, 0, -2, 0), lean=3, bob=4)],
                   recover=[_p((25, 19), (20, 20), (1.0, 0.6), (3, 0, -2, 0), "", lean=2, bob=4), _p((23, 21), (13, 21), (1.0, 0.6), (2, 0, -2, 0), "", lean=1, bob=3)]),
    # Claws in, head down, gone; then up through the floor with both of them.
    "burrow": dict(windup=[_p((23, 21), (20, 22), (1.0, 0.8), lean=1, bow=1), _p((24, 23), (19, 21), (1.0, 0.9), lean=2, bow=3, bob=1), _p((22, 22), (21, 24), (1.0, 1.0), lean=3, bow=4, bob=3)],
                   attack=[_p((24, 13), (20, 12), (0.6, -1.0), (0, 0, 0, 0), bob=-3), _p((25, 15), (21, 14), (1.0, -0.4), bob=-1, lean=1)], recover=SPENT),
    # Wings (or a great many of them) up, then down and through.
    "swoop": dict(windup=[_p((22, 12), (9, 12), (0.6, -1.0)), _p((21, 9), (8, 9), (0.4, -1.0), lean=-1, bob=-1), _p((19, 8), (6, 8), (0.2, -1.0), lean=-2, bob=-2)],
                  attack=[_p((26, 12), (13, 11), (1.0, -0.4), (-2, 3, -4, 3), lean=3, bob=-2), _p((26, 19), (12, 20), (1.0, 0.4), (-2, 3, -4, 3), lean=3, bob=-1)], recover=SPENT),
    # Fists (or whatever they have) up, then left, right, left.
    "flurry": dict(windup=[_p((21, 15), (17, 15), (0.6, -1.0), (1, 0, -1, 0)), _p((20, 13), (17, 14), (0.4, -1.0), lean=-1, bob=1), _p((19, 13), (18, 13), (0.4, -1.0), lean=-2, bob=1)],
                   attack=[_p((28, 14), (16, 14), legs=(3, 0, -2, 0), lean=2), _p((18, 14), (28, 14), (0.4, -1.0), (1, 0, -3, 1), lean=2, bob=1),
                           _p((29, 16), (14, 15), (1.0, 0.1), (4, 0, -3, 0), lean=3, bob=1)], recover=SPENT),
    # Head down, pawing the floor; then it doesn't come up for a while.
    "charge": dict(windup=[_p((14, 19), (9, 18), (-1.0, 0.2), lean=0, bow=2), _p((12, 18), (7, 16), (-1.0, 0.0), (3, 3, -2, 0), lean=-1, bow=3),
                           _p((11, 18), (6, 15), (-1.0, 0.0), (-1, 0, -3, 0), lean=-2, bow=3, bob=1)],
                   attack=[_p((11, 17), (5, 14), (-1.0, -0.1), (4, 0, -4, 2), lean=2, bow=4), _p((12, 17), (6, 14), (-1.0, -0.1), (1, 3, 0, 0), lean=2, bow=4, bob=-1),
                           _p((11, 17), (5, 14), (-1.0, -0.1), (-4, 2, 4, 0), lean=2, bow=4), _p((12, 17), (6, 14), (-1.0, -0.1), (0, 0, 1, 3), lean=2, bow=4, bob=-1)], recover=SPENT),
    # Wound up like a spring, then arms out all the way round.
    "spin": dict(windup=[_p((12, 16), (15, 15), (-1.0, 0.1), lean=-1), _p((8, 15), (16, 14), (-1.0, 0.0), lean=-2, bob=1), _p((5, 14), (17, 14), (-1.0, -0.1), lean=-3, bob=2)],
                 attack=[_p((29, 14), (3, 16), (1.0, -0.1), (1, 0, -1, 2)), _p((29, 17), (3, 13), (1.0, 0.15), (-1, 2, 1, 0), bob=1)],
                 recover=[_p((25, 17), (6, 18), (1.0, 0.6), (3, 0, -3, 0), "hurt", lean=2, head_dx=-1), _p((23, 19), (5, 16), (0.6, 1.0), (3, 0, -3, 0), "hurt", lean=-2, bob=1, head_dx=1)]),
    # Both arms over the head, on its toes; then down, and stuck there.
    "slam": dict(windup=[_p((21, 8), (14, 8), (0.3, -1.0), (1, 0, -1, 0)), _p((19, 2), (13, 4), (0.2, -1.0), (1, 0, -1, 0), bob=0, lean=-1), _p((17, 0), (11, 2), (-0.2, -1.0), (1, 0, -1, 0), bob=-1, lean=-2)],
                 attack=[_p((25, 9), (21, 9), (1.0, -0.5), lean=2, bob=-1), _p((26, 22), (22, 22), (0.9, 0.7), (3, 0, -3, 0), lean=3, bob=3), _p((26, 22), (22, 22), (0.9, 0.7), (3, 0, -3, 0), lean=3, bob=3)], recover=STUCK),
    # One foot up, higher, and then the floor finds out.
    "stomp": dict(windup=[_p((24, 14), (7, 14), (0.4, -1.0), (2, 2, -1, 0), lean=-1), _p((25, 10), (5, 10), (0.4, -1.0), (4, 5, -1, 0), lean=-2, bob=-1), _p((25, 8), (5, 8), (0.3, -1.0), (4, 7, -1, 0), lean=-3, bob=-1)],
                  attack=[_p((26, 18), (5, 18), (1.0, 0.3), (4, 0, -3, 0), lean=2, bob=3), _p((25, 19), (6, 19), (1.0, 0.4), (4, 0, -3, 0), lean=1, bob=2)], recover=SPENT),
    # Point down, both hands, all the way in; then it leans on it.
    "plant": dict(windup=[_p((22, 12), (18, 11), (0.3, 1.0), (1, 0, -1, 0)), _p((21, 7), (17, 5), (0.2, 1.0), (1, 0, -1, 0), lean=-1), _p((20, 4), (16, 2), (0.1, 1.0), (1, 0, -1, 0), lean=-2, bob=-1)],
                  attack=[_p((25, 13), (22, 11), (0.3, 1.0), (3, 0, -2, 0), lean=2), _p((26, 18), (23, 16), (0.2, 1.0), (3, 0, -3, 0), lean=3, bob=3)],
                  recover=[_p((25, 17), (22, 15), (0.1, 1.0), (2, 0, -2, 0), "", lean=3, bob=2), _p((25, 17), (22, 15), (0.1, 1.0), (2, 0, -2, 0), "", lean=3, bob=3)]),
    # From the hip, in both hands, straight out.
    "ram": dict(windup=[_p((18, 17), (15, 16), (1.0, -0.1), lean=-1), _p((15, 16), (12, 15), (1.0, -0.1), lean=-2, bob=1), _p((13, 16), (10, 15), (1.0, -0.15), lean=-3, bob=1)],
                attack=[_p((28, 15), (24, 16), (1.0, 0.0), (4, 0, -3, 0), lean=3), _p((28, 16), (24, 17), (1.0, 0.0), (4, 0, -4, 1), lean=4, bob=1)], recover=SPENT),
    # A cleaver: one arm, straight up, straight down.
    "chop": dict(windup=[_p((19, 7), (24, 16), (0.1, -1.0)), _p((15, 3), (25, 14), (-0.4, -1.0), lean=-1), _p((13, 2), (25, 13), (-0.8, -0.8), lean=-2, bob=-1)],
                 attack=[_p((26, 11), (10, 17), (1.0, -0.3), (3, 0, -2, 0), lean=2), _p((26, 21), (8, 14), (0.8, 0.8), (4, 0, -3, 0), lean=3, bob=2), _p((26, 21), (8, 14), (0.8, 0.8), (4, 0, -3, 0), lean=3, bob=2)], recover=STUCK),
    # Drawn back over the rear shoulder, right through, and round behind the knee.
    "cleave": dict(windup=[_p((15, 11), (12, 16), (-0.1, -1.0), lean=0), _p((8, 9), (11, 17), (-0.6, -1.0), lean=-1), _p((5, 9), (10, 17), (-0.9, -0.7), lean=-3, bob=1)],
                   attack=[_p((24, 11), (10, 18), (1.0, -0.6), lean=1), _p((28, 16), (9, 17), (1.0, 0.1), (3, 0, -2, 0), lean=3), _p((19, 22), (8, 15), (0.0, 1.0), (3, 0, -2, 0), lean=2, bob=2)],
                   recover=[_p((15, 22), (9, 17), (-0.7, 0.8), (3, 0, -2, 0), "", lean=2, bob=2), _p((16, 22), (10, 19), (-0.5, 1.0), (2, 0, -2, 0), "", lean=1, bob=2)]),
    # Wrapped up tight, then everything flung out.
    "fling": dict(windup=[_p((14, 16), (18, 17), (-1.0, 0.2), (1, 0, -1, 0)), _p((11, 15), (20, 16), (-1.0, 0.0), (0, 0, 0, 0), bob=2, bow=1), _p((10, 14), (21, 15), (-1.0, -0.2), (0, 0, 0, 0), bob=3, bow=2)],
                  attack=[_p((30, 11), (2, 11), (1.0, -0.3), (3, 0, -3, 0), bob=-1), _p((30, 15), (2, 15), (1.0, 0.1), (3, 0, -3, 0), bob=1)], recover=SPENT),
    # Swung round the head and let go; then hauled back in, hand over hand.
    "reel": dict(windup=[_p((22, 6), (10, 16), (1.0, -0.5)), _p((18, 2), (10, 15), (-0.8, -0.6), lean=-1), _p((23, 2), (9, 14), (0.9, -0.6), lean=-2)],
                 attack=[_p((29, 13), (12, 16), (1.0, 0.0), (4, 0, -3, 0), lean=3), _p((20, 15), (24, 15), (1.0, 0.0), (3, 0, -3, 0), lean=0, bob=1), _p((11, 15), (17, 16), (1.0, -0.1), (3, 0, -4, 0), lean=-4, bob=2)], recover=SPENT),
    # Mouth first.
    "bite": dict(windup=[_p((20, 19), (9, 18), lean=-1, bob=1, head_dx=-1), _p((18, 19), (7, 18), lean=-2, bob=3, head_dx=-2), _p((17, 19), (6, 18), lean=-3, bob=3, head_dx=-2, head_dy=-1)],
                 attack=[_p((25, 18), (21, 19), legs=(4, 0, -4, 2), lean=3, head_dx=3), _p((25, 19), (22, 20), legs=(4, 0, -4, 1), lean=3, bob=2, head_dx=4, head_dy=2)], recover=SPENT),
    # A sliding tackle.
    "slide": dict(windup=[_p((20, 16), (9, 15), legs=(1, 0, -2, 0), lean=1, bob=1), _p((14, 16), (7, 14), legs=(-1, 0, -3, 0), lean=2, bob=2), _p((12, 15), (5, 12), legs=(-2, 0, -4, 0), lean=3, bob=2)],
                  attack=[_p((18, 10), (4, 13), (0.0, -1.0), (6, 1, 4, 0), lean=-4, bob=3), _p((17, 9), (3, 15), (0.0, -1.0), (7, 0, 5, 0), lean=-5, bob=4)],
                  recover=[_p((22, 21), (6, 22), legs=(5, 0, 3, 0), mood="", lean=-3, bob=4), _p((22, 22), (7, 22), legs=(3, 0, 0, 0), mood="", lean=-1, bob=3)]),
    # Arms up, drawing the air in.
    "gather": dict(windup=[_p((25, 14), (6, 14), (0.4, -1.0)), _p((25, 9), (6, 9), (0.2, -1.0), bob=-1), _p((22, 5), (10, 5), (0.0, -1.0), bob=-1)],
                   attack=[_p((27, 8), (5, 12), (0.6, -1.0), (1, 0, -1, 1), lean=1), _p((25, 12), (4, 8), (0.6, -1.0), (-1, 1, 1, 0), lean=-1)], recover=SPENT),
    # Two fingers in the mouth, and a look round for the others.
    "whistle": dict(windup=[_p((22, 12), (9, 18), (0.3, -1.0), (1, 0, -1, 0)), _p((21, 9), (9, 17), (0.2, -1.0), (1, 0, -1, 0), bob=-1, head_dy=-1), _p((21, 9), (9, 16), (0.2, -1.0), (1, 0, -1, 0), bob=-1, lean=-1, head_dy=-1)],
                    attack=[_p((21, 9), (3, 9), (0.2, -1.0), lean=1, bob=-1), _p((21, 9), (3, 7), (0.2, -1.0), lean=1)], recover=[_p((22, 14), (5, 12), (0.4, -1.0), mood="")]),
    # Over the arm.
    "throw": dict(windup=[_p((14, 13), (22, 16), (0.0, -1.0), lean=0), _p((8, 9), (23, 15), (0.0, -1.0), lean=-1), _p((5, 7), (24, 13), (0.0, -1.0), (3, 2, -2, 0), lean=-3)],
                  attack=[_p((26, 10), (10, 18), (1.0, -0.2), (3, 0, -2, 0), lean=2, thrown=True), _p((27, 18), (8, 16), (1.0, 0.4), (4, 0, -3, 2), lean=3, bob=1, thrown=True)],
                  recover=[_p((23, 21), (10, 20), (0.6, 1.0), (3, 0, -2, 1), "", lean=2, bob=1, thrown=True)]),
    # A dealer's flick, flat and wide.
    "deal": dict(windup=[_p((14, 17), (22, 15), (-1.0, 0.1), lean=-1), _p((9, 16), (23, 14), (-1.0, 0.0), lean=-2, bob=1), _p((6, 15), (24, 14), (-1.0, -0.1), lean=-3, bob=1)],
                 attack=[_p((28, 14), (9, 17), (1.0, 0.0), (3, 0, -2, 0), lean=2, thrown=True), _p((25, 7), (7, 15), (0.8, -0.8), (3, 0, -3, 1), lean=1, thrown=True)],
                 recover=[_p((23, 16), (9, 19), (0.8, -0.4), mood="", thrown=True)]),
    # Drawn up to full height, one arm out: you.
    "point": dict(windup=[_p((20, 14), (10, 18), (0.6, -0.6), (0, 0, 0, 0)), _p((18, 9), (11, 16), (0.2, -1.0), (0, 0, 0, 0), bob=-1, head_dy=-1), _p((18, 7), (11, 15), (0.0, -1.0), (0, 0, 0, 0), bob=-1, lean=-1, head_dy=-1)],
                  attack=[_p((29, 13), (8, 17), (1.0, 0.0), (2, 0, -1, 0), lean=2, thrown=True), _p((27, 11), (8, 15), (1.0, -0.3), (1, 0, -2, 0), lean=-1, thrown=True)],
                  recover=[_p((24, 16), (10, 18), (0.8, 0.4), (0, 0, 0, 0), "", thrown=True)]),
    # A light held high, then swept along the floor.
    "sweep": dict(windup=[_p((22, 11), (10, 18), (0.2, -1.0), (0, 0, 0, 0)), _p((20, 4), (11, 14), (0.0, -1.0), (0, 0, 0, 0), bob=-1), _p((18, 2), (13, 10), (0.0, -1.0), (0, 0, 0, 0), bob=-1, lean=-1)],
                  attack=[_p((28, 15), (12, 14), (1.0, -0.6), lean=2), _p((25, 21), (8, 15), (0.8, -0.6), lean=3, bob=2), _p((15, 21), (7, 16), (0.4, -1.0), lean=2, bob=2)],
                  recover=[_p((18, 20), (9, 19), (0.3, -1.0), (0, 0, 0, 0), "", bob=1)]),
    # Both arms, over the head, and out.
    "heave": dict(windup=[_p((20, 13), (14, 13), (0.0, -1.0), bob=1), _p((17, 4), (12, 5), (0.0, -1.0), lean=-1), _p((14, 1), (9, 3), (0.0, -1.0), lean=-3, bob=-1)],
                  attack=[_p((26, 7), (23, 8), (1.0, -0.4), (3, 0, -2, 0), lean=2, bob=-1, thrown=True), _p((27, 17), (24, 18), (1.0, 0.6), (3, 0, -3, 1), lean=3, bob=2, thrown=True)], recover=SPENT),
    # Swells, holds it, and is knocked back by what comes out.
    "spit": dict(windup=[dict(lean=-1, head_dy=-1, hand=(20, 18), back_hand=(9, 18), mood=""), dict(lean=-1, head_dx=-1, head_dy=-1, hand=(19, 17), back_hand=(8, 17), mood="swell"),
                         dict(lean=-2, head_dx=-2, head_dy=-1, bob=-1, hand=(18, 16), back_hand=(7, 16), mood="swell")],
                 attack=[dict(lean=3, head_dx=2, bob=1, hand=(22, 19), back_hand=(10, 19), mood="spit"), dict(lean=-2, head_dx=-1, bob=1, hand=(21, 19), back_hand=(8, 19), mood="spit"),
                         dict(lean=-1, bob=1, hand=(22, 19), back_hand=(9, 19), mood="spit")],
                 recover=[dict(bob=2, hand=(22, 20), back_hand=(9, 20), mood=""), dict(bob=1, hand=(22, 20), back_hand=(9, 20), mood="")]),
}
# A footman bows first. An officer never lets go of the handlebar.
MOTIONS["bow"] = dict(MOTIONS["double"], windup=[dict(bow=1, legs=(1, 0, -1, 0), hand=(15, 20), back_hand=(10, 20), aim=(-1.0, 0.3), mood="calm")] + WINDUP["bow"])
MOTIONS["ride"] = dict(windup=[dict(bob=0, lean=-1, hand=(22, 13), back_hand=(9, 16), mood="angry")] + WINDUP["ride"], attack=ATTACK["ride"],
                       recover=[dict(lean=1, bob=1, hand=(21, 13), back_hand=(8, 16), mood=""), dict(lean=2, bob=2, hand=(21, 13), back_hand=(8, 18), mood="")])

STYLE_MOTION = {
    "lunge": "lunge", "double": "double", "overrun": "double",
    "swoop": "swoop", "scuttle": "flurry", "pounce": "pounce", "hops": "pounce", "drop": "pounce", "burrow": "burrow",
    "flurry": "flurry", "charge": "charge", "spin": "spin", "vortex": "gather", "slam": "slam", "shatter": "slam", "quake": "stomp",
    "fissure": "plant", "stakes": "plant", "raps": "chop", "herd": "ram", "roots": "stomp", "snip": "ram", "chops": "chop", "cleave": "cleave", "backswing": "cleave", "reap": "cleave",
    "lash": "fling", "reel": "reel", "latch": "bite", "skid": "slide", "whistle": "whistle", "rebound": "ride",
    "lob": "throw", "puddle": "throw", "cluster": "throw", "fan": "deal", "boomerang": "deal", "bolt": "point", "seeker": "point",
    "firewall": "sweep", "volley": "heave",
}
DATA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "data", "enemies")


def style_of(name: str, key: str) -> str:
    """The mob's attack_style (or alt_style) in the game's data, "" when it has none."""
    path = os.path.join(DATA, name + ".tres")
    if not os.path.exists(path):
        return ""
    with open(path, encoding="utf-8") as f:
        found = re.search(r'^%s = &"(\w+)"' % key, f.read(), re.M)
    return found.group(1) if found else ""


def motions(spec: dict, name: str) -> dict[str, dict]:
    """Animation suffix -> motion: "" for the main attack, "_alt" for the other one. A spec's own `motion` wins (the
    footman's bow); what has no arms to swing ("spit") swells and lets go whatever it fires. Bosses and NPCs: none."""
    if spec.get("boss") or spec["k"] >= 14 / 6 or not os.path.exists(os.path.join(DATA, name + ".tres")):
        return {}
    main = spec.get("motion") or ("spit" if spec["attack"] == "spit" else STYLE_MOTION.get(style_of(name, "attack_style"), spec["attack"]))
    out = {"": MOTIONS[main if main in MOTIONS else "slam"]}
    alt = style_of(name, "alt_style")
    if alt:
        out["_alt"] = MOTIONS[STYLE_MOTION[alt]]
    return out


def frames(spec: dict, view: str, name: str = "") -> dict[str, list]:
    style = spec["attack"]
    rest = spec.get("rest", {})
    anims: dict[str, list] = {}
    anims["idle"] = [figure(spec, view, dict(rest, bob=bb, hem=0)) for bb in (0, 0, 1, 1)]
    run = []
    rh, rb = rest.get("hand", (22, 19)), rest.get("back_hand", (9, 19))  # arms out (shamblers) stay out
    for fdx, fl, bdx, bl, bob in RUN:
        run.append(figure(spec, view, dict(rest, bob=bob, legs=(fdx, fl, bdx, bl), hem=-fdx // 2,
                                           hand=(rh[0] - fdx, rh[1]), back_hand=(rb[0] - bdx, rb[1]))))
    anims["run"] = run
    moves = motions(spec, name)
    for suffix, motion in moves.items():
        anims["windup" + suffix] = [figure(spec, view, dict(p, hem=0)) for p in motion["windup"]]
        anims["attack" + suffix] = [figure(spec, view, dict(p, hem=1)) for p in motion["attack"]]
        anims["recover" + suffix] = [figure(spec, view, dict(p, hem=0)) for p in motion["recover"]]
    if not moves:
        anims["windup"] = [figure(spec, view, dict(p, hem=0)) for p in WINDUP[style]]
        anims["attack"] = [figure(spec, view, dict(p, hem=1)) for p in ATTACK[style]]
    if spec.get("boss"):
        for act, rig in BOSS_POSES.items():
            rig = spec.get("poses", {}).get(act, rig)
            anims["windup_" + act] = [figure(spec, view, dict(p, act=act, step=i)) for i, p in enumerate(WINDUP[rig])]
            anims["attack_" + act] = [figure(spec, view, dict(p, act=act, step=i, hit=True, hem=1))
                                      for i, p in enumerate(ATTACK[rig])]
    anims["hurt"] = [figure(spec, view, dict(lean=-1, head_dx=-1, hand=(22, 15), back_hand=(7, 15), mood="hurt"))]
    anims["death"] = death(spec, view)
    return anims


def death(spec: dict, view: str):
    """Stagger, kneel, topple and lie flat, as the contestant does, at the enemy's own size."""
    k = spec["k"]
    top, side = headroom(spec), spec.get("side", 0)
    origin = origin_of(k, top, side)
    stagger = figure(spec, view, dict(hand=(22, 15), back_hand=(7, 14), head_dx=-1, lean=-1, mood="hurt"))
    kneel = figure(spec, view, dict(bob=3, legs=(1, 2, -1, 2), hand=(20, 22), back_hand=(10, 22), mood="hurt"))
    standing, _ = figure(spec, view, dict(hand=(21, 12), back_hand=(8, 12), mood="dead"))
    size, height = standing.size
    topple = Image.new("RGBA", (size, height), (0, 0, 0, 0))
    topple.alpha_composite(standing.rotate(40, resample=Image.NEAREST, center=origin), (round(k), 0))
    flat = Image.new("RGBA", (size, height), (0, 0, 0, 0))
    lying = standing.transpose(Image.ROTATE_90)
    lying = lying.crop(lying.getbbox())
    flat.alpha_composite(lying, (max(0, size // 2 - lying.width // 2), max(0, origin[1] - 1 - lying.height)))
    u = lambda x, y: (round((x + side) * k), round((y + top) * k))
    return [stagger, kneel, (topple, u(14, 22)), (flat, u(16, 26))]


def origin_of(k: float, top: float = 0.0, side: float = 0.0) -> tuple[int, int]:
    size = math.ceil((UNIT + 2 * side) * k - 1e-6)
    return (size // 2, math.ceil((29 + top) * k - 1e-6))


def headroom(spec: dict) -> float:
    """Units of frame added above the rig: bosses stand taller (longer legs) and wear tall hair."""
    return spec.get("headroom", 4 if spec["k"] >= 2 else 0)


# --- Shared costume parts --------------------------------------------------------------------------

def coat(c: Cv, b: Body, main, trim=None, shade=0.72):
    """A plain torso block with a shaded back edge."""
    c.rect(b.x0, b.y0, b.x1, b.y1, main)
    c.rect(b.x0, b.y0 + 1, b.x0 + 1, b.y1, lo(main, shade))
    c.rect(b.x0 + 1, b.y1, b.x1, b.y1, lo(main, 0.85))
    if trim:
        c.rect(b.x0, b.y0, b.x1, b.y0, trim)


def face(c: Cv, b: Body, skin, r=4.5, eyes=EYE, mouth=None, front=True, cheeks=None):
    cx, cy = b.head
    k = c.k
    c.disc(cx, cy, r, lo(skin, 0.88))
    c.disc(cx + 0.4, cy - 0.4, r - 0.6, skin)
    if not front:
        return
    e = max(1, round(k * 0.75))
    eh = e + (1 if k > 2 else 0)
    mw, mh = max(2, round(1.6 * k)), max(1, round(k * 0.4))
    mouth = mouth or lo(skin, 0.6)
    if b.mood == "dead":
        for ex in (cx, cx + 2):
            c.blk(ex, cy + 0.3, e + 1, 1, eyes)
        return
    big = k >= 1.9
    for ex in (cx, cx + 2):
        if big:
            # Boss-size faces: whites, a pupil looking ahead, and a lid shadow over it.
            c.blk(ex - 0.4, cy - 0.2, e + 1, eh + 1, hi(eyes, 0.88))
            c.blk(ex + 0.2, cy, e, eh, eyes)
            c.blk(ex - 0.4, cy - 0.4, e + 1, 1, lo(skin, 0.62))
        else:
            c.blk(ex, cy, e, eh, eyes)
    if big and b.mood != "dead":
        c.blk(cx + 1.6, cy + 1.2, 1, 2, lo(skin, 0.78))                      # the nose: a shade and a glint
        c.px(cx + 1.2, cy + 1.0, hi(skin, 0.25))
    if b.mood == "hurt":
        c.blk(cx, cy + 2, mw + 1, mh, mouth)
        return
    if b.mood == "angry":
        for ex in (cx, cx + 2):
            c.blk(ex - 0.3, cy - 0.8, e + 1, 1, lo(skin, 0.45))
    c.blk(cx + 0.4, cy + 2.2, mw, mh, mouth)
    if cheeks:
        c.blk(cx - 1.2, cy + 1.2, e, 1, cheeks)


def held_line(c: Cv, b: Body, length, col, col_hi=None, w=1.0):
    """A straight held thing (blade, pointer, poker) from the hand along the aim."""
    ax, ay = b.aim
    n = math.hypot(ax, ay) or 1.0
    hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
    tip = (hx + ax / n * length, hy + ay / n * length)
    c.line((hx, hy), tip, col, w)
    if col_hi:
        c.px(tip[0], tip[1], col_hi)
    return tip


def card(c: Cv, x, y, w, h, board, paper, lines=None):
    c.rect(x, y, x + w, y + h, board)
    c.rect(x + 0.5, y + 0.5, x + w - 0.5, y + h - 0.5, paper)
    if lines:
        for i in range(1, int(h)):
            c.rect(x + 1, y + i, x + w - 1, y + i, lines)


# ===================================================================================================
# The Cubicle Farm (Velocorp)
# ===================================================================================================

def middle_manager():
    skin, hair = hexc("e0b089"), hexc("6b5a48")
    shirt, tie, pants = hexc("e9e6dc"), hexc("c0392b"), hexc("4b505c")

    def torso(c, b, f):
        coat(c, b, shirt)
        c.rect(b.x0 - 1, b.y0 + 4, b.x1 + 1, b.y1 - 1, shirt)       # the paunch
        c.rect(b.x0 - 1, b.y0 + 5, b.x0, b.y1 - 1, lo(shirt, 0.8))
        c.rect(b.x0, b.y1, b.x1, b.y1, hexc("2a2a30"))               # belt
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx, b.y0, cx + 1, b.y1 - 2, tie)
            c.dot(cx, b.y1 - 1, lo(tie))
            c.dot(cx + 3, b.y0 + 3, hexc("6a8fd0"))                  # pen in the pocket
            c.rect(cx + 3, b.y0 + 4, cx + 4, b.y0 + 4, lo(shirt, 0.8))
            c.rect(b.x1 - 2, b.y0 + 8, b.x1, b.y0 + 9, hexc("d9cc9a"))  # sweat patch, regrettably

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        if f:
            c.rect(cx - 2, cy - 5, cx + 3, cy - 4, hair)             # receding: a strip and the sides
            c.rect(cx - 4, cy - 3, cx - 3, cy + 1, hair)
            c.rect(cx - 1, cy - 0.5, cx + 3, cy - 0.5, hexc("2a2a30"))  # glasses
            c.dot(cx, cy, hexc("9ad0ff"))
            c.dot(cx + 2, cy, hexc("9ad0ff"))
        else:
            c.disc(cx - 0.5, cy - 0.5, 4.2, hair)
            c.disc(cx + 0.5, cy - 2.5, 2.2, skin)                    # the bald spot

    def prop(c, b, f):
        hx, hy = b.hand
        card(c, hx + 1, hy - 5, 4, 7, hexc("b08f66"), PAPER, PAPER_LO)
        c.dot(hx + 3, hy - 5, hexc("6b6b70"))

    return dict(k=8 / 6, sleeve=shirt, skin=skin, legs=("trousers", pants), shoes=hexc("2a2220"), wide=1,
                torso=torso, head=head, prop=prop, attack="overhead")


def reply_all_slinger():
    skin, hair = hexc("c98f66"), hexc("2a2030")
    top, pants = hexc("3d7fd0"), hexc("2e3646")

    def torso(c, b, f):
        coat(c, b, top)
        if f:
            c.rect(b.x0 + 4, b.y0, b.x0 + 7, b.y0 + 1, hexc("e6eef8"))  # collar
            c.rect(b.x0 + 2, b.y0 + 6, b.x1 - 2, b.y0 + 6, lo(top, 0.85))
            c.rect(b.x0 + 3, b.y0 + 3, b.x0 + 4, b.y0 + 5, hexc("ffd34d"))  # "URGENT" badge
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(top, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        for i, dx in enumerate((-3, -1, 1, 3)):                     # spiky, refreshed every 30 seconds
            c.poly([(cx + dx - 1, cy - 3), (cx + dx + 1, cy - 3), (cx + dx + 0.5, cy - 6 - (i % 2))], hair)
        c.rect(cx - 4, cy - 4, cx + 3, cy - 3, hair)
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
            c.rect(cx - 3, cy - 1, cx - 2, cy + 3, hexc("3a3a44"))   # headset
            c.line((cx - 2, cy + 3), (cx + 1, cy + 3), hexc("3a3a44"), 1)
            c.dot(cx + 1, cy + 3, hexc("ff4a4a"))
        else:
            c.disc(cx, cy, 4.2, hair)
            c.rect(cx - 4.5, cy - 1, cx - 3.5, cy + 2, hexc("3a3a44"))

    def prop(c, b, f):
        hx, hy = b.hand
        for i in range(3):                                           # a fan of memos, all CC'd
            c.rect(hx + 1 + i, hy - 3 - i, hx + 3 + i, hy - i, PAPER if i % 2 == 0 else hexc("ffe9a8"))
        c.dot(hx + 2, hy - 2, hexc("d04040"))

    return dict(k=1.0, sleeve=top, skin=skin, legs=("trousers", pants), shoes=hexc("e8e8e8"),
                torso=torso, head=head, prop=prop, attack="throw")


def seasonal_temp():
    skin, hair = hexc("e8c4a8"), hexc("8a7460")
    sweater, pants = hexc("8e98aa"), hexc("4a5060")
    red, fur = hexc("b8333a"), hexc("ece8e0")

    def torso(c, b, f):
        coat(c, b, sweater)
        for y in range(b.y0 + 2, b.y1, 3):                           # a tired holiday sweater
            for x in range(b.x0 + 1 + (y % 2), b.x1, 3):
                c.dot(x, y, lo(sweater, 0.85))
        c.rect(b.x0, b.y0 + 3, b.x1, b.y0 + 3, hexc("5d8a4e"))
        if f:
            card(c, b.x0 + 2, b.y0 + 5, 4, 2, hexc("2f5fbf"), WHITE)  # name tag: TEMP
            c.rect(b.x0 + 3, b.y0 + 6, b.x0 + 5, b.y0 + 6, hexc("2f5fbf"))
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(sweater, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, mouth=lo(skin, 0.5))
        if f:
            c.dot(cx, cy + 1, lo(skin, 0.75))                         # bags under the eyes
            c.dot(cx + 2, cy + 1, lo(skin, 0.75))
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
        else:
            c.disc(cx, cy, 4.2, hair)
        # A Santa hat from 2009, flopped over and never washed.
        c.poly([(cx - 5, cy - 2), (cx + 4, cy - 2), (cx + 1, cy - 7), (cx - 3, cy - 6)], red)
        c.poly([(cx + 1, cy - 7), (cx - 3, cy - 6), (cx - 6, cy - 4)], lo(red))
        c.rect(cx - 5, cy - 3, cx + 4, cy - 2, fur)
        c.disc(cx - 6, cy - 3.5, 1.1, fur)

    return dict(k=1.0, sleeve=sweater, skin=skin, legs=("trousers", pants), shoes=hexc("3a3028"),
                torso=torso, head=head, attack="lunge")


def access_control_officer():
    """Office security on a two-wheeled scooter: a navy jumper with epaulettes, a peaked cap, mirrored
    glasses, a visitor badge on a lanyard, and one hand that never leaves the handlebar."""
    skin, moustache = hexc("d8a486"), hexc("5a3c28")
    navy, navy_hi, pants = hexc("2c3a5e"), hexc("43558a"), hexc("20263a")
    deck, tyre, hub, post = hexc("d8dce2"), hexc("22242a"), hexc("8a909c"), hexc("6a707c")
    amber = hexc("f0a020")

    def torso(c, b, f):
        coat(c, b, navy)
        c.rect(b.x0, b.y0, b.x0 + 2, b.y0 + 1, amber)                 # epaulettes
        c.rect(b.x1 - 2, b.y0, b.x1, b.y0 + 1, amber)
        c.rect(b.x0, b.y1 - 1, b.x1, b.y1, hexc("14161e"))            # belt, with a radio nobody answers
        c.rect(b.x0 + 1, b.y1 - 3, b.x0 + 2, b.y1, hexc("3a3e4a"))
        if f:
            c.rect(b.x1 - 3, b.y0 + 2, b.x1 - 1, b.y1 - 2, navy_hi)
            c.line((b.x0 + 4, b.y0), (b.x0 + 5, b.y0 + 4), hexc("c03a3a"), 0.8)
            c.rect(b.x0 + 4, b.y0 + 4, b.x0 + 6, b.y0 + 6, WHITE)
            c.dot(b.x0 + 5, b.y0 + 5, hexc("2f5fbf"))
        else:
            c.rect(b.x0 + 2, b.y0 + 3, b.x1 - 2, b.y0 + 5, WHITE)     # SECURITY
            for x in range(int(b.x0) + 3, int(b.x1) - 2, 2):
                c.dot(x, b.y0 + 4, navy)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        if f:
            c.rect(cx - 2, cy - 1, cx + 4, cy, hexc("1c2230"))        # mirrored glasses
            if b.mood != "dead":
                c.dot(cx - 1, cy - 1, hexc("9ad0f0"))
                c.dot(cx + 3, cy - 1, hexc("9ad0f0"))
            c.rect(cx, cy + 2, cx + 4, cy + 2, moustache)
        else:
            c.disc(cx, cy + 1, 4.0, moustache)
        c.poly([(cx - 5, cy - 3), (cx + 5, cy - 3), (cx + 5, cy - 6), (cx - 1, cy - 7), (cx - 6, cy - 5)], navy)
        c.rect(cx - 5, cy - 3, cx + 5, cy - 3, hexc("14161e"))
        if f:
            c.rect(cx + 1, cy - 2, cx + 6, cy - 2, hexc("14161e"))    # the peak
            c.dot(cx + 1, cy - 5, amber)

    def scooter(c, b, f):
        """The deck and wheels stay on the floor whatever the rider does; the post leans with them."""
        lean = b.lean
        c.rect(8, 26, 23, 27, deck)
        c.rect(8, 27, 23, 27, lo(deck))
        for x in (9, 22):
            c.disc(x, 27.5, 3.0, tyre)
            c.disc(x, 27.5, 1.3, hub)
        c.line((21, 25), (23 + lean, 15), post, 1.2)
        c.rect(21 + lean, 14, 25 + lean, 15, tyre)
        c.dot(24 + lean, 17, amber if b.mood == "angry" else hexc("f4f2ec"))  # the lamp goes amber for a pursuit

    return dict(k=7 / 6, side=3, sleeve=navy, skin=skin, legs=("rider", pants), shoes=hexc("14161e"),
                torso=torso, head=head, prop=scooter, attack="ride", motion="ride", rest=dict(hand=(22, 13), back_hand=(10, 18)))


def vp_of_synergy():
    skin, hair = hexc("d9a074"), hexc("c8ccd4")
    suit, suit_hi = hexc("1e2a4a"), hexc("2f3f68")
    shirt, tie, pants = hexc("f4f2ec"), hexc("e0b830"), hexc("1a2440")

    def torso(c, b, f):
        coat(c, b, suit)
        c.rect(b.x0 - 1, b.y0 + 1, b.x0 + 1, b.y0 + 3, suit)          # padded shoulders
        c.rect(b.x1 - 1, b.y0 + 1, b.x1 + 1, b.y0 + 3, suit)
        c.rect(b.x1 - 2, b.y0 + 2, b.x1, b.y1, suit_hi)
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 3, b.y0), (cx + 3, b.y0), (cx, b.y0 + 7)], shirt)
            c.poly([(cx - 0.75, b.y0 + 0.5), (cx + 0.75, b.y0 + 0.5), (cx + 1, b.y0 + 7), (cx, b.y0 + 8.5),
                    (cx - 1, b.y0 + 7)], tie)
            c.px(cx, b.y0 + 2, hi(tie, 0.5))
            c.line((cx - 3, b.y0), (cx - 1, b.y0 + 7), lo(suit, 0.6), 0.5)   # lapels
            c.line((cx + 3, b.y0), (cx + 1, b.y0 + 7), lo(suit, 0.6), 0.5)
            c.rect(b.x1 - 3, b.y0 + 3, b.x1 - 1.5, b.y0 + 3.5, hexc("e04a5a"))  # pocket square
            for y in (b.y0 + 9, b.y0 + 11):
                c.px(cx + 0.2, y, GOLD)
            c.rect(b.x0 + 2, b.y0 + 5, b.x0 + 3, b.y0 + 5.5, GOLD)       # lapel pin: a synergy swoosh
        c.rect(b.x0, b.y1, b.x1, b.y1, hexc("14141a"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, r=4.6)
        if f:
            c.poly([(cx - 5, cy - 1), (cx - 4, cy - 5), (cx + 1, cy - 6), (cx + 4.5, cy - 4.5), (cx + 4, cy - 3),
                    (cx - 1, cy - 3.5), (cx - 3, cy - 1)], hair)            # a silver pompadour
            c.line((cx - 2, cy - 5), (cx + 3, cy - 4.5), hi(hair, 0.5), 0.5)
            if b.mood not in ("hurt", "dead"):
                c.blk(cx - 0.2, cy + 2.1, round(3.2 * c.k), 2, WHITE)    # the grin
                c.blk(cx - 0.6, cy + 2.0, 1, 1, lo(skin, 0.5))
            c.line((cx - 3.5, cy + 0.5), (cx + 0.5, cy + 3), hexc("2a2a30"), 0.5)  # headset mic
            c.px(cx + 0.5, cy + 3, hexc("3a3a44"))
        else:
            c.disc(cx - 0.2, cy - 0.5, 4.5, hair)
            c.rect(cx - 4, cy + 1.5, cx + 3, cy + 3, lo(hair, 0.8))
            c.rect(cx - 4.8, cy - 1, cx - 4.2, cy + 1, hexc("2a2a30"))

    def prop(c, b, f):
        hx, hy = b.hand
        c.rect(hx + 0.5, hy - 1, hx + 2, hy + 2.5, hexc("2a2a30"))       # the clicker
        c.px(hx + 1, hy - 1, hexc("ff3030"))
        if b.mood == "angry":
            tip = held_line(c, b, 6, hexc("ff3030"), hexc("ffb0b0"), 0.4)  # laser pointer, on

    return dict(k=14 / 6, sleeve=suit, skin=skin, legs=("trousers", pants), shoes=hexc("100c0c"),
                shoe_glint=hexc("8a8a9a"), wide=1, tall=1, torso=torso, head=head, prop=prop, attack="overhead")


def hr_rep():
    skin, hair = hexc("e8b48a"), hexc("3a2a22")
    blazer, skirt = hexc("4fa88a"), hexc("2f6a58")

    def torso(c, b, f):
        coat(c, b, blazer)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.poly([(cx - 2, b.y0), (cx + 2, b.y0), (cx, b.y0 + 4)], WHITE)
            c.rect(cx, b.y0 + 1, cx, b.y0 + 4, hexc("c62a36"))
            c.rect(b.x0 + 2, b.y0 + 5, b.x0 + 3, b.y0 + 6, WHITE)        # badge
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(blazer, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, mouth=hexc("a8404a"))
        c.rect(cx - 4, cy - 4, cx + 3, cy - 2, hair)
        c.disc(cx - 3, cy - 5, 2.0, hair)                              # the bun: regulation
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 2, hair)
            c.rect(cx - 1, cy - 0.5, cx + 3, cy - 0.5, hexc("4a3040"))
        else:
            c.disc(cx, cy, 4.2, hair)
            c.disc(cx - 1, cy - 4.5, 2.0, lo(hair, 0.8))

    def prop(c, b, f):
        hx, hy = b.hand
        card(c, hx + 1, hy - 4, 4, 6, hexc("8a6a4a"), PAPER, PAPER_LO)

    return dict(k=1.0, sleeve=blazer, skin=skin, legs=("skirt", skirt, 0), shoes=hexc("201818"),
                torso=torso, head=head, prop=prop, attack="throw")


# ===================================================================================================
# Hollowmere Manor (Gravemark)
# ===================================================================================================

def brooding_heir():
    skin, hair = hexc("e6d6d0"), hexc("16121c")
    coatc, shirt, pants = hexc("40344e"), hexc("ece6dc"), hexc("221c2a")

    def torso(c, b, f):
        coat(c, b, coatc)
        c.poly([(b.x0, b.y1), (b.x0 + 3, b.y1), (b.x0 + 1, b.y1 + 5), (b.x0 - 1, b.y1 + 4)], lo(coatc))  # tails
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.poly([(cx - 3, b.y0), (cx + 3, b.y0), (cx + 1, b.y0 + 6), (cx - 1, b.y0 + 6)], shirt)  # open collar
            c.dot(cx, b.y0 + 2, lo(skin, 0.85))
            c.rect(b.x1 - 1, b.y0 + 1, b.x1, b.y1, hi(coatc, 0.15))
            for y in (b.y0 + 7, b.y0 + 9):
                c.dot(cx + 2, y, GOLD_LO)
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(coatc, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, eyes=hexc("2a1a3a"))
        if f:
            c.poly([(cx - 5, cy + 4), (cx - 5, cy - 3), (cx - 1, cy - 6), (cx + 4, cy - 5), (cx + 3, cy - 2),
                    (cx + 1, cy - 3), (cx - 2, cy - 1), (cx - 3, cy + 5)], hair)  # long hair over one eye
        else:
            c.disc(cx, cy, 4.5, hair)
            c.rect(cx - 4, cy + 2, cx + 3, cy + 5, hair)

    def prop(c, b, f):
        held_line(c, b, 9, STEEL, STEEL_HI, 0.75)                       # a rapier, inherited
        hx, hy = b.hand
        c.rect(hx, hy + 0.5, hx + 1.5, hy + 1, GOLD)

    rest = dict(aim=(0.6, 1.0))
    return dict(k=9 / 6, sleeve=coatc, skin=skin, legs=("trousers", pants), shoes=hexc("120e12"), tall=1,
                torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def grieving_governess():
    skin, hair = hexc("e4d2cc"), hexc("2a2028")
    dress, lace = hexc("4c3466"), hexc("2a1e36")
    tea, tea_lo = hexc("f4f0f4"), hexc("bcb4c8")

    def torso(c, b, f):
        coat(c, b, dress)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 2, b.y0, cx + 2, b.y0 + 1, lace)                  # high mourning collar
            c.dot(cx, b.y0 + 2, hexc("c8c0d0"))                           # cameo brooch
            c.rect(b.x0 + 1, b.y0 + 4, b.x0 + 2, b.y0 + 5, WHITE)          # a hankie, damp
        c.rect(b.x0 + 1, b.y1 - 2, b.x1 - 1, b.y1 - 1, lo(dress, 0.6))    # waist

    def head(c, b, f):
        cx, cy = b.head
        # A black veil falling behind.
        c.poly([(cx - 3, cy - 4), (cx, cy - 6), (cx - 6, cy + 7), (cx - 7, cy + 4)], hexc("1a141e"))
        face(c, b, skin, front=f, mouth=hexc("6a3a52"))
        c.disc(cx - 1, cy - 2.5, 4.2, hair, 3.0)
        c.disc(cx - 3, cy - 5, 2.0, hair)                                  # bun
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 2, hair)
            if b.mood not in ("dead",):
                c.blk(cx + 2, cy + 1, 1, 2, hexc("8ab8f0"))               # a tear
        else:
            c.disc(cx, cy, 4.2, hair)
            c.poly([(cx - 4, cy - 3), (cx + 3, cy - 3), (cx + 4, cy + 6), (cx - 5, cy + 6)], hexc("1a141e"))

    def prop(c, b, f):
        hx, hy = b.hand
        c.rect(hx + 1, hy - 2, hx + 3, hy, tea)                              # a teacup, aimed
        c.dot(hx + 4, hy - 1, tea_lo)
        c.rect(hx + 1, hy, hx + 3, hy, tea_lo)
        c.dot(hx + 2, hy - 2, hexc("8a5a3a"))

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        c.rect(hx - 2, hy + 0.5, hx + 3, hy + 1, tea_lo)                      # the saucer, held for the next one

    return dict(k=1.0, sleeve=dress, skin=skin, legs=("skirt", dress, 2), shoes=hexc("1a1418"),
                torso=torso, head=head, prop=prop, back_prop=back_prop, attack="throw")


def period_footman():
    skin = hexc("f0cfb8")
    wig, wig_lo = hexc("e8e6f0"), hexc("b8b6c8")
    livery, cream, stock = hexc("2b3f6e"), hexc("efe6d2"), hexc("ece8f0")

    def torso(c, b, f):
        coat(c, b, livery)
        c.rect(b.x0 - 1, b.y1 - 3, b.x0 + 1, b.y1 + 3, lo(livery))          # coat skirts
        c.rect(b.x1 - 1, b.y1 - 3, b.x1 + 1, b.y1 + 3, lo(livery))
        c.rect(b.x0 + 1, b.y1, b.x1 - 1, b.y1 + 1, cream)                     # breeches
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 2, b.y0, cx + 1, b.y1 - 1, cream)                     # waistcoat
            for y in range(b.y0 + 2, b.y1 - 1, 2):
                c.dot(cx, y, GOLD)
            for y in range(b.y0, b.y1):
                c.dot(cx - 3, y, GOLD)
                c.dot(cx + 2, y, GOLD)
            c.rect(cx - 2, b.y0 - 1, cx + 1, b.y0, hexc("f8f6f0"))              # jabot
        else:
            c.rect(b.x0 + 1, b.y0 + 2, b.x1 - 1, b.y0 + 2, GOLD_LO)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy - 1.5, 5, wig)
        c.disc(cx - 5, cy + 0.5, 1.8, wig)                                      # side rolls
        c.dot(cx - 5, cy + 1, wig_lo)
        face(c, b, skin, r=3.4, front=f, cheeks=hexc("f0a0a0"))
        if f:
            c.rect(cx - 3, cy - 4, cx + 3, cy - 3, wig)
        else:
            c.disc(cx, cy, 4.2, wig)
            c.rect(cx - 2, cy + 3, cx - 1, cy + 5, wig_lo)                       # queue
            c.rect(cx - 3, cy + 3, cx, cy + 3, hexc("1a1a22"))                     # its black bow

    def prop(c, b, f):
        held_line(c, b, 8, STEEL, STEEL_HI, 0.6)                                # a dress rapier
        hx, hy = b.hand
        c.rect(hx, hy + 0.5, hx + 1.5, hy + 1.2, GOLD)

    rest = dict(aim=(0.7, 1.0))
    spec = dict(k=1.0, sleeve=livery, skin=skin, legs=("trousers", stock), shoes=hexc("1a1a22"),
                shoe_glint=GOLD, torso=torso, head=head, prop=prop, attack="bow", motion="bow", rest=rest)
    return spec


def ossuary_curator():
    skin, hair = hexc("d8cfc0"), hexc("a8a4a0")
    tail, vest, pants = hexc("3a3836"), hexc("6e5a3a"), hexc("2a2826")
    glove = hexc("f0ece4")

    def torso(c, b, f):
        coat(c, b, tail)
        c.poly([(b.x0, b.y1 - 1), (b.x0 + 4, b.y1 - 1), (b.x0 + 1.5, b.y1 + 6), (b.x0 - 1, b.y1 + 5)], lo(tail, 0.8))
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 2.5, b.y0), (cx + 2.5, b.y0), (cx + 2, b.y1 - 1), (cx - 2, b.y1 - 1)], vest)
            c.poly([(cx - 1.5, b.y0), (cx + 1.5, b.y0), (cx, b.y0 + 3)], WHITE)
            c.rect(cx - 1, b.y0 + 0.2, cx + 1, b.y0 + 0.8, hexc("5a1a2a"))          # cravat
            c.line((cx - 2, b.y0 + 6), (cx + 1.5, b.y0 + 5), GOLD, 0.4)              # watch chain
            for y in (b.y0 + 4, b.y0 + 6, b.y0 + 8):
                c.px(cx, y, GOLD_LO)
            c.rect(b.x1 - 3, b.y0 + 2, b.x1 - 2, b.y0 + 4.5, hexc("e8e0d0"))         # a bone in the breast pocket
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(tail, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, r=4.2, eyes=hexc("3a2a2a"))
        c.disc(cx, cy + 2.2, 3.4, skin, 2.6)                                          # a long jaw
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
            c.rect(cx - 3, cy - 4, cx + 1, cy - 3.5, lo(hair, 0.8))                   # three hairs, combed
            if b.mood not in ("hurt", "dead"):
                c.disc(cx + 2, cy, 1.3, GOLD)                                         # monocle
                c.disc(cx + 2, cy, 0.8, hexc("cfe6ff"))
                c.px(cx + 2, cy, EYE)
                c.line((cx + 3, cy + 1), (cx + 3.5, cy + 6), GOLD_LO, 0.3)
            c.rect(cx + 0.5, cy + 3.5, cx + 2, cy + 3.8, lo(skin, 0.6))
        else:
            c.disc(cx, cy, 4.0, skin)
            c.rect(cx - 4, cy - 1, cx - 3, cy + 2, hair)
            c.rect(cx + 2.5, cy - 1, cx + 3.5, cy + 2, hair)

    def prop(c, b, f):
        hx, hy = b.hand
        c.disc(hx + 2.5, hy - 1.5, 2.6, hexc("e8e0cc"))                               # a skull, presented
        c.disc(hx + 2.5, hy + 0.5, 1.6, hexc("d0c6b0"))
        c.disc(hx + 1.6, hy - 1.6, 0.7, hexc("3a3030"))
        c.disc(hx + 3.6, hy - 1.6, 0.7, hexc("3a3030"))
        c.rect(hx + 2, hy + 0.6, hx + 3, hy + 0.9, hexc("6a6050"))

    return dict(k=14 / 6, sleeve=tail, skin=skin, hand_col=glove, legs=("trousers", pants),
                shoes=hexc("14100e"), shoe_glint=hexc("6a6a70"), tall=2, arm_w=1.6,
                torso=torso, head=head, prop=prop, attack="overhead")


def script_doctor():
    skin, hair = hexc("c89070"), hexc("3a2a2a")
    cardigan, shirt, pants = hexc("7c6cd0"), hexc("e8e4d8"), hexc("3a3446")
    beret, scarf = hexc("2a2230"), hexc("c03a4a")

    def torso(c, b, f):
        coat(c, b, cardigan)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 1, b.y0, cx + 1, b.y1 - 1, shirt)
            for y in range(b.y0 + 2, b.y1 - 1, 2):
                c.dot(cx + 2, y, lo(cardigan, 0.6))
            c.rect(b.x0 + 1, b.y0 + 4, b.x0 + 3, b.y0 + 5, lo(cardigan, 0.8))       # elbow-patch energy
        c.rect(b.x0 + 1, b.y0 - 1, b.x1 - 1, b.y0 + 1, scarf)                      # scarf, indoors
        c.rect(b.x0 + 2, b.y0 + 1, b.x0 + 3, b.y0 + 6, lo(scarf, 0.85))
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(cardigan, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
            c.rect(cx - 1, cy - 1, cx + 3, cy - 1, hexc("1a1418"))                   # thick frames
            c.dot(cx + 1, cy, hexc("1a1418"))
            c.rect(cx - 1, cy + 3, cx + 2, cy + 3.5, hair)                           # goatee
        else:
            c.disc(cx, cy, 4.2, hair)
        c.disc(cx - 0.5, cy - 4, 4.5, beret, 1.8)                                   # beret
        c.dot(cx - 1, cy - 6, beret)

    def prop(c, b, f):
        hx, hy = b.hand
        card(c, hx + 1, hy - 4, 4, 5, hexc("d8d0b8"), PAPER, None)                   # the script, in red ink
        for i in range(3):
            c.rect(hx + 2, hy - 3 + i * 1.5, hx + 4, hy - 3 + i * 1.5, hexc("d03030") if i != 1 else PAPER_LO)

    return dict(k=1.0, sleeve=cardigan, skin=skin, legs=("trousers", pants), shoes=hexc("4a2a1e"),
                torso=torso, head=head, prop=prop, attack="throw")


# ===================================================================================================
# The Ossuary Set (Gravemark)
# ===================================================================================================

BONE, BONE_LO, SOCKET = hexc("e6dcc4"), hexc("b8aa8c"), hexc("2a1e1e")


def skull(c: Cv, b: Body, f: bool, r=4.2):
    cx, cy = b.head
    c.disc(cx, cy - 0.5, r, BONE_LO)
    c.disc(cx + 0.4, cy - 0.9, r - 0.6, BONE)
    if f:
        c.rect(cx - 0.5, cy - 0.5, cx + 0.5, cy + 0.5, SOCKET)
        c.rect(cx + 2, cy - 0.5, cx + 3, cy + 0.5, SOCKET)
        c.dot(cx + 1.5, cy + 1.5, SOCKET)
        c.rect(cx - 0.5, cy + 3, cx + 3, cy + 3, BONE_LO)                             # teeth
        for x in (cx, cx + 1.5):
            c.px(x, cy + 3, SOCKET)
    if b.mood == "angry" and f:
        c.px(cx, cy, hexc("ff5a3a"))
        c.px(cx + 2.5, cy, hexc("ff5a3a"))


def background_extra():
    tunic, rope = hexc("8a6a4a"), hexc("c8a868")

    def torso(c, b, f):
        c.rect(b.x0 + 2, b.y0, b.x1 - 2, b.y1, tunic)                                  # a peasant tunic, distressed
        c.rect(b.x0 + 2, b.y0 + 1, b.x0 + 3, b.y1, lo(tunic))
        for x in range(b.x0 + 3, b.x1 - 2, 2):
            c.dot(x, b.y1 + 1, tunic)                                                 # ragged hem
        c.rect(b.x0 + 2, b.y1 - 3, b.x1 - 2, b.y1 - 3, rope)
        if f:
            c.rect(b.x0 + 4, b.y0, b.x1 - 4, b.y0 + 2, BONE_LO)                       # ribs at the collar
            c.dot(b.x0 + 5, b.y0 + 1, SOCKET)
            card(c, b.x0 + 4, b.y0 + 4, 4, 3, hexc("3a3030"), WHITE)                  # EXTRA #12
            c.rect(b.x0 + 5, b.y0 + 5, b.x0 + 7, b.y0 + 5, hexc("3a3030"))

    def head(c, b, f):
        skull(c, b, f)
        cx, cy = b.head
        c.rect(cx - 4, cy - 5, cx + 3, cy - 4, hexc("6a5a44"))                        # a cloth cap, period-ish
        c.dot(cx - 4, cy - 3, hexc("6a5a44"))

    return dict(k=1.0, sleeve=BONE_LO, skin=BONE, arm_w=1.2, legs=("trousers", BONE_LO), shoes=hexc("4a3a2a"),
                torso=torso, head=head, attack="lunge")


def candle_acolyte():
    robe, robe_lo, robe_hi = hexc("3b2b24"), hexc("281d18"), hexc("4d3a30")
    brass, wax, flame, flame_hi = hexc("c8a040"), hexc("f2e6c8"), hexc("ffb84d"), hexc("fff2b0")

    def torso(c, b, f):
        coat(c, b, robe_hi)
        c.rect(b.x0, b.y1 - 4, b.x1, b.y1 - 4, brass)                                   # cord belt
        c.rect(b.x1 - 4, b.y1 - 3, b.x1 - 4, b.y1, brass)

    def head(c, b, f):
        cx, cy = b.head
        c.poly([(cx - 5, cy + 4), (cx - 4, cy - 3), (cx, cy - 7), (cx + 4, cy - 3), (cx + 5, cy + 4)], robe_hi)
        c.poly([(cx - 5, cy + 4), (cx - 4, cy - 3), (cx, cy - 7), (cx - 2, cy + 4)], robe)
        if f:
            c.disc(cx + 1, cy + 1, 2.8, hexc("120c0a"))                                  # nothing in the hood
            if b.mood != "dead":
                c.dot(cx, cy + 1, flame)
                c.dot(cx + 2, cy + 1, flame)

    def prop(c, b, f):
        hx, hy = b.hand
        c.rect(hx, hy - 4, hx + 1, hy, wax)                                               # the candle it carries
        c.rect(hx - 1, hy, hx + 2, hy, brass)
        c.disc(hx + 0.5, hy - 5.5, 1.0 if b.mood != "angry" else 1.5, flame, 1.6 if b.mood != "angry" else 2.2)
        c.dot(hx + 0.5, hy - 6, flame_hi)
        c.dot(hx, hy - 3, hexc("e0d0a8"))                                                 # a drip

    return dict(k=1.0, sleeve=robe_hi, skin=hexc("d8c8b0"), legs=("skirt", robe, 3), torso=torso, head=head,
                prop=prop, attack="throw")


def method_actor():
    skin, hair = hexc("c8a890"), hexc("4a3e36")
    cloak, shirt, pants = hexc("5a4e66"), hexc("8a8070"), hexc("3a3438")

    def torso(c, b, f):
        coat(c, b, shirt)
        c.poly([(b.x0 - 1, b.y0 - 1), (b.x1 - 2, b.y0 - 1), (b.x0 + 3, b.y1 + 3), (b.x0 - 2, b.y1 + 2)], cloak)
        c.line((b.x0, b.y0 + 2), (b.x0, b.y1 + 1), lo(cloak), 1)
        for x in range(b.x0 - 2, b.x0 + 3, 2):
            c.dot(x, b.y1 + 3, lo(cloak))                                                  # tattered
        c.rect(b.x0 + 2, b.y1 - 2, b.x1, b.y1 - 1, hexc("3a2a20"))                       # belt and keys
        c.dot(b.x1 - 2, b.y1, STEEL)
        c.dot(b.x1 - 1, b.y1 + 1, STEEL)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, eyes=hexc("1a1020"))
        if f:
            c.rect(cx - 4, cy - 4, cx + 3, cy - 3, hair)
            c.rect(cx - 4, cy - 3, cx - 3, cy + 2, hair)
            for x, y in ((cx, cy + 3), (cx + 2, cy + 3), (cx + 1, cy + 4), (cx + 3, cy + 2)):
                c.dot(x, y, lo(hair, 1.1))                                                 # nine months of stubble
            if b.mood not in ("hurt", "dead"):
                c.rect(cx - 0.5, cy - 1, cx + 2.5, cy - 1, hair)                         # intensity
        else:
            c.disc(cx, cy, 4.3, hair)
        c.poly([(cx - 5, cy + 1), (cx - 4, cy - 4), (cx, cy - 6), (cx - 2, cy - 1)], cloak)  # cowl

    def prop(c, b, f):
        tip = held_line(c, b, 9, hexc("6a4a30"), None, 0.8)                               # a gravedigger's spade
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        px, py = -uy, ux
        c.poly([(tip[0] + px * 1.6, tip[1] + py * 1.6), (tip[0] - px * 1.6, tip[1] - py * 1.6),
                (tip[0] + ux * 3 - px * 1.2, tip[1] + uy * 3 - py * 1.2),
                (tip[0] + ux * 3 + px * 1.2, tip[1] + uy * 3 + py * 1.2)], STEEL)

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        c.rect(hx - 1, hy + 1, hx + 2, hy + 4, hexc("3a3030"))                            # a lantern
        c.rect(hx - 0.5, hy + 1.5, hx + 1.5, hy + 3.5, hexc("ffc860"))
        c.dot(hx, hy, hexc("3a3030"))

    rest = dict(aim=(0.4, 1.0))
    return dict(k=8 / 6, sleeve=shirt, skin=skin, legs=("trousers", pants), shoes=hexc("2a2220"),
                torso=torso, head=head, prop=prop, back_prop=back_prop, attack="cleave", rest=rest)


def lady_hollowmere():
    skin, hair = hexc("f0e2dc"), hexc("1c1018")
    gown, gown_hi, gown_lo = hexc("a3203f"), hexc("c8405a"), hexc("6a1028")
    lips, pearl = hexc("d02040"), hexc("f4f0f8")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 1
        c.poly([(b.x0 + 1, b.y0 + 2), (b.x1 - 1, b.y0 + 2), (b.x1 - 2.5, b.y1), (b.x0 + 2.5, b.y1)], gown)  # bodice
        c.poly([(b.x1 - 3, b.y0 + 2), (b.x1 - 1, b.y0 + 2), (b.x1 - 2.5, b.y1), (b.x1 - 4, b.y1)], gown_hi)
        c.rect(b.x0 + 1, b.y0, b.x1 - 1, b.y0 + 2, skin if f else gown_lo)         # bare shoulders
        c.rect(b.x0 - 0.5, b.y0 + 1, b.x0 + 1.5, b.y0 + 3, gown_lo)               # puffed sleeves
        c.rect(b.x1 - 1.5, b.y0 + 1, b.x1 + 0.5, b.y0 + 3, gown_lo)
        if f:
            for i in range(5):                                                       # pearls
                c.px(cx - 2 + i, b.y0 + 1 + (1 if 0 < i < 4 else 0) * 0.6, pearl)
            c.disc(cx, b.y0 + 2.6, 0.6, hexc("e83a5a"))                               # a ruby, borrowed
        # A long train sweeping behind.
        c.poly([(b.x0 + 2, b.y1 - 2), (b.x0 - 4 + b.hem, 28), (b.x0 + 4, 28)], gown_lo)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, mouth=lips, r=4.0)
        c.disc(cx - 0.5, cy - 4.5, 3.6, hair, 3.0)                                    # tall updo
        c.disc(cx - 1.5, cy - 7.5, 2.4, hair)
        c.rect(cx - 3.5, cy - 4, cx + 3, cy - 2.5, hair)
        if f:
            c.rect(cx - 4, cy - 2.5, cx - 3, cy + 2, hair)
            for ex in (cx, cx + 2):
                c.blk(ex - 0.4, cy - 0.5, 3, 1, hair)                                    # lashes
            if b.mood == "angry":
                c.blk(cx + 0.5, cy + 2, 3, 3, lips)                                      # a dramatic gasp
            c.blk(cx - 1.4, cy + 1.2, 2, 1, hexc("f0a8b0"))
        else:
            c.disc(cx, cy, 4.0, hair)
        tiara = hexc("e8e4f0")
        c.blk(cx - 2.5, cy - 4.6, round(4.5 * c.k), 1, tiara)                          # tiara
        for i, x in enumerate((-2.2, -0.8, 0.6, 2.0)):
            c.blk(cx + x, cy - 5.1 - (0.5 if i in (1, 2) else 0), 1, 2 + (1 if i in (1, 2) else 0), tiara)
        c.blk(cx + 0.1, cy - 5.9, 2, 2, hexc("e83a5a"))

    def prop(c, b, f):
        hx, hy = b.hand
        # A black lace fan, flicked open.
        c.poly([(hx + 0.5, hy + 0.5), (hx - 1.5, hy - 4), (hx + 1.5, hy - 5), (hx + 4.5, hy - 3.5)], hexc("1a1018"))
        for a in (-1.5, 0, 1.5, 3):
            c.line((hx + 0.5, hy + 0.5), (hx + 0.5 + a, hy - 4 + abs(a) * 0.3), hexc("5a3a4a"), 0.25)

    def back_prop(c, b, f):
        if b.mood == "angry":
            hx, hy = b.back_hand
            c.dot(hx, hy, skin)

    return dict(k=14 / 6, sleeve=skin, skin=skin, arm_w=1.4, legs=("skirt", gown, 4), shoes=None, tall=1,
                torso=torso, head=head, prop=prop, back_prop=back_prop, attack="overhead")


# ===================================================================================================
# The Sewers (Velocorp's first set) and the Rehired (ghouls, any set)
# ===================================================================================================

GOB, GOB_LO = hexc("a6d266"), hexc("8cb852")
SHIRT, SHIRT_LO = hexc("cfe0f0"), hexc("9db4cc")
LANYARD = hexc("3a5bd9")


def goblin_ears(c: Cv, b: Body, skin, f: bool, droop=0.0):
    """The intern family's ears, out to the sides (a droop for the tired and the dead)."""
    cx, cy = b.head
    c.poly([(cx - 3.5, cy - 1), (cx - 7.5, cy - 3 + droop), (cx - 6, cy - 1 + droop), (cx - 3.5, cy + 1.5)], lo(skin, 0.82))
    if f:
        c.poly([(cx + 4.5, cy - 1), (cx + 8.5, cy - 3 + droop), (cx + 7, cy - 1 + droop), (cx + 4.5, cy + 1.5)], skin)
        c.dot(cx + 6, cy - 1 + droop * 0.5, lo(skin, 0.7))


def sewer_spitter():
    """Municipal waste with ambitions: a purple sludge blob in a stolen traffic cone, on two
    pseudopods. It swells up, then spits."""
    slime, slime_hi, slime_lo, slime_dk = hexc("8e5cae"), hexc("c09ae0"), hexc("643c84"), hexc("40245a")
    glow, glow_hi = hexc("9cf06a"), hexc("e4ffc0")
    cone, cone_lo, band = hexc("f27a2a"), hexc("b8501a"), hexc("fff0dc")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.2 if b.mood == "swell" else 0.0
        c.disc(cx, b.y1 - 2, 7 + swell, slime_lo, 6 + swell)                       # the bulk, bottom-heavy
        c.disc(cx + 0.6, b.y1 - 2.6, 6.2 + swell, slime, 5.2 + swell)
        c.disc(cx + 2.5, b.y0 + 4, 1.8, slime_hi, 1.3)                              # wet sheen
        c.px(cx + 3, b.y0 + 3.5, WHITE)
        for (x, y, r) in ((cx - 3, b.y1 - 1, 0.9), (cx + 2.5, b.y1 + 0.5, 0.7), (cx - 0.5, b.y0 + 6, 0.6)):
            c.disc(x, y, r, glow)                                                    # toxic bubbles
        c.rect(cx - 5.5, b.y1 + 2, cx - 4.5, b.y1 + 4.5, slime_dk)                  # drips
        c.rect(cx + 4.5, b.y1 + 2, cx + 5, b.y1 + 5.5, slime_dk)
        c.px(cx + 4.7, b.y1 + 5.5, glow)
        if f:
            c.rect(cx - 4, b.y0 + 2, cx - 2, b.y0 + 2.5, lo(slime, 0.85))           # a hi-vis armband, digested
            c.rect(cx - 4, b.y0 + 3, cx - 2, b.y0 + 3.5, hexc("d8f040"))

    def head(c, b, f):
        cx, cy = b.head
        cy += 2
        c.disc(cx, cy, 5.0, slime_lo, 4.4)
        c.disc(cx + 0.5, cy - 0.4, 4.4, slime, 3.8)
        # A traffic cone worn at an angle, "borrowed" from a road crew, sinking in.
        tilt = -1 if b.mood == "swell" else 0
        bx = cx - 2.5 + tilt
        c.poly([(bx - 3, cy - 2.5), (bx + 2.5, cy - 3.5), (bx - 2 + tilt, cy - 9.5)], cone)
        c.poly([(bx - 3, cy - 2.5), (bx - 0.6, cy - 2.9), (bx - 2 + tilt, cy - 9.5)], cone_lo)
        c.line((bx - 2.2, cy - 5.5), (bx + 0.6, cy - 6.0), band, 0.7)
        c.line((bx - 3.8, cy - 2.4), (bx + 3.4, cy - 3.7), cone_lo, 0.6)
        if not f:
            return
        # Two big wet eyes, slightly different sizes.
        for (ex, r) in ((cx + 0.8, 1.5), (cx + 3.6, 1.2)):
            c.disc(ex, cy - 1.2, r, WHITE)
            if b.mood == "dead":
                c.line((ex - r, cy - 1.2), (ex + r, cy - 1.2), EYE, 0.4)
            elif b.mood != "hurt":
                c.disc(ex + 0.5, cy - 1.0, r * 0.5, EYE)
            else:
                c.px(ex, cy - 1.2, EYE)
        if b.mood in ("swell", "spit"):
            c.disc(cx + 2.5, cy + 1.5, 1.8, slime_dk, 1.5)                          # mouth, full / open
            c.disc(cx + 2.7, cy + 1.6, 1.1, glow, 0.9)
            if b.mood == "spit":
                c.disc(cx + 5.5, cy + 1.2, 1.3, glow)                                # the gob, leaving
                c.px(cx + 5.8, cy + 0.8, glow_hi)
        elif b.mood == "hurt":
            c.rect(cx + 1, cy + 1.5, cx + 3.5, cy + 2, slime_dk)
        else:
            c.rect(cx + 0.5, cy + 1.5, cx + 3.5, cy + 2, slime_dk)                  # a wide, wet grin
            c.px(cx + 1.5, cy + 2.5, glow)

    def prop(c, b, f):
        if b.mood == "swell":
            hx, hy = b.hand
            c.disc(hx + 1, hy, 1.0, glow)                                            # gathering a handful too

    return dict(k=1.0, sleeve=slime, skin=slime, hand_col=slime_lo, arm_w=1.6, legs=("skirt", slime_lo, 3),
                shoes=None, wide=1, torso=torso, head=head, prop=prop, attack="spit")


def rehired_intern():
    """An Unpaid Intern, back from the dead on a zero-hours contract: grey-green, stapled together,
    the same lanyard, a fresh REHIRED sticker. Shambles with its arms out."""
    skin, skin_lo = hexc("9aac84"), hexc("75866a")
    shirt, stain, rot = hexc("b9c6cc"), hexc("8a7a5a"), hexc("5c6a52")

    def torso(c, b, f):
        coat(c, b, shirt)
        for (x, y) in ((b.x0 + 2, b.y1 - 2), (b.x1 - 3, b.y0 + 3), (b.x0 + 5, b.y1 - 1)):
            c.rect(x, y, x + 1, y + 1, stain)                                        # what the hours did
        c.rect(b.x0 + 1, b.y1, b.x0 + 2, b.y1 + 1, shirt)                            # torn hem
        c.dot(b.x1 - 1, b.y1 + 1, shirt)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx - 2, b.y0), (cx, b.y0 + 5), LANYARD, 0.7)                     # the lanyard
            c.line((cx + 2, b.y0), (cx, b.y0 + 5), LANYARD, 0.7)
            card(c, cx - 1, b.y0 + 5, 3, 2, hexc("d03a3a"), WHITE)                   # REHIRED sticker
            c.rect(cx, b.y0 + 6, cx + 2, b.y0 + 6, hexc("d03a3a"))
            c.rect(b.x0 + 1, b.y0 + 2, b.x0 + 2, b.y0 + 4, rot)                      # a hole, with a rib
            c.dot(b.x0 + 1, b.y0 + 3, BONE)

    def head(c, b, f):
        cx, cy = b.head
        goblin_ears(c, b, skin, f, droop=1.5)
        face(c, b, skin, front=f, mouth=hexc("3a2a2a"))
        if f:
            if b.mood != "dead":
                c.blk(cx + 2, cy, max(1, round(c.k * 0.75)), max(1, round(c.k * 0.75)) + 1, hexc("e8f0d8"))  # glazed eye
            c.line((cx - 2, cy - 3), (cx + 2, cy - 2), skin_lo, 0.5)                 # staples across the brow
            for x in (cx - 1, cx + 1):
                c.px(x, cy - 2.6, STEEL)
            c.dot(cx + 3, cy + 2, skin_lo)
        else:
            c.dot(cx - 1, cy - 2, skin_lo)
            c.line((cx - 3, cy), (cx + 1, cy - 3), skin_lo, 0.5)

    rest = dict(hand=(25, 15), back_hand=(23, 16))
    return dict(k=1.0, sleeve=shirt, skin=skin, legs=("trousers", hexc("4a4960")), shoes=hexc("2a2620"),
                torso=torso, head=head, attack="lunge", rest=rest)


def crispy_rehire():
    """Rehired after a workplace fire: charred black, embers in the cracks, still smoking, singed
    lanyard. Small and quick."""
    char, char_hi, ember, ember_hi = hexc("3e322e"), hexc("5a4a42"), hexc("ff7a2a"), hexc("ffd070")
    shirt, smoke = hexc("5c5450"), hexc("9a9490")

    def torso(c, b, f):
        coat(c, b, shirt)
        for (x, y) in ((b.x0 + 2, b.y0 + 3), (b.x1 - 2, b.y1 - 2), (b.x0 + 4, b.y1 - 1)):
            c.rect(x, y, x + 1, y + 1, char)                                         # burnt through
            c.px(x + 0.5, y + 0.5, ember)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx - 2, b.y0), (cx, b.y0 + 4), hexc("2a2a3a"), 0.6)              # what's left of the lanyard
            c.rect(cx - 1, b.y0 + 4, cx + 1, b.y0 + 5, hexc("8a7a6a"))

    def head(c, b, f):
        cx, cy = b.head
        goblin_ears(c, b, char_hi, f, droop=0.5)
        face(c, b, char, front=f, eyes=ember, mouth=ember)
        if f:
            c.line((cx - 2, cy - 1), (cx - 3, cy + 2), ember, 0.4)                    # glowing cracks
            c.line((cx + 3, cy - 3), (cx + 2, cy - 1), ember, 0.4)
            if b.mood == "angry":
                c.px(cx + 1, cy, ember_hi)
        for i, (dx, top) in enumerate(((-2, -6), (0, -7), (2, -6))):                   # singed spikes
            c.line((cx + dx, cy - 3), (cx + dx + (1 if i % 2 else -1) * 0.5, cy + top), char, 0.8)
        # Still smoking.
        drift = {"angry": 1, "hurt": -1}.get(b.mood, 0)
        for (dx, dy, r) in ((-1, -9, 1.0), (1, -11, 1.3), (-1, -13.5, 0.9)):
            if b.mood != "dead" or dy > -10:
                c.disc(cx + dx + drift, cy + dy, r, smoke)

    rest = dict(hand=(24, 16), back_hand=(21, 17))
    return dict(k=5 / 6, sleeve=shirt, skin=char, hand_col=char_hi, legs=("trousers", hexc("2e2a2a")),
                shoes=hexc("1a1614"), torso=torso, head=head, attack="lunge", rest=rest)


def shift_supervisor():
    """An Unpaid Intern who survived long enough to be promoted, at the same salary: stockier, a
    supervisor's white hard hat with a headlamp, a hi-vis vest over a short-sleeved shirt and a tie
    that stops at the belly, a tool belt, a clipboard, and the megaphone it hits you with."""
    vest, vest_hi, vest_lo = hexc("f2861e"), hexc("ffb04a"), hexc("b85a14")
    stripe, stripe_lo = hexc("e8f0f2"), hexc("a8b4ba")
    hat, hat_lo, hat_hi = hexc("eceae2"), hexc("b4b0a4"), hexc("ffffff")
    tie, belt, buckle = hexc("c0392b"), hexc("4a3222"), hexc("d4af37")
    horn, horn_lo, horn_band = hexc("f4f2ec"), hexc("b8b4aa"), hexc("d83a2a")
    skin, skin_lo, brow = GOB, hexc("78a046"), hexc("3a4a22")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 1
        coat(c, b, SHIRT)
        c.disc(cx + 1, b.y1 - 2.5, 5.6, SHIRT, 3.6)                                   # the belly, promoted
        # The vest: two panels open over the shirt, one silver band round the middle.
        c.rect(b.x0, b.y0 + 0.5, cx - 1.5, b.y1, vest)
        c.rect(cx + 2.5, b.y0 + 0.5, b.x1, b.y1, vest)
        c.rect(b.x0, b.y0 + 0.5, b.x0 + 1, b.y1, vest_lo)
        c.rect(cx + 2.5, b.y0 + 0.5, cx + 3, b.y1, vest_hi)
        c.rect(b.x0, b.y1 - 3.2, cx - 1.5, b.y1 - 2.4, stripe)
        c.rect(cx + 2.5, b.y1 - 3.2, b.x1, b.y1 - 2.4, stripe)
        c.rect(b.x0, b.y1 - 2.4, cx - 1.5, b.y1 - 2.2, stripe_lo)
        if f:
            c.poly([(cx - 0.6, b.y0), (cx + 1.6, b.y0), (cx + 1.9, b.y0 + 5.5), (cx + 0.5, b.y0 + 6.5),
                    (cx - 0.9, b.y0 + 5.5)], tie)                                     # a tie that gives up early
            c.rect(cx - 0.2, b.y0 + 0.2, cx + 1.2, b.y0 + 0.9, lo(tie, 0.7))
            c.rect(cx + 3.5, b.y0 + 2, cx + 4.6, b.y0 + 3, PAPER)                     # pens, in the vest pocket
            c.px(cx + 3.8, b.y0 + 1.6, hexc("3a6ad0"))
            c.px(cx + 4.3, b.y0 + 1.6, tie)
        else:
            c.rect(cx - 1.5, b.y0 + 0.5, cx + 2.5, b.y1, vest)                        # the back panel
            c.rect(b.x0 + 1, b.y0 + 2.5, b.x1 - 1, b.y0 + 4.5, hexc("2a2a30"))        # SUPERVISOR, across the back
            for i in range(int(b.x0 + 2), int(b.x1 - 1)):
                c.px(i + 0.2, b.y0 + 3.3, hexc("ffd34d"))
            c.rect(b.x0, b.y1 - 3.2, b.x1, b.y1 - 2.4, stripe)
        # The tool belt: a buckle, a tape measure and keys nobody has the locks for.
        c.rect(b.x0 - 0.3, b.y1, b.x1 + 0.3, b.y1 + 0.8, belt)
        if f:
            c.rect(cx, b.y1, cx + 1, b.y1 + 0.8, buckle)
            c.rect(b.x0 + 0.5, b.y1 + 0.4, b.x0 + 2.2, b.y1 + 2, hexc("f2c81e"))
            c.px(b.x0 + 1.2, b.y1 + 1, hexc("2a2a30"))
            c.px(b.x1 - 1, b.y1 + 1.2, STEEL)
            c.px(b.x1 - 0.6, b.y1 + 1.8, STEEL_HI)

    def head(c, b, f):
        cx, cy = b.head
        goblin_ears(c, b, skin, f)
        face(c, b, skin, front=False)
        if f:
            # Drawn by hand at this size: two tired eyes under one brow, a nose that has seen things,
            # and an underbite with two little tusks.
            if b.mood == "dead":
                for ex in (cx - 0.2, cx + 2.6):
                    c.rect(ex, cy + 0.4, ex + 1.6, cy + 0.9, EYE)
            else:
                for ex in (cx - 0.4, cx + 2.6):
                    c.rect(ex, cy, ex + 1.6, cy + 1.4, WHITE)
                    c.px(ex + 1.2, cy + 0.8, EYE)
                    c.px(ex + 1.2, cy + 1.6, skin_lo)                                    # the bags
                    c.px(ex + 0.2, cy + 1.6, skin_lo)
                y = cy - 0.6
                c.line((cx - 0.8, y + (0.6 if b.mood == "angry" else 0)), (cx + 4.4, y), brow, 0.6)
            c.rect(cx + 1.6, cy + 1.4, cx + 2.4, cy + 2.2, skin_lo)                    # the nose
            if b.mood == "angry":
                c.rect(cx + 0.2, cy + 2.6, cx + 3.6, cy + 4.0, hexc("3a1010"))          # shouting
                c.rect(cx + 0.6, cy + 3.4, cx + 3.2, cy + 4.0, hexc("c04a4a"))
            else:
                c.rect(cx + 0.4, cy + 3.0, cx + 3.4, cy + 3.2, hexc("4a1a1a"))
            c.px(cx + 0.6, cy + 2.6, WHITE)
            c.px(cx + 3.0, cy + 2.6, WHITE)
        # The supervisor's white hard hat (the crew's are yellow), a ridge, a brim and a headlamp.
        c.disc(cx, cy - 3.6, 4.6, hat_lo, 2.6)
        c.disc(cx + 0.3, cy - 4.0, 4.0, hat, 2.3)
        c.rect(cx - 5.2, cy - 2.4, cx + 5.4, cy - 1.8, hat_lo)
        c.rect(cx - 4.8, cy - 2.4, cx + 5.0, cy - 2.2, hat)
        c.rect(cx - 2.6, cy - 5.6, cx - 1.8, cy - 3.2, hat_hi)                          # the shine
        if f:
            c.rect(cx + 2.2, cy - 4.4, cx + 4.0, cy - 2.8, hexc("3a3a44"))
            c.rect(cx + 3.0, cy - 4.0, cx + 3.8, cy - 3.2, hexc("fff3a0"))
        else:
            c.rect(cx - 2, cy - 4.6, cx + 1, cy - 3.6, hexc("3a8a3a"))                  # a safety sticker: 0 DAYS

    def prop(c, b, f):
        # The megaphone: a handle in the fist and the bell pointing where it swings.
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        qx, qy = -uy, ux
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        base = (hx + ux * 0.5, hy + uy * 0.5)
        bell = (hx + ux * 8.0, hy + uy * 8.0)
        c.poly([(base[0] + qx * 1.3, base[1] + qy * 1.3), (base[0] - qx * 1.3, base[1] - qy * 1.3),
                (bell[0] - qx * 3.4, bell[1] - qy * 3.4), (bell[0] + qx * 3.4, bell[1] + qy * 3.4)], horn)
        c.poly([(base[0] - qx * 1.3, base[1] - qy * 1.3), (base[0] - qx * 0.4, base[1] - qy * 0.4),
                (bell[0] - qx * 1.2, bell[1] - qy * 1.2), (bell[0] - qx * 3.4, bell[1] - qy * 3.4)], horn_lo)
        mid = (hx + ux * 4.5, hy + uy * 4.5)
        c.line((mid[0] + qx * 2.3, mid[1] + qy * 2.3), (mid[0] - qx * 2.3, mid[1] - qy * 2.3), horn_band, 1.0)
        c.line((bell[0] + qx * 3.4, bell[1] + qy * 3.4), (bell[0] - qx * 3.4, bell[1] - qy * 3.4), horn_band, 0.8)
        c.dot(hx - 0.2, hy - 0.2, hexc("2a2a30"))                                     # the trigger grip

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        card(c, hx - 2.5, hy - 2, 3, 4.5, hexc("9a7a4a"), PAPER, PAPER_LO)            # the clipboard
        c.rect(hx - 1.6, hy - 2.4, hx - 0.4, hy - 1.8, STEEL)

    rest = dict(hand=(23, 18), back_hand=(8, 18))
    return dict(k=8 / 6, sleeve=SHIRT, skin=skin, legs=("trousers", hexc("3e4256")), shoes=hexc("5a3a1e"),
                shoe_glint=hexc("8a6a3e"), wide=2, arm_w=2.2, torso=torso, head=head, prop=prop,
                back_prop=back_prop, attack="overhead", rest=rest, volume=True, head_scale=1.0, leg=1,
                headroom=2)


def regional_manager():
    """The Sewers' boss: a corner office that is also a drain. A suit worn under chest waders, a
    comb-over held down by sweat, a name plate, and a plunger carried like a sceptre."""
    skin, hair = hexc("e2b090"), hexc("6a5440")
    suit, suit_hi, shirt, tie = hexc("2f3a66"), hexc("44528a"), hexc("ece8dc"), hexc("b82a2a")
    wader, wader_lo, wader_hi = hexc("4f5e3a"), hexc("3a4628"), hexc("6a7a4c")
    wood, cup, cup_lo = hexc("a87a48"), hexc("c8283a"), hexc("8a1a2a")

    def torso(c, b, f):
        coat(c, b, suit)
        c.rect(b.x1 - 2, b.y0 + 2, b.x1, b.y1, suit_hi)
        cx = (b.x0 + b.x1) / 2 + 1
        if f:
            c.poly([(cx - 2.5, b.y0), (cx + 2.5, b.y0), (cx, b.y0 + 6)], shirt)
            c.poly([(cx - 0.7, b.y0 + 0.5), (cx + 0.7, b.y0 + 0.5), (cx + 0.9, b.y0 + 6), (cx, b.y0 + 7),
                    (cx - 0.9, b.y0 + 6)], tie)
            c.line((cx - 2.5, b.y0), (cx - 0.8, b.y0 + 6), lo(suit, 0.6), 0.5)       # lapels
            c.line((cx + 2.5, b.y0), (cx + 0.8, b.y0 + 6), lo(suit, 0.6), 0.5)
            c.rect(b.x0 + 1.5, b.y0 + 4, b.x0 + 4.5, b.y0 + 5, GOLD)                 # name plate: REGIONAL
            c.rect(b.x0 + 2, b.y0 + 4.4, b.x0 + 4, b.y0 + 4.6, GOLD_LO)
        # Chest waders up to the ribs, braces over the suit.
        c.rect(b.x0 - 0.5, b.y0 + 7, b.x1 + 0.5, b.y1 + 1, wader)
        c.rect(b.x0 - 0.5, b.y0 + 7, b.x0 + 1, b.y1 + 1, wader_lo)
        c.rect(b.x0 + 2, b.y0 + 7.5, b.x1 - 2, b.y0 + 8, wader_hi)
        for x in (b.x0 + 2, b.x1 - 3):
            c.rect(x, b.y0, x + 0.7, b.y0 + 7, wader_lo)
        if f:
            c.px(b.x0 + 3, b.y0 + 10, hexc("8a9a5a"))                                 # a damp stain, rising
            c.px(b.x1 - 3, b.y1 - 1, hexc("2a3420"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, r=4.7)
        if f:
            c.poly([(cx - 4, cy - 2.5), (cx - 2, cy - 4.8), (cx + 3.5, cy - 4.4), (cx + 4, cy - 3.5),
                    (cx - 2, cy - 3.6)], hair)                                         # the comb-over
            c.rect(cx - 4.5, cy - 2.5, cx - 3.5, cy + 1.5, hair)
            if b.mood not in ("dead",):
                c.blk(cx - 0.3, cy + 1.5, round(3.6 * c.k), 2, hair)                  # moustache
                c.blk(cx - 0.6, cy + 1.9, 2, 1, lo(hair, 0.8))
            c.px(cx + 4, cy - 1.5, hexc("bfe6ff"))                                     # sweat
            c.px(cx + 4.2, cy - 0.8, hexc("bfe6ff"))
            if b.mood == "angry":
                for ex in (cx, cx + 2):
                    c.blk(ex - 0.4, cy - 0.9, round(1.4 * c.k), 1, lo(hair, 0.7))
        else:
            c.disc(cx - 0.3, cy - 0.2, 4.4, hair)
            c.disc(cx + 0.6, cy - 2.6, 2.4, skin)                                     # the reason for the comb-over
        c.blk(cx - 2.5, cy + 4.3, round(4 * c.k), 1, lo(skin, 0.8))                   # jowls

    def prop(c, b, f):
        tip = held_line(c, b, 11, wood, None, 0.9)                                     # the plunger
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        px_, py_ = -uy, ux
        c.poly([(tip[0] + px_ * 1.2, tip[1] + py_ * 1.2), (tip[0] - px_ * 1.2, tip[1] - py_ * 1.2),
                (tip[0] + ux * 3 - px_ * 2.8, tip[1] + uy * 3 - py_ * 2.8),
                (tip[0] + ux * 3 + px_ * 2.8, tip[1] + uy * 3 + py_ * 2.8)], cup)
        c.line((tip[0] + ux * 3 - px_ * 2.8, tip[1] + uy * 3 - py_ * 2.8),
               (tip[0] + ux * 3 + px_ * 2.8, tip[1] + uy * 3 + py_ * 2.8), cup_lo, 0.6)

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        c.rect(hx - 1, hy - 0.5, hx + 1.5, hy + 2, WHITE)                               # a mug: #1 REGIONAL
        c.rect(hx + 1.5, hy, hx + 2.2, hy + 1.2, PAPER_LO)
        c.px(hx, hy + 0.6, tie)

    rest = dict(aim=(0.25, -1.0))
    return dict(k=14 / 6, sleeve=suit, skin=skin, legs=("trousers", wader), shoes=wader_lo, shoe_glint=wader_hi,
                wide=2, tall=1, arm_w=1.8, torso=torso, head=head, prop=prop, back_prop=back_prop,
                attack="overhead", rest=rest)


# ===================================================================================================
# Staff (not enemies): drawn on the same rig, played by props in game
# ===================================================================================================

def concierge():
    """The Green Room concierge: a System AI service unit in a hotel uniform. The head is a little
    terminal (cyan face, like the menus), a pillbox hat on top, burgundy tails, gold frogging, white
    gloves. Idles politely; "windup" is the wave it gives a contestant who walks up."""
    jacket, jacket_hi, jacket_lo = hexc("7e2438"), hexc("a03650"), hexc("561626")
    case, case_hi, case_lo = hexc("3d4452"), hexc("596274"), hexc("272c36")
    glass, face_c = hexc("0b2228"), hexc("5ff0ff")
    glove = hexc("f4f2ec")

    def torso(c, b, f):
        coat(c, b, jacket)
        c.rect(b.x1 - 2, b.y0 + 1, b.x1, b.y1, jacket_hi)
        c.poly([(b.x0, b.y1 - 1), (b.x0 + 3, b.y1 - 1), (b.x0 + 1, b.y1 + 5), (b.x0 - 1.5, b.y1 + 4)], jacket_lo)  # tails
        c.rect(b.x0 - 0.5, b.y0, b.x0 + 2, b.y0 + 1, GOLD)                                 # epaulettes
        c.rect(b.x1 - 1.5, b.y0, b.x1 + 0.5, b.y0 + 1, GOLD)
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 2, b.y0), (cx + 2, b.y0), (cx, b.y0 + 4)], WHITE)
            c.poly([(cx - 2, b.y0 + 0.5), (cx, b.y0 + 1.3), (cx - 2, b.y0 + 2)], hexc("d4af37"))  # bow tie
            c.poly([(cx + 2, b.y0 + 0.5), (cx, b.y0 + 1.3), (cx + 2, b.y0 + 2)], hexc("d4af37"))
            for y in range(int(b.y0 + 4), int(b.y1 - 1), 2):                                  # gold frogging
                c.line((cx - 2.5, y), (cx + 2.5, y), GOLD_LO, 0.5)
                c.px(cx - 2.5, y, GOLD)
                c.px(cx + 2.5, y, GOLD)
            card(c, b.x0 + 1, b.y0 + 3, 2, 1, GOLD_LO, GOLD)                                  # name badge
        c.rect(b.x0, b.y1, b.x1, b.y1, jacket_lo)

    def head(c, b, f):
        cx, cy = b.head
        # The terminal head, slightly wider than tall, with a little antenna.
        c.rect(cx - 4.5, cy - 3.5, cx + 4, cy + 3, case_lo)
        c.rect(cx - 4, cy - 3.5, cx + 4, cy + 2.5, case)
        c.rect(cx + 3, cy - 3, cx + 4, cy + 2.5, case_hi)
        c.rect(cx - 1, cy + 3, cx + 1, cy + 4, case_lo)                                        # neck
        # Pillbox hat with a gold band.
        c.rect(cx - 2.5, cy - 6.5, cx + 2, cy - 4, jacket)
        c.rect(cx - 2.5, cy - 4.8, cx + 2, cy - 4.2, GOLD)
        c.rect(cx + 1, cy - 6.5, cx + 2, cy - 4, jacket_hi)
        if not f:
            c.rect(cx - 3, cy - 2.5, cx + 3, cy + 1.5, case_lo)                                # vents on the back
            return
        c.rect(cx - 3, cy - 2.5, cx + 3, cy + 1.5, glass)
        if b.mood == "dead":
            for ex in (cx - 1.5, cx + 1.5):
                c.line((ex - 0.8, cy - 1.5), (ex + 0.8, cy), face_c, 0.4)
                c.line((ex - 0.8, cy), (ex + 0.8, cy - 1.5), face_c, 0.4)
            return
        if b.mood == "hurt":
            c.blk(cx - 2, cy - 0.5, round(4.5 * c.k), 1, face_c)
            return
        u = max(1, round(c.k))
        for ex in (cx - 2, cx + 1):
            if b.mood == "angry":                                                               # the wave: ^ ^
                c.blk(ex, cy - 1, u, u, face_c)
                c.blk(ex + 1, cy - 2, u, u, face_c)
                c.blk(ex + 2, cy - 1, u, u, face_c)
            else:
                c.blk(ex + 1, cy - 2, u, 2 * u, face_c)
        c.blk(cx - 1, cy + 0.5, u, u, face_c)                                                    # the smile
        c.blk(cx, cy + 1, 3 * u, u, face_c)
        c.blk(cx + 3, cy + 0.5, u, u, face_c)
        c.blk(cx - 3, cy - 2.5, u, u, hexc("2a5a64"))                                          # glare

    rest = dict(hand=(21, 19), back_hand=(10, 19))
    return dict(k=1.0, sleeve=jacket, skin=case, hand_col=glove, legs=("trousers", hexc("1e1a24")),
                shoes=hexc("100c10"), shoe_glint=GOLD, torso=torso, head=head, attack="overhead", rest=rest)


# ===================================================================================================
# The Sewers: more of the locals
# ===================================================================================================

def pipe_rat():
    """A sewer rat the size of a dog, on its hind legs, in a hi-vis sash someone put on it as a joke.
    It crouches, then pounces."""
    fur, fur_hi, fur_lo = hexc("7a6a5c"), hexc("9c8a78"), hexc("54483e")
    pink, vis = hexc("e89aa0"), hexc("d8f040")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y1 - 3, 5.5, fur_lo, 6)                                       # a pear of a body
        c.disc(cx + 0.5, b.y1 - 3.4, 4.8, fur, 5.3)
        c.disc(cx + 1.6, b.y1 - 1.5, 2.6, fur_hi, 3.0)                              # pale belly
        if f:
            c.line((cx - 4, b.y0 + 2), (cx + 4, b.y1 - 2), vis, 1.0)                 # the sash
            c.px(cx, b.y0 + 5.5, hexc("f4f4f4"))

    def head(c, b, f):
        cx, cy = b.head
        cy += 2
        c.disc(cx - 2.5, cy - 4, 1.8, fur_lo)                                       # ears
        c.disc(cx - 2.5, cy - 4, 1.0, pink)
        c.disc(cx, cy, 3.6, fur_lo, 3.2)
        c.disc(cx + 0.4, cy - 0.3, 3.1, fur, 2.7)
        if f:
            c.disc(cx + 1.5, cy - 4.2, 1.8, fur_lo)
            c.disc(cx + 1.5, cy - 4.2, 1.0, pink)
            c.poly([(cx + 2, cy - 1.5), (cx + 7.5, cy + 0.8), (cx + 2, cy + 2)], fur)  # the snout
            c.disc(cx + 7.3, cy + 0.7, 0.8, pink)
            c.px(cx + 3, cy + 2.6, WHITE)                                            # buck teeth
            c.px(cx + 3.5, cy + 2.6, WHITE)
            eye = hexc("ff4a3a") if b.mood == "angry" else EYE
            if b.mood == "dead":
                c.line((cx + 1, cy - 1), (cx + 2.5, cy - 1), EYE, 0.4)
            else:
                c.disc(cx + 1.8, cy - 1, 0.8, eye)
            for dy in (-0.4, 0.8):
                c.line((cx + 5, cy + 1), (cx + 8.5, cy + 1 + dy * 2), lo(fur, 0.5), 0.3)  # whiskers
        else:
            c.disc(cx + 1.5, cy - 4.2, 1.8, fur_lo)

    def back_prop(c, b, f):
        x, y = b.x0 + 1, b.y1 - 1
        pts = [(x, y), (x - 3, y + 2), (x - 6, y + 1), (x - 8, y - 2), (x - 9, y - 5)]
        for p0, p1 in zip(pts, pts[1:]):
            c.line(p0, p1, pink, 0.9)                                                 # the tail

    rest = dict(hand=(21, 17), back_hand=(11, 17))
    return dict(k=5 / 6, sleeve=fur, skin=fur, hand_col=pink, arm_w=1.4, legs=("trousers", fur_lo),
                shoes=pink, torso=torso, head=head, back_prop=back_prop, attack="lunge", rest=rest)


def fatberg():
    """A congealed mass of grease, wet wipes and regret, wearing a lost rubber duck. It quivers, then
    bursts sludge in every direction."""
    fat, fat_hi, fat_lo, fat_dk = hexc("c8b47a"), hexc("ece0a8"), hexc("94844e"), hexc("5e5230")
    wipe, duck, beak = hexc("f2f0e8"), hexc("f4d02a"), hexc("f0802a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.5 if b.mood == "swell" else 0.0
        c.disc(cx, b.y1 - 2, 8 + swell, fat_dk, 6.5 + swell)
        c.disc(cx + 0.6, b.y1 - 2.8, 7.2 + swell, fat_lo, 5.8 + swell)
        c.disc(cx + 1.2, b.y1 - 3.6, 6.0 + swell, fat, 4.8 + swell)
        c.disc(cx + 3, b.y0 + 4, 1.6, fat_hi, 1.1)
        for (x, y) in ((cx - 5, b.y1 - 3), (cx + 2, b.y1), (cx - 1, b.y0 + 5)):
            c.rect(x, y, x + 2, y + 1, wipe)                                          # wet wipes, embedded
            c.px(x + 1, y + 1, PAPER_LO)
        c.disc(cx - 3, b.y1 + 1, 0.9, hexc("6a8fd0"))                                 # a bottle cap
        c.rect(cx - 6, b.y1 + 2, cx - 5, b.y1 + 5, fat_dk)                            # drips
        c.rect(cx + 5, b.y1 + 2, cx + 5.5, b.y1 + 4.5, fat_dk)

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.disc(cx, cy, 5.0, fat_lo, 4.2)
        c.disc(cx + 0.5, cy - 0.4, 4.3, fat, 3.6)
        dx = -2 if b.mood == "swell" else 0
        c.disc(cx - 1 + dx, cy - 5, 2.0, duck, 1.6)                                    # the duck, perched
        c.disc(cx + 0.6 + dx, cy - 6.5, 1.3, duck)
        c.rect(cx + 1.6 + dx, cy - 6.5, cx + 2.6 + dx, cy - 6, beak)
        c.px(cx + 1 + dx, cy - 7, EYE)
        if not f:
            return
        for (ex, r) in ((cx + 0.5, 1.2), (cx + 3.2, 1.4)):
            c.disc(ex, cy - 0.6, r, hexc("fff8d8"))
            if b.mood == "dead":
                c.line((ex - r, cy - 0.6), (ex + r, cy - 0.6), EYE, 0.4)
            elif b.mood != "hurt":
                c.disc(ex + 0.4, cy - 0.4, r * 0.5, EYE)
        if b.mood in ("swell", "spit"):
            c.disc(cx + 2, cy + 2, 1.6, fat_dk, 1.3)
            if b.mood == "spit":
                c.disc(cx + 5, cy + 1.6, 1.2, fat_hi)
        else:
            c.rect(cx + 0.5, cy + 2, cx + 3, cy + 2.4, fat_dk)

    return dict(k=8 / 6, sleeve=fat, skin=fat, hand_col=fat_lo, arm_w=1.8, legs=("skirt", fat_lo, 3),
                shoes=None, wide=1, torso=torso, head=head, attack="spit")


def drain_unblocker():
    """A contractor from the lowest bidder: blue overalls, a backwards cap, a plunger the length of an
    arm. Winds up, then spins with it like a discus thrower who has given up."""
    skin, hair = hexc("d6a27c"), hexc("3a2a20")
    overall, overall_lo, shirt = hexc("3b5ea8"), hexc("2a4278"), hexc("d8d2c0")
    cap, wood, rubber = hexc("d0482e"), hexc("a8783e"), hexc("b0262a")

    def torso(c, b, f):
        coat(c, b, shirt)
        c.rect(b.x0 + 1, b.y0 + 3, b.x1 - 1, b.y1, overall)                          # the bib
        c.rect(b.x0 + 1, b.y0 + 3, b.x0 + 2, b.y1, overall_lo)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx - 3, b.y0), (cx - 3, b.y0 + 3), overall, 0.8)                 # straps
            c.line((cx + 3, b.y0), (cx + 3, b.y0 + 3), overall, 0.8)
            c.dot(cx - 3, b.y0 + 3, GOLD)
            c.dot(cx + 3, b.y0 + 3, GOLD)
            c.rect(cx - 1, b.y0 + 5, cx + 1, b.y0 + 7, overall_lo)                   # pocket, with a wrench
            c.line((cx, b.y0 + 4), (cx, b.y0 + 6), STEEL, 0.5)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        c.disc(cx - 0.5, cy - 3, 4.2, cap, 2.2)                                       # backwards cap
        c.rect(cx - 6, cy - 3, cx - 3, cy - 2, lo(cap, 0.75))                         # the peak, behind
        if f:
            c.rect(cx - 4, cy - 1, cx - 3, cy + 2, hair)
            c.rect(cx, cy + 3, cx + 3, cy + 3.5, lo(hair, 0.9))                       # stubble
        else:
            c.disc(cx, cy, 4.0, hair)
            c.disc(cx - 0.5, cy - 3, 4.2, cap, 2.2)

    def prop(c, b, f):
        tip = held_line(c, b, 9, wood, w=0.9)                                         # the plunger
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        c.disc(tip[0] + ax / n, tip[1] + ay / n, 2.2, rubber, 1.6)
        c.disc(tip[0] + ax / n * 1.4, tip[1] + ay / n * 1.4, 1.4, lo(rubber, 0.7), 1.0)

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=7 / 6, sleeve=shirt, skin=skin, legs=("trousers", overall), shoes=hexc("3a2a1a"),
                torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def suit_of_armour():
    """The hallway's decorative suit, still on its rounds. Plate, a visored helm with a red plume and a
    two-handed mace raised over the head before it comes down: the slowest, loudest hit in the house."""
    plate, plate_hi, plate_lo = hexc("9aa4b4"), hexc("d4dae4"), hexc("5c6676")
    plume, wood = hexc("b02630"), hexc("6a4a2e")

    def torso(c, b, f):
        coat(c, b, plate)
        c.rect(b.x0, b.y0, b.x0 + 1, b.y1, plate_lo)
        c.rect(b.x0 - 1, b.y0 - 1, b.x0 + 2, b.y0 + 1, plate_hi)                   # pauldrons
        c.rect(b.x1 - 2, b.y0 - 1, b.x1 + 1, b.y0 + 1, plate_hi)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx, b.y0 + 1), (cx, b.y1 - 1), plate_hi, 0.6)                 # the breastplate ridge
            for y in range(b.y0 + 3, b.y1, 2):
                c.rect(b.x0 + 1, y, b.x1 - 1, y, plate_lo)                         # lames
        else:
            c.rect(b.x0 + 1, b.y0 + 2, b.x1 - 1, b.y0 + 3, plate_lo)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.4, plate)
        c.disc(cx + 1, cy - 1, 2.0, plate_hi, 1.2)
        c.rect(cx - 1, cy - 8, cx + 1, cy - 4, plume)                              # the plume
        c.disc(cx - 1, cy - 7, 1.6, plume)
        if f:
            c.rect(cx - 3, cy - 0.5, cx + 3, cy + 0.5, hexc("14141c"))              # visor slit
            c.rect(cx - 3, cy + 2, cx + 3, cy + 2.4, plate_lo)
        else:
            c.rect(cx - 3, cy + 1, cx + 3, cy + 2, plate_lo)

    def prop(c, b, f):
        tip = held_line(c, b, 9, wood, w=0.9)                                      # the mace
        c.disc(tip[0], tip[1], 2.4, plate_lo, 1.8)
        c.disc(tip[0] - 0.6, tip[1] - 0.6, 1.0, plate_hi)

    rest = dict(aim=(0.5, -1.0))
    return dict(k=8 / 6, sleeve=plate, skin=plate_lo, hand_col=plate_lo, legs=("trousers", plate_lo),
                shoes=plate_lo, torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


def scullery_maid():
    """Below stairs, underpaid, overarmed: a mob cap, a grey dress, an apron and a paring knife she
    uses three times a second. No wind-up worth the name, not much behind it either."""
    skin, hair = hexc("e8bca0"), hexc("6a3a22")
    dress, dress_lo, apron, cap = hexc("5e5a66"), hexc("44404c"), hexc("ece6da"), hexc("f4f0e8")

    def torso(c, b, f):
        coat(c, b, dress)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 3, b.y0 + 1, cx + 2, b.y1 + 2, apron)                       # apron
            c.rect(cx - 3, b.y0 + 1, cx - 2, b.y1 + 2, lo(apron, 0.85))
            c.rect(b.x0 + 1, b.y0 + 4, b.x1 - 1, b.y0 + 4, lo(apron, 0.8))          # the apron string
        else:
            c.line((b.x0 + 2, b.y0 + 4), (b.x0 + 4, b.y0 + 6), apron, 0.6)          # the bow at the back
            c.line((b.x1 - 2, b.y0 + 4), (b.x1 - 4, b.y0 + 6), apron, 0.6)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=3.4, front=f, cheeks=hexc("e89a8a"))
        c.disc(cx, cy - 2.5, 4.4, cap, 2.6)                                         # mob cap
        c.rect(cx - 4, cy - 2, cx + 4, cy - 1.5, lo(cap, 0.85))
        if f:
            c.rect(cx - 4, cy - 1, cx - 3, cy + 2, hair)
            c.rect(cx + 3, cy - 1, cx + 4, cy + 1, hair)
        else:
            c.disc(cx, cy + 0.5, 3.8, hair)
            c.disc(cx, cy - 2.5, 4.4, cap, 2.6)

    def prop(c, b, f):
        held_line(c, b, 4, STEEL, STEEL_HI, 0.5)                                    # paring knife

    rest = dict(aim=(0.8, 0.6))
    return dict(k=1.0, sleeve=dress, skin=skin, legs=("skirt", dress_lo, 3), shoes=hexc("2a2026"),
                torso=torso, head=head, prop=prop, attack="lunge", rest=rest)


# ===================================================================================================
# Hollowmere: the house's own things, and the crypt's
# ===================================================================================================

def dust_sheet_phantom():
    """Whatever was under the dust sheet in the shut-up rooms, still wearing it: a grey-white sheet with
    two eye holes, a hem that never touches the floor, and the good china, thrown three plates at a time."""
    sheet, sheet_hi, sheet_lo = hexc("cfccc4"), hexc("eeece6"), hexc("8e8a84")
    hole, china, blue = hexc("16141c"), hexc("f4f2ee"), hexc("4a6ab8")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y0 + 4, 5.5, sheet_lo, 5)
        c.disc(cx + 0.5, b.y0 + 3.6, 5.0, sheet, 4.6)
        c.line((cx - 2, b.y0 + 2), (cx - 3, b.y1), sheet_lo, 0.6)                     # folds
        c.line((cx + 2, b.y0 + 3), (cx + 2.5, b.y1), sheet_hi, 0.5)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.8, sheet_lo, 4.6)
        c.disc(cx + 0.5, cy - 0.4, 4.3, sheet, 4.1)
        c.disc(cx + 1.6, cy - 2.2, 1.6, sheet_hi, 1.0)
        if f:
            if b.mood == "dead":
                c.rect(cx - 2, cy, cx, cy + 0.4, hole)
                c.rect(cx + 2, cy, cx + 4, cy + 0.4, hole)
            else:
                ry = 1.6 if b.mood == "angry" else 1.2
                c.disc(cx - 1, cy, 0.9, hole, ry)                                    # eye holes
                c.disc(cx + 3, cy, 0.9, hole, ry)

    def prop(c, b, f):
        hx, hy = b.hand
        c.disc(hx + 0.5, hy - 0.5, 2.0, china, 1.2)                                  # a dinner plate
        c.disc(hx + 0.5, hy - 0.5, 1.2, blue, 0.6)

    rest = dict(hand=(21, 16), back_hand=(11, 17))
    return dict(k=7 / 6, sleeve=sheet, skin=sheet, hand_col=sheet_lo, arm_w=1.6, legs=("skirt", sheet, 3),
                shoes=None, torso=torso, head=head, prop=prop, attack="throw", rest=rest)


def crypt_bat():
    """A bat from the crypt roof, big enough to have opinions: leathery wings for arms, ears taller than
    its head, and two quick bites, no wind-up worth the name."""
    fur, fur_lo, wing, wing_lo = hexc("4a3a40"), hexc("2c2228"), hexc("6a4a56"), hexc("3e2a34")
    pink, eye = hexc("d07a8a"), hexc("ff5a3a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        flap = -2 if b.bob else 1
        for side in (-1, 1):                                                         # the wings
            x = cx + side * 2
            c.poly([(x, b.y0 + 1), (x + side * 9, b.y0 - 2 + flap), (x + side * 8, b.y0 + 5 + flap),
                    (x + side * 5, b.y0 + 3), (x + side * 3, b.y0 + 7)], wing if side > 0 else wing_lo)
        c.disc(cx, b.y0 + 4, 3.6, fur_lo, 4.2)
        c.disc(cx + 0.5, b.y0 + 3.6, 3.1, fur, 3.7)

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.poly([(cx - 3, cy - 2), (cx - 2.5, cy - 7), (cx - 0.5, cy - 2)], fur_lo)     # ears
        c.poly([(cx + 1, cy - 2), (cx + 2.5, cy - 7), (cx + 3.5, cy - 2)], fur)
        c.disc(cx, cy, 3.2, fur_lo, 2.9)
        c.disc(cx + 0.4, cy - 0.3, 2.7, fur, 2.4)
        if f:
            if b.mood == "dead":
                c.line((cx - 1.5, cy - 0.5), (cx + 2.5, cy - 0.5), fur_lo, 0.4)
            else:
                c.disc(cx - 0.8, cy - 0.5, 0.7, eye)
                c.disc(cx + 1.8, cy - 0.5, 0.7, eye)
            c.disc(cx + 0.6, cy + 1.2, 0.8, pink, 0.5)
            c.px(cx, cy + 2, WHITE)                                                   # fangs
            c.px(cx + 1.3, cy + 2, WHITE)

    rest = dict(hand=(20, 17), back_hand=(12, 17))
    return dict(k=5 / 6, sleeve=wing_lo, skin=fur, hand_col=fur_lo, arm_w=1.0, legs=("trousers", fur_lo),
                shoes=pink, torso=torso, head=head, attack="lunge", rest=rest)


def bone_golem():
    """Eleven generations of Hollowmeres, tidied out of their niches and stacked into one big relative:
    a ribcage of ribcages, a skull for a head and a thighbone club. Lifts it high before it lands."""
    bone, bone_hi, bone_lo, bone_dk = hexc("e2d8bc"), hexc("f6efda"), hexc("b0a484"), hexc("6e6450")
    socket, glow = hexc("1a1416"), hexc("8ad0c8")

    def torso(c, b, f):
        coat(c, b, bone_dk)
        for y in range(b.y0 + 1, b.y1, 2):
            c.rect(b.x0, y, b.x1, y, bone)                                         # ribs
            c.px(b.x0, y, bone_lo)
        cx = (b.x0 + b.x1) // 2 + 1
        c.rect(cx, b.y0, cx + 1, b.y1, bone_lo if not f else bone_hi)              # the spine / sternum
        c.disc(b.x0, b.y0, 2.0, bone, 1.4)                                         # skull pauldrons
        c.disc(b.x1, b.y0, 2.0, bone, 1.4)
        if f:
            c.px(b.x0 - 0.5, b.y0, socket)
            c.px(b.x1 + 0.5, b.y0, socket)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.2, bone_lo, 4.4)
        c.disc(cx + 0.5, cy - 0.5, 3.7, bone, 3.9)
        c.disc(cx + 1.5, cy - 2.5, 1.5, bone_hi, 1.0)
        if f:
            ec = glow if b.mood == "angry" else socket
            c.disc(cx - 1, cy, 1.1, socket)
            c.disc(cx + 2.4, cy, 1.1, socket)
            if b.mood != "dead":
                c.px(cx - 1, cy, ec)
                c.px(cx + 2.4, cy, ec)
            for x in range(-1, 4):
                c.px(cx + x, cy + 3, bone_hi)                                         # teeth
            c.rect(cx - 1, cy + 3.5, cx + 3, cy + 3.8, socket)

    def prop(c, b, f):
        tip = held_line(c, b, 8, bone, w=1.0)                                       # the thighbone
        c.disc(tip[0], tip[1], 1.8, bone_hi, 1.4)

    rest = dict(aim=(0.5, -1.0))
    return dict(k=7 / 6, sleeve=bone_lo, skin=bone, hand_col=bone, legs=("trousers", bone_lo),
                shoes=bone_dk, wide=1, torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


# ===================================================================================================
# The Kitchens (Gravemark Season 2): below stairs, where the gravy boat goes
# ===================================================================================================

def giant_cockroach():
    """Two hundred years of crumbs made them this size: a glossy brown shell, six legs' worth of
    scuttle in two, long feelers, and two quick bites."""
    shell, shell_hi, shell_lo, leg = hexc("6a3a1e"), hexc("a8643a"), hexc("40220e"), hexc("2a160a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y1 - 3, 6.0, shell_lo, 5.2)
        c.disc(cx + 0.5, b.y1 - 3.5, 5.4, shell, 4.6)
        c.line((cx + 0.5, b.y0 + 2), (cx + 0.5, b.y1 + 1), shell_lo, 0.6)            # the wing seam
        c.disc(cx + 2.5, b.y0 + 4, 1.6, shell_hi, 1.0)                               # the gloss
        for dy in (0, 2.5):
            c.line((cx - 5, b.y1 - 4 + dy), (cx - 8, b.y1 - 1 + dy), leg, 0.6)         # spare legs
            c.line((cx + 5, b.y1 - 4 + dy), (cx + 8, b.y1 - 1 + dy), leg, 0.6)

    def head(c, b, f):
        cx, cy = b.head
        cy += 4
        c.disc(cx, cy, 3.0, leg, 2.6)
        c.disc(cx + 0.4, cy - 0.3, 2.5, shell_lo, 2.1)
        if f:
            c.line((cx - 1, cy - 2), (cx - 5, cy - 9), leg, 0.4)                       # feelers
            c.line((cx + 2, cy - 2), (cx + 6, cy - 9), leg, 0.4)
            if b.mood != "dead":
                c.disc(cx - 0.8, cy - 0.3, 0.7, hexc("e8d8a0"))
                c.disc(cx + 1.8, cy - 0.3, 0.7, hexc("e8d8a0"))
            c.rect(cx - 0.5, cy + 2, cx + 1.5, cy + 2.5, hexc("c08a50"))                # mandibles
        else:
            c.line((cx - 1, cy - 2), (cx - 4, cy - 8), leg, 0.4)

    rest = dict(hand=(21, 18), back_hand=(11, 18))
    return dict(k=6 / 6, sleeve=leg, skin=leg, hand_col=leg, arm_w=0.9, legs=("trousers", leg),
                shoes=leg, wide=1, torso=torso, head=head, attack="lunge", rest=rest)


def sink_lamprey():
    """Lives in the great stone sink's dishwater and comes out of it mouth first: a grey eel standing on
    its tail, all ring of teeth, trailing suds."""
    eel, eel_hi, eel_lo, mouth = hexc("6e7a80"), hexc("9aa6ac"), hexc("464e54"), hexc("8a2a32")
    suds = hexc("e8eef0")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.rect(cx - 3, b.y0, cx + 3, b.y1 + 3, eel_lo)
        c.rect(cx - 2, b.y0, cx + 3, b.y1 + 3, eel)
        c.rect(cx + 1, b.y0, cx + 2, b.y1 + 3, eel_hi)
        for x in (-4, -1, 3):
            c.disc(cx + x, b.y1 + 4, 1.4, suds, 0.9)                                     # suds

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.disc(cx, cy, 3.6, eel_lo)
        c.disc(cx + 0.5, cy - 0.3, 3.1, eel)
        if f:
            r = 2.2 if b.mood in ("angry", "spit") else 1.6
            c.disc(cx + 0.5, cy + 0.5, r, mouth)
            for a in range(0, 360, 60):
                rad = math.radians(a)
                c.px(cx + 0.5 + math.cos(rad) * r, cy + 0.5 + math.sin(rad) * r, WHITE)   # the ring of teeth
            if b.mood != "dead":
                c.px(cx - 2, cy - 2, hexc("f0e060"))
                c.px(cx + 3, cy - 2, hexc("f0e060"))

    rest = dict(hand=(18, 19), back_hand=(14, 19))
    return dict(k=6 / 6, sleeve=eel, skin=eel, hand_col=eel_lo, arm_w=0.8, legs=("skirt", eel_lo, 1),
                shoes=None, torso=torso, head=head, attack="lunge", rest=rest)


def copper_pan_poltergeist():
    """Nobody you can see, only the kitchen's copper pans hanging off the air in roughly the shape of
    a cook, with a ladle for a head. They rattle before three of them fly at once."""
    copper, copper_hi, copper_lo, handle = hexc("c0703a"), hexc("f0a870"), hexc("7a4020"), hexc("2a2220")
    glow = hexc("a8e0d8")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        shake = 1 if b.mood == "angry" else 0
        for (x, y, r) in ((cx - 2 + shake, b.y0 + 2, 3.2), (cx + 2 - shake, b.y0 + 6, 3.0), (cx - 1, b.y1, 2.6)):
            c.disc(x, y, r, copper_lo, r * 0.8)
            c.disc(x + 0.4, y - 0.3, r * 0.8, copper, r * 0.6)
            c.px(x + r * 0.5, y - r * 0.4, copper_hi)
        c.line((cx - 5, b.y0 + 2), (cx - 8, b.y0), handle, 0.7)
        c.line((cx + 5, b.y0 + 6), (cx + 8, b.y0 + 4), handle, 0.7)

    def head(c, b, f):
        cx, cy = b.head
        c.line((cx, cy + 3), (cx, cy + 7), handle, 0.7)
        c.disc(cx, cy, 2.6, copper_lo, 2.2)                                              # the ladle
        c.disc(cx + 0.3, cy - 0.2, 2.1, copper, 1.7)
        if f and b.mood != "dead":
            c.px(cx - 1, cy, glow)
            c.px(cx + 1, cy, glow)

    rest = dict(hand=(21, 15), back_hand=(11, 16))
    return dict(k=7 / 6, sleeve=copper_lo, skin=copper, hand_col=copper, arm_w=1.2, legs=("skirt", hexc("4a3a34"), 1),
                shoes=None, torso=torso, head=head, attack="throw", rest=rest)


def range_salamander():
    """Moved into the cold range when the fire went out and has kept it warm since: a fat orange newt
    on its hind legs, back spotted with soot, that swells and spits burning grease."""
    skin, skin_hi, skin_lo, soot = hexc("e0702a"), hexc("f8b060"), hexc("a04a1a"), hexc("2a1a14")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.2 if b.mood == "swell" else 0.0
        c.disc(cx, b.y1 - 3, 5.2 + swell, skin_lo, 5.6 + swell)
        c.disc(cx + 0.6, b.y1 - 3.4, 4.6 + swell, skin, 5.0 + swell)
        c.disc(cx + 2, b.y1 - 2, 2.4, hexc("f8d088"), 3.0)                               # pale belly
        for (x, y) in ((-3, -6), (-1, -2), (-4, 0)):
            c.disc(cx + x, b.y1 + y, 0.9, soot)                                          # soot spots

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.disc(cx, cy, 3.8, skin_lo, 3.0)
        c.disc(cx + 0.5, cy - 0.3, 3.3, skin, 2.6)
        if f:
            c.disc(cx - 1, cy - 1.5, 1.0, hexc("1a1008"))
            c.disc(cx + 2.5, cy - 1.5, 1.0, hexc("1a1008"))
            c.px(cx - 0.8, cy - 1.8, WHITE)
            c.px(cx + 2.7, cy - 1.8, WHITE)
            if b.mood in ("swell", "spit"):
                c.disc(cx + 1, cy + 1.5, 1.2, hexc("ffd040"), 0.8)
            else:
                c.line((cx - 1, cy + 1.5), (cx + 3, cy + 1.5), skin_lo, 0.4)

    def back_prop(c, b, f):
        x, y = b.x0 + 1, b.y1
        c.poly([(x, y - 2), (x - 6, y + 3), (x - 7, y + 2), (x, y + 1)], skin_lo)          # the tail

    return dict(k=6 / 6, sleeve=skin, skin=skin, hand_col=skin_lo, arm_w=1.2, legs=("trousers", skin_lo),
                shoes=skin_lo, torso=torso, head=head, back_prop=back_prop, attack="spit")


def ogre_cook():
    """The house's last cook, who was an ogre; nobody in the family ever mentioned it. Green, huge, a
    stained apron, a tall hat, a cleaver and standards."""
    skin, skin_lo, apron, apron_lo, stain = hexc("7aa060"), hexc("587a44"), hexc("ece6d8"), hexc("c4bca8"), hexc("8a5a2a")
    steel = hexc("c8ccd4")

    def torso(c, b, f):
        coat(c, b, hexc("5a5a64"))
        c.rect(b.x0 + 1, b.y0 + 1, b.x1 - 1, b.y1 + 2, apron)                            # the apron
        c.rect(b.x0 + 1, b.y0 + 1, b.x0 + 2, b.y1 + 2, apron_lo)
        if f:
            c.disc((b.x0 + b.x1) / 2 + 1, b.y0 + 6, 1.4, stain, 1.0)                        # gravy
            c.px(b.x1 - 2, b.y1, stain)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.8, front=f, mouth=skin_lo)
        c.rect(cx - 3.5, cy - 9, cx + 3.5, cy - 4, WHITE)                                  # the hat
        c.disc(cx, cy - 9, 4.0, WHITE, 2.0)
        c.rect(cx - 3.5, cy - 5, cx + 3.5, cy - 4, apron_lo)
        if f:
            c.px(cx - 1, cy + 3, WHITE)                                                    # tusks
            c.px(cx + 3, cy + 3, WHITE)
            c.disc(cx - 5, cy, 1.2, skin_lo)                                               # ears

    def prop(c, b, f):
        tip = held_line(c, b, 4, hexc("3a2a1a"), w=0.8)
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        px, py = -ay / n, ax / n
        c.poly([(tip[0], tip[1]), (tip[0] + ax / n * 5, tip[1] + ay / n * 5),
                (tip[0] + ax / n * 5 + px * 3, tip[1] + ay / n * 5 + py * 3), (tip[0] + px * 3, tip[1] + py * 3)], steel)

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=9 / 6, sleeve=skin, skin=skin, hand_col=skin_lo, legs=("trousers", hexc("3a3a44")),
                shoes=hexc("2a2220"), wide=1, headroom=5, torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def dumbwaiter():
    """The house's dumbwaiter, which has started sending things up on its own: a wooden cabinet on
    stubby legs, its hatch open on a tray, a bell on top that rings when the cellar's dead are coming."""
    wood, wood_hi, wood_lo, dark = hexc("7a5030"), hexc("a07048"), hexc("4e321e"), hexc("1a120c")
    brass, tray = hexc("d0a040"), hexc("c8ccd4")

    def torso(c, b, f):
        c.rect(b.x0 - 1, b.y0 - 2, b.x1 + 1, b.y1 + 2, wood_lo)
        c.rect(b.x0, b.y0 - 2, b.x1 + 1, b.y1 + 2, wood)
        c.rect(b.x1, b.y0 - 2, b.x1 + 1, b.y1 + 2, wood_hi)
        if f:
            c.rect(b.x0 + 1, b.y0 + 1, b.x1 - 1, b.y1 - 1, dark)                         # the hatch
            c.rect(b.x0 + 1, b.y1 - 2, b.x1 - 1, b.y1 - 1, tray)                         # a tray
            c.line((b.x0 + 1, b.y0 + 1), (b.x1 - 1, b.y0 + 1), wood_lo, 0.5)

    def head(c, b, f):
        cx, cy = b.head
        cy += 5
        c.rect(cx - 4, cy - 1, cx + 4, cy + 1, wood_lo)
        c.disc(cx, cy - 3, 1.8, brass, 1.6)                                               # the bell
        c.px(cx, cy - 5, brass)
        if b.mood in ("swell", "spit", "angry"):
            c.line((cx + 3, cy - 5), (cx + 5, cy - 7), hexc("f0e0a0"), 0.4)               # ringing
            c.line((cx - 3, cy - 5), (cx - 5, cy - 7), hexc("f0e0a0"), 0.4)

    return dict(k=7 / 6, sleeve=wood_lo, skin=wood, hand_col=wood_lo, arm_w=0.8, legs=("trousers", wood_lo),
                shoes=wood_lo, wide=1, torso=torso, head=head, attack="spit")


# ===================================================================================================
# Velocorp Season 2: the Loading Docks and the Showroom
# ===================================================================================================

HIVIS, HIVIS_LO = hexc("e8e030"), hexc("b0a820")


def _crate(c, x0, y0, x1, y1, wood, wood_lo, wood_hi):
    c.rect(x0, y0, x1, y1, wood_lo)
    c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, wood)
    for y in range(int(y0) + 3, int(y1), 3):
        c.rect(x0 + 1, y, x1 - 1, y, wood_lo)                                        # planks
    c.line((x0 + 1, y0 + 1), (x1 - 1, y1 - 1), wood_hi, 0.6)                          # the brace


def crate_mimic():
    """A shipping crate that sat in the dark long enough to grow teeth: a lid that is a jaw, a tongue,
    stubby legs, a FRAGILE stencil it does not honour."""
    wood, wood_lo, wood_hi, tongue = hexc("a8784a"), hexc("6e4a2a"), hexc("c89a64"), hexc("c0404a")

    def torso(c, b, f):
        _crate(c, b.x0 - 2, b.y0 + 1, b.x1 + 2, b.y1 + 2, wood, wood_lo, wood_hi)
        if f:
            c.rect(b.x0, b.y1 - 2, b.x0 + 4, b.y1 - 1, hexc("c03030"))                 # FRAGILE

    def head(c, b, f):
        cx, cy = b.head
        cy += 5
        gape = 2.5 if b.mood == "angry" else 1.0
        c.rect(cx - 6, cy - 2 - gape, cx + 6, cy - gape, wood_lo)                       # the lid
        c.rect(cx - 5, cy - 1.5 - gape, cx + 5, cy - 0.5 - gape, wood)
        if f:
            c.rect(cx - 5, cy - gape, cx + 5, cy + 1, hexc("1a100a"))
            for x in range(-4, 5, 2):
                c.px(cx + x, cy - gape + 0.5, WHITE)                                     # teeth
                c.px(cx + x + 1, cy + 0.5, WHITE)
            if b.mood == "angry":
                c.disc(cx + 1, cy, 1.4, tongue, 0.8)
            if b.mood != "dead":
                c.px(cx - 3, cy - gape - 1.5, hexc("ffd040"))
                c.px(cx + 3, cy - gape - 1.5, hexc("ffd040"))

    rest = dict(hand=(20, 19), back_hand=(12, 19))
    return dict(k=6 / 6, sleeve=wood_lo, skin=wood, hand_col=wood_lo, arm_w=0.9, legs=("trousers", wood_lo),
                shoes=wood_lo, wide=1, torso=torso, head=head, attack="lunge", rest=rest)


def pallet_golem():
    """Stacked pallets held together by banding straps and spite; a pallet for a head with two knot-hole
    eyes. Rears up, then stamps."""
    wood, wood_lo, wood_hi, strap = hexc("c0a070"), hexc("8a6e48"), hexc("e0c48e"), hexc("3a5ab0")

    def torso(c, b, f):
        for i, y in enumerate(range(b.y0 - 1, b.y1 + 2, 3)):
            c.rect(b.x0 - 1, y, b.x1 + 1, y + 1, wood if i % 2 else wood_hi)
            c.rect(b.x0 - 1, y + 2, b.x1 + 1, y + 2, wood_lo)
        for x in (b.x0 + 1, b.x1 - 2):
            c.rect(x, b.y0 - 1, x + 1, b.y1 + 2, wood_lo)                              # blocks
        c.rect((b.x0 + b.x1) // 2, b.y0 - 1, (b.x0 + b.x1) // 2 + 0.6, b.y1 + 2, strap)  # banding strap

    def head(c, b, f):
        cx, cy = b.head
        c.rect(cx - 5, cy - 3, cx + 5, cy + 3, wood_lo)
        c.rect(cx - 5, cy - 3, cx + 5, cy - 2, wood_hi)
        c.rect(cx - 5, cy, cx + 5, cy + 1, wood)
        if f and b.mood != "dead":
            eye = hexc("ff8a30") if b.mood == "angry" else hexc("2a1a0a")
            c.disc(cx - 2, cy - 1, 0.9, eye)
            c.disc(cx + 2.5, cy - 1, 0.9, eye)

    rest = dict(aim=(0.5, -1.0))
    return dict(k=8 / 6, sleeve=wood_lo, skin=wood, hand_col=wood_lo, legs=("trousers", wood_lo),
                shoes=wood_lo, wide=1, torso=torso, head=head, attack="overhead", rest=rest)


def kobold_dockhand():
    """The night shift: a small orange kobold in a hard hat two sizes too big and a hi-vis vest, with
    a box cutter."""
    skin, skin_lo, hat = hexc("d8783a"), hexc("a8542a"), hexc("f0c020")

    def torso(c, b, f):
        coat(c, b, hexc("4a4a52"))
        c.rect(b.x0 + 1, b.y0 + 1, b.x1 - 1, b.y1, HIVIS)
        if f:
            c.rect(b.x0 + 1, b.y0 + 4, b.x1 - 1, b.y0 + 5, hexc("d8d8d8"))               # reflective band

    def head(c, b, f):
        cx, cy = b.head
        cy += 2
        c.disc(cx, cy, 3.4, skin_lo, 3.0)
        c.disc(cx + 0.5, cy - 0.3, 2.9, skin, 2.5)
        c.disc(cx, cy - 3, 4.4, hat, 2.0)                                                  # the hard hat
        c.rect(cx - 5, cy - 2, cx + 5, cy - 1.5, lo(hat, 0.8))
        if f:
            c.poly([(cx + 2, cy), (cx + 6, cy + 1), (cx + 2, cy + 2)], skin)                 # snout
            if b.mood != "dead":
                c.px(cx + 1, cy - 0.5, hexc("ffe060"))
            c.px(cx + 4, cy + 1.6, WHITE)

    def prop(c, b, f):
        held_line(c, b, 3, hexc("c8ccd4"), w=0.6)

    rest = dict(hand=(21, 17), back_hand=(11, 17))
    return dict(k=5 / 6, sleeve=HIVIS_LO, skin=skin, hand_col=skin, arm_w=1.0, legs=("trousers", hexc("3a3a44")),
                shoes=hexc("2a2220"), torso=torso, head=head, prop=prop, attack="lunge", rest=rest)


def rack_spider():
    """A spider the size of a pallet jack from the top racks: grey-violet, eight eyes, legs like
    racking struts, a strand of shrink-wrap trailing off it."""
    body, body_lo, body_hi, wrap = hexc("5c5866"), hexc("3a3844"), hexc("7e7a8a"), hexc("d8e4ec")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        for side in (-1, 1):
            for i, dy in enumerate((-2, 1, 4)):
                x0, y0 = cx + side * 3, b.y1 - 4 + dy
                c.line((x0, y0), (x0 + side * 6, y0 - 3), body_lo, 0.7)
                c.line((x0 + side * 6, y0 - 3), (x0 + side * 8, y0 + 4), body_lo, 0.7)
        c.disc(cx, b.y1 - 3, 5.0, body_lo, 4.4)
        c.disc(cx + 0.5, b.y1 - 3.4, 4.4, body, 3.8)
        c.disc(cx + 2, b.y1 - 5, 1.4, body_hi, 0.9)
        c.line((cx - 4, b.y1), (cx - 7, b.y1 + 4), wrap, 0.5)

    def head(c, b, f):
        cx, cy = b.head
        cy += 5
        swell = 0.8 if b.mood in ("swell", "spit") else 0.0
        c.disc(cx, cy, 3.0 + swell, body_lo, 2.6 + swell)
        c.disc(cx + 0.4, cy - 0.3, 2.5 + swell, body, 2.1 + swell)
        if f and b.mood != "dead":
            for (x, y) in ((-1.5, -1), (0, -1.5), (1.5, -1.5), (3, -1), (-0.5, 0.3), (2, 0.3)):
                c.px(cx + x, cy + y, hexc("ff4a5a"))

    return dict(k=6 / 6, sleeve=body_lo, skin=body, hand_col=body_lo, arm_w=0.7, legs=("trousers", body_lo),
                shoes=body_lo, wide=1, torso=torso, head=head, attack="spit")


def hobgoblin_foreman():
    """Whistle, clipboard, a wide swing: a broad grey-green hobgoblin in a hi-vis vest with FOREMAN on
    the back, a white hard hat and a crowbar."""
    skin, skin_lo = hexc("7a8a5a"), hexc("5a6a40")

    def torso(c, b, f):
        coat(c, b, hexc("5a4a3a"))
        c.rect(b.x0 + 1, b.y0, b.x1 - 1, b.y1, HIVIS)
        c.rect(b.x0 + 1, b.y0 + 4, b.x1 - 1, b.y0 + 5, hexc("d8d8d8"))
        if f:
            c.line((b.x0 + 2, b.y0), (b.x0 + 4, b.y0 + 3), hexc("2a2a2a"), 0.4)              # whistle cord
            c.disc(b.x0 + 4, b.y0 + 3.5, 0.8, hexc("c8ccd4"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.6, front=f, mouth=skin_lo)
        c.disc(cx, cy - 3.5, 4.6, WHITE, 2.2)
        c.rect(cx - 5.5, cy - 2.5, cx + 5.5, cy - 2, hexc("c8c8c0"))
        if f:
            c.poly([(cx - 5, cy - 1), (cx - 8, cy - 3), (cx - 5, cy + 1)], skin)               # ears
            c.px(cx + 2, cy + 3, WHITE)

    def prop(c, b, f):
        tip = held_line(c, b, 9, hexc("b03030"), w=0.8)
        c.line(tip, (tip[0] - 1.5, tip[1] + 1.5), hexc("b03030"), 0.8)

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=8 / 6, sleeve=skin, skin=skin, hand_col=skin_lo, legs=("trousers", hexc("3a3a44")),
                shoes=hexc("2a2220"), wide=1, torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def packing_station():
    """A packing bench that packs on its own: a steel bench on legs, a tape gun for an arm, a roll of
    brown tape on top and a stack of flat cardboard."""
    steel, steel_lo, card, tape = hexc("8a8e96"), hexc("5a5e66"), hexc("b08a5a"), hexc("c89a5a")

    def torso(c, b, f):
        c.rect(b.x0 - 2, b.y0, b.x1 + 2, b.y0 + 2, steel)                                    # the bench top
        c.rect(b.x0 - 2, b.y0 + 2, b.x1 + 2, b.y0 + 2.5, steel_lo)
        c.rect(b.x0 - 1, b.y0 + 3, b.x1 + 1, b.y1, steel_lo)
        if f:
            c.rect(b.x0, b.y0 + 4, b.x1, b.y1 - 2, card)                                   # cardboard
            c.rect(b.x0, b.y0 + 6, b.x1, b.y0 + 6, lo(card, 0.7))

    def head(c, b, f):
        cx, cy = b.head
        cy += 6
        c.disc(cx, cy - 1, 2.8, tape, 2.0)                                                   # the tape roll
        c.disc(cx, cy - 1, 1.2, steel_lo, 0.8)
        if b.mood in ("angry", "spit", "swell"):
            c.line((cx + 3, cy - 1), (cx + 6, cy - 3), tape, 0.6)

    return dict(k=7 / 6, sleeve=steel_lo, skin=steel, hand_col=steel_lo, arm_w=0.8, legs=("trousers", steel_lo),
                shoes=steel_lo, wide=1, torso=torso, head=head, attack="spit")


def flat_pack_golem():
    """Assembled from the wrong instructions: birch panels in roughly the right places, a drawer for a
    chest, shelves for arms, a hex key stuck in its head, screws left over."""
    birch, birch_lo, birch_hi, screw = hexc("e0c896"), hexc("b09a6a"), hexc("f4e4bc"), hexc("8a8e96")

    def torso(c, b, f):
        c.rect(b.x0 - 1, b.y0, b.x1 + 1, b.y1 + 1, birch_lo)
        c.rect(b.x0, b.y0, b.x1 + 1, b.y1, birch)
        c.rect(b.x1, b.y0, b.x1 + 1, b.y1, birch_hi)
        if f:
            cx = (b.x0 + b.x1) // 2
            c.rect(b.x0 + 1, b.y0 + 3, b.x1 - 1, b.y0 + 6, birch_lo)                          # a drawer
            c.rect(cx, b.y0 + 4, cx + 1, b.y0 + 4.5, screw)
            c.px(b.x0 + 1, b.y1 - 1, screw)
            c.px(b.x1 - 1, b.y0 + 1, screw)

    def head(c, b, f):
        cx, cy = b.head
        c.rect(cx - 4, cy - 3, cx + 4, cy + 3, birch_lo)
        c.rect(cx - 3.5, cy - 3, cx + 4, cy + 2.5, birch)
        c.line((cx + 2, cy - 3), (cx + 4, cy - 7), screw, 0.6)                                 # the hex key
        c.line((cx + 4, cy - 7), (cx + 6, cy - 7), screw, 0.6)
        if f and b.mood != "dead":
            c.disc(cx - 1.5, cy, 0.8, hexc("2a2a3a"))
            c.disc(cx + 2, cy, 0.8, hexc("2a2a3a"))

    def prop(c, b, f):
        tip = held_line(c, b, 7, birch_lo, w=1.2)                                               # a loose shelf
        c.px(tip[0], tip[1], screw)

    rest = dict(aim=(0.4, -1.0))
    return dict(k=7 / 6, sleeve=birch_lo, skin=birch, hand_col=birch_lo, legs=("trousers", birch_lo),
                shoes=birch_lo, torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def rug_lurker():
    """A blue-and-yellow striped rug that breathes, rising off the floor on its hind edge: a rug with a
    face, a fringe for teeth."""
    blue, blue_lo, yellow, fringe = hexc("3a5ab0"), hexc("2a4080"), hexc("f0c830"), hexc("f4ecd8")

    def torso(c, b, f):
        c.rect(b.x0 - 2, b.y0 - 1, b.x1 + 2, b.y1 + 3, blue_lo)
        c.rect(b.x0 - 1, b.y0 - 1, b.x1 + 2, b.y1 + 2, blue)
        for y in range(b.y0 + 1, b.y1 + 2, 4):
            c.rect(b.x0 - 1, y, b.x1 + 2, y + 1, yellow)                                        # stripes
        for x in range(int(b.x0) - 1, int(b.x1) + 3, 2):
            c.px(x, b.y1 + 3.5, fringe)

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.rect(cx - 5, cy - 2, cx + 5, cy + 2, blue)
        c.rect(cx - 5, cy - 2, cx + 5, cy - 1, yellow)
        for x in range(-5, 6, 2):
            c.px(cx + x, cy - 3, fringe)                                                          # fringe
        if f and b.mood != "dead":
            c.disc(cx - 2, cy + 0.5, 0.8, hexc("f8f0d0"))
            c.disc(cx + 2.5, cy + 0.5, 0.8, hexc("f8f0d0"))
            c.px(cx - 2, cy + 0.5, hexc("1a1a2a"))
            c.px(cx + 2.5, cy + 0.5, hexc("1a1a2a"))

    rest = dict(hand=(20, 18), back_hand=(12, 18))
    return dict(k=6 / 6, sleeve=blue_lo, skin=blue, hand_col=blue_lo, arm_w=0.9, legs=("skirt", blue_lo, 2),
                shoes=None, torso=torso, head=head, attack="lunge", rest=rest)


def display_moth():
    """Huge and pale, drawn to the display lamps: dusty cream wings with two eye spots, feathery
    antennae, a furry body."""
    wing, wing_lo, fur, spot = hexc("e4dcc4"), hexc("b8ae94"), hexc("c8bca0"), hexc("6a5a8a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        flap = -1.5 if b.bob else 1
        for side in (-1, 1):
            x = cx + side * 2
            pts = [(x, b.y0 + 1), (x + side * 8, b.y0 - 3 + flap), (x + side * 9, b.y0 + 4 + flap), (x + side * 4, b.y1)]
            c.poly(pts, wing if side > 0 else wing_lo)
            c.disc(x + side * 5.5, b.y0 + 1.5 + flap, 1.4, spot, 1.2)
        c.disc(cx, b.y0 + 5, 2.4, fur, 5.0)

    def head(c, b, f):
        cx, cy = b.head
        cy += 4
        c.disc(cx, cy, 2.6, fur, 2.4)
        c.line((cx - 1, cy - 2), (cx - 4, cy - 7), wing_lo, 0.6)                                   # antennae
        c.line((cx + 1, cy - 2), (cx + 4, cy - 7), wing_lo, 0.6)
        if f and b.mood != "dead":
            c.disc(cx - 1, cy, 0.8, hexc("1a1a1a"))
            c.disc(cx + 1.5, cy, 0.8, hexc("1a1a1a"))

    rest = dict(hand=(19, 17), back_hand=(13, 17))
    return dict(k=6 / 6, sleeve=fur, skin=fur, hand_col=wing_lo, arm_w=0.7, legs=("trousers", wing_lo),
                shoes=wing_lo, torso=torso, head=head, attack="spit", rest=rest)


def meatball_jelly():
    """From the canteen's hot counter: a quivering heap of brown meatballs in pale cream sauce, with a
    sprig of something green and a lingonberry eye."""
    ball, ball_lo, ball_hi, sauce, berry = hexc("8a5030"), hexc("5e341e"), hexc("b07048"), hexc("e8d8b0"), hexc("c02838")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.0 if b.mood == "swell" else 0.0
        c.disc(cx, b.y1 - 1, 7.5 + swell, sauce, 5.5 + swell)
        for (x, y, r) in ((-4, -2, 2.6), (0, -4, 3.0), (4, -2, 2.6), (-2, 1, 2.6), (3, 1, 2.4)):
            c.disc(cx + x, b.y1 + y, r, ball_lo)
            c.disc(cx + x + 0.4, b.y1 + y - 0.4, r - 0.6, ball)
            c.px(cx + x + 1, b.y1 + y - 1, ball_hi)

    def head(c, b, f):
        cx, cy = b.head
        cy += 4
        c.disc(cx, cy, 3.2, ball_lo)
        c.disc(cx + 0.4, cy - 0.4, 2.6, ball)
        c.line((cx, cy - 3), (cx + 2, cy - 5), hexc("4a8a3a"), 0.6)                                 # parsley
        if f and b.mood != "dead":
            c.disc(cx - 1, cy, 1.0, berry)
            c.disc(cx + 1.8, cy, 1.0, berry)

    return dict(k=7 / 6, sleeve=sauce, skin=ball, hand_col=sauce, arm_w=1.2, legs=("skirt", sauce, 3),
                shoes=None, wide=1, torso=torso, head=head, attack="spit")


def assembly_imp():
    """Holds the instructions, and therefore the power: a small red imp in a blue shop apron, a hex key
    in one hand and the instruction booklet tucked under the other arm."""
    skin, skin_lo, apron = hexc("c84030"), hexc("8a2a20"), hexc("2a4a9a")

    def torso(c, b, f):
        coat(c, b, skin)
        c.rect(b.x0 + 1, b.y0 + 1, b.x1 - 1, b.y1 + 1, apron)
        if f:
            c.rect(b.x0 + 2, b.y0 + 3, b.x0 + 5, b.y0 + 4, hexc("f0c830"))                       # name badge
            c.rect(b.x1 - 4, b.y0 + 5, b.x1 + 1, b.y0 + 9, WHITE)                                # the booklet
            c.rect(b.x1 - 3, b.y0 + 6, b.x1, b.y0 + 6, hexc("8a8a8a"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.0, front=f, mouth=skin_lo)
        c.poly([(cx - 3, cy - 3), (cx - 4, cy - 7), (cx - 1, cy - 4)], skin_lo)                    # horns
        c.poly([(cx + 2, cy - 4), (cx + 4, cy - 7), (cx + 4, cy - 3)], skin_lo)

    def prop(c, b, f):
        tip = held_line(c, b, 3, hexc("8a8e96"), w=0.6)
        c.line(tip, (tip[0] + 1.5, tip[1]), hexc("8a8e96"), 0.6)

    def back_prop(c, b, f):
        x, y = b.x0 + 1, b.y1
        c.line((x, y), (x - 4, y + 3), skin_lo, 0.6)
        c.poly([(x - 4, y + 2), (x - 6, y + 3.5), (x - 4, y + 4)], skin_lo)                           # the tail

    rest = dict(hand=(21, 17), back_hand=(11, 17))
    return dict(k=6 / 6, sleeve=skin, skin=skin, hand_col=skin_lo, legs=("trousers", hexc("2a2a34")),
                shoes=hexc("1a1a1a"), torso=torso, head=head, prop=prop, back_prop=back_prop, attack="lunge", rest=rest)


def returns_desk():
    """The Returns Desk: a blue-and-yellow service counter on legs, a RETURNS sign on a pole, a bell, a
    pile of slightly wrong furniture behind it."""
    blue, blue_lo, yellow, top = hexc("2a4a9a"), hexc("1a3070"), hexc("f0c830"), hexc("e0c896")

    def torso(c, b, f):
        c.rect(b.x0 - 2, b.y0, b.x1 + 2, b.y0 + 2, top)                                          # counter top
        c.rect(b.x0 - 2, b.y0 + 2, b.x1 + 2, b.y1 + 1, blue_lo)
        c.rect(b.x0 - 1, b.y0 + 2, b.x1 + 2, b.y1, blue)
        if f:
            c.rect(b.x0, b.y0 + 4, b.x1, b.y0 + 5, yellow)

    def head(c, b, f):
        cx, cy = b.head
        c.line((cx, cy + 4), (cx, cy - 2), hexc("8a8e96"), 0.6)
        c.rect(cx - 4, cy - 5, cx + 4, cy - 2, yellow)                                             # RETURNS sign
        c.rect(cx - 3, cy - 4, cx + 3, cy - 3.4, blue_lo)
        c.disc(cx + 4, cy + 5, 1.2, hexc("d0a040"), 0.9)                                             # the bell
        if b.mood in ("angry", "spit", "swell"):
            c.line((cx + 5, cy + 3), (cx + 7, cy + 1), hexc("f0e0a0"), 0.4)

    return dict(k=7 / 6, sleeve=blue_lo, skin=blue, hand_col=blue_lo, arm_w=0.8, legs=("trousers", blue_lo),
                shoes=blue_lo, wide=1, torso=torso, head=head, attack="spit")


# ===================================================================================================
# The Grounds (Gravemark Season 2): the estate at night
# ===================================================================================================

YEW, YEW_LO, YEW_HI = hexc("3a6a3a"), hexc("264a28"), hexc("5a8a4a")


def _hedge(c, cx, cy, rx, ry, salt=0):
    c.disc(cx, cy, rx, YEW_LO, ry)
    c.disc(cx + 0.4, cy - 0.4, rx - 0.6, YEW, ry - 0.6)
    for i in range(4):
        a = (i * 97 + salt * 31) % 360
        c.px(cx + math.cos(math.radians(a)) * rx * 0.5, cy + math.sin(math.radians(a)) * ry * 0.5, YEW_HI)


def topiary_hound():
    """A yew hedge clipped into a hound: a clipped body, a muzzle and two pointed ears, and a pair of
    berries for eyes."""
    def torso(c, b, f):
        _hedge(c, (b.x0 + b.x1) / 2 + 0.5, b.y1 - 3, 6.0, 4.5, 1)

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        _hedge(c, cx, cy, 3.4, 3.0, 2)
        c.poly([(cx - 3, cy - 2), (cx - 2, cy - 6), (cx - 0.5, cy - 2.5)], YEW_LO)
        c.poly([(cx + 1, cy - 2.5), (cx + 2.5, cy - 6), (cx + 3.5, cy - 2)], YEW)
        if f:
            c.poly([(cx + 2, cy), (cx + 6, cy + 0.8), (cx + 2, cy + 2.2)], YEW)
            if b.mood != "dead":
                eye = hexc("ff3a3a") if b.mood == "angry" else hexc("c02838")
                c.px(cx + 1, cy - 0.6, eye)

    rest = dict(hand=(21, 19), back_hand=(11, 19))
    return dict(k=6 / 6, sleeve=YEW_LO, skin=YEW, hand_col=YEW_LO, arm_w=1.2, legs=("trousers", YEW_LO),
                shoes=YEW_LO, wide=1, torso=torso, head=head, attack="lunge", rest=rest)


def lake_toad():
    """Waist-high, warty, khaki and wet from the black lake, with a pale throat that swells before it
    jumps."""
    skin, skin_lo, wart, throat = hexc("5a7040"), hexc("3e4e2a"), hexc("7a8a50"), hexc("d8d0a0")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y1 - 2, 6.5, skin_lo, 5.0)
        c.disc(cx + 0.5, b.y1 - 2.6, 5.8, skin, 4.4)
        for (x, y) in ((-3, -4), (2, -5), (-1, -1), (4, -2)):
            c.disc(cx + x, b.y1 + y, 0.8, wart)

    def head(c, b, f):
        cx, cy = b.head
        cy += 5
        c.disc(cx, cy, 4.4, skin_lo, 3.0)
        c.disc(cx + 0.4, cy - 0.3, 3.9, skin, 2.6)
        if b.mood in ("angry", "swell"):
            c.disc(cx + 1, cy + 2.5, 2.6, throat, 1.8)                                        # the gulp
        for ex in (cx - 2, cx + 2.5):
            c.disc(ex, cy - 2.5, 1.4, skin_lo)
            if f and b.mood != "dead":
                c.disc(ex, cy - 2.6, 0.9, hexc("e0c040"))
                c.px(ex, cy - 2.6, hexc("1a1a1a"))
        if f:
            c.line((cx - 3, cy + 1), (cx + 4, cy + 1), skin_lo, 0.4)

    rest = dict(hand=(21, 19), back_hand=(11, 19))
    return dict(k=6 / 6, sleeve=skin, skin=skin, hand_col=skin_lo, arm_w=1.2, legs=("trousers", skin_lo),
                shoes=skin_lo, wide=1, torso=torso, head=head, attack="lunge", rest=rest)


def scarecrow():
    """From the old orchard: a sacking head with stitched eyes, a battered hat, a tattered coat on a
    cross-pole, straw poking out at the cuffs, and a windfall apple to throw."""
    sack, sack_lo, coat_c, straw, hat = hexc("c8a870"), hexc("9a8050"), hexc("5a4a6a"), hexc("e8c860"), hexc("3a3028")

    def torso(c, b, f):
        coat(c, b, coat_c)
        c.rect(b.x0 - 3, b.y0, b.x1 + 3, b.y0 + 1, hexc("6a4a2e"))                                  # cross-pole
        for x in (b.x0 + 1, b.x1 - 2):
            c.rect(x, b.y0 + 3, x + 1, b.y0 + 4, hexc("8a6a8a"))                                       # patches
        c.line((b.x0, b.y1), (b.x0 - 1, b.y1 + 2), straw, 0.5)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.2, sack_lo)
        c.disc(cx + 0.4, cy - 0.3, 3.7, sack)
        c.disc(cx, cy - 4, 5.0, hat, 1.4)                                                              # the hat
        c.disc(cx - 0.5, cy - 5.5, 2.6, hat, 2.0)
        if f:
            for ex in (cx - 1.5, cx + 2):
                c.line((ex - 0.8, cy - 0.8), (ex + 0.8, cy + 0.8), hexc("1a1a1a"), 0.4)
                c.line((ex - 0.8, cy + 0.8), (ex + 0.8, cy - 0.8), hexc("1a1a1a"), 0.4)
            c.line((cx - 2, cy + 2.4), (cx + 3, cy + 2.4), hexc("1a1a1a"), 0.4)

    def prop(c, b, f):
        hx, hy = b.hand
        c.disc(hx + 0.5, hy - 0.5, 1.4, hexc("8a5a2a"))                                                  # a windfall apple
        c.px(hx + 0.5, hy - 2, hexc("4a6a2a"))

    rest = dict(hand=(22, 15), back_hand=(10, 15))
    return dict(k=7 / 6, sleeve=coat_c, skin=sack, hand_col=straw, legs=("trousers", hexc("4a3a2a")),
                shoes=hexc("2a2018"), torso=torso, head=head, prop=prop, attack="throw", rest=rest)


def marsh_wisp():
    """A cold light over the lake: a bright teal flame with a pale core and a trailing wisp, and two
    dark eye-holes in the glow."""
    glow, glow_lo, core = hexc("7ae0d8"), hexc("3a9aa0"), hexc("e8fffa")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.poly([(cx - 3, b.y0 + 2), (cx + 3, b.y0 + 2), (cx + 1, b.y1 + 4), (cx - 1, b.y1 + 5)], glow_lo)
        c.poly([(cx - 2, b.y0 + 2), (cx + 2, b.y0 + 2), (cx + 0.5, b.y1 + 2)], glow)

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.disc(cx, cy, 4.0, glow_lo)
        c.disc(cx + 0.3, cy - 0.3, 3.2, glow)
        c.disc(cx + 0.6, cy - 0.6, 1.8, core)
        c.poly([(cx - 2, cy - 3), (cx, cy - 8), (cx + 2, cy - 3)], glow)
        if f and b.mood != "dead":
            c.disc(cx - 1, cy, 0.7, hexc("1a3a40"))
            c.disc(cx + 2, cy, 0.7, hexc("1a3a40"))

    return dict(k=5 / 6, sleeve=glow_lo, skin=glow, hand_col=glow, arm_w=0.6, legs=("skirt", glow_lo, 1),
                shoes=None, torso=torso, head=head, attack="spit")


def groundskeeper():
    """Unpaid since 1806 and still trimming: a grey, long-dead gardener in a moss-green smock and a
    flat cap, with a pair of shears as long as he is."""
    skin, smock, cap = hexc("a8b0a0"), hexc("4a5a3a"), hexc("3a3a30")

    def torso(c, b, f):
        coat(c, b, smock)
        c.rect(b.x0 + 1, b.y0 + 5, b.x1 - 1, b.y0 + 6, lo(smock, 0.8))
        if f:
            c.px(b.x0 + 2, b.y0 + 8, hexc("6a8a4a"))                                                   # a sprig of moss

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.4, front=f, mouth=lo(skin, 0.6))
        c.disc(cx, cy - 3.5, 4.6, cap, 1.6)
        c.rect(cx, cy - 3, cx + 5, cy - 2.4, cap)
        if f:
            c.rect(cx - 2, cy + 3, cx + 3, cy + 3.6, hexc("d0d0c8"))                                     # whiskers

    def prop(c, b, f):
        tip = held_line(c, b, 10, hexc("a8acb4"), w=0.7)
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        c.line(tip, (tip[0] - ay / n * 2, tip[1] + ax / n * 2), hexc("a8acb4"), 0.7)                    # the open blade

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=8 / 6, sleeve=smock, skin=skin, hand_col=skin, legs=("trousers", hexc("3a3428")),
                shoes=hexc("2a2018"), torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def chapel_bell():
    """The ruined chapel's bell in a broken wooden frame: green-bronze, cracked, a rope that swings on
    its own."""
    bronze, bronze_lo, verdigris, wood = hexc("b08a40"), hexc("7a5a28"), hexc("5aa08a"), hexc("5a3a24")

    def torso(c, b, f):
        for x in (b.x0 - 2, b.x1 + 2):
            c.rect(x, b.y0 - 6, x + 1, b.y1 + 2, wood)                                                    # the frame
        c.rect(b.x0 - 2, b.y0 - 7, b.x1 + 3, b.y0 - 6, wood)
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.poly([(cx - 2, b.y0 - 5), (cx + 2, b.y0 - 5), (cx + 5, b.y1), (cx - 5, b.y1)], bronze_lo)
        c.poly([(cx - 1.5, b.y0 - 5), (cx + 2, b.y0 - 5), (cx + 4, b.y1 - 1), (cx - 3, b.y1 - 1)], bronze)
        c.px(cx - 2, b.y0, verdigris)
        c.px(cx + 1, b.y0 + 3, verdigris)
        c.line((cx + 1, b.y0 - 3), (cx - 1, b.y1 - 2), bronze_lo, 0.4)                                  # the crack
        swing = 2 if b.mood in ("swell", "spit", "angry") else 0
        c.line((cx, b.y1), (cx + swing, b.y1 + 5), hexc("c8b890"), 0.5)                                 # the rope

    def head(c, b, f):
        pass

    return dict(k=7 / 6, sleeve=wood, skin=bronze, hand_col=wood, arm_w=0.1, legs=("trousers", wood),
                shoes=wood, wide=1, torso=torso, head=head, attack="spit")


# ===================================================================================================
# Wychwood (the campaign's woods, Act 1)
# ===================================================================================================

def board_hound():
    """The Board's retrieval hound: a lean grey-brown mastiff in a studded leather collar with a brass
    Board tag, red eyes when angry."""
    fur, fur_lo, fur_hi = hexc("7a6a5a"), hexc("544638"), hexc("9a8a76")
    leather, brass = hexc("3a2418"), hexc("d8b040")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y1 - 3, 7.0, fur_lo, 3.8)
        c.disc(cx + 0.4, b.y1 - 3.6, 6.3, fur, 3.3)
        c.line((cx - 5, b.y1 - 5), (cx + 4, b.y1 - 5.5), fur_hi, 0.4)
        c.line((cx - 7, b.y1 - 3), (cx - 10, b.y1 - 6), fur_lo, 0.6)                                   # tail
        for x in (-4, 4):
            c.rect(cx + x - 1, b.y1 - 1, cx + x, b.y1 + 1, fur_lo)                                      # legs

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.disc(cx, cy, 3.6, fur_lo, 3.2)
        c.disc(cx + 0.4, cy - 0.4, 3.0, fur, 2.7)
        c.poly([(cx - 3, cy - 2), (cx - 3.5, cy - 5.5), (cx - 0.8, cy - 2.5)], fur_lo)                  # drop ears
        c.poly([(cx + 1.5, cy - 2.5), (cx + 3.5, cy - 5), (cx + 4, cy - 1.5)], fur_lo)
        c.rect(cx - 3, cy + 2.4, cx + 3, cy + 3.8, leather)                                              # the collar
        for x in (-2, 0, 2):
            c.px(cx + x, cy + 3, hexc("a8a8a0"))
        if f:
            c.poly([(cx + 2, cy - 0.5), (cx + 6.5, cy + 0.5), (cx + 2, cy + 2.4)], fur_hi)
            c.px(cx + 6, cy + 0.6, hexc("1a1a1a"))
            c.disc(cx + 0.5, cy + 5.2, 0.9, brass)                                                       # the tag
            if b.mood != "dead":
                eye = hexc("ff3030") if b.mood == "angry" else hexc("c8a040")
                c.px(cx + 1, cy - 0.8, eye)
                c.px(cx + 2, cy - 0.8, eye)

    rest = dict(hand=(21, 19), back_hand=(11, 19))
    return dict(k=6 / 6, sleeve=fur_lo, skin=fur, hand_col=fur_lo, arm_w=1.2, legs=("trousers", fur_lo),
                shoes=fur_lo, wide=1, torso=torso, head=head, attack="lunge", rest=rest)


def tusked_boar():
    """A bristly dark-brown wild boar, low and wide, with pale curved tusks and a ridge of hair."""
    hide, hide_lo, bristle, tusk = hexc("4a3020"), hexc("2e1c12"), hexc("6a4a30"), hexc("ece0c0")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y1 - 3, 8.0, hide_lo, 4.6)
        c.disc(cx + 0.4, b.y1 - 3.6, 7.3, hide, 4.1)
        for i in range(6):                                                                               # the ridge
            x = cx - 6 + i * 2.2
            c.poly([(x - 1, b.y1 - 6.5), (x, b.y1 - 9.5), (x + 1, b.y1 - 6.5)], bristle)
        for x in (-5, 5):
            c.rect(cx + x - 1, b.y1 - 1, cx + x + 1, b.y1 + 1, hide_lo)

    def head(c, b, f):
        cx, cy = b.head
        cy += 4
        c.disc(cx, cy, 4.2, hide_lo, 3.4)
        c.disc(cx + 0.4, cy - 0.4, 3.7, hide, 3.0)
        c.poly([(cx - 3, cy - 2.5), (cx - 3, cy - 5.5), (cx - 0.5, cy - 3)], hide_lo)                    # ears
        c.poly([(cx + 1, cy - 3), (cx + 3, cy - 5.5), (cx + 3.5, cy - 2)], hide)
        if f:
            c.disc(cx + 4, cy + 1, 2.2, hexc("8a5a4a"), 1.8)                                              # snout
            c.px(cx + 5, cy + 0.6, hide_lo)
            c.poly([(cx + 3, cy + 2), (cx + 4.5, cy + 4), (cx + 6.5, cy + 0.8), (cx + 5.5, cy + 2)], tusk)
            if b.mood != "dead":
                c.px(cx + 1.5, cy - 1, hexc("ff4a30") if b.mood == "angry" else hexc("e8d0a0"))

    rest = dict(hand=(21, 19), back_hand=(11, 19))
    return dict(k=7 / 6, sleeve=hide_lo, skin=hide, hand_col=hide_lo, arm_w=1.4, legs=("trousers", hide_lo),
                shoes=hide_lo, wide=1, torso=torso, head=head, attack="lunge", rest=rest)


def bramble_shambler():
    """A walking thicket: a tangle of dark thorny vines in a rough humanoid hump, purple blackberries
    and thorns as pale pixels."""
    vine, vine_lo, vine_hi = hexc("3a2a38"), hexc("221a24"), hexc("5a4458")
    berry, thorn = hexc("7a2a8a"), hexc("e0d8b8")

    def tangle(c, cx, cy, rx, ry, salt):
        c.disc(cx, cy, rx, vine_lo, ry)
        c.disc(cx + 0.4, cy - 0.4, rx - 0.7, vine, ry - 0.7)
        for i in range(5):
            a = (i * 71 + salt * 37) % 360
            x, y = cx + math.cos(math.radians(a)) * rx * 0.8, cy + math.sin(math.radians(a)) * ry * 0.8
            c.line((x, y), (x + math.cos(math.radians(a)) * 2, y + math.sin(math.radians(a)) * 2), vine_hi, 0.4)
            c.px(x + math.cos(math.radians(a)) * 2.4, y + math.sin(math.radians(a)) * 2.4, thorn)

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        tangle(c, cx, b.y1 - 3, 8.0, 7.0, 1)
        tangle(c, cx - 1, b.y0 + 2, 6.0, 4.5, 2)
        for (x, y) in ((-4, 1), (3, 4), (5, -1), (-2, 7)):
            c.disc(cx + x, b.y0 + y, 1.1, berry)
            c.px(cx + x - 0.4, b.y0 + y - 0.5, hexc("c07ad0"))

    def head(c, b, f):
        cx, cy = b.head
        tangle(c, cx, cy + 1, 3.8, 3.4, 3)
        if f:
            if b.mood != "dead":
                c.px(cx - 0.5, cy + 0.5, hexc("e8e060"))
                c.px(cx + 2, cy + 0.5, hexc("e8e060"))
            c.px(cx + 1, cy + 2.6, thorn)

    rest = dict(hand=(23, 17), back_hand=(9, 17))
    return dict(k=8 / 6, sleeve=vine_lo, skin=vine, hand_col=vine_hi, arm_w=2.0, legs=("trousers", vine_lo),
                shoes=vine_lo, wide=1, torso=torso, head=head, attack="overhead", rest=rest)


def spriggan():
    """A small bark-skinned woodland sprite with a leafy crown, glowing green eyes and a bundle of
    thorn darts."""
    bark, bark_lo, leaf, leaf_hi = hexc("7a5a3a"), hexc("4e3624"), hexc("5a8a30"), hexc("8aba48")

    def torso(c, b, f):
        coat(c, b, bark)
        c.line((b.x0 + 2, b.y0 + 1), (b.x0 + 2, b.y1 - 1), bark_lo, 0.4)
        c.line((b.x1 - 2, b.y0 + 2), (b.x1 - 2, b.y1 - 2), bark_lo, 0.4)
        c.px(b.x0 + 4, b.y0 + 3, leaf)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.2, bark_lo)
        c.disc(cx + 0.4, cy - 0.4, 3.6, bark)
        for i, dx in enumerate((-4, -2, 0, 2, 4)):                                                       # leafy crown
            c.poly([(cx + dx - 1.2, cy - 2.5), (cx + dx, cy - 7 - (i % 2)), (cx + dx + 1.2, cy - 2.5)],
                   leaf if i % 2 else leaf_hi)
        c.poly([(cx - 4.5, cy), (cx - 7, cy - 2.5), (cx - 3.5, cy - 1)], bark_lo)                       # pointed ears
        c.poly([(cx + 3.5, cy - 1), (cx + 6.5, cy - 2.5), (cx + 4.5, cy + 0.5)], bark)
        if f:
            if b.mood != "dead":
                for ex in (cx - 0.8, cx + 2):
                    c.blk(ex, cy - 0.5, 1, 2, hexc("7aff5a"))
            c.line((cx - 0.5, cy + 2.4), (cx + 3, cy + 2.4), bark_lo, 0.4)

    def prop(c, b, f):
        hx, hy = b.hand
        for dy in (-1.5, 0, 1.5):
            c.line((hx - 1, hy + dy), (hx + 3, hy + dy - 1), hexc("d8d0a8"), 0.4)                         # darts
        c.px(hx + 3, hy - 2.5, hexc("ece4c0"))

    rest = dict(hand=(21, 16), back_hand=(11, 16))
    return dict(k=5 / 6, sleeve=bark_lo, skin=bark, hand_col=bark_lo, arm_w=0.8, legs=("trousers", bark_lo),
                shoes=leaf, torso=torso, head=head, prop=prop, attack="throw", rest=rest)


def huntsman():
    """The Warden's Huntsman: a dark green hunting coat, a brown leather bandolier, a feathered hunter's
    hat and a heavy billhook."""
    green, leather, hatc, skin = hexc("2e4a30"), hexc("6a4428"), hexc("3a3024"), hexc("c89a78")

    def torso(c, b, f):
        coat(c, b, green)
        c.line((b.x0, b.y0), (b.x1, b.y1), leather, 0.9)                                                  # the bandolier
        for t in (0.3, 0.6):
            c.px(b.x0 + (b.x1 - b.x0) * t, b.y0 + (b.y1 - b.y0) * t - 1, hexc("d8b040"))
        c.rect(b.x0, b.y1 - 1, b.x1, b.y1, hexc("2a1a10"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.4, front=f, mouth=lo(skin, 0.6))
        c.disc(cx, cy - 3.2, 5.6, hatc, 1.2)                                                              # brim
        c.poly([(cx - 3, cy - 3.5), (cx - 2, cy - 7.5), (cx + 3, cy - 7.5), (cx + 4, cy - 3.5)], hatc)
        c.line((cx + 3, cy - 6), (cx + 7, cy - 10), hexc("d8503a"), 0.6)                                  # the feather
        c.line((cx + 3, cy - 6), (cx + 6, cy - 8), hexc("e8e0c0"), 0.4)

    def prop(c, b, f):
        tip = held_line(c, b, 11, hexc("5a3a22"), w=0.8)
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        c.poly([tip, (tip[0] - ay / n * 3.5, tip[1] + ax / n * 3.5),
                (tip[0] - ax / n * 3, tip[1] - ay / n * 3)], hexc("b8bcc4"))                              # the hooked blade
        c.px(tip[0], tip[1], hexc("eef0f4"))

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=8 / 6, sleeve=green, skin=skin, hand_col=leather, legs=("trousers", hexc("3a3022")),
                shoes=hexc("2a1c12"), torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def wasp_nest():
    """A papery grey-ochre wasp nest hanging from a broken branch stump, banded, with a dark entrance
    hole and a couple of wasps circling."""
    paper, paper_lo, paper_hi, wood = hexc("b8a478"), hexc("847450"), hexc("d8c898"), hexc("4e3624")
    yel, blk = hexc("f0d020"), hexc("1a1a1a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.rect(cx - 6, b.y0 - 8, cx + 5, b.y0 - 6, wood)                                                  # the branch stump
        c.rect(cx - 1, b.y0 - 6, cx + 1, b.y0 - 4, wood)
        c.poly([(cx - 2, b.y0 - 4), (cx + 2, b.y0 - 4), (cx + 6, b.y1 - 4), (cx + 3, b.y1 + 1),
                (cx - 3, b.y1 + 1), (cx - 6, b.y1 - 4)], paper_lo)
        c.poly([(cx - 1.5, b.y0 - 4), (cx + 2, b.y0 - 4), (cx + 5, b.y1 - 4), (cx + 2, b.y1),
                (cx - 3, b.y1), (cx - 5, b.y1 - 4)], paper)
        for i, y in enumerate((b.y0, b.y0 + 3, b.y0 + 6)):                                                # bands
            c.line((cx - 5 + i * 0.5, y), (cx + 5 - i * 0.5, y + 1), paper_lo, 0.4)
        c.px(cx - 2, b.y0 - 1, paper_hi)
        c.disc(cx + 0.5, b.y1 - 1.5, 1.7, blk, 1.3)                                                       # the hole
        ang = 2 if b.mood in ("swell", "spit", "angry") else 0
        for (x, y) in ((-8, -2), (8, 1 + ang), (7, -5)):
            c.px(cx + x, b.y0 + y, yel)
            c.px(cx + x + 1, b.y0 + y, blk)

    def head(c, b, f):
        pass

    return dict(k=6 / 6, sleeve=wood, skin=paper, hand_col=wood, arm_w=0.1, legs=("trousers", wood),
                shoes=wood, wide=1, torso=torso, head=head, attack="spit")


def wasp():
    """A single oversized wasp: a yellow and black striped body hung under a buzz of pale wings, a
    stinger, and no patience."""
    yel, yel_lo, blk, wing, wing_lo = hexc("f0d020"), hexc("a08810"), hexc("1e1a14"), hexc("d8ecf0"), hexc("9ab8c4")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        flap = -2 if b.bob else 1
        for side in (-1, 1):                                                                              # the wings
            x = cx + side * 1.5
            c.poly([(x, b.y0 + 1), (x + side * 8, b.y0 - 4 + flap), (x + side * 9, b.y0 + 1 + flap),
                    (x + side * 3, b.y0 + 4)], wing if side > 0 else wing_lo)
        c.disc(cx, b.y0 + 2, 2.4, blk, 2.2)                                                                 # thorax
        c.disc(cx + 0.3, b.y0 + 7, 3.4, yel_lo, 4.2)                                                       # abdomen
        c.disc(cx + 0.5, b.y0 + 6.6, 3.0, yel, 3.8)
        for dy in (5.0, 7.5, 10.0):
            c.rect(cx - 3, b.y0 + dy, cx + 3.5, b.y0 + dy + 0.9, blk)
        c.poly([(cx - 1, b.y0 + 10.5), (cx + 1.5, b.y0 + 10.5), (cx + 0.3, b.y0 + 14)], blk)             # the stinger

    def head(c, b, f):
        cx, cy = b.head
        cy += 4
        c.disc(cx, cy, 2.8, blk, 2.5)
        c.disc(cx + 0.4, cy - 0.2, 2.2, yel, 2.0)
        c.line((cx + 1, cy - 2), (cx + 3, cy - 5), blk, 0.4)                                                # feelers
        c.line((cx - 1, cy - 2), (cx - 3, cy - 5), blk, 0.4)
        if f and b.mood != "dead":
            c.disc(cx - 1, cy, 0.8, hexc("2a1010"))
            c.disc(cx + 1.6, cy, 0.8, hexc("2a1010"))
            c.px(cx + 0.3, cy + 2, blk)                                                                    # mandibles

    rest = dict(hand=(19, 18), back_hand=(13, 18))
    return dict(k=5 / 6, sleeve=blk, skin=yel, hand_col=blk, arm_w=0.4, legs=("trousers", blk),
                shoes=blk, torso=torso, head=head, attack="lunge", rest=rest)


def warden_ashby():
    """The Board's retrieval agent: a tall, gaunt old gamekeeper gone corporate. A shin-length grey greatcoat
    under a shoulder cape, two rows of brass, a flat cap with the Board's badge, a heavy grey moustache, an
    oxblood muffler, Vask's warrant (red wax seal) through his belt, a hound whistle on a chain, and an
    iron-shod staff taller than he is. The dialogue bust is p_warden in art/portrait_art.py: keep the two alike."""
    coatc, capec, brass, muffler, skin = hexc("565c66"), hexc("434852"), hexc("d8b040"), hexc("7e2a30"), hexc("c8a083")
    tweed, leather, grey, iron = hexc("4a4238"), hexc("4a2e1c"), hexc("c4c4c0"), hexc("8a8e96")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        coat(c, b, coatc)
        c.rect(b.x0, b.y1 - 2.0, b.x1, b.y1 - 1.9, leather)                                               # the belt
        if f:
            for y in (b.y0 + 5.6, b.y1 - 3.6, b.y1 + 0.2):                                                # the brass
                for x in (cx - 0.6, cx + 3.2):
                    c.blk(x, y, 2, 2, brass)
            c.blk(cx + 1.0, b.y1 - 2.4, 4, 4, brass)                                                      # the buckle
            c.poly([(b.x0 + 1.6, b.y1 - 5.4), (b.x0 + 3.6, b.y1 - 6), (b.x0 + 4.8, b.y1 + 1), (b.x0 + 2.8, b.y1 + 1.4)], PAPER)
            c.line((b.x0 + 3.5, b.y1 - 5.6), (b.x0 + 4.4, b.y1 + 0.6), PAPER_LO, 0.4)
            c.disc(b.x0 + 3.2, b.y1 - 3.4, 0.9, hexc("c02a2a"))                                           # its seal
        else:
            c.line((cx, b.y0 + 5), (cx, b.y1), lo(coatc, 0.7), 0.4)
            for x in (cx - 2, cx + 2):
                c.blk(x, b.y1 - 1.6, 2, 2, brass)
            cape(c, b, f)                                                                                 # (no grip step from behind)

    def cape(c, b, f):
        """Over the shoulders and the tops of the sleeves, so it is drawn after the arms."""
        cx = (b.x0 + b.x1) / 2 + 0.5
        y = b.y0
        c.poly([(cx - 3, y - 1), (cx + 3, y - 1), (b.x1 + 0.4, y + 1), (b.x1 + 1.6, y + 5), (cx + 2.5, y + 4.4),
                (cx - 3, y + 5), (b.x0 - 1.6, y + 5), (b.x0 - 0.4, y + 1)], capec)
        c.line((b.x0 - 1.4, y + 4.7), (cx - 3, y + 4.7), lo(capec, 0.66), 0.4)
        c.line((cx + 2.5, y + 4.1), (b.x1 + 1.4, y + 4.7), lo(capec, 0.66), 0.4)
        c.poly([(cx - 3.6, y - 1.0), (cx + 4, y - 1.0), (cx + 3.2, y + 0.9), (cx - 3, y + 0.9)], muffler)
        c.line((cx - 3, y + 0.3), (cx + 3.2, y + 0.3), lo(muffler, 0.7), 0.4)
        if f:
            c.line((cx + 0.6, y + 1), (cx + 1.0, y + 4.2), lo(capec, 0.6), 0.4)                             # where it closes
            for i in range(5):                                                                            # the chain
                c.px(cx - 2.6 + i * 0.8, y + 2.0 + math.sin(i / 4 * math.pi) * 1.2, brass)
            c.blk(cx - 3.2, y + 2.0, 2, 4, hexc("e4e8ee"))                                                # the whistle

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx - 0.2, cy + 1.6, 3.7, lo(skin, 0.88), 3.6)                                              # a long jaw
        face(c, b, skin, r=4.4, front=f, mouth=lo(skin, 0.6))
        if f:
            for ex in (cx - 0.8, cx + 1.8):                                                               # brows
                c.blk(ex, cy - 1.0, 4, 1, lo(grey, 0.6) if b.mood == "angry" else grey)
            c.poly([(cx - 1.4, cy + 3.4), (cx - 0.2, cy + 1.7), (cx + 3.4, cy + 1.7), (cx + 4.4, cy + 3.4),
                    (cx + 2.8, cy + 2.9), (cx + 1.6, cy + 2.5), (cx + 0.2, cy + 2.9)], hexc("dcdcd6"))    # the moustache
        c.rect(cx - 3.8, cy - 1.6, cx - 3.4, cy + 0.8, lo(grey, 0.82))                                    # sideburns
        if not f:
            c.rect(cx - 3.6, cy - 1.2, cx + 2.8, cy + 0.2, lo(grey, 0.82))
        c.poly([(cx - 5.4, cy - 2.0), (cx - 4.8, cy - 5.0), (cx - 1.5, cy - 6.4), (cx + 3, cy - 5.6),
                (cx + 5.4, cy - 3.2), (cx + 4.8, cy - 1.8)], tweed)                                       # the flat cap
        c.line((cx - 1.5, cy - 6), (cx - 2.4, cy - 2.4), lo(tweed, 0.78), 0.4)
        if f:
            c.poly([(cx - 0.6, cy - 2.8), (cx + 5.4, cy - 3), (cx + 7.0, cy - 1.4), (cx + 0.2, cy - 1.6)], lo(tweed, 0.62))
            c.blk(cx + 1.0, cy - 4.8, 4, 4, brass)                                                        # the badge

    def prop(c, b, f):
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ax, ay = ax / n, ay / n
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        upright = ay < -0.95
        up = 17.0 if upright else 13.0
        # Standing, the iron shoe is planted; walking, it swings clear of the ground.
        down = (28.0 - hy) if upright else 9.0
        if upright and b.legs != (0, 0, 0, 0):
            down -= 2.0
        head_end, shoe = (hx + ax * up, hy + ay * up), (hx - ax * down, hy - ay * down)
        c.line(shoe, head_end, hexc("7a5634"), 1.0)
        c.line((hx + ax * (up - 2.4), hy + ay * (up - 2.4)), head_end, iron, 1.3)
        c.line(shoe, (shoe[0] + ax * 2.4, shoe[1] + ay * 2.4), iron, 1.3)
        c.disc(head_end[0] + 0.2, head_end[1], 1.5, brass)

    rest = dict(hand=(24, 15), back_hand=(9, 18), aim=(0.0, -1.0))
    return dict(k=14 / 6, side=9, headroom=6, leg=4, wide=-1, head_scale=0.8, sleeve=coatc, skin=skin, hand_col=leather,
                legs=("greatcoat", coatc), shoes=hexc("2a201a"), torso=torso, head=head, prop=prop, grip=cape,
                attack="staff", rest=rest)


# ===================================================================================================
# Lowfield (the campaign's farmland, Act 2) and the Pumping Station's keeper
# ===================================================================================================

STRAW, STRAW_LO, STRAW_HI = hexc("d8b04a"), hexc("a07c2e"), hexc("f2d880")


def giant_mole():
    """A mole the size of a pig: black velvet, a pink starred snout, spade hands and no eyes worth the name."""
    fur, fur_lo, fur_hi, pink = hexc("3e3844"), hexc("26222c"), hexc("66606e"), hexc("e08a90")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx - 3, b.y1 + 1, 9.0, fur_lo, 5.6)
        c.disc(cx - 2.6, b.y1 + 0.3, 8.2, fur, 4.8)
        c.line((cx - 7, b.y1 - 3.2), (cx - 1, b.y1 - 4.4), fur_hi, 0.6)
        c.line((cx - 11, b.y1 + 2), (cx - 14, b.y1), pink, 0.7)
        for dx, dy in ((-6, 1), (-3, 3), (4, 2)):                                                        # soil on the pelt
            c.px(cx + dx, b.y1 + dy - 3, hexc("7a5434"))

    def head(c, b, f):
        cx, cy = b.head
        cx, cy = cx + 4, cy + 13
        c.disc(cx, cy, 4.8, fur_lo, 4.2)
        c.disc(cx + 0.4, cy - 0.4, 4.2, fur, 3.6)
        if f:
            c.poly([(cx + 1, cy - 1.6), (cx + 6.4, cy + 0.6), (cx + 1, cy + 2.6)], fur_hi)
            c.disc(cx + 6.4, cy + 0.6, 1.5, pink)
            for a in range(0, 360, 72):                                                                  # the star
                c.px(cx + 6.4 + math.cos(math.radians(a)) * 2.2, cy + 0.6 + math.sin(math.radians(a)) * 2.0, hexc("f4b0b0"))
            if b.mood == "angry":
                c.rect(cx + 2, cy + 2.4, cx + 4.4, cy + 3.0, WHITE)
            elif b.mood != "dead":
                c.px(cx + 1.4, cy - 1.0, hexc("0e0c12"))

    def grip(c, b, f):
        for hx, hy in (b.hand, b.back_hand) if b.mood != "dead" else ():                                 # the spades
            c.disc(hx + 1, hy + 2, 2.3, pink, 1.8)
            for dy in (-1, 0.4, 1.8):
                c.line((hx + 2.4, hy + 2 + dy), (hx + 4.2, hy + 1.8 + dy), hexc("f4ead8"), 0.6)

    rest = dict(hand=(20, 23), back_hand=(9, 23))
    return dict(k=7 / 6, side=3, sleeve=fur_lo, skin=pink, hand_col=pink, arm_w=2.0, legs=("none",), shoes=None, noarms=True,
                wide=1, torso=torso, head=head, grip=grip, attack="lunge", rest=rest)


def crow_flock():
    """Five crows that move as one bird: the pack in a single sheet, flapping out of step."""
    blk, blk_hi, beak = hexc("22222e"), hexc("4c4c66"), hexc("c8a040")
    spots = ((-7, -1), (1, -7), (8, -2), (-3, 6), (6, 5))

    def bird(c, x, y, up, live, angry):
        lift = -3.2 if up else 1.8
        c.poly([(x - 0.6, y), (x - 3.4, y + lift), (x - 6.0, y + lift * 0.5 + 0.8), (x - 2, y + 1.4)], blk)
        c.poly([(x + 0.6, y), (x + 3.0, y + lift), (x + 5.4, y + lift * 0.5 + 0.8), (x + 2, y + 1.4)], blk_hi)
        c.disc(x, y + 0.5, 2.0, blk, 1.4)
        c.disc(x + 2.0, y - 0.2, 1.1, blk)
        c.poly([(x + 2.8, y - 0.6), (x + 4.6, y + 0.3), (x + 2.8, y + 0.5)], beak)
        if live:
            c.px(x + 2.2, y - 0.5, hexc("ff4a30") if angry else hexc("f0f0ff"))

    def torso(c, b, f):
        cx, cy = 15.5 + b.lean * 1.4, 15.0 + b.bob * 1.4
        spread = 0.72 if b.mood == "angry" and b.lean > 0 else (1.15 if b.mood == "angry" else 1.0)
        for i, (dx, dy) in enumerate(spots):
            if b.mood == "dead":
                c.disc(25 - i % 2, 6 + i * 4.6, 1.2, blk, 2.0)   # (the lying frame turns this on its side)
                continue
            bird(c, cx + dx * spread, cy + dy * spread, (i + b.bob + b.legs[1]) % 2 == 0, True, b.mood == "angry")

    def head(c, b, f):
        pass

    return dict(k=6 / 6, sleeve=blk, skin=blk, hand_col=blk, arm_w=0.01, legs=("none",), shoes=None, noarms=True,
                torso=torso, head=head, attack="lunge")


def gnoll_reaper():
    """A spotted gnoll in a harvest smock and a straw hat with holes for its ears, carrying a scythe it was
    never hired to carry."""
    fur, fur_lo, smock, spot = hexc("b08a54"), hexc("7a5c36"), hexc("8a7a5c"), hexc("5a4026")

    def torso(c, b, f):
        coat(c, b, smock)
        c.rect(b.x0, b.y1 - 2, b.x1, b.y1 - 1, hexc("4a3626"))
        for x in (3, 6, 9):
            c.line((b.x0 + x, b.y0 + 1), (b.x0 + x, b.y0 + 4), lo(smock, 0.8), 0.4)                       # smocking
        c.poly([(b.x0 + 2, b.y0), (b.x1 - 2, b.y0), ((b.x0 + b.x1) / 2, b.y0 + 3)], hexc("a83a2e"))       # neckerchief

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.4, fur_lo)
        c.disc(cx + 0.4, cy - 0.3, 3.8, fur)
        for dx, dy in ((-2.5, 1.5), (-1, 3), (-3, -0.5)):
            c.px(cx + dx, cy + dy, spot)
        if f:
            c.poly([(cx + 1.5, cy - 0.8), (cx + 7, cy + 0.8), (cx + 6.6, cy + 2.6), (cx + 1.5, cy + 3.4)], fur)
            c.rect(cx + 6, cy + 0.4, cx + 7, cy + 1.2, EYE)
            c.line((cx + 2, cy + 2.6), (cx + 6.4, cy + 2.2), spot, 0.4)
            if b.mood == "angry":
                for x in (3, 4.6, 6):
                    c.px(cx + x, cy + 3, WHITE)
            if b.mood != "dead":
                c.blk(cx + 1.4, cy - 0.8, 2, 1, hexc("ffd34d"))
        c.poly([(cx - 4, cy - 3), (cx - 4.4, cy - 8), (cx - 1, cy - 4)], fur_lo)                           # ears through the hat
        c.poly([(cx + 1.5, cy - 4), (cx + 3.4, cy - 8.4), (cx + 4.4, cy - 3)], fur)
        c.disc(cx, cy - 3, 6.2, STRAW_LO, 1.4)
        c.disc(cx + 0.2, cy - 3.4, 5.8, STRAW, 1.1)
        c.disc(cx, cy - 4.4, 3.2, STRAW, 1.8)
        c.line((cx - 3, cy - 3.8), (cx + 3, cy - 3.8), hexc("a83a2e"), 0.5)

    def prop(c, b, f):
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ax, ay = ax / n, ay / n
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        tip = (hx + ax * 11, hy + ay * 11)
        c.line((hx - ax * 6, hy - ay * 6), tip, hexc("7a5634"), 0.8)
        px, py = -ay, ax
        c.poly([tip, (tip[0] + px * 5 + ax * 1.5, tip[1] + py * 5 + ay * 1.5), (tip[0] + px * 10 - ax * 2, tip[1] + py * 10 - ay * 2),
                (tip[0] + px * 5 - ax * 0.6, tip[1] + py * 5 - ay * 0.6)], STEEL)
        c.line(tip, (tip[0] + px * 5 + ax * 1.2, tip[1] + py * 5 + ay * 1.2), STEEL_HI, 0.4)

    rest = dict(hand=(22, 16), back_hand=(11, 18), aim=(0.15, -1.0))
    return dict(k=7 / 6, side=9, headroom=6, sleeve=smock, skin=fur, hand_col=fur, legs=("trousers", hexc("4e4438")),
                shoes=fur_lo, torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def sinkhole_ooze():
    """What comes up a sinkhole: brown Dungeon slurry with a gatepost, a boot and a daisy still in it."""
    mud, mud_lo, mud_hi, glow = hexc("6e4e34"), hexc("44301f"), hexc("9c7650"), hexc("8af0c0")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.2 if b.mood in ("swell", "spit") else 0.0
        c.rect(cx - 6, b.y0 - 1, cx - 4.4, b.y1 - 1, hexc("8a6a44"))                                      # the gatepost
        c.rect(cx - 6.6, b.y0 + 1, cx - 1, b.y0 + 2, hexc("6a4e30"))
        c.disc(cx, b.y1 - 1, 8.0 + swell, mud_lo, 6.0 + swell)
        c.disc(cx + 0.5, b.y1 - 1.8, 7.1 + swell, mud, 5.2 + swell)
        c.line((cx - 1, b.y1 - 6), (cx + 4, b.y1 - 5), mud_hi, 0.6)
        c.poly([(cx + 4, b.y1 - 5), (cx + 6.4, b.y1 - 7), (cx + 8, b.y1 - 5.4), (cx + 6, b.y1 - 3)], hexc("2a2220"))   # a boot
        for dx, dy in ((-4, 0), (2, 2), (5, 0.5)):
            c.disc(cx + dx, b.y1 + dy, 1.0, glow if b.mood in ("swell", "spit") else mud_hi)

    def head(c, b, f):
        cx, cy = b.head
        cy += 5
        c.disc(cx, cy, 3.8, mud_lo)
        c.disc(cx + 0.4, cy - 0.4, 3.2, mud)
        c.line((cx - 1, cy - 3), (cx - 1.6, cy - 6), hexc("4a7a2e"), 0.4)                                 # the daisy
        c.disc(cx - 1.6, cy - 6.4, 1.3, WHITE)
        c.px(cx - 1.6, cy - 6.4, hexc("ffd34d"))
        if f and b.mood != "dead":
            c.disc(cx - 0.6, cy - 0.2, 0.9, glow)
            c.disc(cx + 2.4, cy - 0.2, 0.9, glow)
            if b.mood in ("spit", "swell"):
                c.disc(cx + 1, cy + 2, 1.3, mud_lo)

    return dict(k=7 / 6, sleeve=mud_lo, skin=mud, hand_col=mud_lo, arm_w=1.3, legs=("skirt", mud_lo, 3), shoes=None,
                wide=1, torso=torso, head=head, attack="spit")


def land_surveyor():
    """The Board's Land Surveyor: a tan duster, a bowler, a red and white ranging pole and the confidence of a
    man whose map already shows you gone."""
    tan, brown, skin, red = hexc("c0a070"), hexc("4e3c2c"), hexc("dcae8c"), hexc("c0342c")

    def torso(c, b, f):
        coat(c, b, tan)
        c.line((b.x0, b.y0), (b.x1 - 1, b.y1 - 2), brown, 0.8)                                             # the satchel strap
        c.rect(b.x0 - 1, b.y1 - 4, b.x0 + 3, b.y1, brown)
        if f:
            c.rect(b.x0 + 5, b.y0, b.x0 + 7, b.y0 + 5, WHITE)
            c.rect(b.x0 + 5.6, b.y0 + 1, b.x0 + 6.4, b.y0 + 5, hexc("2e4a5e"))
            c.disc(b.x1 - 2.4, b.y0 + 4, 1.0, GOLD)                                                        # the Board's badge

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.4, front=f, mouth=lo(skin, 0.6))
        if f:
            c.rect(cx - 0.4, cy + 1.5, cx + 3.4, cy + 2.0, brown)                                          # a clipped moustache
            c.disc(cx + 2.4, cy + 0.2, 1.3, hexc("bfe8f0"))                                                # a monocle, for angles
            c.px(cx + 2.4, cy + 0.2, EYE)
        c.disc(cx, cy - 3.0, 5.6, lo(brown), 1.0)
        c.disc(cx, cy - 4.4, 3.8, brown, 2.8)
        c.line((cx - 3.6, cy - 3.6), (cx + 3.6, cy - 3.6), red, 0.5)

    def prop(c, b, f):
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        for i in range(-3, 6):                                                                             # the ranging pole
            p0 = (hx + ax / n * i * 2.6, hy + ay / n * i * 2.6)
            p1 = (hx + ax / n * (i + 1) * 2.6, hy + ay / n * (i + 1) * 2.6)
            c.line(p0, p1, red if i % 2 else WHITE, 0.9)
        c.px(hx - ax / n * 9, hy - ay / n * 9, STEEL)

    rest = dict(hand=(23, 16), back_hand=(9, 18), aim=(0.0, -1.0))
    return dict(k=8 / 6, side=8, headroom=6, sleeve=tan, skin=skin, hand_col=brown, legs=("greatcoat", tan), shoes=brown,
                torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


def straw_pile():
    """A haystack with half-built scarecrows sticking out of it, waiting their turn to climb down."""
    wood, cloth = hexc("5e4226"), hexc("7a5a8a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        wake = b.mood in ("swell", "spit", "angry")
        for dx, h, tilt in ((-6, 10, -1.6), (5.5, 8, 1.4), (0, 12, 0.4)):                                  # the ones not finished yet
            x, y = cx + dx, b.y1 - 5
            tip = (x + tilt, y - h - (1 if wake else 0))
            c.line((x, y), tip, wood, 0.8)
            c.line((tip[0] - 3, tip[1] + 3.2), (tip[0] + 3, tip[1] + 2.6), wood, 0.7)
            c.disc(tip[0], tip[1], 1.9, hexc("c8b088"))
            c.px(tip[0] + 0.4, tip[1], hexc("ff9a20") if wake else EYE)
        c.poly([(cx - 9.5, b.y1 + 6), (cx - 7, b.y1 - 4), (cx - 1, b.y1 - 9), (cx + 5, b.y1 - 6), (cx + 9.5, b.y1 + 6)], STRAW_LO)
        c.poly([(cx - 8.5, b.y1 + 5), (cx - 6, b.y1 - 3.4), (cx - 0.6, b.y1 - 8), (cx + 3.5, b.y1 - 5), (cx + 7, b.y1 + 5)], STRAW)
        for i in range(13):
            x, y = cx - 6 + (i * 5 % 13), b.y1 - 4 + (i * 7 % 9)
            c.line((x, y), (x + 1.6, y + 1.2), STRAW_HI if i % 3 else STRAW_LO, 0.4)
        c.poly([(cx - 5, b.y1 + 1), (cx - 2, b.y1), (cx - 2.6, b.y1 + 3), (cx - 5.4, b.y1 + 3.4)], cloth)   # a spare smock
        if wake:
            c.disc(cx + 1.5, b.y1, 2.6, hexc("2a1c10"), 2.0)
            c.px(cx + 0.6, b.y1 - 0.2, hexc("ff9a20"))
            c.px(cx + 2.4, b.y1 - 0.2, hexc("ff9a20"))

    return dict(k=7 / 6, sleeve=wood, skin=STRAW, hand_col=wood, arm_w=0.01, legs=("none",), shoes=None, noarms=True, headroom=3,
                torso=torso, head=lambda c, b, f: None, attack="spit")


def strawman():
    """One of the pile's: a sack, a hat, two sticks and a grudge about the crows."""
    sack, shirt, wood = hexc("c8b088"), hexc("6a4a7a"), hexc("5e4226")

    def torso(c, b, f):
        coat(c, b, shirt)
        for x in (b.x0 + 1, b.x0 + 5, b.x1 - 1):
            c.line((x, b.y1), (x - 1, b.y1 + 3), STRAW, 0.6)
        c.rect(b.x0 + 3, b.y0 + 4, b.x0 + 6, b.y0 + 7, hexc("a8843a"))                                     # a patch

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.2, lo(sack))
        c.disc(cx + 0.4, cy - 0.3, 3.6, sack)
        for dx in (-3, -1, 2, 4):
            c.line((cx + dx, cy + 3), (cx + dx - 0.5, cy + 5.4), STRAW, 0.5)
        c.disc(cx, cy - 3, 5.4, lo(wood), 1.1)
        c.poly([(cx - 3, cy - 3.4), (cx - 1, cy - 8), (cx + 3, cy - 6.6), (cx + 3.4, cy - 3.4)], wood)
        if f:
            for ex in (cx - 0.4, cx + 2.4):
                c.blk(ex, cy - 0.4, 1, 2, hexc("ff9a20") if b.mood == "angry" else EYE)
            for i in range(4):
                c.px(cx - 0.6 + i, cy + 2 + (i % 2) * 0.6, EYE)                                             # stitches

    rest = dict(hand=(24, 14), back_hand=(6, 14))
    return dict(k=5 / 6, sleeve=wood, skin=STRAW, hand_col=STRAW, arm_w=1.0, legs=("trousers", wood), shoes=wood,
                torso=torso, head=head, attack="lunge", rest=rest)


def threshing_engine():
    """The Board's Threshing Engine: a traction boiler with a red flywheel, a straw-stuffed hopper, a drum of
    hooked blades across the front and nobody at all in the driver's seat."""
    green, green_lo, iron, iron_hi, red, brass = hexc("2f5a44"), hexc("1e3c2e"), hexc("33343c"), hexc("6a6e7a"), hexc("b8322a"), hexc("d8b040")

    def wheel(c, x, y, r, col):
        c.disc(x, y, r, iron)
        c.disc(x, y, r - 0.9, col)
        c.disc(x, y, r - 1.7, lo(col, 0.6))
        for a in range(0, 180, 45):
            dx, dy = math.cos(math.radians(a + 20)) * (r - 1), math.sin(math.radians(a + 20)) * (r - 1)
            c.line((x - dx, y - dy), (x + dx, y + dy), col, 0.5)
        c.disc(x, y, 1.1, brass)

    def torso(c, b, f):
        y = b.y1
        c.rect(b.x0 - 7, y - 11, b.x0 + 1, y + 2, green_lo)                                                 # the hopper
        c.rect(b.x0 - 7, y - 11, b.x0 + 0.4, y + 1, green)
        c.poly([(b.x0 - 8.5, y - 12), (b.x0 + 2, y - 12), (b.x0 + 0.5, y - 9.4), (b.x0 - 7, y - 9.4)], red)
        for i in range(6):
            c.line((b.x0 - 7.6 + i * 1.6, y - 12), (b.x0 - 8.4 + i * 1.9, y - 15 - (i * 5 % 3)), STRAW if i % 2 else STRAW_HI, 0.7)
        c.rect(b.x0 + 0.5, y - 8, b.x1 + 3, y + 2, green_lo)                                                # the boiler
        c.rect(b.x0 + 0.5, y - 8, b.x1 + 3, y, green)
        c.rect(b.x0 + 0.5, y - 7.4, b.x1 + 3, y - 6.8, hi(green, 0.35))
        for x in (b.x0 + 3, b.x1 - 0.5):
            c.rect(x, y - 8, x + 0.6, y + 2, brass)
        c.rect(b.x1 - 1.5, y - 20, b.x1 + 1, y - 8, iron)                                                   # the stack
        c.rect(b.x1 - 1.5, y - 20, b.x1 - 0.9, y - 8, iron_hi)
        c.poly([(b.x1 - 3, y - 22), (b.x1 + 2.6, y - 22), (b.x1 + 1.2, y - 19.4), (b.x1 - 1.6, y - 19.4)], brass)
        hot = b.mood == "angry"
        if b.mood != "dead":
            for i, r in enumerate((1.6, 2.2)):
                c.disc(b.x1 - 1.5 - i * 2.5 - b.bob, y - 24 - i * 2.4, r, hexc("a8a4a0") if not hot else hexc("6a5a56"))
        c.disc(b.x0 + 7, y - 3.4, 2.4, iron)                                                                 # the firebox door
        c.disc(b.x0 + 7, y - 3.4, 1.7, hexc("ffb030") if hot else hexc("c0501e"))
        if hot:
            c.disc(b.x0 + 7.2, y - 3.2, 0.8, hexc("fff0b0"))
        c.rect(b.x0 + 1, y - 13, b.x0 + 4.4, y - 12, hexc("5e4226"))                                         # the empty seat
        c.rect(b.x0 + 0.6, y - 16, b.x0 + 1.4, y - 12, hexc("5e4226"))
        wheel(c, b.x0 - 3, y + 3, 5.0, red)
        wheel(c, b.x1 - 0.5, y + 4, 3.8, red)

    def prop(c, b, f):
        """The threshing drum: it spins up for a wind-up and comes down for a strike."""
        cx = b.x1 + 6.5 + max(0, b.lean) * 0.6
        cy = b.y1 + 1.5 - (3.5 if b.mood == "angry" and b.lean <= 0 else 0)
        c.line((b.x1 - 1, b.y1 - 2), (cx, cy), iron_hi, 1.2)
        turn = 20 if b.bob else 0
        for a in range(turn, 360 + turn, 45):                                                               # hooked tines
            ax, ay = math.cos(math.radians(a)), math.sin(math.radians(a))
            c.line((cx + ax * 3, cy + ay * 3), (cx + ax * 5.6, cy + ay * 5.6), STEEL, 0.6)
            c.px(cx + ax * 5.6 - ay, cy + ay * 5.6 + ax, STEEL_HI)
        c.disc(cx, cy, 3.6, iron)
        c.disc(cx - 0.2, cy - 0.3, 2.9, lo(red, 0.85))
        c.disc(cx, cy, 1.0, brass)

    return dict(k=14 / 6, side=10, headroom=10, leg=0, sleeve=iron, skin=iron, hand_col=iron, arm_w=0.01, legs=("none",), shoes=None,
                noarms=True, wide=2, torso=torso, head=lambda c, b, f: None, prop=prop, attack="overhead")


def mr_penstock():
    """Head Keeper Penstock: eighty years on the night shift, in a brass-collared diving dress and a copper helmet
    he no longer takes off, with a valve key as long as he is."""
    canvas, canvas_lo, copper, copper_hi, copper_lo, rubber = hexc("8a8262"), hexc("645e46"), hexc("b8703a"), hexc("f0b070"), hexc("7a4420"), hexc("33302e")
    glass, lit = hexc("1c4a50"), hexc("8af0e0")

    def torso(c, b, f):
        coat(c, b, canvas)
        c.rect(b.x0, b.y1 - 2, b.x1, b.y1 - 0.6, rubber)                                                     # the weight belt
        for x in (b.x0 + 1, b.x0 + 5, b.x1 - 3):
            c.rect(x, b.y1 - 2.6, x + 2, b.y1 - 0.2, hexc("6a6e78"))
        c.poly([(b.x0 - 1.4, b.y0 + 3), (b.x0 + 0.6, b.y0 - 0.6), (b.x1 - 0.6, b.y0 - 0.6), (b.x1 + 1.4, b.y0 + 3)], copper)   # the collar plate
        c.line((b.x0 - 1, b.y0 + 2.8), (b.x1 + 1, b.y0 + 2.8), copper_lo, 0.6)
        for i in range(5):
            c.px(b.x0 + 1 + i * (b.x1 - b.x0 - 2) / 4, b.y0 + 1.6, copper_hi)
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.disc(cx, b.y0 + 6.2, 1.8, hexc("e8e4d4"))                                                      # a pressure gauge
            c.line((cx, b.y0 + 6.2), (cx + (1.2 if b.mood == "angry" else -0.8), b.y0 + 5.2), hexc("c0342c"), 0.4)
            c.rect(b.x0 + 1.4, b.y0 + 5, b.x0 + 3.6, b.y0 + 7.6, PAPER)                                      # the shift log
        else:
            c.rect(b.x0 + 2, b.y0 + 3, b.x1 - 2, b.y1 - 3, copper_lo)                                        # the tank

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy - 0.4, 6.0, copper_lo)
        c.disc(cx - 0.3, cy - 0.8, 5.4, copper)
        c.disc(cx - 1.8, cy - 3.0, 1.8, copper_hi, 1.0)
        c.rect(cx - 1.2, cy - 7.6, cx + 1.2, cy - 6, copper_lo)
        c.line((cx, cy - 7.4), (cx - 6, cy - 9), rubber, 0.9)                                                # the air hose, going nowhere
        c.line((cx - 6, cy - 9), (cx - 9, cy - 3), rubber, 0.9)
        if f:
            c.disc(cx + 1.4, cy - 0.2, 3.3, copper_lo)
            c.disc(cx + 1.4, cy - 0.2, 2.6, glass)
            c.line((cx + 1.4, cy - 2.8), (cx + 1.4, cy + 2.4), copper_lo, 0.35)
            c.line((cx - 1.2, cy - 0.2), (cx + 4, cy - 0.2), copper_lo, 0.35)
            if b.mood != "dead":
                eye = hexc("ff6a3a") if b.mood == "angry" else lit
                c.blk(cx + 0.2, cy - 1.2, 2, 2, eye)
                c.blk(cx + 2.2, cy - 1.2, 2, 2, eye)
        c.disc(cx - 4.6, cy, 1.3, glass)

    def prop(c, b, f):
        tip = held_line(c, b, 13, hexc("7a7e88"), w=1.2)                                                     # the valve key
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ax, ay = ax / n, ay / n
        c.line((b.hand[0] + 0.5 - ax * 6, b.hand[1] + 1 - ay * 6), (b.hand[0] + 0.5, b.hand[1] + 1), hexc("7a7e88"), 1.2)
        c.disc(tip[0], tip[1], 4.0, hexc("c0342c"))
        c.disc(tip[0], tip[1], 2.8, hexc("5a1a18"))
        for a in (0, 60, 120):
            dx, dy = math.cos(math.radians(a)) * 3.4, math.sin(math.radians(a)) * 3.4
            c.line((tip[0] - dx, tip[1] - dy), (tip[0] + dx, tip[1] + dy), hexc("e0584a"), 0.6)
        c.disc(tip[0], tip[1], 1.0, GOLD)

    rest = dict(hand=(24, 16), back_hand=(8, 18), aim=(0.15, -1.0))
    return dict(k=14 / 6, side=14, headroom=14, wide=2, head_scale=0.95, sleeve=canvas, skin=copper, hand_col=rubber, arm_w=2.8,
                legs=("trousers", canvas_lo), shoes=hexc("5a5e68"), torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


# ===================================================================================================
# Ashgate (the campaign's city): the Board's evacuation men, and what the Dungeon has sent up ahead of itself
# ===================================================================================================

NAVY, NAVY_HI, SASH = hexc("2b3350"), hexc("46527c"), hexc("e8a02c")


def relocation_officer():
    """The Board's Relocation Officer: a navy greatcoat, a peaked cap with a brass plate, an amber sash and a sign that
    says THIS WAY, which he holds in front of him like a door."""
    skin, brass, board, board_lo = hexc("d8a888"), hexc("d8b040"), hexc("c8b488"), hexc("8a7450")

    def torso(c, b, f):
        coat(c, b, NAVY)
        c.line((b.x0 + 1, b.y0), (b.x1 - 1, b.y1 - 2), SASH, 1.3)
        if f:
            for i in range(3):
                c.px(b.x1 - 4, b.y0 + 2 + i * 2.4, brass)
        c.rect(b.x0, b.y1 - 1, b.x1, b.y1 - 0.4, lo(NAVY, 0.5))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.3, front=f, mouth=lo(skin, 0.55))
        c.rect(cx - 4.6, cy - 4, cx + 4.4, cy - 2.2, NAVY)
        c.poly([(cx - 5.4, cy - 4), (cx - 4, cy - 7), (cx + 4.6, cy - 7), (cx + 6, cy - 4)], NAVY_HI)
        if f:
            c.poly([(cx + 0.5, cy - 2.4), (cx + 6.4, cy - 2.4), (cx + 5.4, cy - 1.2), (cx + 1, cy - 1.2)], hexc("14161e"))
            c.rect(cx + 1.4, cy - 5.6, cx + 3, cy - 4, brass)

    def grip(c, b, f):
        """The sign: held upright at rest, flat out ahead for a shove."""
        x, y = b.hand[0] + 1.6, b.hand[1] + 1
        w, h = 3.2, 7.4
        c.rect(x - 0.6, y - 1, x + 0.2, y + 8, board_lo)
        c.poly([(x - w, y - h), (x + w, y - h + 1.4), (x + w, y + 3.6), (x - w, y + 2.2)], board_lo)
        c.poly([(x - w + 0.7, y - h + 1), (x + w - 0.6, y - h + 2.2), (x + w - 0.6, y + 2.7), (x - w + 0.7, y + 1.4)], board)
        c.line((x - 1.8, y - 2.4), (x + 1.4, y - 1.7), hexc("a83a2c"), 1.0)                                    # an arrow
        c.poly([(x + 0.8, y - 3.8), (x + 2.6, y - 1.6), (x + 0.6, y + 0.2)], hexc("a83a2c"))

    rest = dict(hand=(23, 16), back_hand=(10, 18), aim=(1.0, 0.0))
    return dict(k=6 / 6, side=5, headroom=2, sleeve=NAVY, skin=skin, hand_col=hexc("e8e4da"), legs=("greatcoat", NAVY), shoes=hexc("1a1a22"),
                torso=torso, head=head, grip=grip, prop=lambda c, b, f: None if f else grip(c, b, f), attack="lunge", rest=rest)


def watch_sergeant():
    """The Watch Sergeant: a black cape with a brass chain, a tall comb helmet, mutton chops, a lantern on the belt and a
    truncheon that has been everywhere he has."""
    black, black_hi, brass, skin, wood = hexc("23242e"), hexc("444860"), hexc("e0b848"), hexc("d09878"), hexc("7a4a2c")

    def torso(c, b, f):
        coat(c, b, black)
        c.poly([(b.x0 - 1.6, b.y0 + 7), (b.x0 + 0.5, b.y0 - 0.6), (b.x1 - 0.5, b.y0 - 0.6), (b.x1 + 1.6, b.y0 + 7)], black_hi)     # the cape
        c.poly([(b.x0 - 1.6, b.y0 + 7), (b.x0 + 0.5, b.y0 - 0.6), (b.x0 + 2.6, b.y0 + 6.4)], black)
        c.line((b.x0 + 3, b.y0 + 1), (b.x1 - 3, b.y0 + 1.8), brass, 0.6)
        c.rect(b.x0, b.y1 - 2, b.x1, b.y1 - 0.8, hexc("5a3a22"))
        if f:
            c.rect(b.x0 + 1, b.y1 - 2.6, b.x0 + 4, b.y1 + 1.4, brass)                                           # the lantern
            c.rect(b.x0 + 1.7, b.y1 - 1.8, b.x0 + 3.2, b.y1 + 0.6, hexc("fff0a0"))
            for i in range(3):                                                                                    # stripes
                c.line((b.x1 - 3.6, b.y0 + 3.4 + i), (b.x1 - 0.6, b.y0 + 2.8 + i), brass, 0.4)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.5, front=f, mouth=lo(skin, 0.5))
        for dx in ((-3.6, 4.0) if f else (-3.6,)):                                                             # chops
            c.disc(cx + dx, cy + 1.6, 1.5, hexc("b8a890"), 2.2)
        if f:
            c.rect(cx - 0.8, cy + 1.6, cx + 3.6, cy + 2.4, hexc("b8a890"))
        c.disc(cx, cy - 3.4, 4.9, black, 4.4)
        c.rect(cx - 5.6, cy - 3, cx + 5.8, cy - 1.8, black_hi)
        c.poly([(cx - 3, cy - 7), (cx - 0.6, cy - 9.6), (cx + 3, cy - 7)], brass)                               # the comb
        if f:
            c.disc(cx + 1.6, cy - 4.6, 1.4, brass)
            c.px(cx + 1.6, cy - 4.6, WHITE)

    def prop(c, b, f):
        held_line(c, b, 11, lo(wood), w=1.9)
        tip = held_line(c, b, 10.6, wood, w=1.3)
        c.disc(tip[0], tip[1], 1.5, brass)

    rest = dict(hand=(23, 17), back_hand=(9, 18), aim=(0.5, -1.0))
    return dict(k=8 / 6, side=8, headroom=7, sleeve=black, skin=skin, hand_col=WHITE, legs=("trousers", hexc("2b3042")), shoes=hexc("14141a"),
                torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


COBBLE, COBBLE_LO, COBBLE_HI = hexc("7c7f8e"), hexc("4c4e5c"), hexc("aeb2c0")


def cobble_golem():
    """A piece of street that stood up: cobblestones packed in mud, a drain cover for a chest and an iron bollard for a fist."""
    mud, iron, glow = hexc("3c3430"), hexc("2c2e38"), hexc("ff9a3a")

    def stones(c, cx, cy, rx, ry, salt):
        for i in range(-3, 4):
            for j in range(-3, 4):
                x, y = cx + i * 2.9 + (j % 2) * 1.4, cy + j * 2.5
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 0.86:
                    tone = (i * 7 + j * 5 + salt) % 4
                    c.disc(x, y, 1.45, COBBLE_LO, 1.25)
                    c.disc(x - 0.15, y - 0.2, 1.15, COBBLE_HI if tone == 0 else COBBLE, 0.95)

    def torso(c, b, f):
        cx, cy = (b.x0 + b.x1) / 2 + 0.5, (b.y0 + b.y1) / 2
        c.disc(cx, cy, 8.4, mud, 6.6)
        stones(c, cx, cy, 8.6, 6.8, 1)
        if f:
            c.disc(cx + 0.6, cy + 0.6, 3.4, iron, 3.0)                                                         # the drain cover
            for dx in (-1.6, 0, 1.6):
                c.rect(cx + 0.4 + dx, cy - 1.4, cx + 0.8 + dx, cy + 2.4, glow if b.mood == "angry" else COBBLE_LO)

    def head(c, b, f):
        cx, cy = b.head
        cy += 1.5
        c.disc(cx, cy, 4.4, mud, 3.6)
        stones(c, cx, cy, 4.6, 3.8, 2)
        if f and b.mood != "dead":
            for ex in (cx - 0.6, cx + 2.2):
                c.blk(ex, cy - 0.4, 2, 2, glow)

    def fist(c, b, f):
        x, y = b.hand[0] + 0.6, b.hand[1] + 1
        c.disc(x, y, 3.3, mud, 3.0)
        c.rect(x - 1.7, y - 4, x + 1.7, y + 3, iron)                                                              # the bollard
        c.disc(x, y - 4.2, 2.1, hexc("4a4e5e"), 1.3)
        c.rect(x - 1.7, y - 1.6, x + 1.7, y - 0.8, hexc("d8d4c8"))

    def back(c, b, f):
        x, y = b.back_hand[0] + 0.6, b.back_hand[1] + 1
        c.disc(x, y, 3.1, mud, 2.9)
        stones(c, x, y, 3.6, 3.4, 3)

    rest = dict(hand=(24, 18), back_hand=(7, 18))
    return dict(k=8 / 6, side=5, headroom=4, wide=1, sleeve=COBBLE_LO, skin=COBBLE, hand_col=COBBLE_LO, arm_w=2.6, legs=("trousers", COBBLE_LO),
                shoes=mud, torso=torso, head=head, prop=fist, back_prop=back, attack="overhead", rest=rest)


def rooftop_gargoyle():
    """A rain-black gargoyle off the guttering: bat wings, ram's horns, a lead spout for a mouth and a very long memory."""
    st, st_lo, st_hi, lead, eye = hexc("5c6672"), hexc("363e4a"), hexc("8c98a6"), hexc("7a8c96"), hexc("ffd24a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        up = 5 if b.bob < 0 or b.mood == "angry" else 0
        for s in (-1, 1):                                                                                         # the wings
            x = cx + s * 3
            tip = (x + s * 11, b.y0 - 5 - up)
            c.poly([(x, b.y0 + 1), tip, (x + s * 11.6, b.y0 + 4 - up * 0.4), (x + s * 8, b.y0 + 3), (x + s * 7, b.y0 + 8), (x + s * 3.6, b.y0 + 6), (x, b.y1)], st_lo)
            c.line((x, b.y0 + 1), tip, st, 0.8)
            c.line((x, b.y0 + 2), (x + s * 7, b.y0 + 7), st, 0.4)
        c.disc(cx, b.y0 + 5, 5.4, st_lo, 6.0)
        c.disc(cx + 0.4, b.y0 + 4.6, 4.7, st, 5.3)
        if f:
            c.line((cx - 1, b.y0 + 2), (cx + 3.6, b.y0 + 2.4), st_hi, 0.5)
            for i in range(3):
                c.line((cx - 1.4, b.y0 + 5 + i * 1.8), (cx + 2.6, b.y0 + 5 + i * 1.8), st_lo, 0.35)

    def head(c, b, f):
        cx, cy = b.head
        cy += 1
        for s in (-1, 1):                                                                                         # horns
            c.line((cx + s * 2.6, cy - 2.6), (cx + s * 5.6, cy - 4.6), st_hi, 1.1)
            c.line((cx + s * 5.6, cy - 4.6), (cx + s * 5.4, cy - 1.4), st_hi, 0.8)
        c.disc(cx, cy, 4.2, st_lo, 3.8)
        c.disc(cx + 0.4, cy - 0.3, 3.6, st, 3.2)
        if f:
            c.rect(cx + 1.6, cy + 0.8, cx + 6, cy + 2.2, lead)                                                       # the spout
            c.disc(cx + 6, cy + 1.5, 0.9, hexc("1c2028"))
            if b.mood != "dead":
                for ex in (cx - 0.8, cx + 2.2):
                    c.blk(ex, cy - 1, 2, 1, eye)
        c.line((cx - 3, cy - 1), (cx - 2, cy - 2.8), st_hi, 0.4)

    rest = dict(hand=(22, 20), back_hand=(10, 20))
    return dict(k=6 / 6, side=8, headroom=5, sleeve=st_lo, skin=st, hand_col=st_hi, arm_w=1.5, legs=("trousers", st_lo),
                shoes=st_lo, torso=torso, head=head, attack="lunge", rest=rest)


def canal_naga():
    """Up out of the canal by the waist: a scaled coil in canal green, a fringed hood, a boatman's lost cap and a mouthful of dock water."""
    sc, sc_lo, sc_hi, belly, fin = hexc("2f7a6c"), hexc("1a4a46"), hexc("62b89c"), hexc("c8d8a0"), hexc("e07a4a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.0 if b.mood in ("swell", "spit") else 0.0
        for rx, y, col in ((8.6, b.y1 + 5, sc_lo), (8.0, b.y1 + 4.2, sc), (6.8, b.y1 + 1.8, sc_lo), (6.2, b.y1 + 1, sc)):   # the coils
            c.disc(cx - 0.6, y, rx, col, 2.6)
        c.line((cx + 7, b.y1 + 5), (cx + 11, b.y1 + 2), sc, 1.4)
        c.poly([(cx + 10, b.y1 + 2.6), (cx + 13, b.y1 - 0.6), (cx + 12.6, b.y1 + 4)], fin)
        for i in range(6):
            c.px(cx - 6 + i * 2.2, b.y1 + 3.4 + (i % 2) * 0.8, sc_hi)
        c.disc(cx, b.y0 + 5, 4.6 + swell, sc_lo, 6.6)
        c.disc(cx + 0.3, b.y0 + 4.8, 4.0 + swell, sc, 6.0)
        if f:
            c.disc(cx + 1.2, b.y0 + 5.4, 2.3 + swell, belly, 5.0)
            for i in range(4):
                c.line((cx - 0.6, b.y0 + 2 + i * 2), (cx + 3, b.y0 + 2.2 + i * 2), lo(belly, 0.75), 0.35)

    def head(c, b, f):
        cx, cy = b.head
        c.poly([(cx - 7, cy + 4), (cx - 6.4, cy - 3), (cx, cy - 5.6), (cx + 6.6, cy - 3), (cx + 7, cy + 4), (cx, cy + 6)], sc_lo)   # the hood
        for s in (-1, 1):
            for dy in (-1.5, 1, 3.5):
                c.line((cx + s * 3, cy + dy), (cx + s * 6.4, cy + dy - 0.8), fin, 0.6)
        c.disc(cx, cy, 4.0, sc_lo, 3.8)
        c.disc(cx + 0.4, cy - 0.3, 3.4, sc, 3.2)
        c.disc(cx, cy - 3.6, 4.0, hexc("28324a"), 1.6)                                                              # the cap
        c.rect(cx - 0.5, cy - 3, cx + 5, cy - 2.2, hexc("14161e"))
        if f and b.mood != "dead":
            for ex in (cx - 0.6, cx + 2.4):
                c.blk(ex, cy - 0.8, 2, 2, hexc("ffe04a"))
                c.px(ex + 0.5, cy - 0.2, EYE)
            if b.mood in ("swell", "spit"):
                c.disc(cx + 1.6, cy + 2, 1.6, hexc("9ae0f0"))
            else:
                c.line((cx, cy + 2), (cx + 3, cy + 2), sc_lo, 0.4)

    rest = dict(hand=(22, 17), back_hand=(8, 17))
    return dict(k=7 / 6, side=5, headroom=4, sleeve=sc_lo, skin=sc_hi, hand_col=sc_hi, arm_w=1.3, legs=("none",), shoes=None,
                torso=torso, head=head, attack="spit", rest=rest)


def the_breach():
    """A crack in the street that has started to have ideas: heaved-up kerbstones round a red-lit hole, roots feeling about
    for the edges and a street sign on its way in."""
    root, root_hi, glow, hot = hexc("5a3a3a"), hexc("8c5e52"), hexc("e0502c"), hexc("ffb84a")

    def torso(c, b, f):
        cx, y = (b.x0 + b.x1) / 2 + 0.5, b.y1 + 2
        wake = b.mood in ("swell", "spit", "angry")
        c.rect(cx - 6.6, y - 13, cx - 5.8, y, hexc("2c2e38"))                                                        # the street sign
        c.poly([(cx - 10, y - 14.6), (cx - 1.6, y - 12.6), (cx - 1.8, y - 9.8), (cx - 10.2, y - 11.8)], hexc("e4e0d0"))
        c.line((cx - 8.6, y - 12.8), (cx - 3.4, y - 11.6), hexc("34405e"), 0.7)
        for i, (dx, h) in enumerate(((-9, 5), (-5, 7.5), (0.5, 6), (5, 8.5), (9, 5))):                              # the kerb, standing up
            c.poly([(cx + dx - 2.4, y + 2), (cx + dx - 1.8 + (i % 2), y - h + 1), (cx + dx + 1.4, y - h), (cx + dx + 2.6, y + 2)], COBBLE_LO)
            c.poly([(cx + dx - 1.7, y + 1), (cx + dx - 1.2 + (i % 2), y - h + 1.4), (cx + dx + 0.6, y - h + 0.8), (cx + dx + 1.2, y + 1)], COBBLE_HI if i % 2 else COBBLE)
        c.disc(cx, y + 2, 9.6, hexc("1c0e12"), 4.0)
        c.disc(cx, y + 2.4, 7.6, lo(glow, 0.7), 2.9)
        c.disc(cx, y + 2.8, 5.4, glow, 2.0)
        if wake:
            c.disc(cx, y + 2.6, 3.6, hot, 1.5)
        for i, (dx, tx, th) in enumerate(((-6, -9, 6), (-2, -3.5, 10), (3, 5, 9), (7, 11, 5))):                    # roots
            up = th + (3 if wake else 0) + b.bob
            c.line((cx + dx, y + 3), (cx + (dx + tx) / 2 + 1, y - up * 0.5), root, 1.3)
            c.line((cx + (dx + tx) / 2 + 1, y - up * 0.5), (cx + tx, y - up), root_hi, 0.8)
        for i in range(4):
            c.disc(cx - 9 + i * 6, y + 5.4, 1.7, COBBLE_LO, 1.3)
            c.disc(cx - 9.2 + i * 6, y + 5.1, 1.2, COBBLE, 0.9)

    return dict(k=8 / 6, sleeve=root, skin=root, hand_col=root, arm_w=0.01, legs=("none",), shoes=None, noarms=True, headroom=4, side=4,
                torso=torso, head=lambda c, b, f: None, attack="spit")


def rootbound():
    """Somebody the Breach had already: grey clothes, no hurry, and roots where the laces, the fingers and the opinions were."""
    cloth, skin, root, root_hi, glow = hexc("5e6270"), hexc("9aa694"), hexc("5a3a3a"), hexc("8c5e52"), hexc("ff8a3a")

    def torso(c, b, f):
        coat(c, b, cloth)
        c.line((b.x0, b.y0 + 2), (b.x1, b.y0 + 6), root, 1.0)
        c.line((b.x1, b.y0 + 1), (b.x0 + 1, b.y1 - 1), root_hi, 0.7)
        c.line((b.x0 + 4, b.y1), (b.x0 + 2, b.y1 + 4), root, 0.8)
        if f:
            c.rect(b.x1 - 4, b.y0 + 3, b.x1 - 1.6, b.y0 + 5, hexc("e8c860"))                                         # an evacuation tag

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.2, lo(skin))
        c.disc(cx + 0.4, cy - 0.3, 3.6, skin)
        for dx, dy in ((-4, -6), (-0.5, -8), (3.4, -6.4)):
            c.line((cx + dx * 0.4, cy - 2.6), (cx + dx, cy + dy), root, 0.9)
            c.line((cx + dx * 0.7, cy + dy * 0.7), (cx + dx + 1.6, cy + dy + 1), root_hi, 0.5)
        if f and b.mood != "dead":
            for ex in (cx - 0.6, cx + 2.2):
                c.blk(ex, cy - 0.4, 2, 2, glow)
            c.line((cx, cy + 2.2), (cx + 3, cy + 1.9), lo(skin, 0.5), 0.5)

    rest = dict(hand=(24, 15), back_hand=(20, 16))
    return dict(k=5.5 / 6, sleeve=cloth, skin=root_hi, hand_col=root, arm_w=1.5, legs=("trousers", hexc("3e424e")), shoes=root,
                torso=torso, head=head, attack="lunge", rest=rest)


def the_founder():
    """The Founder: Josiah Calloway in bronze gone green, frock coat and top hat, ten feet of him off the plinth, with the
    ribbon-cutting scissors he was cast with."""
    br, br_lo, br_hi, gr, gr_hi, steel = hexc("7a5a36"), hexc("4a3420"), hexc("c89a58"), hexc("4a8a78"), hexc("84c0a8"), hexc("c8ccd8")

    def verd(c, pts):
        for x, y, r in pts:
            c.disc(x, y, r, gr, r * 0.7)
            c.px(x - r * 0.3, y - r * 0.3, gr_hi)

    def torso(c, b, f):
        coat(c, b, br)
        c.poly([(b.x0 - 1, b.y1 - 2), (b.x1 + 1, b.y1 - 2), (b.x1 + 2.4, b.y1 + 4), (b.x0 - 2.4, b.y1 + 4)], br_lo)
        c.poly([(b.x0, b.y1 - 2), (b.x1, b.y1 - 2), (b.x1 + 1, b.y1 + 3), (b.x0 - 1.4, b.y1 + 3)], br)
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 3, b.y0), (cx + 3.4, b.y0), (cx + 1, b.y1 - 2), (cx - 1, b.y1 - 2)], br_lo)
            c.poly([(cx - 3.6, b.y0), (cx - 1.6, b.y0), (cx - 1.4, b.y0 + 7)], br_hi)
            c.poly([(cx + 4, b.y0), (cx + 2, b.y0), (cx + 1.6, b.y0 + 7)], br_hi)
            c.line((cx - 1, b.y1 - 4), (cx + 5, b.y1 - 3), br_hi, 0.5)                                            # the watch chain
            for i in range(3):
                c.px(cx, b.y0 + 3 + i * 2.2, br_hi)
        verd(c, [(b.x0 + 1, b.y0 + 1, 2.2), (b.x1 - 1.6, b.y0 + 0.8, 1.8), (b.x0 + 3, b.y1 - 1, 1.6), (b.x1 - 0.5, b.y1 + 1.4, 1.5)])

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.8, br_lo)
        c.disc(cx + 0.3, cy - 0.3, 4.3, br)
        for dx in ((-3.4, 3.8) if f else (-3.4,)):
            c.disc(cx + dx, cy + 2.4, 1.9, br_lo, 2.8)
            c.disc(cx + dx - 0.2, cy + 2, 1.3, br_hi, 2.0)
        if f:
            e = hexc("ff7a3a") if b.mood == "angry" else hexc("e8e0c0")
            for ex in (cx - 0.6, cx + 2.2):
                c.blk(ex, cy - 0.6, 3, 2, e)
                c.rect(ex - 0.4, cy - 1.6, ex + 1.4, cy - 1.0, br_lo)
            c.line((cx - 0.4, cy + 2.6), (cx + 3, cy + 2.4), br_lo, 0.6)
        c.disc(cx, cy - 4.4, 6.4, br_lo, 1.4)                                                                       # the top hat
        c.poly([(cx - 4, cy - 5), (cx - 4.4, cy - 12), (cx + 4.6, cy - 12), (cx + 4.2, cy - 5)], br)
        c.rect(cx - 4, cy - 6.8, cx + 4.2, cy - 5.4, br_lo)
        c.disc(cx + 0.1, cy - 11.6, 4.5, br_hi, 1.1)
        verd(c, [(cx - 2.6, cy - 9.4, 1.6), (cx + 2.8, cy - 11.4, 1.7), (cx - 3.4, cy - 3.4, 1.4)])
        if not b.worn and b.mood != "angry":
            c.disc(cx + 1, cy - 14, 1.9, hexc("a8b0c0"), 1.5)                                                         # a pigeon
            c.disc(cx + 2.8, cy - 15.2, 1.0, hexc("6a7490"))
            c.px(cx + 4, cy - 15.2, SASH)

    def prop(c, b, f):
        """The scissors: two blades as long as he is, open when he means it."""
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        spread = 0.34 if b.mood == "angry" and not b.hit else (0.05 if b.hit else 0.14)
        for s in (-1, 1):
            ca, sa = math.cos(spread * s), math.sin(spread * s)
            vx, vy = ux * ca - uy * sa, ux * sa + uy * ca
            px, py = -vy * s, vx * s
            root = (hx + ux * 3, hy + uy * 3)
            tip = (root[0] + vx * 15, root[1] + vy * 15)
            c.poly([(root[0] - px * 0.4, root[1] - py * 0.4), (root[0] + px * 1.9, root[1] + py * 1.9), tip], lo(steel, 0.7))
            c.line(root, tip, steel, 0.8)
            loop = (hx - vx * 4 + px * 1.6, hy - vy * 4 + py * 1.6)
            c.line(root, loop, hexc("c8982c"), 1.1)
            c.disc(loop[0], loop[1], 2.6, hexc("c8982c"))
            c.disc(loop[0], loop[1], 1.4, br_lo)
        c.disc(hx + ux * 3, hy + uy * 3, 1.2, GOLD)

    rest = dict(hand=(24, 17), back_hand=(9, 17), aim=(0.4, -1.0))
    return dict(k=15 / 6, side=16, headroom=18, wide=2, sleeve=br, skin=br_hi, hand_col=br, arm_w=2.8, legs=("trousers", br_lo), shoes=br_lo,
                torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


def chair_calloway():
    """Chair Calloway: a long charcoal coat with a crimson lining and a chain of office, silver hair pinned up like a verdict,
    and the Board's gavel, which was made for a bigger table."""
    coal, coal_hi, crimson, skin, silver, wood = hexc("2c2a34"), hexc("504c60"), hexc("a02438"), hexc("d8b096"), hexc("d8dce6"), hexc("6a3424")

    def torso(c, b, f):
        coat(c, b, coal)
        c.poly([(b.x0 - 2, b.y0 + 2.4), (b.x0 + 0.4, b.y0 - 1), (b.x1 - 0.4, b.y0 - 1), (b.x1 + 2, b.y0 + 2.4)], coal_hi)        # square shoulders
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 2.8, b.y0 - 1), (cx + 3, b.y0 - 1), (cx + 0.8, b.y0 + 7), (cx - 0.6, b.y0 + 7)], hexc("ece6da"))
            c.poly([(cx - 4, b.y0 - 1), (cx - 2, b.y0 - 1), (cx - 0.2, b.y1), (cx - 1.8, b.y1)], crimson)
            c.poly([(cx + 4.2, b.y0 - 1), (cx + 2.4, b.y0 - 1), (cx + 0.6, b.y1), (cx + 2, b.y1)], crimson)
            for i in range(7):                                                                                            # the chain of office
                t = i / 6
                c.disc(cx - 5 + t * 10.4, b.y0 + 1 + math.sin(t * math.pi) * 5, 0.75, GOLD)
            c.disc(cx + 0.2, b.y0 + 7.4, 1.7, GOLD)
            c.disc(cx + 0.2, b.y0 + 7.4, 0.9, crimson)
        else:
            c.line(((b.x0 + b.x1) / 2, b.y0 + 2), ((b.x0 + b.x1) / 2, b.y1), lo(coal, 0.6), 0.6)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx - 1.6, cy - 5.4, 2.9, lo(silver, 0.8), 2.6)                                                            # the bun
        c.disc(cx - 1.9, cy - 5.9, 2.2, silver, 1.9)
        c.line((cx - 5.4, cy - 7.4), (cx + 2.4, cy - 3.8), crimson, 0.6)                                                 # and what holds it
        c.disc(cx - 0.4, cy - 0.8, 5.0, lo(silver, 0.8), 4.6)
        face(c, b, skin, r=4.4, front=f, mouth=hexc("8a2434"))
        c.disc(cx - 0.6, cy - 3.2, 4.6, silver, 2.0)
        if f:
            c.disc(cx - 3.8, cy - 0.4, 1.3, silver, 2.8)
            c.line((cx - 1, cy - 0.1), (cx + 4.2, cy - 0.1), GOLD, 0.35)                                                  # half-moon glasses
            c.disc(cx - 3.6, cy + 2.6, 0.6, GOLD)

    def prop(c, b, f):
        """The gavel: a handle as long as an arm and a head as big as hers."""
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        px, py = -uy, ux
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        at = lambda along, out: (hx + ux * along + px * out, hy + uy * along + py * out)
        c.line(at(-5, 0), at(8, 0), lo(wood, 0.7), 1.7)
        c.line(at(-5, 0), at(8, 0), wood, 1.0)
        c.poly([at(6, -5.4), at(6, 5.4), at(11.4, 5.4), at(11.4, -5.4)], lo(wood, 0.75))
        c.poly([at(6.8, -4.8), at(6.8, 4.8), at(10.2, 4.8), at(10.2, -4.8)], hexc("8c4a30"))
        for o in (-5, -3, 3, 5):
            c.line(at(5.8, o), at(11.6, o), GOLD, 0.7)

    rest = dict(hand=(24, 17), back_hand=(8, 18), aim=(0.35, -1.0))
    return dict(k=13 / 6, side=15, headroom=15, wide=1, sleeve=coal, skin=skin, hand_col=skin, arm_w=2.4, legs=("greatcoat", coal),
                shoes=hexc("16141c"), torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


# ===================================================================================================
# The Bureau (third show-runner): the Archive and the Condemned Wing
# ===================================================================================================

def silverfish_swarm():
    """Dog-sized and silver-grey: a segmented body tapering to a tail with three bristles, long
    antennae, low to the ground."""
    sil, sil_lo, sil_hi = hexc("a8b0b8"), hexc("6e7680"), hexc("d4dae0")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        for i in range(4):
            r = 3.6 - i * 0.6
            x = cx - i * 2.6
            c.disc(x, b.y1 - 1, r, sil_lo, r * 0.8)
            c.disc(x + 0.3, b.y1 - 1.4, r - 0.6, sil, (r - 0.6) * 0.8)
            c.px(x + 0.5, b.y1 - 2.4, sil_hi)
        tx = cx - 10
        for dy in (-2, 0, 2):
            c.line((tx, b.y1 - 1), (tx - 3, b.y1 - 1 + dy), sil_lo, 0.4)

    def head(c, b, f):
        cx, cy = b.head
        cy += 6
        c.disc(cx + 1, cy, 2.6, sil_lo, 2.0)
        c.disc(cx + 1.3, cy - 0.3, 2.2, sil, 1.7)
        c.line((cx + 2, cy - 1.5), (cx + 7, cy - 5), sil_lo, 0.4)
        c.line((cx + 1, cy - 1.5), (cx + 3, cy - 6), sil_lo, 0.4)
        if f and b.mood != "dead":
            c.px(cx + 2.5, cy - 0.5, hexc("1a1a22"))

    rest = dict(hand=(20, 19), back_hand=(12, 19))
    return dict(k=5 / 6, sleeve=sil_lo, skin=sil, hand_col=sil_lo, arm_w=0.6, legs=("trousers", sil_lo),
                shoes=sil_lo, wide=1, torso=torso, head=head, attack="lunge", rest=rest)


def paper_golem():
    """A hulking golem folded from old yellowed forms and index cards, creases showing, a red wax seal
    for an eye."""
    pa, pa_lo, pa_hi, wax = hexc("d8c88a"), hexc("a8985a"), hexc("ece0b0"), hexc("b02828")

    def torso(c, b, f):
        c.rect(b.x0 - 1, b.y0, b.x1 + 1, b.y1 + 1, pa_lo)
        c.rect(b.x0, b.y0, b.x1 + 1, b.y1, pa)
        for y in range(int(b.y0) + 2, int(b.y1), 3):
            c.rect(b.x0, y, b.x1 + 1, y, pa_lo)
        c.rect(b.x1, b.y0, b.x1 + 1, b.y1, pa_hi)
        if f:
            c.rect(b.x0 + 2, b.y0 + 2, b.x0 + 6, b.y0 + 4, pa_hi)
            c.line((b.x0 + 3, b.y0 + 3), (b.x0 + 5, b.y0 + 3), hexc("5a4a3a"), 0.3)

    def head(c, b, f):
        cx, cy = b.head
        c.rect(cx - 4, cy - 3, cx + 4, cy + 3, pa_lo)
        c.rect(cx - 3.5, cy - 3, cx + 4, cy + 2.5, pa)
        c.line((cx - 3, cy - 1), (cx + 3, cy - 1), pa_lo, 0.3)
        if f and b.mood != "dead":
            c.disc(cx + 0.5, cy, 1.7, wax, 1.5)
            c.px(cx + 0.2, cy - 0.5, hexc("e86060"))

    def prop(c, b, f):
        held_line(c, b, 6, pa_lo, w=1.4)

    rest = dict(aim=(0.4, -1.0))
    return dict(k=7 / 6, sleeve=pa_lo, skin=pa, hand_col=pa_lo, arm_w=1.3, legs=("trousers", pa_lo),
                shoes=pa_lo, torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


def bookend_gargoyle():
    """A stone gargoyle bookend: grey stone, wings folded, half a row of leather books stuck to its
    back."""
    st, st_lo, st_hi = hexc("8a8e96"), hexc("5a5e68"), hexc("b0b4bc")
    books = (hexc("6a3a24"), hexc("2a4a3a"), hexc("7a2a30"), hexc("4a3a2a"))

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        for i, col in enumerate(books):
            x = b.x0 - 3 - i * 1.6
            c.rect(x, b.y0 - 2 + (i % 2), x + 1.4, b.y1, col)
        c.poly([(cx - 3, b.y0), (cx - 6, b.y0 - 4), (cx - 5, b.y1)], st_lo)
        c.rect(b.x0, b.y0, b.x1 + 1, b.y1 + 1, st_lo)
        c.rect(b.x0 + 0.5, b.y0, b.x1 + 1, b.y1, st)
        c.rect(b.x1, b.y0, b.x1 + 1, b.y1, st_hi)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 3.8, st_lo, 3.2)
        c.disc(cx + 0.4, cy - 0.3, 3.3, st, 2.8)
        c.poly([(cx - 3, cy - 2), (cx - 4, cy - 6), (cx - 1, cy - 3)], st_lo)
        c.poly([(cx + 1.5, cy - 3), (cx + 4, cy - 6), (cx + 4, cy - 2)], st_lo)
        if f and b.mood != "dead":
            c.px(cx, cy - 0.5, hexc("e8c040"))
            c.px(cx + 2.5, cy - 0.5, hexc("e8c040"))
            c.line((cx - 1, cy + 2), (cx + 3, cy + 2), st_lo, 0.4)

    return dict(k=6 / 6, sleeve=st_lo, skin=st, hand_col=st_lo, arm_w=1.0, legs=("trousers", st_lo),
                shoes=st_lo, wide=1, torso=torso, head=head, attack="lunge")


def inkblot_ooze():
    """A glossy black-blue ink blob with drips, a spilled brass inkwell on its head and two pale eyes."""
    ink, ink_lo, ink_hi, brass = hexc("1e2650"), hexc("0e1230"), hexc("4a5a9a"), hexc("c8a040")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.0 if b.mood in ("swell", "spit") else 0.0
        c.disc(cx, b.y1 - 1, 7.0 + swell, ink_lo, 5.2 + swell)
        c.disc(cx + 0.4, b.y1 - 1.6, 6.2 + swell, ink, 4.6 + swell)
        c.px(cx + 3, b.y1 - 4, ink_hi)
        c.px(cx + 4, b.y1 - 3, ink_hi)
        for x in (-4, 0, 4):
            c.line((cx + x, b.y1 + 3), (cx + x, b.y1 + 5), ink, 0.6)

    def head(c, b, f):
        cx, cy = b.head
        cy += 4
        c.disc(cx, cy, 3.2, ink_lo)
        c.disc(cx + 0.3, cy - 0.3, 2.7, ink)
        c.rect(cx - 2, cy - 5, cx + 2, cy - 3, brass)
        c.rect(cx - 1, cy - 6, cx + 1, cy - 5, hexc("8a6a20"))
        c.line((cx + 2, cy - 4), (cx + 4, cy - 1), ink, 0.6)
        if f and b.mood != "dead":
            c.disc(cx - 1, cy, 0.9, hexc("e8ecff"))
            c.disc(cx + 1.8, cy, 0.9, hexc("e8ecff"))

    return dict(k=6 / 6, sleeve=ink_lo, skin=ink, hand_col=ink_lo, arm_w=1.0, legs=("skirt", ink_lo, 2),
                shoes=None, wide=1, torso=torso, head=head, attack="spit")


def red_tape_mummy():
    """A 1790s clerk wrapped in red tape instead of bandages: sleeve garters, a quill behind the ear."""
    tape, tape_lo, skin = hexc("c02830"), hexc("7e1a20"), hexc("b8a888")

    def torso(c, b, f):
        coat(c, b, tape)
        for y in range(int(b.y0) + 1, int(b.y1), 3):
            c.rect(b.x0, y, b.x1, y + 0.6, tape_lo)
        for x in (b.x0, b.x1 - 1):
            c.rect(x, b.y0 + 5, x + 1, b.y0 + 6, hexc("2a2a2a"))
        if f:
            c.rect(b.x0 + 2, b.y0 + 2, b.x0 + 5, b.y0 + 3, WHITE)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.6, front=f, mouth=lo(skin, 0.6))
        c.line((cx - 4, cy - 2), (cx + 4, cy + 1), tape, 0.7)
        c.line((cx - 4, cy + 1), (cx + 3, cy - 2), tape_lo, 0.6)
        c.line((cx + 3, cy - 1), (cx + 7, cy - 7), WHITE, 0.5)
        if f and b.mood != "dead":
            c.px(cx + 1, cy, hexc("e8d040"))

    def prop(c, b, f):
        held_line(c, b, 5, hexc("d8c8a0"), w=0.6)

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=8 / 6, sleeve=tape, skin=skin, hand_col=skin, legs=("trousers", tape_lo),
                shoes=hexc("2a2220"), wide=1, torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def the_shredder():
    """A walking office paper shredder: a grey box on stubby legs, a slot mouth spitting paper strips,
    a red LED eye."""
    box, box_lo, box_hi = hexc("7a7e86"), hexc("4a4e56"), hexc("a4a8b0")

    def torso(c, b, f):
        c.rect(b.x0 - 2, b.y0, b.x1 + 2, b.y1 + 1, box_lo)
        c.rect(b.x0 - 1, b.y0, b.x1 + 2, b.y1, box)
        c.rect(b.x0 - 1, b.y0, b.x1 + 2, b.y0 + 1, box_hi)
        if f:
            c.rect(b.x0 + 1, b.y0 + 4, b.x1 - 1, b.y0 + 5, hexc("e8e0d0"))
            c.rect(b.x0 + 1, b.y0 + 6, b.x1, b.y0 + 7, hexc("e8e0d0"))

    def head(c, b, f):
        cx, cy = b.head
        cy += 6
        c.rect(cx - 5, cy - 2, cx + 5, cy + 2, box_lo)
        c.rect(cx - 4, cy - 2, cx + 5, cy + 1.5, box)
        c.rect(cx - 3, cy, cx + 3, cy + 0.8, hexc("101014"))
        if b.mood in ("spit", "angry", "swell"):
            for x in (-2, 0, 2):
                c.line((cx + x, cy + 1), (cx + x + 1, cy + 4), hexc("e8e0d0"), 0.4)
        if f and b.mood != "dead":
            c.disc(cx + 3.5, cy - 1, 0.9, hexc("ff2a2a"))

    return dict(k=8 / 6, sleeve=box_lo, skin=box, hand_col=box_lo, arm_w=0.9, legs=("trousers", box_lo),
                shoes=box_lo, wide=1, torso=torso, head=head, attack="spit")


def wet_floor_sign():
    """The yellow A-frame WET FLOOR sign walking on two little legs, a black slipping-figure icon on
    its front."""
    yel, yel_lo, blk = hexc("f0d020"), hexc("b09a10"), hexc("1e1e22")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.poly([(cx - 5, b.y1 + 1), (cx - 2.5, b.y0 - 4), (cx + 2.5, b.y0 - 4), (cx + 5, b.y1 + 1)], yel_lo)
        c.poly([(cx - 4, b.y1 + 1), (cx - 2, b.y0 - 4), (cx + 2.5, b.y0 - 4), (cx + 5, b.y1 + 1)], yel)
        if f:
            c.disc(cx - 0.5, b.y0 - 1, 0.9, blk)
            c.line((cx - 0.5, b.y0), (cx + 1.5, b.y0 + 3), blk, 0.5)
            c.line((cx + 1.5, b.y0 + 3), (cx - 1.5, b.y1 - 1), blk, 0.5)
            c.line((cx - 1, b.y0 + 1), (cx - 3, b.y0 - 1), blk, 0.4)

    def head(c, b, f):
        pass

    return dict(k=5 / 6, sleeve=yel_lo, skin=yel, hand_col=yel_lo, arm_w=0.4, legs=("trousers", blk),
                shoes=blk, torso=torso, head=head, attack="lunge")


def cement_golem():
    """Wet grey cement poured into a person shape: drips, a trowel stuck in its shoulder, rebar poking
    out."""
    ce, ce_lo, ce_hi, rebar = hexc("8a8a84"), hexc("5e5e5a"), hexc("b4b4ac"), hexc("8a4a2a")

    def torso(c, b, f):
        c.rect(b.x0 - 1, b.y0, b.x1 + 1, b.y1 + 1, ce_lo)
        c.rect(b.x0, b.y0, b.x1 + 1, b.y1, ce)
        c.rect(b.x1, b.y0, b.x1 + 1, b.y1, ce_hi)
        for x in (b.x0 + 1, b.x0 + 4, b.x1 - 1):
            c.line((x, b.y1), (x, b.y1 + 3), ce, 0.6)
        c.line((b.x0 + 2, b.y0), (b.x0 + 1, b.y0 - 4), rebar, 0.4)
        c.line((b.x1 - 1, b.y0 + 1), (b.x1 + 1, b.y0 - 3), rebar, 0.4)
        c.line((b.x1 - 3, b.y0 + 1), (b.x1 - 1, b.y0 - 3), hexc("a0a4ac"), 0.5)
        c.rect(b.x1 - 2, b.y0 - 4, b.x1 + 1, b.y0 - 2, hexc("a0a4ac"))

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.0, ce_lo, 3.6)
        c.disc(cx + 0.4, cy - 0.3, 3.5, ce, 3.1)
        if f and b.mood != "dead":
            c.disc(cx - 1, cy, 0.8, hexc("2a2a2a"))
            c.disc(cx + 2, cy, 0.8, hexc("2a2a2a"))

    def prop(c, b, f):
        held_line(c, b, 6, ce_lo, w=1.4)

    rest = dict(aim=(0.4, -1.0))
    return dict(k=7 / 6, sleeve=ce_lo, skin=ce, hand_col=ce_lo, arm_w=1.3, legs=("trousers", ce_lo),
                shoes=ce_lo, torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


def dust_devil():
    """A whirl of pale plaster dust: a cone of swirling beige-white streaks, two dark eyes, debris
    flecks."""
    d1, d2, d3 = hexc("e8dcc4"), hexc("c8b898"), hexc("f8f0e0")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.poly([(cx - 6, b.y0), (cx + 6, b.y0), (cx + 1, b.y1 + 4), (cx - 1, b.y1 + 4)], d2)
        c.poly([(cx - 5, b.y0), (cx + 5, b.y0), (cx + 0.5, b.y1 + 2)], d1)
        for i, y in enumerate(range(int(b.y0) + 1, int(b.y1) + 3, 3)):
            w = 5 - i
            c.line((cx - w, y), (cx + w, y + 1), d3 if i % 2 else d2, 0.5)
        for (x, y) in ((-8, 1), (7, 4), (-6, 9), (8, -2)):
            c.px(cx + x, b.y0 + y, hexc("8a7a62"))

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.disc(cx, cy, 3.6, d2)
        c.disc(cx + 0.3, cy - 0.3, 3.0, d1)
        if f and b.mood != "dead":
            c.disc(cx - 1, cy, 0.8, hexc("2a2418"))
            c.disc(cx + 2, cy, 0.8, hexc("2a2418"))

    return dict(k=6 / 6, sleeve=d2, skin=d1, hand_col=d2, arm_w=0.6, legs=("skirt", d2, 1),
                shoes=None, torso=torso, head=head, attack="lunge")


def loose_nail_gun():
    """A yellow-and-black construction nail gun on a short tripod of legs, nails sticking out of the
    magazine."""
    yel, blk, steel = hexc("f0c020"), hexc("26242a"), hexc("a4a8b0")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.rect(cx - 4, b.y0 + 1, cx + 5, b.y0 + 5, blk)
        c.rect(cx - 3.5, b.y0 + 1, cx + 5, b.y0 + 4.5, yel)
        c.rect(cx - 3, b.y0 + 3, cx + 4, b.y0 + 3.6, blk)
        c.rect(cx - 1, b.y0 + 5, cx + 1, b.y1, blk)
        c.rect(cx - 5, b.y0 + 5, cx - 1, b.y0 + 7, steel)
        for x in (-5, -4, -3, -2):
            c.px(cx + x, b.y0 + 8, steel)

    def head(c, b, f):
        cx, cy = b.head
        cy += 5
        c.rect(cx, cy - 1, cx + 6, cy + 1, steel)
        c.px(cx + 7, cy, hexc("e0e0e8"))
        if f and b.mood != "dead":
            c.px(cx - 1, cy - 1, hexc("ff3a2a"))

    return dict(k=5 / 6, sleeve=blk, skin=yel, hand_col=blk, arm_w=0.5, legs=("trousers", blk),
                shoes=blk, torso=torso, head=head, attack="spit")


def live_wire_serpent():
    """A coil of black electrical cable rearing like a cobra, a copper bare-wire head with crackling
    blue sparks."""
    cab, cab_lo, copper, spark = hexc("2a2a30"), hexc("141418"), hexc("c87a3a"), hexc("7ad0ff")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y1, 6.5, cab_lo, 3.2)
        c.disc(cx + 0.3, b.y1 - 0.4, 5.6, cab, 2.6)
        c.disc(cx, b.y1 - 2.5, 4.0, cab_lo, 2.0)
        c.disc(cx + 0.3, b.y1 - 2.8, 3.2, cab, 1.5)
        c.line((cx + 2, b.y1 - 3), (cx, b.y0 + 3), cab, 1.6)
        c.px(cx + 3, b.y1 - 1, hexc("5a5a64"))

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.poly([(cx - 3, cy + 2), (cx, cy - 3), (cx + 3, cy + 2)], cab_lo)
        c.disc(cx, cy, 2.2, copper)
        for (x, y) in ((-4, -3), (4, -2), (0, -6), (5, 2)):
            c.line((cx, cy), (cx + x, cy + y), spark, 0.4)
        if f and b.mood != "dead":
            c.px(cx - 0.7, cy, hexc("1a1a1a"))
            c.px(cx + 1, cy, hexc("1a1a1a"))

    return dict(k=6 / 6, sleeve=cab, skin=cab, hand_col=cab_lo, arm_w=0.5, legs=("skirt", cab_lo, 1),
                shoes=None, wide=1, torso=torso, head=head, attack="spit")


def foreman_1712():
    """Ghost of an 18th-century building foreman: pale blue-green translucent tint, tricorn hat,
    leather apron, a carpenter's square."""
    gh, gh_lo, gh_hi = hexc("9acabc"), hexc("6a9a90"), hexc("d0f0e8")
    apron = hexc("7a9a8a")

    def torso(c, b, f):
        coat(c, b, gh_lo)
        c.rect(b.x0 + 1, b.y0 + 2, b.x1 - 1, b.y1 + 1, apron)
        c.rect(b.x0 + 1, b.y0 + 2, b.x1 - 1, b.y0 + 3, gh_hi)
        c.line((b.x0, b.y1 + 1), (b.x0 - 1, b.y1 + 4), gh, 0.5)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, gh, r=4.4, front=f, mouth=gh_lo)
        c.poly([(cx - 6, cy - 2), (cx, cy - 7), (cx + 6, cy - 2), (cx, cy - 3)], hexc("5a7a74"))
        c.rect(cx - 6, cy - 3, cx + 6, cy - 2, hexc("3e5a56"))

    def prop(c, b, f):
        tip = held_line(c, b, 6, hexc("c8b890"), w=0.7)
        c.line(tip, (tip[0] + 2, tip[1] + 2), hexc("c8b890"), 0.7)

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=7 / 6, sleeve=gh_lo, skin=gh, hand_col=gh_hi, legs=("trousers", gh_lo),
                shoes=gh_lo, torso=torso, head=head, prop=prop, attack="lunge", rest=rest)


def the_scaffold():
    """A walking tower of scaffolding poles and planks, caution tape fluttering, a hazard lamp on top."""
    pole, pole_lo, plank, tape = hexc("a4a8b0"), hexc("6a6e76"), hexc("a07a4a"), hexc("f0c020")

    def torso(c, b, f):
        for x in (b.x0 - 2, b.x1 + 2):
            c.rect(x, b.y0 - 9, x + 0.8, b.y1 + 2, pole_lo)
        for y in (b.y0 - 8, b.y0 - 2, b.y0 + 4):
            c.rect(b.x0 - 2, y, b.x1 + 3, y + 1.4, plank)
            c.rect(b.x0 - 2, y + 1, b.x1 + 3, y + 1.4, hexc("6a4a2a"))
        c.line((b.x0 - 2, b.y0 - 7), (b.x1 + 2, b.y0 - 2), pole, 0.5)
        c.line((b.x1 + 2, b.y0 - 7), (b.x0 - 2, b.y0 - 2), pole, 0.5)
        c.line((b.x0 - 2, b.y0 + 5), (b.x1 + 4, b.y0 + 1), tape, 0.8)
        c.line((b.x1 + 4, b.y0 + 1), (b.x1 + 6, b.y0 + 3), tape, 0.8)

    def head(c, b, f):
        cx, cy = b.head
        cy -= 6
        c.rect(cx - 2, cy, cx + 2, cy + 3, hexc("8a5a10"))
        c.disc(cx, cy - 1, 2.4, hexc("ff9a20"), 2.0)
        c.px(cx, cy - 2, hexc("fff0b0"))

    return dict(k=9 / 6, sleeve=pole_lo, skin=pole, hand_col=pole_lo, arm_w=0.6, legs=("trousers", pole_lo),
                shoes=pole_lo, wide=1, headroom=6, torso=torso, head=head, attack="spit")


def clerk_of_records():
    """The Archive's boss: a towering undead clerk in ink-stained grey-black robes, sleeve garters,
    half-moon spectacles, swinging a rubber stamp the size of a door."""
    skin, robe, ink = hexc("a8aca8"), hexc("3a3c44"), hexc("1a1a30")

    def torso(c, b, f):
        coat(c, b, robe)
        c.rect(b.x0, b.y0 + 6, b.x1, b.y0 + 8, ink)
        for x in (b.x0, b.x1 - 1):
            c.rect(x, b.y0 + 4, x + 1.2, b.y0 + 5, hexc("c8a040"))
        for (x, y) in ((2, 3), (5, 9), (8, 5)):
            c.px(b.x0 + x, b.y0 + y, ink)
        if f:
            c.rect(b.x0 + 3, b.y0 + 1, b.x0 + 8, b.y0 + 2, hexc("c8c8c0"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=4.8, front=f, mouth=lo(skin, 0.55))
        c.disc(cx, cy - 4, 4.4, hexc("2a2a30"), 1.2)
        if f:
            c.disc(cx - 1.5, cy, 1.5, hexc("d8e0e8"), 0.6)
            c.disc(cx + 2.5, cy, 1.5, hexc("d8e0e8"), 0.6)
            c.line((cx - 0.2, cy - 0.3), (cx + 1, cy - 0.3), hexc("c8c8c8"), 0.3)
            if b.mood != "dead":
                c.px(cx - 1.5, cy + 0.3, hexc("e8d040"))
                c.px(cx + 2.5, cy + 0.3, hexc("e8d040"))

    def prop(c, b, f):
        tip = held_line(c, b, 10, hexc("6a4a2e"), w=1.2)
        c.rect(tip[0] - 5, tip[1] - 2, tip[0] + 5, tip[1] + 3, hexc("5a3a24"))
        c.rect(tip[0] - 4.5, tip[1] - 1.5, tip[0] + 4.5, tip[1] + 2.5, hexc("c02a30"))
        c.rect(tip[0] - 3, tip[1] - 0.2, tip[0] + 3, tip[1] + 0.6, hexc("f0d0d0"))

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=14 / 6, sleeve=robe, skin=skin, hand_col=skin, legs=("skirt", robe, 3),
                shoes=None, wide=1, headroom=7, torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


NPCS = {"concierge": concierge}


ENEMIES = {
    "sewer_spitter": sewer_spitter, "rehired_intern": rehired_intern, "crispy_rehire": crispy_rehire,
    "shift_supervisor": shift_supervisor, "regional_manager": regional_manager,
    "middle_manager": middle_manager, "reply_all_slinger": reply_all_slinger, "seasonal_temp": seasonal_temp,
    "access_control_officer": access_control_officer,
    "vp_of_synergy": vp_of_synergy, "hr_rep": hr_rep,
    "brooding_heir": brooding_heir, "grieving_governess": grieving_governess, "period_footman": period_footman,
    "ossuary_curator": ossuary_curator, "script_doctor": script_doctor,
    "background_extra": background_extra, "candle_acolyte": candle_acolyte, "method_actor": method_actor,
    "lady_hollowmere": lady_hollowmere,
    "pipe_rat": pipe_rat, "fatberg": fatberg, "drain_unblocker": drain_unblocker,
    "suit_of_armour": suit_of_armour, "scullery_maid": scullery_maid,
    "dust_sheet_phantom": dust_sheet_phantom, "crypt_bat": crypt_bat, "bone_golem": bone_golem,
    "giant_cockroach": giant_cockroach, "sink_lamprey": sink_lamprey, "copper_pan_poltergeist": copper_pan_poltergeist,
    "range_salamander": range_salamander, "ogre_cook": ogre_cook, "dumbwaiter": dumbwaiter,
    "crate_mimic": crate_mimic, "pallet_golem": pallet_golem, "kobold_dockhand": kobold_dockhand, "rack_spider": rack_spider,
    "hobgoblin_foreman": hobgoblin_foreman, "packing_station": packing_station,
    "flat_pack_golem": flat_pack_golem, "rug_lurker": rug_lurker, "display_moth": display_moth,
    "meatball_jelly": meatball_jelly, "assembly_imp": assembly_imp, "returns_desk": returns_desk,
   
    "topiary_hound": topiary_hound, "lake_toad": lake_toad, "scarecrow": scarecrow, "marsh_wisp": marsh_wisp,
    "groundskeeper": groundskeeper, "chapel_bell": chapel_bell,
    "board_hound": board_hound, "tusked_boar": tusked_boar, "bramble_shambler": bramble_shambler, "spriggan": spriggan, "huntsman": huntsman, "wasp_nest": wasp_nest, "wasp": wasp, "giant_mole": giant_mole, "crow_flock": crow_flock, "gnoll_reaper": gnoll_reaper,
    "sinkhole_ooze": sinkhole_ooze, "land_surveyor": land_surveyor, "straw_pile": straw_pile, "strawman": strawman,
    "threshing_engine": threshing_engine, "mr_penstock": mr_penstock, "warden_ashby": warden_ashby,
    "relocation_officer": relocation_officer, "watch_sergeant": watch_sergeant, "cobble_golem": cobble_golem, "rooftop_gargoyle": rooftop_gargoyle,
    "canal_naga": canal_naga, "the_breach": the_breach, "rootbound": rootbound, "the_founder": the_founder, "chair_calloway": chair_calloway,
    "silverfish_swarm": silverfish_swarm, "paper_golem": paper_golem, "bookend_gargoyle": bookend_gargoyle, "inkblot_ooze": inkblot_ooze, "red_tape_mummy": red_tape_mummy, "the_shredder": the_shredder, "wet_floor_sign": wet_floor_sign, "cement_golem": cement_golem, "dust_devil": dust_devil, "loose_nail_gun": loose_nail_gun, "live_wire_serpent": live_wire_serpent, "foreman_1712": foreman_1712, "the_scaffold": the_scaffold, "clerk_of_records": clerk_of_records,
}


# --- Sheets ----------------------------------------------------------------------------------------

def build_enemy_sheet(name: str, spec: dict, out_dir: str) -> dict:
    """Like make_slice.build_sheet, at the enemy's own frame size; the meta adds frame, origin and the
    body radius the sheet is painted for (EnemyBase scales by body_radius / radius)."""
    k = spec["k"]
    top = headroom(spec)
    side = spec.get("side", 0)
    size = math.ceil((UNIT + 2 * side) * k - 1e-6)
    height = math.ceil((UNIT + top) * k - 1e-6)
    origin = origin_of(k, top, side)
    views = ["front", "back"]
    per_view = {v: frames(spec, v, name) for v in views}
    names = list(per_view["front"].keys())
    cols = max(len(f) for f in per_view["front"].values())
    sheet = Image.new("RGBA", (cols * size, len(views) * len(names) * height), (0, 0, 0, 0))
    meta = {"columns": cols, "rows": len(views) * len(names), "view_rows": len(names), "anims": {}, "hands": {},
            "frame": (size, height), "origin": origin, "radius": round(6.0 * k, 3)}
    for vi, view in enumerate(views):
        meta["hands"][view] = {}
        for ai, anim in enumerate(names):
            row = vi * len(names) + ai
            hands = []
            for fi, (img, hand) in enumerate(per_view[view][anim]):
                sheet.alpha_composite(ms.outline(img), (fi * size, row * height))
                hands.append((hand[0] - origin[0], hand[1] - origin[1]))
            meta["hands"][view][anim] = hands
            if vi == 0:
                meta["anims"][anim] = {"row": ai, "count": len(per_view[view][anim]),
                                       "fps": ms.ANIM_FPS.get(anim.split("_")[0], 8.0),
                                       "loop": ms.ANIM_LOOP.get(anim.split("_")[0], False)}
    sheet.save(os.path.join(out_dir, name + ".png"))
    return meta


def build(out_dir: str) -> dict:
    import boss_art  # it dresses the rig above
    specs = {name: make() for name, make in dict(ENEMIES, **NPCS).items()}
    specs.update(boss_art.specs())
    return {name: build_enemy_sheet(name, spec, out_dir) for name, spec in specs.items()}
