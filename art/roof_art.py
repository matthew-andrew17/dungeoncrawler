"""Roof textures for Roof (world/roof.gd): one seamless 32x32 tile per roof style, laid along each
roof face with the courses parallel to the eaves (u along the eave, v up the slope). Run alone or
from make_slice.py; writes game/assets/tiles/roof_<style>.png. Deterministic (seeded per style)."""
import os
import random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "tiles")
S = 32


def hexc(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def slate():
    """Staggered rows of blue-grey slates, each with its own tone, a dark lap line under every course
    and the odd patch of moss and a chipped corner."""
    rnd = random.Random(11)
    im = Image.new("RGBA", (S, S))
    px = im.load()
    base = [hexc("5a6272"), hexc("525a6a"), hexc("626a7a"), hexc("4a5262")]
    for row in range(4):
        y0 = row * 8
        off = 4 if row % 2 else 0
        for col in range(4):
            tone = rnd.choice(base)
            x0 = (col * 8 + off) % S
            for y in range(8):
                for x in range(8):
                    c = tone
                    if y == 7:
                        c = hexc("262a34")                                  # the lap shadow
                    elif x == 7:
                        c = shade(tone, 0.7)                                # the joint
                    elif y == 0:
                        c = shade(tone, 1.15)                               # the lit top edge
                    px[(x0 + x) % S, y0 + y] = c
            if rnd.random() < 0.3:                                           # moss
                mx, my = x0 + rnd.randint(1, 5), y0 + rnd.randint(2, 5)
                for d in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1)):
                    px[(mx + d[0]) % S, (my + d[1]) % S] = hexc("4a6a3a") if rnd.random() < 0.7 else hexc("6a8a4a")
            if rnd.random() < 0.2:                                           # a chipped corner
                px[(x0 + 6) % S, y0 + 5] = hexc("262a34")
                px[(x0 + 5) % S, y0 + 6] = hexc("262a34")
    return im


def thatch():
    """Bundled straw in overlapping courses: streaks running up the slope, a darker shadow line at the
    foot of each course and a few dark, weathered strands."""
    rnd = random.Random(23)
    im = Image.new("RGBA", (S, S))
    px = im.load()
    straws = [hexc("b89a5a"), hexc("a88a4a"), hexc("c8aa6a"), hexc("98804a")]
    for x in range(S):
        col = rnd.choice(straws)
        for y in range(S):
            course = y % 8
            c = col
            if rnd.random() < 0.15:
                c = rnd.choice(straws)
            if course >= 6:
                c = shade(c, 0.62 if course == 7 else 0.8)                  # the course's shadowed foot
            elif course == 0:
                c = shade(c, 1.12)
            px[x, y] = c
    for n in range(10):                                                     # weathered strands
        x, y = rnd.randrange(S), rnd.randrange(S)
        for k in range(rnd.randint(3, 6)):
            px[x, (y - k) % S] = hexc("6a5a3a")
    return im


def tin():
    """Corrugated tin: ridges running up the slope, lit on one side, with rust streaks and rivets."""
    rnd = random.Random(37)
    im = Image.new("RGBA", (S, S))
    px = im.load()
    for x in range(S):
        phase = x % 4
        c = [hexc("9aa0a0"), hexc("b8bebe"), hexc("8a9090"), hexc("6a7070")][phase]
        for y in range(S):
            px[x, y] = c
    for n in range(5):                                                      # rust runs down from the laps
        x = rnd.randrange(S)
        for y in range(rnd.randint(4, 14)):
            if rnd.random() < 0.85:
                px[x, y] = hexc("8a5a3a") if y % 3 else hexc("a06a3a")
    for x in range(1, S, 8):                                                # rivets on the lap line
        px[x, 30] = hexc("4a4a4a")
        px[x, 15] = hexc("4a4a4a")
    for x in range(S):
        px[x, 31] = hexc("4a5050")
    return im


def city():
    """Welsh slates in the rain: blue-black, small and even, with a wet edge here and there."""
    rnd = random.Random(5)
    im = Image.new("RGBA", (S, S))
    px = im.load()
    base = [hexc("565e76"), hexc("515970"), hexc("5c647d"), hexc("4b5269")]
    for row in range(8):
        for col in range(8):
            tone = rnd.choice(base)
            wet = rnd.random() < 0.12
            for y in range(4):
                for x in range(4):
                    c = hexc("363c50") if y == 3 else shade(tone, 0.84) if x == 3 else shade(tone, 1.35 if wet else 1.1) if y == 0 else tone
                    px[(col * 4 + (row % 2) * 2 + x) % S, row * 4 + y] = c
    return im


STYLES = {"city": city, "slate": slate, "thatch": thatch, "tin": tin}


def build(out_dir: str = OUT) -> list:
    os.makedirs(out_dir, exist_ok=True)
    paths = []
    for name, fn in STYLES.items():
        path = os.path.join(out_dir, "roof_%s.png" % name)
        fn().save(path)
        paths.append(path)
    return paths


if __name__ == "__main__":
    for p in build():
        print("wrote", p)
