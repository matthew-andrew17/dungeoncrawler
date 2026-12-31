#!/usr/bin/env python3
"""The brush for the conversation portraits (art/portrait_art.py): 84x98 pixel-art busts.

Everything big is painted SS times too large as smooth shapes that shade themselves (a key light from the
upper left), then brought down to the pixel grid: every pixel belongs to one material and takes one tone of
that material's ramp, so the result is clean pixel art and never a blurred photo. Small things (eyes, mouths)
are put down pixel by pixel afterwards, because that is where a face lives.

Coordinates are final pixels, floats allowed. A shape's points are joined by a smooth curve; a point with a
third element (any value) is a sharp corner.
"""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 84, 98
SS = 5
TONES = 7
INK = (20, 15, 28)


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))
    return tuple(c)


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def ramp(base, dark="1c1230", light="fff2d0", lo=0.78, hi=0.48):
    """Seven tones round a colour: shadows lean to a cool plum, lights to a warm cream."""
    out = []
    for i in range(TONES):
        t = i / (TONES - 1)
        if t < 0.5:
            k = (0.5 - t) * 2
            out.append(mix(base, dark, lo * k ** 1.05))
        else:
            k = (t - 0.5) * 2
            out.append(mix(base, light, hi * k ** 1.25))
    return out


def skin(base, dark="4a1830", light="fff0d2"):
    """Skin keeps blood in its shadows."""
    return ramp(base, dark, light, 0.8, 0.6)


def spline(pts, closed=True, step=6):
    """Catmull-Rom through pts; a point with a third element is a corner."""
    n = len(pts)
    out = []
    for i in range(n if closed else n - 1):
        p1, p2 = pts[i], pts[(i + 1) % n]
        p0 = pts[i - 1] if (closed or i > 0) else p1
        p3 = pts[(i + 2) % n] if (closed or i + 2 < n) else p2
        if len(p1) > 2:
            p0 = p1
        if len(p2) > 2:
            p3 = p2
        for s in range(step):
            t = s / step
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                                    + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t3) for k in (0, 1)))
    if not closed:
        out.append(tuple(pts[-1][:2]))
    return out


def blur(a, r):
    """Gaussian blur of a float array, r in final pixels."""
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), "L")
    pad = int(r * SS * 2) + 2
    big = Image.fromarray(np.pad(np.asarray(im), pad, mode="edge"))
    big = big.filter(ImageFilter.GaussianBlur(r * SS))
    return np.asarray(big, dtype=np.float32)[pad:-pad, pad:-pad] / 255.0


class Paint:
    def __init__(self, seed=1, light=(-0.62, -0.66)):
        self.mats = []  # ramps
        self.mat = np.zeros((H * SS, W * SS), np.int16)
        self.val = np.full((H * SS, W * SS), 0.4, np.float32)
        self.fig = np.zeros((H * SS, W * SS), bool)
        self.mask = None  # the last shape
        self.rng = random.Random(seed)
        self.light = light
        self.window = None  # while set, shapes only show inside this mask
        self.after = []  # pixel work, once the big shapes are down
        self.rim = None
        self.is_fig = False
        self.keys = {}  # material index -> key name (contestants)
        self.yy, self.xx = np.mgrid[0:H * SS, 0:W * SS].astype(np.float32) / SS

    # --- shapes -----------------------------------------------------------------------------------
    def shape(self, pts, smooth=True):
        im = Image.new("L", (W * SS, H * SS), 0)
        path = spline(pts) if smooth else [p[:2] for p in pts]
        ImageDraw.Draw(im).polygon([(x * SS, y * SS) for x, y in path], fill=255)
        return np.asarray(im) > 127

    def oval(self, cx, cy, rx, ry=None, rot=0.0):
        ry = rx if ry is None else ry
        x, y = self.xx - cx, self.yy - cy
        c, s = math.cos(rot), math.sin(rot)
        return ((x * c + y * s) / rx) ** 2 + ((-x * s + y * c) / ry) ** 2 <= 1

    def stroke(self, pts, width, taper=False, smooth=True):
        im = Image.new("L", (W * SS, H * SS), 0)
        d = ImageDraw.Draw(im)
        path = spline(pts, False) if smooth else [p[:2] for p in pts]
        if not smooth:
            fine = []
            for (x0, y0), (x1, y1) in zip(path, path[1:]):
                m = max(2, int(math.hypot(x1 - x0, y1 - y0) * 2))
                fine += [(x0 + (x1 - x0) * i / m, y0 + (y1 - y0) * i / m) for i in range(m + 1)]
            path = fine
        else:
            fine = []
            for (x0, y0), (x1, y1) in zip(path, path[1:]):
                m = max(1, int(math.hypot(x1 - x0, y1 - y0) * 2))
                fine += [(x0 + (x1 - x0) * i / m, y0 + (y1 - y0) * i / m) for i in range(m)]
            path = fine + [path[-1]]
        n = len(path)
        for i, (x, y) in enumerate(path):
            t = i / max(1, n - 1)
            w = width * (math.sin(math.pi * (0.08 + 0.92 * t)) * 0.85 + 0.15 if taper == 2 else (1 - 0.85 * t) if taper else 1)
            r = max(0.3, w / 2) * SS
            d.ellipse([x * SS - r, y * SS - r, x * SS + r, y * SS + r], fill=255)
        return np.asarray(im) > 127

    # --- painting ---------------------------------------------------------------------------------
    def part(self, what, colors, form=4.0, base=0.5, k=0.42, edge=0.16, cast=0.22, drop=(1.6, 2.4), clip=None, smooth=True, key=None):
        """Lays a shape down. form = how deep it curves (pixels), k = how hard the light models it,
        edge = a thin bevel, cast = the shadow it drops on what is already there."""
        m = what if isinstance(what, np.ndarray) else self.shape(what, smooth)
        if clip is not None:
            m = m & clip
        if self.window is not None:
            m = m & self.window
        if not m.any():
            self.mask = m
            return m
        if cast:
            sh = np.roll(np.roll(blur(m.astype(np.float32), 1.6), int(drop[0] * SS), 1), int(drop[1] * SS), 0)
            ok = self.fig if self.is_fig else np.ones_like(self.fig)
            self.val = np.where(ok, self.val - cast * sh, self.val)
        v = np.full(m.shape, base, np.float32)
        for r, amount in ((form, k), (1.1, edge)):
            if amount:
                h = blur(m.astype(np.float32), r)
                gy, gx = np.gradient(h, 1.0 / SS)
                slope = r * 2.6
                nx, ny = -gx * slope, -gy * slope
                v += amount * (nx * self.light[0] + ny * self.light[1]) / np.sqrt(1 + 0.55 * (nx * nx + ny * ny))
        self.mats.append([rgb(c) for c in colors])
        if key:
            self.keys[len(self.mats)] = key
        self.mat[m] = len(self.mats)
        self.val[m] = v[m]
        self.fig[m] = self.is_fig
        self.mask = m
        return m

    def tone(self, what, amount, soft=1.0, clip=True, smooth=True):
        """Lightens (+) or darkens (-) softly; within the last shape unless clip says otherwise."""
        m = what if isinstance(what, np.ndarray) else self.shape(what, smooth)
        a = m.astype(np.float32) if soft <= 0 else blur(m.astype(np.float32), soft)
        c = self.mask if clip is True else clip
        if c is None or c is False:
            self.val += a * amount
        else:
            self.val[c] += (a * amount)[c]

    def spot(self, cx, cy, rx, ry, amount, soft=None, clip=True, rot=0.0):
        self.tone(self.oval(cx, cy, rx, ry, rot), amount, soft if soft is not None else min(rx, ry) * 0.45, clip)

    def crease(self, pts, amount=-0.2, width=1.2, soft=0.5, clip=True, taper=2):
        self.tone(self.stroke(pts, width, taper), amount, soft, clip)

    def flow(self, a, b, n=8, amp=0.16, width=1.3, clip=True, soft=0.35):
        """Strands between two guide curves (same number of points): hair, fur, cloth."""
        for i in range(n):
            t = (i + 0.5 + self.rng.uniform(-0.3, 0.3)) / n
            pts = [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t) for p, q in zip(a, b)]
            up = amp if i % 2 else -amp
            self.crease(pts, up * self.rng.uniform(0.7, 1.3), width * self.rng.uniform(0.7, 1.3), soft, clip)

    def gradient(self, colors, top=0.6, bottom=0.2):
        """The backdrop: one ramp, falling off downwards."""
        self.mats.append([rgb(c) for c in colors])
        self.mat[:] = len(self.mats)
        self.val = top + (bottom - top) * self.yy / H

    def halo(self, cx, cy, r, amount, squash=1.0):
        """Light on the backdrop."""
        d = np.sqrt((self.xx - cx) ** 2 + ((self.yy - cy) / squash) ** 2) / r
        self.val += np.where(self.fig, 0, amount * np.clip(1 - d, 0, 1) ** 1.3)

    def vignette(self, amount=0.22):
        d = np.sqrt(((self.xx - W / 2) / (W / 2)) ** 2 + ((self.yy - H * 0.45) / (H * 0.6)) ** 2)
        self.val -= np.where(self.fig, 0, amount * np.clip(d - 0.45, 0, 1))

    def figure(self, rim=None):
        """From here on it is the sitter, not the backdrop. rim = the colour of the light behind them."""
        self.is_fig = True
        self.rim = rgb(rim) if rim else None

    # --- pixels -----------------------------------------------------------------------------------
    def px(self, x, y, color, a=1.0):
        self.after.append((int(round(x)), int(round(y)), rgb(color), a))

    def row(self, x, y, text, colors):
        """A row of pixels from a string: each letter a key of colors, '.' nothing."""
        for i, ch in enumerate(text):
            if ch != "." and ch in colors:
                self.px(x + i, y, colors[ch])

    def grid(self, x, y, rows, colors, flip=False):
        for j, r in enumerate(rows):
            self.row(x, y + j, r[::-1] if flip else r, colors)

    def dash(self, pts, color, a=1.0):
        """A one-pixel line through pts."""
        seen = set()
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = int(max(abs(x1 - x0), abs(y1 - y0), 1))
            for i in range(n + 1):
                p = (int(round(x0 + (x1 - x0) * i / n)), int(round(y0 + (y1 - y0) * i / n)))
                if p not in seen:
                    seen.add(p)
                    self.px(*p, color, a)

    # --- down to the grid ---------------------------------------------------------------------------
    def render(self, want_keys=False):
        n = SS * SS
        mat = self.mat.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, n)
        val = self.val.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, n)
        fig = self.fig.reshape(H, SS, W, SS).transpose(0, 2, 1, 3).reshape(H, W, n).mean(2) > 0.5
        best = np.zeros((H, W), np.int16)
        top = np.zeros((H, W), np.int16)
        for m in range(1, len(self.mats) + 1):
            count = (mat == m).sum(2)
            win = count > top
            best[win], top[win] = m, count[win]
        same = mat == best[:, :, None]
        v = np.where(same, val, 0).sum(2) / np.maximum(1, same.sum(2))
        # The backdrop's own paint is dithered, the way a 16-bit sky is.
        bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47
        sky = (best == 1) & ~fig
        v = v + np.where(sky, np.tile(bayer, (H // 4 + 1, W // 4 + 1))[:H, :W] / TONES, 0)
        tone = np.clip((v * TONES).astype(int), 0, TONES - 1)
        # Lone pixels join their neighbours: clusters, not noise.
        for _ in range(2):
            t = np.pad(tone, 1, mode="edge")
            b = np.pad(best, 1, mode="edge")
            around = [(t[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx], b[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx] == best)
                      for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            alone = np.ones_like(fig)
            total, count = np.zeros_like(tone), np.zeros_like(tone)
            for tt, ok in around:
                alone &= ~(ok & (tt == tone))
                total += np.where(ok, tt, 0)
                count += ok
            fix = alone & (count > 0) & ~sky
            tone = np.where(fix, np.round(total / np.maximum(1, count)).astype(int), tone)
        lut = np.zeros((len(self.mats) + 1, TONES, 3), np.float32)
        for i, r in enumerate(self.mats):
            for j in range(TONES):
                lut[i + 1, j] = r[min(len(r) - 1, round(j * (len(r) - 1) / (TONES - 1)))]
        out = lut[best, tone]
        # A dark line round the sitter, and the light behind them catching the right-hand edge.
        f = np.pad(fig, 2)
        c = f[2:-2, 2:-2]
        near = f[2:-2, 1:-3] | f[2:-2, 3:-1] | f[1:-3, 2:-2] | f[3:-1, 2:-2]
        line = ~c & near
        out[line] = np.array(INK) * 0.75 + out[line] * 0.25
        if self.rim:
            right = c & (~f[2:-2, 3:-1] | ~f[1:-3, 2:-2] & ~f[2:-2, 4:])
            out[right] = out[right] * 0.35 + np.array(self.rim) * 0.65
        for x, y, col, a in self.after:
            if 0 <= x < W and 0 <= y < H:
                out[y, x] = out[y, x] * (1 - a) + np.array(col) * a
                if want_keys:
                    best[y, x] = 0 if a >= 1 else best[y, x]
        img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGB")
        if want_keys:
            return img, best, tone, fig
        return img


# --- faces ------------------------------------------------------------------------------------------
class Face:
    """A head turned a little to one side (d = -1 looks left, 1 looks right), and where things on it go."""

    def __init__(self, p, sk, cx=42, top=17, chin=60, w=31, jaw=0.80, chinw=0.36, cheek=0.98, d=-1, neck=13, brow=0.99, key=None,
                 ear=True, form=6.5, neck_y=None):
        self.p, self.sk, self.d, self.key = p, sk, d, key
        self.cx, self.top, self.chin, self.w, self.h = cx, top, chin, w, chin - top
        h = self.h
        self.fx = cx + d * w * 0.10
        self.ey = top + h * 0.52
        self.ny = top + h * 0.72
        self.my = top + h * 0.835
        self.near = self.fx - d * w * 0.235
        self.far = self.fx + d * w * 0.215
        # Neck first.
        ny = neck_y or chin + 14
        nx = cx - d * 1.5
        p.part([(nx - neck / 2, chin - 12, 0), (nx + neck / 2, chin - 12, 0), (nx + neck / 2, chin + 4), (nx + neck / 2 + 4, ny, 0),
                (nx - neck / 2 - 4, ny, 0), (nx - neck / 2, chin + 4)], sk, form=4, base=0.42, key=key)
        p.spot(cx, chin + 1.5, w * 0.36, 6.5, -0.34, 1.6)
        if ear:
            ex = cx - d * w * 0.49
            p.part(p.oval(ex, self.ey + 2.5, 3.0, 5.0, 0.12 * d), sk, form=2, base=0.46, key=key)
            p.spot(ex - d * 0.3, self.ey + 2.8, 1.3, 2.8, -0.25, 0.5)
        s = lambda t, y: (cx + d * t * w * 0.5, top + y * h)
        self.outline = [s(0, 0), s(0.62, 0.055), s(0.95, 0.24), s(brow * 0.97, 0.42), s(0.90, 0.51), s(cheek * 0.97, 0.63),
                        s(jaw * 0.95, 0.80), s(chinw + 0.16, 0.955), s(0.12, 1.0), s(-chinw + 0.10, 0.965), s(-jaw, 0.79),
                        s(-cheek, 0.58), s(-1.0, 0.36), s(-0.88, 0.17), s(-0.55, 0.04)]
        self.mask = p.part(self.outline, sk, form=form, base=0.55, k=0.40, edge=0.10, key=key)
        # The planes of a face: sockets, cheekbones, the shade under the lip, the turned-away side.
        p.spot(self.near, self.ey - 0.5, w * 0.17, h * 0.062, -0.16, 1.1)
        p.spot(self.far, self.ey - 0.5, w * 0.14, h * 0.062, -0.17, 1.1)
        p.spot(self.near - d * 0.8, self.ey + h * 0.16, w * 0.13, h * 0.055, 0.08, 1.4)
        p.spot(self.far + d * 0.4, self.ey + h * 0.15, w * 0.09, h * 0.05, 0.08, 1.2)
        p.spot(self.fx + d * 0.4, self.my + h * 0.055, w * 0.10, h * 0.014, -0.14, 0.7)
        p.spot(cx + w * 0.47, self.ey + h * 0.16, w * 0.13, h * 0.36, -0.13, 2.2)
        self.sock = sk[1]

    def nose(self, length=1.0, width=1.0, tip=1.0, hook=0.0, turn=0.0, tint=None):
        """The bridge, a tip with its light, and nostrils. hook bends the bridge out, turn lifts the tip."""
        p, d, w, h = self.p, self.d, self.w, self.h
        x, y0, y1 = self.fx + d * w * 0.03, self.ey - 1, self.ey + (self.ny - self.ey) * length
        t = w * 0.085 * tip * width
        p.mask = self.mask
        # shadow side, then the ridge
        p.crease([(x + 1.6 * width, y0), (x + 2.2 * width + max(0, d) * hook, (y0 + y1) / 2), (x + t + 1.4, y1 - 0.5)], -0.18, 2.4 * width, 0.7, self.mask, False)
        p.crease([(x - 0.4, y0), (x - 0.4 + d * hook * 1.4, (y0 + y1) / 2), (x + d * 0.6, y1 - 1)], 0.15, 1.7 * width, 0.5, self.mask, False)
        sk = self.sk if tint is None else tint
        p.part(p.oval(x + d * 0.8, y1 - turn, t + 0.9, t * 0.92 + 0.5), sk, form=2.4, base=0.60, k=0.32, edge=0.04, cast=0.26, drop=(0.9, 1.5), clip=self.mask, key=self.key)
        p.spot(x + d * 0.8 - 0.8, y1 - turn - 0.9, 1.1, 0.8, 0.2, 0.3)
        self.nx, self.nose_y = x, y1
        dk = mix(self.sk[1], self.sk[0], 0.4)
        yy = y1 - turn + t * 0.75 + 0.3
        p.px(x + d * 0.8 - t * 0.62, yy, dk, 0.85)
        p.px(x + d * 0.8 + t * 0.62, yy, dk, 0.85)
        p.px(x + d * 0.8 + t * 0.62 + 1, yy, dk, 0.35)

    def eyes(self, iris="4a6a8a", open=3, look=0, lid=None, lash=False, white="f4efe4", bags=0, tilt=0, wide=0, shut=False, shadow=None, y=0):
        """open = rows of eye showing (1 narrow .. 4 startled); tilt > 0 = the outer corners drop (kind)."""
        p, d = self.p, self.d
        line = mix(self.sk[0], INK, 0.55)
        up = mix(self.sk[2], self.sk[1], 0.5) if shadow is None else shadow
        for cx, n, near in ((self.near, 7 + wide, True), (self.far, 6 + wide, False)):
            outer = -d if near else d
            x0 = int(round(cx - n / 2 + 0.01))
            y0 = int(round(self.ey + y)) - (open // 2)
            if shut:
                for i in range(n):
                    p.px(x0 + i, y0 + 1 + (1 if 0 < i < n - 1 else 0), line)
                continue
            for i in range(n):
                end = i in (0, n - 1)
                out = (i == n - 1) if outer > 0 else (i == 0)
                inn = end and not out
                dy = (tilt if out else 0) + (1 if inn and open > 1 else 0) + (1 if out and tilt == 0 and open > 2 else 0)
                p.px(x0 + i, y0 - 1 + dy, line)
                if not end:
                    p.px(x0 + i, y0 - 2, up, 0.75)
                    for j in range(open):
                        shade = mix(white, self.sk[2], 0.42 if j == 0 or i in (1, n - 2) else 0.06)
                        p.px(x0 + i, y0 + j, shade)
                    p.px(x0 + i, y0 + open, mix(self.sk[1], self.sk[2], 0.5), 0.6)
                elif out and lash:
                    p.px(x0 + i + outer, y0 - 2 + dy, line)
                    p.px(x0 + i, y0 + dy, line, 0.6)
            # iris: three wide, dark rim above, a light below, one glint
            ix = int(round(cx + look + d * 0.6)) - 1
            for i in range(3):
                for j in range(open):
                    if open >= 4 and j == open - 1 and i != 1:
                        continue
                    c = mix(iris, INK, 0.62 if j == 0 else 0.25 if i != 1 else 0.0)
                    if i == 1 and j == (1 if open > 1 else 0):
                        c = INK
                    elif j == open - 1 and open > 1:
                        c = mix(iris, "ffffff", 0.22)
                    p.px(ix + i, y0 + j, c)
            if open > 1:
                p.px(ix, y0, "ffffff")
            for b in range(bags):
                for i in range(1, n - 1):
                    p.px(x0 + i, y0 + open + 2 + b * 2, mix(self.sk[1], self.sk[2], 0.3), 0.55)

    def brows(self, color, thick=2, angle=0, lift=0, arch=1, gap=0, uneven=0):
        """angle > 0 = drawn down in the middle (cross), < 0 = raised in the middle (worried)."""
        p, d = self.p, self.d
        c0, c1 = rgb(color), mix(color, INK, 0.35)
        for cx, n, near in ((self.near, 9, True), (self.far, 7, False)):
            outer = -d if near else d
            y = self.ey - 5.5 - lift - (uneven if near else 0)
            for i in range(n):
                t = i / (n - 1)  # inner .. outer
                x = cx - outer * (n / 2 - 0.5 - gap) + outer * i
                yy = y + angle * (1 - t) * 1.0 - arch * math.sin(math.pi * min(1, t * 1.15)) * 1.0 + 0.6 * t + max(0, -angle) * t
                k = thick if t < 0.72 else max(1, thick - 1)
                for j in range(k):
                    p.px(x, yy + j, c0 if j == 0 and k > 1 else c1, 0.95 if t < 0.9 else 0.6)

    def mouth(self, kind="flat", lip=None, w=9, x=0, y=0, teeth="f6f0e2"):
        """flat, smile, smirk, grin, frown, purse, open, laugh, gap (a grin with one missing), worry."""
        p, d = self.p, self.d
        sk = self.sk
        cx, my = self.fx + d * 0.6 + x, int(round(self.my + y))
        dark = mix(sk[0], "3a0c18", 0.5)
        lip_c = lip or mix(sk[2], "a8443c", 0.34)
        low = mix(lip_c, sk[5], 0.35)
        x0 = int(round(cx - w / 2))
        def curve(i, amount):
            t = (i / (w - 1)) * 2 - 1
            return -amount * t * t
        if kind in ("flat", "purse", "frown", "smile", "smirk", "worry"):
            amount = {"flat": 0, "purse": 0.4, "frown": -1.7, "smile": 1.8, "smirk": 0, "worry": -1.0}[kind]
            for i in range(w):
                yy = curve(i, amount) + (1 if amount > 0 else 0)
                if kind == "smirk":
                    t = i / (w - 1)
                    side = t if d < 0 else 1 - t  # up on the near side
                    yy = -3.0 * max(0, side - 0.5) + 0.6
                p.px(x0 + i, my + yy, dark)
                if 0 < i < w - 1:
                    p.px(x0 + i, my + yy - 1, lip_c, 0.75 if lip else 0.35)
                if 1 < i < w - 2:
                    p.px(x0 + i, my + yy + 1, low, 0.95 if lip else 0.7)
                    if lip:
                        p.px(x0 + i, my + yy + 2, mix(lip_c, sk[2], 0.4), 0.7)
            if kind in ("smile", "smirk"):
                for e, on in ((-1, d > 0 or kind == "smile"), (w, d < 0 or kind == "smile")):
                    if on:
                        p.px(x0 + e, my + (-1 if kind == "smile" else -2), sk[1], 0.7)
        else:
            tall = {"grin": 2, "gap": 2, "open": 3, "laugh": 4}[kind]
            bend = {"grin": 1.6, "gap": 1.6, "open": 0.3, "laugh": 1.2}[kind]
            for i in range(w):
                t = abs(i / (w - 1) * 2 - 1)
                yy = int(round(curve(i, bend) + bend * 0.6)) + my - 1
                hh = max(1, int(round(tall * math.sqrt(max(0, 1 - t * t * 0.85)))))
                p.px(x0 + i, yy - 1, dark)
                for j in range(hh):
                    c = teeth if j < (2 if kind in ("grin", "gap", "laugh") else 1) else mix("7a2028", dark, 0.3)
                    if t > 0.75:
                        c = mix(c, dark, 0.45)
                    p.px(x0 + i, yy + j, c)
                p.px(x0 + i, yy + hh, dark if t < 0.95 else sk[1], 0.9)
                if 0.0 <= t < 0.6:
                    p.px(x0 + i, yy + hh + 1, low, 0.8)
            if kind == "gap":
                g = int(round(cx + 1))
                for j in range(2):
                    p.px(g, my + j - (0 if bend < 1 else 0), dark)
            for e in (-1, w):
                p.px(x0 + e, my - 2, sk[1], 0.6)

    def lines(self, age=1):
        """Laughter lines, then a forehead, then everything else."""
        p, d, w, h = self.p, self.d, self.w, self.h
        for sx in (-1, 1):
            nx = self.fx + sx * w * 0.15
            p.crease([(nx, self.ny - 1), (nx + sx * w * 0.075, self.ny + h * 0.055), (nx + sx * w * 0.075, self.my + 0.5)], -0.13 - 0.04 * age, 1.3, 0.45, self.mask)
        if age > 1:
            for i in range(age):
                y = self.ey - h * (0.21 + i * 0.05)
                p.crease([(self.fx - w * 0.26, y + 0.6), (self.fx, y), (self.fx + w * 0.24, y + 0.7)], -0.13, 1.0, 0.35, self.mask)
        if age > 2:
            for cx, s in ((self.near, -d), (self.far, d)):
                for i in range(2):
                    p.crease([(cx + s * w * 0.14, self.ey + 1 + i), (cx + s * w * 0.2, self.ey + (i * 2.4) - 0.6)], -0.14, 0.9, 0.3, self.mask)
                p.crease([(cx - w * 0.11, self.ey + h * 0.085), (cx + w * 0.10, self.ey + h * 0.09)], -0.12, 1.1, 0.4, self.mask)

    def blush(self, color="d8584a", a=0.28, r=2):
        for cx in (self.near - self.d * 1, self.far + self.d * 0.5):
            for j in range(-r + 1, r):
                for i in range(-r - 1, r + 2):
                    if abs(i) + abs(j) * 1.5 <= r + 1:
                        self.p.px(cx + i, self.ey + self.h * 0.16 + j, color, a)

    def freckles(self, color="a85a3a", n=9):
        for _ in range(n):
            cx = self.p.rng.choice((self.near, self.far, self.fx))
            self.p.px(cx + self.p.rng.uniform(-3.5, 3.5), self.ey + self.h * 0.13 + self.p.rng.uniform(-1.5, 2.0), color, 0.5)

    def at(self, t, y):
        """A point on the head: t -1..1 across (1 = the way it looks), y 0 crown .. 1 chin."""
        return (self.cx + self.d * t * self.w * 0.5, self.top + y * self.h)


# --- clothes ------------------------------------------------------------------------------------------
def torso(p, colors, cx=42, top=66, width=70, slope=9, form=9, base=0.48, key=None, neck=16, bottom=100):
    """Shoulders and chest, off the bottom of the picture."""
    l, r = cx - width / 2, cx + width / 2
    m = p.part([(cx - neck / 2, top - 4), (cx - width * 0.32, top + slope * 0.35), (l + 2, top + slope), (l - 2, top + slope + 14), (l - 3, bottom, 0),
                (r + 3, bottom, 0), (r + 2, top + slope + 14), (r - 2, top + slope), (cx + width * 0.32, top + slope * 0.35), (cx + neck / 2, top - 4)],
               colors, form=form, base=base, k=0.44, edge=0.12, key=key)
    return m


def panel(p, pts, colors, **kw):
    kw.setdefault("form", 3)
    kw.setdefault("cast", 0.18)
    return p.part([(x, y, 0) for x, y in (q[:2] for q in pts)], colors, **kw)


def glasses(p, f, kind="round", color="2a2430", r=4.5, tint=None, y=0.0, shine=True):
    """Frames over the eyes, one pixel thick, with an arm to the ear."""
    d = f.d
    for cx, rr in ((f.near, r), (f.far, r * 0.86)):
        cy = f.ey + y + 0.3
        pts = []
        if kind == "round":
            n = 40
            pts = [(cx + rr * math.cos(i / n * math.tau), cy + rr * math.sin(i / n * math.tau)) for i in range(n + 1)]
        elif kind == "square":
            pts = [(cx - rr, cy - rr * 0.8), (cx + rr, cy - rr * 0.8), (cx + rr, cy + rr * 0.8), (cx - rr, cy + rr * 0.8), (cx - rr, cy - rr * 0.8)]
        elif kind == "half":
            pts = [(cx - rr, cy), (cx + rr, cy), (cx + rr, cy + 1), (cx + rr - 1, cy + 2), (cx + rr - 2, cy + 3), (cx - rr + 2, cy + 3), (cx - rr + 1, cy + 2), (cx - rr, cy + 1), (cx - rr, cy)]
        elif kind == "aviator":
            pts = [(cx - rr, cy - rr * 0.7), (cx + rr, cy - rr * 0.7), (cx + rr * 0.8, cy + rr * 0.5), (cx, cy + rr * 0.9), (cx - rr * 0.8, cy + rr * 0.5), (cx - rr, cy - rr * 0.7)]
        if tint:
            for yy in range(int(cy - rr), int(cy + rr) + 1):
                xs = [q[0] for a, b in zip(pts, pts[1:]) for q in _cross(a, b, yy)]
                if len(xs) >= 2:
                    for xx in range(int(round(min(xs))), int(round(max(xs))) + 1):
                        t = (yy - cy + rr) / (2 * rr)
                        p.px(xx, yy, mix(tint[0], tint[1], min(1, max(0, t))), tint[2] if len(tint) > 2 else 1.0)
        p.dash(pts, color)
        if shine:
            p.px(cx - rr * 0.45, cy - rr * 0.4, "ffffff", 0.8)
            p.px(cx - rr * 0.45 + 1, cy - rr * 0.4 - 1, "ffffff", 0.5)
    top = f.ey + y - (r * 0.5 if kind in ("aviator", "square") else 0 if kind != "round" else 1)
    p.dash([(f.near + d * r, top), (f.far - d * r * 0.86, top)], color)
    p.dash([(f.near - d * r, top), (f.cx - d * f.w * 0.49, top - 0.5)], color)


def _cross(a, b, y):
    (x0, y0), (x1, y1) = a, b
    if (y0 <= y < y1) or (y1 <= y < y0):
        return [(x0 + (x1 - x0) * (y - y0) / (y1 - y0), y)]
    return []
