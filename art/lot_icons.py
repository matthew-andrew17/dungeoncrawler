"""The Lot's little pictures (16x16): one emblem per vendor, so the same mark says "gear", "potions" or
"unlocks" over a building, on its signpost, on the map and in its menu, plus the icons for what the
vendors sell. Written by lot_art.build (via make_slice.py) as lot_icons.png + lot_icon_meta.gd, drawn by
ui/lot_icon.gd. Preview: python3 art/lot_icons.py out.png
"""
import os
import sys

from PIL import Image, ImageDraw

S = 16
INK = (10, 14, 24)
WHITE, PALE, GREY, DARK = (240, 246, 255), (176, 196, 214), (110, 128, 150), (58, 70, 92)
GOLD, GOLD_D = (255, 210, 77), (196, 132, 36)
RED, RED_D = (255, 90, 98), (164, 36, 58)
CYAN, CYAN_D = (122, 240, 255), (40, 136, 170)
PINK, PINK_D = (255, 134, 196), (182, 58, 126)
GREEN, GREEN_D = (118, 240, 150), (38, 142, 84)
PURPLE, PURPLE_D = (196, 156, 255), (112, 74, 188)
ORANGE, ORANGE_D = (255, 166, 84), (190, 92, 30)
WOOD, WOOD_D = (186, 124, 72), (118, 72, 42)
BLUE, BLUE_D = (108, 164, 255), (44, 84, 190)
VIOLET = (196, 104, 255)
SKIN = (236, 190, 152)


class Icon:
    def __init__(self):
        self.img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def r(self, x0, y0, x1, y1, c):
        self.d.rectangle((x0, y0, x1, y1), fill=c + (255,))

    def e(self, x0, y0, x1, y1, c):
        self.d.ellipse((x0, y0, x1, y1), fill=c + (255,))

    def p(self, pts, c):
        self.d.polygon(pts, fill=c + (255,))

    def l(self, pts, c, w=1):
        self.d.line(pts, fill=c + (255,), width=w)

    def rows(self, x, y, grid, colours):
        for j, row in enumerate(grid):
            for i, ch in enumerate(row):
                if ch in colours:
                    self.img.putpixel((x + i, y + j), colours[ch] + (255,))

    def outlined(self):
        out = self.img.copy()
        for y in range(S):
            for x in range(S):
                if self.img.getpixel((x, y))[3]:
                    continue
                if any(0 <= x + dx < S and 0 <= y + dy < S and self.img.getpixel((x + dx, y + dy))[3]
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out.putpixel((x, y), INK + (255,))
        return out


# --- vendors ---

def stage(i):  # a clapperboard
    i.r(1, 7, 14, 14, DARK)
    i.r(2, 8, 13, 13, GREY)
    i.r(3, 10, 9, 10, WHITE)
    i.r(3, 12, 11, 12, PALE)
    i.p([(1, 5), (13, 1), (14, 3), (2, 6)], GOLD)
    for x in (4, 8, 12):
        i.l([(x, 5 - (x - 1) // 4), (x - 1, 6 - (x - 1) // 4)], INK, 1)


def tour(i):  # an information point
    i.e(1, 1, 14, 14, CYAN_D)
    i.e(2, 2, 13, 13, CYAN)
    i.r(7, 4, 8, 5, INK)
    i.r(7, 7, 8, 11, INK)
    i.r(6, 7, 6, 7, INK)
    i.r(6, 11, 9, 11, INK)


def unlocks(i):  # an open padlock
    i.l([(4, 7), (4, 4), (5, 2), (9, 2), (10, 4)], PALE, 2)
    i.r(3, 7, 12, 14, GOLD)
    i.r(3, 13, 12, 14, GOLD_D)
    i.r(7, 9, 8, 10, INK)
    i.r(7, 11, 7, 12, INK)


def fame(i):  # a trophy
    i.r(4, 1, 11, 6, GOLD)
    i.r(5, 7, 10, 8, GOLD)
    i.r(4, 1, 5, 6, WHITE)
    i.r(1, 2, 2, 5, GOLD_D)
    i.r(13, 2, 14, 5, GOLD_D)
    i.r(2, 2, 3, 2, GOLD_D)
    i.r(12, 2, 13, 2, GOLD_D)
    i.r(7, 9, 8, 11, GOLD_D)
    i.r(4, 12, 11, 14, PURPLE_D)
    i.r(4, 12, 11, 12, PURPLE)


def merch(i):  # a T-shirt with a star
    i.p([(4, 2), (6, 2), (9, 2), (11, 2), (15, 6), (12, 8), (12, 14), (3, 14), (3, 8), (0, 6)], PINK)
    i.r(3, 13, 12, 14, PINK_D)
    i.r(6, 2, 9, 3, PINK_D)
    i.rows(5, 6, ("..#..", "#####", ".###.", ".#.#."), {"#": WHITE})


def craft(i):  # a red and a blue potion
    potion_at(i, 5, RED, RED_D, 3)
    potion_at(i, 11, BLUE, BLUE_D, 5)


def potion_at(i, cx, c, dark, top):
    i.r(cx - 1, top - 1, cx + 1, top, WOOD)
    i.r(cx - 1, top + 1, cx + 1, top + 3, PALE)
    i.e(cx - 4, top + 3, cx + 3, 14, dark)
    i.e(cx - 3, top + 4, cx + 2, 13, c)
    i.r(cx - 2, top + 5, cx - 2, top + 6, WHITE)


def tavern(i):  # a foaming mug
    i.r(3, 5, 10, 14, ORANGE)
    i.r(3, 13, 10, 14, ORANGE_D)
    i.r(5, 7, 5, 12, GOLD)
    i.r(8, 7, 8, 12, ORANGE_D)
    i.r(11, 6, 13, 7, PALE)
    i.r(13, 7, 14, 11, PALE)
    i.r(11, 11, 13, 12, PALE)
    i.r(2, 3, 11, 5, WHITE)
    i.r(3, 1, 6, 3, WHITE)
    i.r(8, 2, 10, 3, WHITE)
    i.r(3, 6, 4, 7, WHITE)


def props(i):  # a theatre mask
    i.r(2, 2, 13, 8, PURPLE)
    i.r(3, 9, 12, 11, PURPLE)
    i.r(5, 12, 10, 13, PURPLE_D)
    i.r(12, 2, 13, 8, PURPLE_D)
    i.r(4, 5, 6, 6, INK)
    i.r(9, 5, 11, 6, INK)
    i.r(5, 9, 10, 9, INK)
    i.r(4, 8, 4, 8, INK)
    i.r(11, 8, 11, 8, INK)


def network(i):  # a sealed door with two key slots
    i.r(2, 1, 13, 14, DARK)
    i.r(3, 2, 12, 14, RED_D)
    i.r(7, 2, 8, 14, DARK)
    i.r(4, 4, 5, 9, RED)
    i.r(10, 4, 11, 9, RED)
    i.r(5, 11, 6, 12, GOLD)
    i.r(9, 11, 10, 12, GOLD)


def vat(i):  # a glass tube with someone in it
    i.r(3, 1, 12, 2, GREY)
    i.r(3, 13, 12, 14, GREY)
    i.r(4, 3, 11, 12, GREEN_D)
    i.r(5, 3, 5, 12, GREEN)
    i.e(6, 4, 9, 7, GREEN)
    i.r(6, 8, 9, 11, GREEN)
    i.r(10, 5, 10, 5, WHITE)


def build(i):  # a hard hat
    i.p([(3, 10), (3, 7), (5, 4), (10, 4), (12, 7), (12, 10)], GOLD)
    i.r(7, 3, 8, 9, WHITE)
    i.r(1, 10, 14, 12, GOLD_D)
    i.r(1, 10, 14, 10, GOLD)


def staff(i):  # a person and a plus: hire someone
    i.e(3, 1, 8, 6, SKIN)
    i.r(3, 1, 8, 2, WOOD_D)
    i.p([(1, 14), (1, 10), (3, 8), (8, 8), (10, 10), (10, 14)], ORANGE)
    i.r(11, 5, 12, 10, GREEN)
    i.r(9, 7, 14, 8, GREEN)


# --- what they sell and say ---

def potion(i):
    potion_at(i, 8, RED, RED_D, 2)


def mana_potion(i):
    potion_at(i, 8, BLUE, BLUE_D, 2)


def bottle(i, size, c, dark):
    """A belt potion (systems/loot/potions.gd). The shape says how big it is: vial, flask, round flask, gilt jug."""
    if size == 1:
        i.r(7, 5, 8, 6, WOOD)
        i.r(7, 7, 8, 8, PALE)
        i.r(5, 9, 10, 14, dark)
        i.r(5, 9, 9, 13, c)
        i.r(6, 10, 6, 11, WHITE)
    elif size == 2:
        i.r(7, 2, 8, 3, WOOD)
        i.r(7, 4, 8, 6, PALE)
        i.p([(7, 7), (8, 7), (12, 13), (11, 14), (4, 14), (3, 13)], dark)
        i.p([(7, 8), (8, 8), (10, 12), (9, 13), (5, 13), (4, 12)], c)
        i.r(6, 10, 6, 11, WHITE)
    elif size == 3:
        i.r(6, 1, 9, 2, WOOD)
        i.r(6, 3, 9, 4, PALE)
        i.e(2, 4, 13, 14, dark)
        i.e(2, 4, 12, 13, c)
        i.r(4, 7, 4, 9, WHITE)
        i.r(5, 6, 5, 6, WHITE)
    else:
        i.r(5, 0, 10, 1, GOLD)
        i.r(6, 2, 9, 3, PALE)
        i.r(1, 5, 14, 12, GOLD_D)
        i.e(2, 3, 13, 14, dark)
        i.e(2, 3, 12, 13, c)
        i.r(5, 4, 10, 4, GOLD)
        i.r(7, 7, 8, 11, WHITE)
        i.r(5, 9, 10, 9, WHITE)


def _bottle(size, c, dark):
    return lambda i: bottle(i, size, c, dark)


def rejuv(i, full):  # a heart-shaped flask; the full one is gilt
    i.r(7, 1, 8, 2, GOLD if full else WOOD)
    i.r(7, 3, 8, 4, PALE)
    i.e(2, 4, 8, 10, PURPLE_D)
    i.e(7, 4, 13, 10, PURPLE_D)
    i.p([(2, 8), (13, 8), (8, 14), (7, 14)], PURPLE_D)
    i.e(3, 5, 7, 9, VIOLET)
    i.e(8, 5, 12, 9, VIOLET)
    i.p([(3, 8), (12, 8), (8, 12), (7, 12)], VIOLET)
    i.r(4, 6, 4, 7, WHITE)
    if full:
        i.r(1, 3, 1, 5, GOLD)
        i.r(0, 4, 2, 4, GOLD)
        i.r(14, 10, 14, 12, GOLD)
        i.r(13, 11, 15, 11, GOLD)
        i.r(6, 8, 9, 8, GOLD)


def arrows(i):  # flaming arrows
    for x, y in ((0, 3), (3, 0)):
        i.l([(1 + x, 11 + y), (9 + x, 3 + y)], WOOD, 1)
    i.p([(8, 6), (13, 1), (14, 7), (10, 9)], RED)
    i.p([(10, 6), (13, 3), (13, 7)], GOLD)
    i.r(1, 13, 3, 14, PALE)


def dish(i):  # a covered plate
    i.p([(2, 10), (3, 6), (6, 4), (9, 4), (12, 6), (13, 10)], PALE)
    i.r(4, 6, 5, 8, WHITE)
    i.r(7, 2, 8, 3, GOLD)
    i.r(1, 11, 14, 12, GREY)
    i.r(3, 13, 12, 13, DARK)


def drink(i):  # a glass of the house red
    i.p([(3, 2), (12, 2), (11, 6), (9, 8), (6, 8), (4, 6)], PALE)
    i.p([(4, 4), (11, 4), (10, 6), (9, 7), (6, 7), (5, 6)], RED)
    i.r(7, 9, 8, 12, PALE)
    i.r(4, 13, 11, 14, PALE)


def coffee(i):
    i.r(2, 6, 10, 13, WHITE)
    i.r(2, 12, 10, 13, PALE)
    i.r(3, 6, 9, 7, WOOD_D)
    i.r(11, 7, 13, 8, PALE)
    i.r(12, 8, 13, 11, PALE)
    i.r(11, 10, 12, 11, PALE)
    i.l([(4, 4), (5, 3), (4, 1)], GREY)
    i.l([(8, 4), (9, 3), (8, 1)], GREY)


def perk(i):  # a signed contract
    i.r(2, 1, 11, 14, WHITE)
    i.r(4, 3, 9, 3, GREY)
    i.r(4, 5, 9, 5, GREY)
    i.r(4, 7, 7, 7, GREY)
    i.l([(4, 11), (6, 10), (7, 11), (9, 10)], BLUE)
    i.e(8, 8, 14, 14, RED)
    i.r(10, 10, 12, 12, GOLD)


def show(i):  # a television
    i.l([(5, 1), (7, 4)], PALE)
    i.l([(11, 1), (9, 4)], PALE)
    i.r(1, 4, 14, 13, DARK)
    i.r(2, 5, 10, 12, CYAN)
    i.p([(5, 6), (5, 11), (9, 8)], WHITE)
    i.r(12, 6, 13, 7, GOLD)
    i.r(12, 9, 13, 10, RED)
    i.r(3, 14, 4, 14, GREY)
    i.r(11, 14, 12, 14, GREY)


def species(i):  # a goblin's head
    i.p([(0, 4), (4, 6), (4, 9)], GREEN_D)
    i.p([(15, 4), (11, 6), (11, 9)], GREEN_D)
    i.e(3, 2, 12, 13, GREEN)
    i.r(5, 6, 6, 7, INK)
    i.r(9, 6, 10, 7, INK)
    i.r(6, 10, 9, 10, INK)
    i.r(6, 11, 6, 11, WHITE)


def body(i):  # a figure
    i.e(5, 1, 10, 6, SKIN)
    i.r(4, 7, 11, 11, CYAN)
    i.r(2, 7, 3, 11, SKIN)
    i.r(12, 7, 13, 11, SKIN)
    i.r(5, 12, 7, 14, DARK)
    i.r(8, 12, 10, 14, BLUE_D)


def season(i):  # a calendar page
    i.r(2, 3, 13, 14, WHITE)
    i.r(2, 3, 13, 6, RED)
    i.r(4, 1, 5, 4, GREY)
    i.r(10, 1, 11, 4, GREY)
    for x in (4, 7, 10):
        i.r(x, 8, x + 1, 9, GREY)
        i.r(x, 11, x + 1, 12, GREY)
    i.r(10, 11, 11, 12, RED)


def rerun(i):  # a loop arrow
    i.d.arc((2, 2, 13, 13), 30, 330, fill=ORANGE + (255,), width=2)
    i.p([(10, 7), (15, 7), (13, 2)], ORANGE)


def play(i):  # on air
    i.e(1, 1, 14, 14, RED_D)
    i.e(2, 2, 13, 13, RED)
    i.p([(6, 4), (6, 11), (12, 7)], WHITE)


def kit(i):  # a packed holdall
    i.l([(5, 5), (5, 2), (10, 2), (10, 5)], WOOD_D, 1)
    i.r(1, 5, 14, 13, WOOD)
    i.r(1, 12, 14, 13, WOOD_D)
    i.r(1, 8, 14, 8, WOOD_D)
    i.r(6, 7, 9, 10, GOLD)
    i.r(2, 6, 4, 6, SKIN)


def talk(i):  # a speech bubble
    i.r(1, 2, 14, 10, WHITE)
    i.p([(3, 10), (8, 10), (3, 14)], WHITE)
    i.r(4, 5, 5, 6, DARK)
    i.r(7, 5, 8, 6, DARK)
    i.r(10, 5, 11, 6, DARK)


def key(i):
    i.e(1, 4, 8, 11, GOLD)
    i.r(4, 7, 5, 8, INK)
    i.r(8, 7, 14, 8, GOLD)
    i.r(11, 9, 12, 10, GOLD_D)
    i.r(14, 9, 14, 11, GOLD_D)


def residuals(i):  # a coin with an R
    i.e(1, 1, 14, 14, GOLD_D)
    i.e(2, 1, 13, 12, GOLD)
    i.rows(6, 3, ("###.", "#..#", "###.", "#.#.", "#..#", "#..#"), {"#": INK})


def rules(i):  # a notebook
    i.r(3, 1, 13, 14, CYAN_D)
    i.r(4, 2, 13, 13, CYAN)
    i.r(3, 1, 4, 14, DARK)
    i.r(6, 4, 11, 4, INK)
    i.r(6, 7, 11, 7, INK)
    i.r(6, 10, 9, 10, INK)


def lock(i):
    i.l([(4, 7), (4, 4), (5, 2), (10, 2), (11, 4), (11, 7)], GREY, 2)
    i.r(3, 7, 12, 14, GREY)
    i.r(3, 13, 12, 14, DARK)
    i.r(7, 9, 8, 12, INK)


def retiree(i):  # a rosette with a star
    i.p([(4, 8), (3, 15), (6, 13), (8, 15), (8, 8)], RED_D)
    i.p([(11, 8), (12, 15), (9, 13), (7, 15), (7, 8)], RED)
    i.e(2, 0, 13, 11, GOLD)
    i.rows(5, 3, ("..#..", "#####", ".###.", ".#.#."), {"#": WHITE})


ICONS = {f.__name__: f for f in (
    stage, tour, unlocks, fame, merch, craft, tavern, props, network, vat, build, staff,
    potion, mana_potion, arrows, dish, drink, coffee, perk, show, species, body, season, rerun, play, kit,
    talk, key, residuals, rules, lock, retiree)}
# The belt's bottles, by Potions id.
for _n in range(1, 5):
    ICONS["heal_%d" % _n] = _bottle(_n, RED, RED_D)
    ICONS["mana_%d" % _n] = _bottle(_n, BLUE, BLUE_D)
ICONS["rejuv_1"] = lambda i: rejuv(i, False)
ICONS["rejuv_2"] = lambda i: rejuv(i, True)


def sheet():
    out = Image.new("RGBA", (S * len(ICONS), S), (0, 0, 0, 0))
    for n, make in enumerate(ICONS.values()):
        icon = Icon()
        make(icon)
        out.alpha_composite(icon.outlined(), (n * S, 0))
    return out


def write(sprites_dir):
    sheet().save(os.path.join(sprites_dir, "lot_icons.png"))
    lines = ["class_name LotIconMeta",
             "## GENERATED by art/lot_icons.py (via art/make_slice.py): do not edit by hand. The Lot's vendor emblems",
             "## and goods, 16x16 each, in sheet order.",
             "",
             'const PATH := "res://assets/sprites/lot_icons.png"',
             "const SIZE := %d" % S,
             "const ORDER: Array[StringName] = [%s]" % ", ".join('&"%s"' % k for k in ICONS),
             ""]
    with open(os.path.join(sprites_dir, "lot_icon_meta.gd"), "w", newline="\n") as f:
        f.write("\n".join(lines))


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    write(os.path.join(here, "..", "game", "assets", "sprites"))
    if len(sys.argv) > 1:
        art, k, cols = sheet(), 6, 8
        n = len(ICONS)
        board = Image.new("RGBA", (cols * (S + 4) * k, ((n + cols - 1) // cols) * (S + 4) * k), (20, 30, 44, 255))
        for j in range(n):
            icon = art.crop((j * S, 0, j * S + S, S)).resize((S * k, S * k), Image.NEAREST)
            board.alpha_composite(icon, ((j % cols) * (S + 4) * k + 2 * k, (j // cols) * (S + 4) * k + 2 * k))
        board.save(sys.argv[1])
