"""Set dressing: the furniture and landmarks that make a room read as what it is called (a dining table in
the Dining Hall, a range in the Great Kitchen, gravestones by the Ruined Chapel).

One 48x64 frame each on the prop sheet (biome_art.PROPS), feet at the anchor, front facing down-left.
Pieces named `*_table`, `d_conveyor` and `k_block` fill their whole tile so a run of them joins up, whichever
way the room was turned. Rooms use them through RoomPrefab.dressing, BiomeDefinition.themes and
CampaignMap.dressing. Run through make_slice.py; `python3 art/dressing_art.py out.png` draws a contact sheet.
"""
import sys

from PIL import Image

from biome_art import AG, AR, CU, CW, FLAME, FURN, GR, KI, LD, LO, MA, OS, SR, STAFF, WW, Prop, disc, hx

SW = hx({"pipe": "7a5a3a", "pipe_hi": "a07a50", "pipe_lo": "543c26", "valve": "c23f2f", "rust": "9a4e2a",
         "slime": "6fae3a", "slime_hi": "a8d860", "drum": "4a6a5a", "drum_hi": "64887a", "drum_lo": "32483e",
         "cap": "b0503a", "cap_hi": "d87a58", "spot": "f0dcb8", "stem": "d8c8a0", "stem_lo": "a89870",
         "metal": "8a9098", "metal_hi": "b0b6be", "metal_lo": "5a6068"})
LAB = hx({"steel": "8a94a0", "steel_hi": "b4bec8", "steel_lo": "5a6470", "dark": "2a3038", "glass": "2f8a8a",
          "glass_hi": "8af0e0", "glass_lo": "1c5a60", "glow": "c8fff4", "body": "1a4448", "amber": "ffb43a",
          "red": "ff5a4f", "green": "63f08a", "copper": "c0703a", "copper_hi": "f0a870", "copper_lo": "7a4020"})
CANVAS = hx({"hi": "c8b48a", "mid": "a8946a", "lo": "80704e", "dark": "2a2218", "red": "a03a2e", "pole": "5e4a36",
             "ember": "ff7a2a", "ash": "4a4440", "sign": "a8865a", "sign_lo": "7a5e3c", "linen": "e6dcc6",
             "linen_lo": "bfb49c"})


def legs(s, sx, sy, h, c):
    for ix, iy in ((-sx, -sy), (sx, -sy), (-sx, sy), (sx, sy)):
        s.box(0.8, 0.8, h, c, c, c, ox=ix, oy=iy)


def bottle(s, x, y, h, c, hi):
    s.rect(x, y - h, x + 1, y, c)
    s.dot(x, y - h, hi)


# --- Hollowmere Manor ---------------------------------------------------------------------------

def m_table():
    """A length of the dining table: white cloth, a gold runner, a plate and a candle stub."""
    s = Prop()
    legs(s, 6.5, 6.5, 8, MA["wood_dk"])
    p = s.box(8, 8, 4, MA["sheet"], MA["sheet_lo"], MA["ivory_lo"], z0=7)
    s.poly([p(-8, -1.5, 4), p(8, -1.5, 4), p(8, 1.5, 4), p(-8, 1.5, 4)], MA["burg"])
    for ix, iy in ((-4, 5), (4, -5)):
        x, y = p(ix, iy, 4)
        s.ell(x - 3, y - 1.5, x + 3, y + 1.5, MA["gold"])
        s.ell(x - 2, y - 1, x + 2, y + 1, MA["ivory"])
    x, y = p(0, 0, 4)
    s.rect(round(x), round(y) - 5, round(x) + 1, round(y), FLAME["wax"])
    s.rect(round(x) - 1, round(y), round(x) + 2, round(y), MA["gold_lo"])
    return s.done()


def _shelves(w, d, h, c_hi, c, c_lo, rows, spines, salt=0):
    """A bookcase: a carcass with shelves of coloured spines on its front (left) face."""
    s = Prop()
    p = s.box(w, d, h, c_hi, c, c_lo, oy=-3)
    gap = (h - 3) / rows
    for r in range(rows):
        z0 = 2 + r * gap
        s.poly([p(-w + 1, d, z0), p(w - 1, d, z0), p(w - 1, d, z0 + gap - 1.5), p(-w + 1, d, z0 + gap - 1.5)], c_lo)
        n = int(w * 2 - 2)
        for i in range(n):
            pick = (i * 7 + r * 5 + salt) % (len(spines) + 1)
            if pick == len(spines):
                continue
            ix = -w + 1.5 + i
            tall = gap - 2.5 - ((i * 3 + r) % 3) * 0.7
            s.line([p(ix, d, z0), p(ix, d, z0 + tall)], spines[pick])
    return s, p


def m_bookcase():
    s, p = _shelves(8, 3, 34, MA["panel_hi"], MA["wood"], MA["wood_lo"], 4,
                    [MA["burg_hi"], MA["navy"], MA["gold_lo"], MA["wood_hi"], MA["ivory_lo"]])
    s.line([p(-8, 3, 34), p(8, 3, 34)], MA["gold"])
    return s.done()


def m_armchair():
    s = Prop()
    s.box(5.5, 1.5, 15, MA["burg_hi"], MA["burg"], MA["burg_lo"], oy=-4)
    s.box(1.5, 4.5, 9, MA["burg_hi"], MA["burg"], MA["burg_lo"], ox=-5)
    s.box(4, 4, 6, MA["burg_hi"], MA["burg_lo"], MA["burg_lo"], oy=0.5)
    p = s.box(1.5, 4.5, 9, MA["burg_hi"], MA["burg"], MA["burg_lo"], ox=5)
    s.line([p(-1.5, 4.5, 9), p(1.5, 4.5, 9)], MA["gold"])
    return s.done()


def m_armchair_back():
    """The armchair from behind: whoever sits in it has their back to us."""
    s = Prop()
    s.box(1.5, 4.5, 9, MA["burg_hi"], MA["burg"], MA["burg_lo"], ox=-5)
    s.box(4, 4, 6, MA["burg_hi"], MA["burg_lo"], MA["burg_lo"], oy=-0.5)
    s.box(1.5, 4.5, 9, MA["burg_hi"], MA["burg"], MA["burg_lo"], ox=5)
    p = s.box(5.5, 1.5, 15, MA["burg_hi"], MA["burg"], MA["burg_lo"], oy=4)
    s.line([p(-5.5, 1.5, 15), p(5.5, 1.5, 15)], MA["gold"])
    s.line([p(-5.5, 1.5, 2), p(5.5, 1.5, 2)], MA["wood_lo"])
    return s.done()


def _dining_chair(back_oy):
    """A gilt-topped dining chair; back_oy says which side its back is on."""
    s = Prop()

    def back():
        p = s.box(4, 0.8, 18, MA["gold"], MA["wood_hi"], MA["wood_lo"], oy=back_oy)
        s.poly([p(-2.5, 0.8, 10), p(2.5, 0.8, 10), p(2.5, 0.8, 16), p(-2.5, 0.8, 16)], MA["burg"])
    if back_oy < 0:
        back()
    for ox, oy in ((-3, -3), (3, -3), (-3, 3), (3, 3)):
        s.box(0.7, 0.7, 6, MA["wood"], MA["wood"], MA["wood_lo"], ox=ox, oy=oy)
    s.box(4, 4, 2.5, MA["burg_hi"], MA["wood"], MA["wood_lo"], z0=6)
    if back_oy > 0:
        back()
    return s.done()


def m_chair():
    return _dining_chair(-3.5)


def m_chair_back():
    return _dining_chair(3.5)


def m_piano():
    """An upright piano, lid up, two keys missing."""
    s = Prop()
    s.box(8, 3, 21, MA["wood_hi"], MA["wood_dk"], MA["gap"], oy=-4)
    p = s.box(8, 3, 11, MA["wood_hi"], MA["wood_dk"], MA["gap"], oy=1)
    s.poly([p(-7, 0, 11), p(7, 0, 11), p(7, 3, 11), p(-7, 3, 11)], MA["ivory"])
    for i in range(-6, 7, 2):
        if i not in (2,):
            s.line([p(i, 0, 11), p(i, 1.6, 11)], MA["gap"])
    q = s.box(3, 0.5, 5, MA["ivory"], MA["ivory"], MA["ivory_lo"], z0=12, oy=-1)
    s.line([q(-2, 0.5, 3), q(2, 0.5, 3)], MA["gap"])
    return s.done()


def m_sideboard():
    """A sideboard with a mantel clock and a decanter."""
    s = Prop()
    p = s.box(8, 3.5, 12, MA["panel_hi"], MA["wood"], MA["wood_lo"], oy=-3)
    for a in (-4, 4):
        s.poly([p(a - 3, 3.5, 2), p(a + 3, 3.5, 2), p(a + 3, 3.5, 10), p(a - 3, 3.5, 10)], MA["panel_lo"])
        x, y = p(a + 1.5, 3.5, 6)
        s.dot(round(x), round(y), MA["gold_hi"])
    c = s.box(2.5, 1.5, 9, MA["gold"], MA["wood_hi"], MA["wood_dk"], z0=12, oy=-3)
    x, y = c(0, 1.5, 5)
    s.ell(x - 2, y - 2, x + 2, y + 2, MA["ivory"])
    s.dot(round(x), round(y), MA["gap"])
    x, y = p(5.5, 0, 12)
    bottle(s, round(x), round(y), 5, MA["glass_hi"], MA["ivory"])
    return s.done()


def m_horse():
    """The nursery's rocking horse. It has been facing the door."""
    s = Prop()
    s.line([(12, 55), (18, 58), (30, 58), (36, 55)], MA["burg_hi"], 2)
    for x in (17, 21, 28, 32):
        s.line([(x, 47), (x - 1 if x < 24 else x + 1, 57)], MA["ivory_lo"], 2)
    s.ell(15, 40, 34, 50, MA["ivory"])
    s.poly([(16, 45), (12, 33), (17, 31), (22, 42)], MA["ivory"])
    s.poly([(17, 31), (8, 35), (9, 38), (16, 37)], MA["ivory"])
    s.dot(12, 34, MA["gap"])
    s.line([(18, 30), (22, 41)], MA["gold_lo"], 2)
    s.poly([(22, 40), (29, 40), (28, 45), (23, 45)], MA["burg"])
    s.line([(34, 43), (38, 50)], MA["gold_lo"], 2)
    return s.done()


# --- The Kitchens -------------------------------------------------------------------------------

def k_range():
    """The cold cast-iron range, unlit since 1806, a copper pot still on it."""
    s = Prop()
    p = s.box(8, 5.5, 13, KI["iron_hi"], KI["iron"], KI["tile_b"], oy=-1)
    for a in (-4, 4):
        s.poly([p(a - 3, 5.5, 2), p(a + 3, 5.5, 2), p(a + 3, 5.5, 9), p(a - 3, 5.5, 9)], KI["iron_hi"])
        s.poly([p(a - 2, 5.5, 3), p(a + 2, 5.5, 3), p(a + 2, 5.5, 8), p(a - 2, 5.5, 8)], KI["tile_b"])
    s.line([p(-7, 5.5, 11), p(7, 5.5, 11)], KI["copper_hi"])
    x, y = p(3, -1, 13)
    s.rect(x - 4, y - 7, x + 4, y - 1, KI["copper"])
    s.ell(x - 4, y - 3, x + 4, y + 1, KI["copper_lo"])
    s.ell(x - 4, y - 9, x + 4, y - 5, KI["copper_hi"])
    s.ell(x - 3, y - 8, x + 3, y - 6, KI["iron"])
    s.box(2, 2, 18, KI["iron_hi"], KI["iron"], KI["tile_b"], z0=13, ox=-5, oy=-4)
    return s.done()


def k_block():
    """A length of the great prep table: scrubbed boards, a loaf, a cleaver left standing in it."""
    s = Prop()
    legs(s, 6.5, 6.5, 9, KI["wood_lo"])
    p = s.box(8, 8, 3, KI["crumb"], KI["wood"], KI["wood_lo"], z0=8)
    for a in (-4, 0, 4):
        s.line([p(-8, a, 3), p(8, a, 3)], KI["wood"])
    x, y = p(-3, 3, 3)
    s.ell(x - 4, y - 4, x + 3, y + 1, KI["copper"])
    s.line([(x - 2, y - 3), (x + 1, y - 2)], KI["crumb"])
    x, y = p(3, -2, 3)
    s.poly([(x - 1, y), (x + 5, y - 2), (x + 5, y - 7), (x - 1, y - 5)], KI["glaze"])
    s.line([(x + 5, y - 6), (x + 9, y - 8)], KI["wood_lo"], 2)
    return s.done()


def k_shelf():
    s = Prop()
    p = s.box(8, 3, 32, KI["wood"], KI["wood_lo"], KI["tile_b"], oy=-4)
    for r in range(3):
        z = 3 + r * 10
        s.poly([p(-7, 3, z), p(7, 3, z), p(7, 3, z + 8), p(-7, 3, z + 8)], KI["tile_b"])
        for i, a in enumerate((-5, -1.5, 2, 5)):
            c = (KI["glaze"], KI["blue"], KI["copper"], KI["crumb"], KI["suds"])[(i * 2 + r) % 5]
            h = 5 if (i + r) % 2 else 3.5
            s.poly([p(a - 1.4, 3, z), p(a + 1.4, 3, z), p(a + 1.4, 3, z + h), p(a - 1.4, 3, z + h)], c)
            s.line([p(a - 1.4, 3, z + h), p(a + 1.4, 3, z + h)], KI["wash_lo"])
        s.line([p(-8, 3, z - 0.5), p(8, 3, z - 0.5)], KI["wood"])
    return s.done()


def _barrel(s, x, y, w, h, top, mid, lo, band, inside=None):
    s.rect(x - w, y - h, x + w, y, mid)
    s.rect(x + w // 2, y - h, x + w, y, lo)
    s.ell(x - w, y - 3, x + w, y + 3, mid)
    s.ell(x - w - 1, y - h * 0.65, x + w + 1, y - h * 0.3, mid)
    for z in (0.2, 0.75):
        s.line([(x - w - 0.5, y - h * z), (x, y - h * z + 2), (x + w + 0.5, y - h * z)], band)
    s.ell(x - w, y - h - 3, x + w, y - h + 3, top)
    if inside:
        s.ell(x - w + 2, y - h - 2, x + w - 2, y - h + 2, inside)


def k_barrel():
    s = Prop()
    _barrel(s, 24, 55, 8, 17, KI["crumb"], KI["wood"], KI["wood_lo"], KI["iron_hi"])
    return s.done()


def k_tub():
    """A copper wash tub, still full."""
    s = Prop()
    _barrel(s, 24, 55, 11, 10, KI["copper_hi"], KI["copper"], KI["copper_lo"], KI["copper_hi"], KI["water"])
    for x, y in ((19, 45), (25, 44), (29, 46), (22, 46)):
        disc(s.img, x, y, 1.6, KI["suds"])
    s.line([(29, 43), (36, 30)], KI["wood"], 2)
    return s.done()


def k_sacks():
    s = Prop()
    for x, y, c, lo in ((18, 47, KI["wash_lo"], KI["wash_dk"]), (30, 48, KI["crumb"], KI["wood"]), (24, 52, KI["wash"], KI["wash_dk"])):
        s.ell(x - 7, y - 9, x + 7, y + 5, lo)
        s.ell(x - 7, y - 10, x + 5, y + 3, c)
        s.poly([(x - 3, y - 9), (x + 2, y - 9), (x + 3, y - 13), (x - 4, y - 13)], c)
        s.line([(x - 3, y - 9), (x + 2, y - 9)], lo)
    return s.done()


# --- The Ice House (a campaign side place) --------------------------------------------------------

IC = hx({"top": "dcf4fa", "left": "93cadf", "right": "5f9fc2", "glint": "f4feff", "deep": "3f7ea6", "straw": "d8b860", "straw_lo": "9a7c3c"})


def _ice(s, hx_, hy, h, z0=0, ox=0, oy=0):
    p = s.box(hx_, hy, h, IC["top"], IC["left"], IC["right"], z0=z0, ox=ox, oy=oy)
    s.line([p(-hx_ + 1.5, hy, h - 2), p(-1, hy, h - 2)], IC["glint"])
    s.line([p(-hx_ + 3, hy, h - 5), p(-1, hy, 2)], IC["right"])
    s.line([p(hx_, hy - 3, 3), p(hx_, -2, h - 3)], IC["left"])
    return p


def _straw(s, n, salt=0):
    for i in range(n):
        x, y = 12 + (i * 11 + salt) % 25, 55 + (i * 7 + salt) % 5
        s.line([(x, y), (x + 3, y - 1 + i % 3)], IC["straw"] if i % 3 else IC["straw_lo"])


def i_ice():
    """A stack of lake ice, three blocks high, in its straw."""
    s = Prop()
    _ice(s, 8, 7.5, 10)
    _ice(s, 7.5, 7, 10, 10, 0.5, 0)
    _ice(s, 6, 5.5, 8, 20, -0.5, 0.5)
    _straw(s, 9)
    return s.done()


def i_block():
    """One block of ice, cut square, with a rope round it to shove by."""
    s = Prop()
    p = _ice(s, 7.5, 7.5, 13)
    for a, b in (((-7.5, 7.5, 7), (7.5, 7.5, 7)), ((7.5, 7.5, 7), (7.5, -7.5, 7))):
        s.line([p(*a), p(*b)], CANVAS["mid"], 2)
    s.line([p(0, 7.5, 0), p(0, 7.5, 13)], IC["deep"])
    return s.done()


def i_sledge():
    """The kitchen's ice sledge: two runners, a slatted bed and a loop of rope."""
    s = Prop()
    for oy in (-5, 5):
        s.box(9.5, 0.9, 3, KI["iron_hi"], KI["iron"], KI["iron"], oy=oy)
    p = s.box(8.5, 7, 2.5, WW["wood_hi"] if "wood_hi" in WW else KI["wood"], KI["wood"], KI["wood_lo"], z0=4)
    for ix in (-5, -1.5, 2, 5.5):
        s.line([p(ix, -7, 2.5), p(ix, 7, 2.5)], KI["wood_lo"])
    a, b = p(-8.5, 5, 1), p(-8.5, -5, 1)
    s.line([a, (a[0] - 5, a[1] + 1), (b[0] - 5, b[1] + 4), b], CANVAS["hi"])
    return s.done()


def i_swan():
    """A swan carved out of ice for the middle of somebody's table. It has been ready for some time."""
    s = Prop()
    s.box(6, 6, 9, KI["wash"], KI["wash_lo"], KI["wash_dk"])
    s.box(4.5, 4.5, 2, KI["plate"], KI["glaze_lo"], KI["glaze_lo"], z0=9)
    s.ell(14, 33, 34, 44, IC["left"])
    s.ell(15, 32, 32, 41, IC["top"])
    s.poly([(24, 36), (37, 27), (36, 34), (31, 42)], IC["right"])
    s.poly([(25, 35), (34, 28), (32, 35), (28, 40)], IC["top"])
    for a, b in (((17, 38), (14, 32)), ((14, 32), (15, 26)), ((15, 26), (18, 23)), ((18, 23), (16, 20))):
        s.line([a, b], IC["left"], 4)
        s.line([(a[0] - 1, a[1]), (b[0] - 1, b[1])], IC["glint"])
    s.line([(14, 20), (11, 22)], IC["deep"], 2)
    return s.done()


# --- The Ossuary --------------------------------------------------------------------------------

def o_tomb():
    """A Hollowmere cousin's stone tomb, the lid not quite shut."""
    s = Prop()
    s.box(8, 5.5, 2, OS["stone_hi"], OS["stone"], OS["stone_lo"])
    p = s.box(7, 4.5, 10, OS["socket"], OS["stone"], OS["stone_lo"], z0=2)
    for a in (-4.5, 0, 4.5):
        s.poly([p(a - 1.5, 4.5, 2), p(a + 1.5, 4.5, 2), p(a + 1.5, 4.5, 8), p(a - 1.5, 4.5, 8)], OS["rock_dk"])
    q = s.box(7.5, 4.5, 2.5, OS["stone_hi"], OS["stone"], OS["stone_lo"], z0=12, ox=1, oy=-1)
    s.line([q(-5, 0, 2.5), q(5, 0, 2.5)], OS["bone_lo"], 2)
    s.line([q(2, -2.5, 2.5), q(2, 2.5, 2.5)], OS["bone_lo"], 2)
    return s.done()


def o_urn():
    s = Prop()
    s.box(4, 4, 9, OS["stone_hi"], OS["stone"], OS["stone_lo"])
    s.ell(17, 33, 31, 47, OS["bone_lo"])
    s.ell(17, 32, 29, 45, OS["bone_mid"])
    s.rect(21, 28, 27, 33, OS["bone_mid"])
    s.ell(19, 26, 29, 30, OS["bone"])
    s.line([(18, 39), (30, 39)], OS["violet"])
    return s.done()


def o_pew():
    s = Prop()
    s.box(8, 1, 14, OS["earth"], OS["earth_lo"], OS["socket"], oy=-3)
    p = s.box(8, 3, 6, OS["earth"], OS["earth_lo"], OS["socket"], oy=1)
    s.line([p(-8, 3, 6), p(8, 3, 6)], OS["stone"])
    return s.done()


def o_pew_back():
    s = Prop()
    s.box(8, 3, 6, OS["earth"], OS["earth_lo"], OS["socket"], oy=-1)
    p = s.box(8, 1, 14, OS["earth"], OS["earth_lo"], OS["socket"], oy=3)
    s.line([p(-8, 1, 14), p(8, 1, 14)], OS["stone"])
    s.line([p(-7, 1, 5), p(7, 1, 5)], OS["socket"])
    return s.done()


# --- The Archive --------------------------------------------------------------------------------

def a_cabinet():
    """Oak filing cabinet, one drawer left open on somebody."""
    s = Prop()
    p = s.box(5.5, 5, 28, AR["cab_hi"], AR["cab"], AR["cab_lo"], oy=-2)
    for r in range(4):
        z = 1.5 + r * 6.6
        s.poly([p(-4.5, 5, z), p(4.5, 5, z), p(4.5, 5, z + 5.4), p(-4.5, 5, z + 5.4)], AR["cab_hi"] if r != 2 else AR["cab_dk"])
        s.line([p(-1.5, 5, z + 2.7), p(1.5, 5, z + 2.7)], AR["brass"])
    d = s.box(4.5, 2, 5, AR["paper"], AR["cab_hi"], AR["cab_lo"], z0=14.7, oy=5)
    s.line([d(-1.5, 2, 2.5), d(1.5, 2, 2.5)], AR["brass"])
    s.line([d(-3, 0, 5), d(3, 0, 5)], AR["paper_hi"], 2)
    return s.done()


def a_index():
    """The card index: forty brass-handled little drawers."""
    s = Prop()
    p = s.box(8, 4, 19, AR["cab_hi"], AR["cab"], AR["cab_lo"], oy=-3)
    for r in range(4):
        for i in range(6):
            a, z = -7.2 + i * 2.5, 1.5 + r * 4.3
            s.poly([p(a, 4, z), p(a + 1.8, 4, z), p(a + 1.8, 4, z + 3.2), p(a, 4, z + 3.2)], AR["cab_dk"])
            x, y = p(a + 0.9, 4, z + 1.6)
            s.dot(round(x), round(y), AR["brass"])
    x, y = p(-2, 0, 19)
    s.poly([(x - 5, y), (x, y - 2.5), (x + 5, y), (x, y + 2.5)], AR["card"])
    s.line([(x - 3, y), (x, y + 1.5)], AR["ink"])
    return s.done()


def a_table():
    """A length of reading table with a green-shaded lamp."""
    s = Prop()
    legs(s, 6.5, 6.5, 9, AR["oak_lo"])
    p = s.box(8, 8, 3, AR["cab_hi"], AR["cab"], AR["cab_lo"], z0=8)
    s.poly([p(-6, -6, 3), p(6, -6, 3), p(6, 6, 3), p(-6, 6, 3)], AR["green"])
    s.poly([p(-5, 1, 3), p(0, 1, 3), p(0, 5, 3), p(-5, 5, 3)], AR["paper_hi"])
    s.poly([p(1, 0, 3), p(5, 0, 3), p(5, 4, 3), p(1, 4, 3)], AR["paper"])
    x, y = p(0, -3, 3)
    s.rect(round(x), round(y) - 8, round(x), round(y), AR["brass"])
    s.poly([(x - 5, y - 7), (x + 5, y - 7), (x + 3, y - 11), (x - 3, y - 11)], hx({"g": "3f9a6a"})["g"])
    s.line([(x - 5, y - 7), (x + 5, y - 7)], hx({"g": "c8ffd8"})["g"])
    return s.done()


def a_papers():
    """Three hundred years of forms, stacked and leaning."""
    s = Prop()
    for i in range(9):
        s.box(5 - (i % 3) * 0.4, 5, 2.4, AR["paper_hi"], AR["paper"] if i % 2 else AR["card"], AR["paper_lo"],
              z0=i * 2.4, ox=((i * 5) % 3 - 1) * 0.8 + i * 0.15, oy=((i * 7) % 3 - 1) * 0.7)
    q = s.box(4, 4, 1, AR["paper_hi"], AR["stamp"], AR["stamp"], z0=21.6, ox=1)
    s.line([q(-2, 0, 1), q(2, 0, 1)], AR["ink"])
    s.poly([(8, 57), (15, 54), (20, 57), (13, 60)], AR["paper"])
    return s.done()


# --- The Condemned Wing -------------------------------------------------------------------------

def c_scaffold():
    s = Prop()
    for ix, iy in ((-7, -7), (7, -7)):
        s.box(0.7, 0.7, 38, CW["nail"], CW["nail"], CW["raw_lo"], ox=ix, oy=iy)
    for z in (13, 30):
        s.box(8, 8, 1.5, CW["board_hi"], CW["board"], CW["board_lo"], z0=z)
    for ix, iy in ((-7, 7), (7, 7)):
        s.box(0.7, 0.7, 38, CW["nail"], CW["nail"], CW["raw_lo"], ox=ix, oy=iy)
    p = s.box(0.1, 0.1, 0.1, CW["nail"], CW["nail"], CW["nail"])
    s.line([p(-7, 7, 2), p(7, 7, 12)], CW["raw"])
    s.line([p(7, 7, 14), p(7, -7, 28)], CW["raw_lo"])
    s.line([p(-7, 7, 22), p(7, 7, 22)], CW["yellow"], 2)
    s.box(2, 2, 4, CW["cement"], CW["raw"], CW["raw_lo"], z0=31.5, ox=2, oy=2)
    return s.done()


def c_mixer():
    s = Prop()
    s.line([(14, 57), (22, 42)], CW["nail"], 2)
    s.line([(34, 57), (26, 42)], CW["raw_lo"], 2)
    s.line([(13, 57), (35, 57)], CW["nail"], 2)
    s.ell(12, 28, 35, 49, CW["tape"])
    s.ell(16, 33, 35, 49, hx({"c": "b89018"})["c"])
    s.ell(9, 27, 23, 39, CW["cement"])
    s.ell(11, 29, 21, 37, CW["pit"])
    s.ell(12, 32, 20, 37, CW["raw_lo"])
    s.ell(29, 52, 37, 60, CW["black"])
    s.ell(31, 54, 35, 58, CW["nail"])
    return s.done()


def c_bricks():
    s = Prop()
    for r in range(5):
        p = s.box(7 - (r == 4) * 2.5, 5.5, 3, CW["brick"], CW["brick"] if r % 2 else CW["brick_lo"], CW["brick_lo"], z0=2 + r * 3)
        w = 7 - (r == 4) * 2.5
        for a in (-3.5, 0, 3.5):
            a += 1.7 * (r % 2)
            if abs(a) < w:
                s.line([p(a, 5.5, 0), p(a, 5.5, 3)], CW["mortar"])
        s.line([p(-w, 5.5, 0), p(w, 5.5, 0), p(w, -5.5, 0)], CW["mortar"])
    return s.done()


def c_trestle():
    """A joiner's trestle table: boards, a saw and a plan dated 1712."""
    s = Prop()
    for a in (-5, 5):
        s.box(0.8, 5, 9, CW["timber"], CW["timber"], CW["timber_lo"], ox=a)
    p = s.box(8, 5.5, 2, CW["board_hi"], CW["board"], CW["board_lo"], z0=9)
    s.poly([p(-6, -3, 2), p(1, -3, 2), p(1, 3, 2), p(-6, 3, 2)], CW["water"])
    for a in (-4, -2, 0):
        s.line([p(a, -2, 2), p(a, 2, 2)], CW["plaster_hi"])
    s.poly([p(2.5, 3, 2), p(6.5, -3, 2), p(6.5, 0, 2)], CW["nail"])
    s.box(1, 1, 1.5, CW["brick"], CW["brick_lo"], CW["brick_lo"], z0=11, ox=6.5, oy=-3.5)
    return s.done()


def c_drum():
    """A cable drum on its side."""
    s = Prop()
    _barrel(s, 24, 54, 6, 14, CW["board_hi"], CW["black"], CW["pit"], CW["gap"])
    s.ell(12, 50, 36, 61, CW["board_lo"])
    s.ell(12, 48, 36, 59, CW["board"])
    s.rect(18, 40, 30, 53, CW["rebar"])
    for y in range(41, 53, 3):
        s.line([(18, y), (24, y + 2), (30, y)], CW["gap"])
    s.ell(12, 33, 36, 45, CW["board_lo"])
    s.ell(12, 31, 36, 43, CW["board_hi"])
    s.ell(21, 35, 27, 39, CW["gap"])
    return s.done()


# --- The Showroom -------------------------------------------------------------------------------

def _tag(s, x, y):
    """The price tag every piece in the Showroom wears."""
    s.line([(x, y), (x + 2, y + 3)], SR["joint"])
    s.rect(x, y + 3, x + 5, y + 7, SR["yellow"])
    s.line([(x + 1, y + 5), (x + 4, y + 5)], SR["blue_lo"])


def s_bed():
    s = Prop()
    s.box(6, 1, 15, SR["birch"], SR["birch_lo"], SR["birch_lo"], oy=-7)
    p = s.box(6, 7.5, 5, SR["white"], SR["birch"], SR["birch_lo"])
    s.box(5.5, 7, 3, SR["white"], SR["white_lo"], SR["white_lo"], z0=5)
    s.box(5.8, 4.5, 3.6, SR["blue"], SR["blue_lo"], SR["blue_lo"], z0=5, oy=3)
    s.box(4, 1.8, 2, SR["white"], SR["white_lo"], SR["white_lo"], z0=8, oy=-4)
    x, y = p(6, 5, 7)
    _tag(s, round(x) - 2, round(y))
    return s.done()


def s_kitchen():
    """A model kitchen unit: sink, tap, and doors that open on nothing."""
    s = Prop()
    p = s.box(8, 5, 12, SR["birch"], SR["white"], SR["white_lo"], oy=-2)
    for a in (-4, 4):
        s.line([p(a - 3.4, 5, 1.5), p(a + 3.4, 5, 1.5), p(a + 3.4, 5, 10.5), p(a - 3.4, 5, 10.5), p(a - 3.4, 5, 1.5)], SR["cap_lo"])
        s.line([p(a - 1, 5, 9), p(a + 1, 5, 9)], SR["blue"])
    s.poly([p(-5, -3, 12), p(1, -3, 12), p(1, 2, 12), p(-5, 2, 12)], SR["joint"])
    x, y = p(-2, -3.5, 12)
    s.line([(x, y), (x, y - 7), (x - 3, y - 7), (x - 3, y - 5)], SR["cap_hi"])
    x, y = p(6, 0, 12)
    s.rect(x - 2, y - 5, x + 2, y, SR["red"])
    _tag(s, 31, 45)
    return s.done()


def s_wardrobe():
    s = Prop()
    p = s.box(6.5, 4, 35, SR["birch"], SR["birch"], SR["birch_lo"], oy=-3)
    s.line([p(0, 4, 1), p(0, 4, 34)], SR["birch_lo"], 1)
    s.poly([p(0.8, 4, 4), p(5.5, 4, 4), p(5.5, 4, 31), p(0.8, 4, 31)], hx({"m": "b8d4e0"})["m"])
    s.line([p(1.8, 4, 24), p(4.5, 4, 29)], SR["cap_hi"])
    x, y = p(-1, 4, 17)
    s.rect(round(x), round(y), round(x), round(y) + 2, SR["joint"])
    _tag(s, 15, 38)
    return s.done()


def s_trolley():
    s = Prop()
    for ix, iy in ((-5, -3), (5, -3), (-5, 3), (5, 3)):
        x, y = s.box(0.1, 0.1, 0.1, SR["pit"], SR["pit"], SR["pit"])(ix, iy, 0)
        s.ell(x - 1.5, y - 2, x + 1.5, y + 1, SR["pit"])
    p = s.box(6, 4, 2, SR["cap_lo"], SR["blue"], SR["blue_lo"], z0=2)
    s.box(4.5, 3, 6, SR["box"], SR["box_lo"], SR["box_lo"], z0=4)
    s.box(3, 2.5, 5, SR["box"], SR["box_lo"], SR["box_lo"], z0=10, ox=-0.5)
    s.line([p(6, 4, 2), p(7, 4, 16), p(7, -4, 16), p(6, -4, 2)], SR["blue"], 1)
    s.line([p(7, 4, 16), p(7, -4, 16)], SR["yellow"], 2)
    return s.done()


def s_bin():
    """A bargain bin."""
    s = Prop()
    p = s.box(7, 6, 11, SR["blue_lo"], SR["yellow"], hx({"y": "c09a18"})["y"])
    s.poly([p(-5, 6, 4), p(5, 6, 4), p(5, 6, 8), p(-5, 6, 8)], SR["red"])
    s.line([p(-3.5, 6, 6), p(3.5, 6, 6)], SR["white"], 1)
    for i, (x, y, c) in enumerate(((18, 43, "white"), (23, 41, "red"), (29, 43, "birch"), (24, 45, "blue"), (20, 46, "birch_lo"), (28, 46, "lamp"))):
        s.box(1.8, 1.6, 3, SR[c], SR["joint"], SR["cap_lo"], z0=56 - y + 2, ox=(x - 24) * 0.5, oy=-(x - 24) * 0.5)
    return s.done()


# --- The Loading Docks --------------------------------------------------------------------------

def d_conveyor():
    """A length of roller conveyor with a parcel riding it."""
    s = Prop()
    legs(s, 6, 6, 8, LD["plate"])
    p = s.box(8, 8, 3, LD["plate"], LD["yellow"], LD["yellow_lo"], z0=7)
    for a in range(-7, 8, 2):
        s.line([p(a, -6.5, 3), p(a, 6.5, 3)], LD["black"] if a % 4 == 1 else LD["plate_hi"])
    s.box(3.5, 3, 6, LD["box"], LD["box_lo"], LD["box_lo"], z0=10)
    s.box(0.6, 3, 6.1, LD["wrap"], LD["wrap"], LD["wrap"], z0=10)
    return s.done()


def d_canteen():
    """The night shift's canteen table, trays and all."""
    s = Prop()
    s.box(8, 1.2, 5, LD["rack"], LD["rack"], LD["rack"], oy=-6.5)
    p = s.box(8, 3.5, 10, LD["shutter"], LD["shutter_lo"], LD["plate"], oy=0)
    for a in (-4, 3):
        s.poly([p(a - 2, -2, 10), p(a + 2, -2, 10), p(a + 2, 2, 10), p(a - 2, 2, 10)], LD["rack_o"])
        x, y = p(a, 0, 10)
        s.ell(x - 1.5, y - 1, x + 1.5, y + 0.5, LD["wrap"])
    s.box(8, 1.2, 5, LD["rack"], LD["rack"], LD["rack"], oy=6.5)
    return s.done()


# --- The Cubicle Farm ---------------------------------------------------------------------------

def b_table():
    """A length of boardroom table."""
    s = Prop()
    s.box(5, 5, 8, CU["desk_lo"], CU["desk_lo"], CU["base"])
    p = s.box(8, 8, 2.5, CU["desk_hi"], CU["desk"], CU["desk_lo"], z0=8)
    s.poly([p(-5, 2, 2.5), p(-1, 2, 2.5), p(-1, 6, 2.5), p(-5, 6, 2.5)], CU["white"])
    s.line([p(-4, 3, 2.5), p(-2, 3, 2.5)], CU["blue"])
    s.poly([p(2, -6, 2.5), p(6, -6, 2.5), p(6, -2, 2.5), p(2, -2, 2.5)], CU["white"])
    s.box(1, 1, 3, CU["coffee"], CU["red"], CU["red"], z0=10.5, ox=3, oy=2)
    return s.done()


def b_server():
    s = Prop()
    p = s.box(5.5, 5.5, 33, CU["metal_hi"], CU["metal"], CU["void"], oy=-1)
    for r in range(7):
        z = 2 + r * 4.3
        s.poly([p(-4.5, 5.5, z), p(4.5, 5.5, z), p(4.5, 5.5, z + 3), p(-4.5, 5.5, z + 3)], CU["void"])
        for i in range(4):
            x, y = p(-3 + i * 1.6, 5.5, z + 1.5)
            s.dot(round(x), round(y), (CU["led_g"], CU["led_g"], CU["led_r"], CU["screen"])[(i + r * 3) % 4])
        s.line([p(2.8, 5.5, z + 1.5), p(4, 5.5, z + 1.5)], CU["cable_hi"])
    return s.done()


def b_vending():
    """The break room's vending machine. Everything is 40 cents more than the slot takes."""
    s = Prop()
    p = s.box(6, 5, 33, CU["red"], hx({"r": "a83328"})["r"], hx({"r": "7a231c"})["r"], oy=-2)
    s.poly([p(-5, 5, 9), p(2.5, 5, 9), p(2.5, 5, 30), p(-5, 5, 30)], CU["void"])
    for r in range(4):
        for i in range(3):
            c = (CU["poster_y"], CU["screen"], CU["leaf_hi"], CU["white"], CU["red"])[(r * 3 + i * 2) % 5]
            a, z = -4.2 + i * 2.4, 10.5 + r * 5
            s.poly([p(a, 5, z), p(a + 1.6, 5, z), p(a + 1.6, 5, z + 3), p(a, 5, z + 3)], c)
    s.poly([p(3.5, 5, 18), p(5.2, 5, 18), p(5.2, 5, 25), p(3.5, 5, 25)], CU["white"])
    s.poly([p(-4, 5, 3), p(2, 5, 3), p(2, 5, 6), p(-4, 5, 6)], CU["void"])
    return s.done()


# --- The Sewers ---------------------------------------------------------------------------------

def w_pipe():
    """A standpipe with a red valve wheel."""
    s = Prop()
    s.ell(15, 51, 33, 60, SW["pipe_lo"])
    s.ell(15, 49, 33, 58, SW["pipe"])
    s.rect(19, 24, 28, 53, SW["pipe"])
    s.rect(20, 24, 21, 53, SW["pipe_hi"])
    s.rect(26, 24, 28, 53, SW["pipe_lo"])
    s.ell(17, 20, 30, 28, SW["pipe_hi"])
    s.ell(20, 22, 27, 26, SW["pipe_lo"])
    s.rect(18, 36, 29, 38, SW["pipe_hi"])
    s.ell(12, 38, 24, 50, SW["valve"])
    s.ell(14, 40, 22, 48, SW["pipe_lo"])
    s.line([(12, 44), (24, 44)], SW["valve"], 1)
    s.line([(18, 38), (18, 50)], SW["valve"], 1)
    s.line([(28, 39), (29, 47)], SW["slime"], 2)
    s.dot(29, 48, SW["slime_hi"])
    return s.done()


def w_barrel():
    s = Prop()
    _barrel(s, 24, 55, 8, 19, SW["drum_hi"], SW["drum"], SW["drum_lo"], SW["drum_hi"], SW["slime"])
    s.rect(18, 43, 24, 49, hx({"y": "e0c030"})["y"])
    s.line([(21, 44), (21, 46)], SW["drum_lo"])
    s.dot(21, 48, SW["drum_lo"])
    s.line([(28, 37), (29, 50)], SW["slime"], 2)
    return s.done()


def w_mushroom():
    """Suspicious mushrooms, waist high."""
    s = Prop()
    for x, y, h, r in ((31, 54, 11, 6), (16, 55, 8, 5), (23, 55, 22, 10)):
        s.rect(x - 2, y - h, x + 2, y, SW["stem"])
        s.rect(x + 1, y - h, x + 2, y, SW["stem_lo"])
        s.ell(x - r, y - h - r * 0.9, x + r, y - h + r * 0.55, SW["cap"])
        s.ell(x - r + 1, y - h - r * 0.9, x + r - 3, y - h, SW["cap_hi"])
        for dx, dy in ((-r * 0.5, -r * 0.3), (r * 0.2, -r * 0.55), (r * 0.5, 0)):
            disc(s.img, x + dx, y - h + dy, max(1, r * 0.17), SW["spot"])
    return s.done()


def w_junk():
    """What people flush: a shopping trolley, a tyre, somebody's umbrella."""
    s = Prop()
    s.ell(9, 47, 24, 59, LD["black"])
    s.ell(13, 50, 20, 56, SW["pipe_lo"])
    p = s.box(5, 4, 8, SW["metal_lo"], SW["metal"], SW["metal_lo"], z0=6, ox=3, oy=-2)
    for a in range(-4, 5, 2):
        s.line([p(a, 4, 0), p(a, 4, 8)], SW["metal_lo"])
    s.line([p(-5, 4, 4), p(5, 4, 4)], SW["metal_hi"])
    s.line([p(5, 4, 8), p(8, 4, 12), p(8, -4, 12)], SW["valve"], 2)
    s.line([p(-3, 4, 0), p(-3, 4, -5)], SW["metal"])
    s.line([p(4, 4, 0), p(4, 4, -5)], SW["metal"])
    s.line([(16, 48), (23, 29)], SW["pipe_lo"], 1)
    s.poly([(14, 47), (19, 30), (24, 40)], hx({"v": "5a4a8a"})["v"])
    return s.done()


# --- The Grounds --------------------------------------------------------------------------------

def g_statue():
    """A marble ancestor on a plinth, one arm raised, the hand long gone."""
    s = Prop()
    s.box(5.5, 5.5, 3, GR["stone"], GR["stone_lo"], GR["gravel_lo"])
    p = s.box(4.5, 4.5, 10, GR["stone"], GR["stone_lo"], GR["gravel_lo"], z0=3)
    s.line([p(-2.5, 4.5, 6), p(2.5, 4.5, 6)], GR["gravel_lo"], 2)
    hi, mid, lo = GR["moon"], GR["stone"], GR["stone_lo"]
    s.poly([(19, 43), (29, 43), (27, 27), (21, 27)], mid)
    s.poly([(25, 43), (29, 43), (27, 27), (25, 27)], lo)
    s.line([(21, 41), (22, 29)], hi)
    s.ell(21, 19, 27, 26, mid)
    s.line([(22, 20), (22, 24)], hi)
    s.line([(27, 29), (32, 20)], mid, 2)
    s.line([(21, 29), (18, 36)], mid, 2)
    s.dot(19, 42, GR["blade"])
    s.dot(27, 41, GR["blade"])
    return s.done()


def g_bench():
    s = Prop()
    for a in (-5, 5):
        s.box(1.2, 3, 6, GR["stone"], GR["stone_lo"], GR["gravel_lo"], ox=a)
    p = s.box(8, 3.5, 2, GR["stone"], GR["stone_lo"], GR["gravel_lo"], z0=6)
    s.line([p(-7, 0, 2), p(-2, 1, 2)], GR["blade"])
    return s.done()


def g_grave():
    s = Prop()
    s.ell(11, 51, 33, 61, GR["grass_lo"])
    s.ell(13, 51, 31, 59, GR["bark"])
    p = s.box(5, 1.5, 12, GR["stone"], GR["stone"], GR["stone_lo"], oy=-3)
    x, y = p(0, 1.5, 12)
    s.ell(x - 5, y - 5, x + 5, y + 5, GR["stone"])
    s.line([p(-2.5, 1.5, 9), p(2.5, 1.5, 9)], GR["gravel_lo"])
    s.line([p(-2, 1.5, 6), p(2, 1.5, 6)], GR["gravel_lo"])
    s.line([p(-4.5, 1.5, 1), p(4.5, 1.5, 1)], GR["blade"], 1)
    return s.done()


def g_planter():
    """A stone urn of roses that nobody waters."""
    s = Prop()
    s.box(4, 4, 4, GR["stone"], GR["stone_lo"], GR["gravel_lo"])
    s.poly([(16, 40), (32, 40), (28, 51), (20, 51)], GR["stone"])
    s.poly([(26, 40), (32, 40), (28, 51), (25, 51)], GR["stone_lo"])
    s.rect(15, 38, 33, 40, GR["stone"])
    for x, y, r, c in ((20, 35, 4, "leaf_hi"), (28, 35, 4, "leaf"), (24, 31, 5, "leaf_hi"), (24, 36, 4, "leaf")):
        disc(s.img, x, y, r, GR[c])
    for x, y in ((19, 33), (25, 28), (29, 34), (23, 34)):
        disc(s.img, x, y, 1.4, GR["berry"])
    return s.done()


# --- Wychwood -----------------------------------------------------------------------------------

def y_logs():
    s = Prop()
    for r, n in enumerate((4, 3, 2)):
        for i in range(n):
            x = 13 + i * 6 + r * 3
            y = 54 - r * 5 + i * 1.2
            s.poly([(x, y - 3), (x + 11, y - 8), (x + 13, y - 3), (x + 2, y + 2)], WW["bark"])
            disc(s.img, x, y, 3, WW["bark_lo"])
            disc(s.img, x, y, 2.3, WW["litter_hi"])
            s.dot(round(x), round(y), WW["litter_lo"])
    return s.done()


def y_stone():
    """A standing stone, older than the paperwork."""
    s = Prop()
    s.poly([(15, 55), (17, 24), (21, 17), (28, 19), (32, 30), (33, 55), (24, 59)], WW["stone"])
    s.poly([(27, 19), (32, 30), (33, 55), (25, 59), (26, 34)], WW["stone_lo"])
    s.line([(18, 26), (17, 50)], hx({"c": "9a9c8e"})["c"])
    for pts in (((20, 30), (23, 34), (20, 38)), ((21, 42), (21, 48)), ((19, 45), (23, 45))):
        s.line(list(pts), WW["leaf_dk"])
    s.ell(14, 51, 24, 59, WW["stone_moss"])
    s.ell(26, 18, 31, 23, WW["stone_moss"])
    s.line([(29, 24), (30, 33)], WW["stone_moss"], 2)
    return s.done()


def y_kennel():
    """One of the Warden's kennels: planks, a tin roof and a chain with nothing on it."""
    s = Prop()
    p = s.box(6, 6, 10, WW["bark"], WW["bark_hi"], WW["bark"])
    x, y = p(0, 6, 0)
    s.poly([p(-3, 6, 0), p(3, 6, 0), p(3, 6, 6), p(0, 6, 8.5), p(-3, 6, 6)], WW["leaf_dk"])
    s.poly([p(-7, 7, 9), p(-7, -7, 9), p(0, -7, 17), p(0, 7, 17)], WW["stone_lo"])
    s.poly([p(-6, 6, 10), p(6, 6, 10), p(0, 6, 16)], WW["bark_hi"])
    s.poly([p(0, 7, 17), p(0, -7, 17), p(7, -7, 9), p(7, 7, 9)], WW["stone"])
    s.line([p(0, 7, 17), p(0, -7, 17)], WW["foam"])
    s.line([(16, 57), (12, 59), (8, 57)], WW["foam"])
    return s.done()


def y_kiln():
    """A charcoal-burner's clamp: a turf mound with the fire breathing in it."""
    s = Prop()
    s.ell(6, 42, 42, 62, WW["dirt_lo"])
    s.poly([(7, 53), (14, 36), (22, 29), (27, 29), (35, 37), (41, 53)], WW["dirt"])
    s.ell(7, 45, 41, 60, WW["dirt"])
    s.poly([(27, 29), (35, 37), (41, 53), (33, 59), (28, 45)], WW["dirt_lo"])
    for x, y in ((14, 44), (20, 38), (30, 41), (35, 50), (18, 53), (26, 50)):
        s.line([(x, y), (x + 3, y + 1)], WW["moss_hi"], 2)
    for x, y in ((15, 51), (24, 56), (33, 54)):
        s.rect(x, y, x + 2, y + 1, CANVAS["ember"])
        s.dot(x + 1, y, FLAME["flame"])
    s.rect(22, 27, 26, 30, WW["leaf_dk"])
    s.rect(23, 28, 25, 28, CANVAS["ember"])
    return s.done()


def y_stump():
    s = Prop()
    s.poly([(12, 57), (17, 44), (31, 44), (37, 57), (28, 60), (19, 60)], WW["bark"])
    s.poly([(27, 44), (31, 44), (37, 57), (28, 60)], WW["bark_lo"])
    s.ell(16, 39, 32, 48, WW["bark_hi"])
    s.ell(18, 40, 30, 47, WW["litter_hi"])
    s.ell(21, 42, 27, 45, WW["litter"])
    s.line([(26, 42), (33, 30)], WW["bark_hi"], 2)
    s.poly([(30, 33), (37, 34), (37, 28), (32, 28)], WW["stone"])
    s.line([(37, 28), (37, 34)], WW["foam"])
    return s.done()


# --- Vask's labs --------------------------------------------------------------------------------

def l_vat():
    """A Continuity vat: a brass-bound tube of green water with somebody half finished in it."""
    s = Prop()
    s.ell(12, 47, 36, 61, LAB["steel_lo"])
    s.rect(12, 49, 36, 54, LAB["steel_lo"])
    s.ell(12, 43, 36, 56, LAB["steel"])
    s.rect(15, 14, 33, 49, LAB["glass"])
    s.ell(15, 44, 33, 53, LAB["glass"])
    s.rect(28, 14, 33, 48, LAB["glass_lo"])
    s.ell(20, 20, 28, 28, LAB["body"])
    s.poly([(20, 28), (28, 28), (27, 40), (25, 49), (22, 49), (21, 40)], LAB["body"])
    s.rect(17, 16, 18, 46, LAB["glass_hi"])
    for x, y in ((21, 17), (30, 31), (27, 44), (22, 40), (30, 21)):
        s.dot(x, y, LAB["glow"])
    s.rect(14, 10, 34, 15, LAB["copper"])
    s.ell(14, 5, 34, 14, LAB["copper_hi"])
    s.ell(19, 7, 29, 12, LAB["copper_lo"])
    s.line([(14, 47), (24, 52), (34, 47)], LAB["copper_hi"], 1)
    s.dot(17, 53, LAB["green"])
    s.dot(20, 55, LAB["amber"])
    return s.done()


def l_console():
    s = Prop()
    p = s.box(8, 4, 11, LAB["steel_hi"], LAB["steel"], LAB["steel_lo"], oy=-2)
    q = s.box(7, 1.5, 12, LAB["steel_hi"], LAB["dark"], LAB["steel_lo"], z0=11, oy=-4)
    s.poly([q(-6, 1.5, 2), q(0, 1.5, 2), q(0, 1.5, 10), q(-6, 1.5, 10)], LAB["glass_lo"])
    s.line([q(-5, 1.5, 5), q(-4, 1.5, 5), q(-3, 1.5, 9), q(-2, 1.5, 3), q(-1, 1.5, 5)], LAB["glass_hi"])
    for i in range(4):
        x, y = q(1.5 + i * 1.3, 1.5, 8)
        s.rect(round(x), round(y), round(x), round(y) + 1, (LAB["amber"], LAB["green"], LAB["red"], LAB["green"])[i])
    for a in range(-6, 7, 2):
        x, y = p(a, 2, 11)
        s.dot(round(x), round(y), LAB["dark"])
    s.poly([p(1, 4, 2), p(6, 4, 2), p(6, 4, 8), p(1, 4, 8)], LAB["steel_lo"])
    return s.done()


def l_bench():
    """A workbench of glassware, notes and half a clock."""
    s = Prop()
    legs(s, 6.5, 3.5, 9, LAB["steel_lo"])
    p = s.box(8, 5, 2, KI["crumb"], KI["wood"], KI["wood_lo"], z0=9)
    x, y = p(-4, 0, 2)
    s.poly([(x - 4, y), (x + 4, y), (x + 1, y - 7), (x - 1, y - 7)], LAB["glass_hi"])
    s.poly([(x - 3, y), (x + 3, y), (x + 2, y - 3), (x - 2, y - 3)], LAB["green"])
    s.rect(round(x) - 1, round(y) - 10, round(x) + 1, round(y) - 7, LAB["glass_hi"])
    x, y = p(1, -2, 2)
    bottle(s, round(x), round(y), 8, LAB["amber"], LAB["glow"])
    bottle(s, round(x) + 4, round(y) + 1, 6, LAB["red"], LAB["glow"])
    s.poly([p(1, 1, 2), p(6, 1, 2), p(6, 4, 2), p(1, 4, 2)], AR["paper_hi"])
    s.line([p(2, 2, 2), p(5, 2, 2)], AR["ink"])
    return s.done()


def l_turbine():
    """The annexe's turbine: copper windings on a steel bed, still turning."""
    s = Prop()
    s.box(8, 7, 5, LAB["steel_hi"], LAB["steel"], LAB["steel_lo"])
    s.ell(9, 25, 39, 51, LAB["copper_lo"])
    s.ell(9, 23, 36, 49, LAB["copper"])
    for r in (11, 8, 5):
        s.ell(22 - r, 36 - r, 22 + r, 36 + r, LAB["copper_hi"] if r != 8 else LAB["copper_lo"])
    s.ell(19, 33, 25, 39, LAB["dark"])
    s.dot(21, 35, LAB["glow"])
    s.line([(34, 27), (40, 20), (40, 12)], LAB["steel_hi"], 2)
    s.dot(15, 52, LAB["green"])
    s.dot(18, 54, LAB["amber"])
    return s.done()


# --- Lowfield -----------------------------------------------------------------------------------

def f_haystack():
    s = Prop()
    s.ell(7, 46, 41, 62, LO["wheat_lo"])
    s.poly([(7, 54), (10, 40), (17, 30), (24, 26), (32, 31), (38, 41), (41, 54)], LO["wheat"])
    s.ell(7, 45, 41, 61, LO["wheat"])
    s.poly([(24, 26), (32, 31), (38, 41), (41, 54), (33, 60), (30, 44)], LO["wheat_lo"])
    for x, y in ((13, 44), (18, 36), (22, 48), (15, 53), (27, 40), (24, 56), (33, 47), (20, 41)):
        s.line([(x, y), (x + 3, y + 2)], LO["wheat_hi"])
    s.line([(24, 27), (24, 18)], LO["wood_lo"], 2)
    s.poly([(25, 18), (31, 20), (25, 22)], LO["red"])
    return s.done()


def f_cart():
    """A hay cart with a wheel off."""
    s = Prop()
    p = s.box(8, 5, 5, LO["wood_hi"], LO["wood"], LO["wood_lo"], z0=6)
    s.box(7, 4, 5, LO["wheat_hi"], LO["wheat"], LO["wheat_lo"], z0=11)
    for a in range(-6, 7, 4):
        s.line([p(a, 5, 0), p(a, 5, 5)], LO["wood_lo"])
    for ix in (-5, 5):
        x, y = p(ix, 6, -2)
        s.ell(x - 5, y - 5, x + 5, y + 5, LO["wood_lo"])
        s.ell(x - 3, y - 3, x + 3, y + 3, LO["wood_hi"])
        s.line([(x - 3, y), (x + 3, y)], LO["wood_lo"])
        s.line([(x, y - 3), (x, y + 3)], LO["wood_lo"])
    return s.done()


def _rails(along_x):
    """A length of post and rail; a run of them joins up along its axis."""
    s = Prop()
    for z in (4, 9):
        s.box(8 if along_x else 0.7, 0.7 if along_x else 8, 1.8, LO["wood_hi"], LO["wood"], LO["wood_lo"], z0=z)
    s.box(1.3, 1.3, 14, LO["wood_hi"], LO["wood"], LO["wood_lo"])
    return s.done()


def f_rail_x():
    return _rails(True)


def f_rail_y():
    return _rails(False)


def f_trough():
    s = Prop()
    p = s.box(8, 5, 7, LO["stone_hi"], LO["stone"], LO["stone_lo"])
    s.poly([p(-6.5, -3.5, 7), p(6.5, -3.5, 7), p(6.5, 3.5, 7), p(-6.5, 3.5, 7)], LO["stone_lo"])
    s.poly([p(-6, -2.5, 7), p(6, -2.5, 7), p(6, 3.5, 7), p(-6, 3.5, 7)], LO["soil_lo"])        # dry, like everything here
    s.poly([p(-4, 0, 7), p(2, 0, 7), p(2, 2.5, 7), p(-4, 2.5, 7)], LO["water"])
    s.line([p(-3, 1, 7), p(0, 1, 7)], LO["water_hi"])
    return s.done()


def f_stake():
    """A Board survey stake: red and white, numbered, flagged, hammered in without asking."""
    s = Prop()
    s.ell(17, 53, 31, 60, LO["soil_lo"])
    for i in range(6):
        s.rect(22, 24 + i * 6, 25, 29 + i * 6, LO["red"] if i % 2 else LO["lime"])
    s.poly([(26, 24), (39, 28), (26, 33)], LO["red"])
    s.poly([(26, 24), (39, 28), (26, 28)], LO["red_hi"])
    s.rect(16, 40, 31, 48, LO["lime"])
    s.line([(18, 43), (29, 43)], LO["iron"])
    s.line([(18, 45), (25, 45)], LO["iron"])
    return s.done()


def f_theodolite():
    s = Prop()
    for x in (14, 24, 35):
        s.line([(24, 32), (x, 58 if x != 24 else 61)], LO["wood_lo"], 2)
    s.box(3, 3, 3, LO["iron_hi"], LO["iron"], LO["iron"], z0=22)
    s.ell(17, 21, 31, 31, hx({"c": "c8a040"})["c"])
    s.ell(20, 23, 28, 30, LO["iron"])
    s.poly([(12, 21), (33, 14), (35, 19), (14, 26)], hx({"c": "e0bc60"})["c"])
    s.ell(31, 13, 37, 20, LO["water_hi"])
    return s.done()


def f_well():
    s = Prop()
    s.box(7, 7, 8, LO["stone_hi"], LO["stone"], LO["stone_lo"])
    s.ell(14, 38, 34, 48, LO["pit"])
    for x in (13, 34):
        s.rect(x, 18, x + 1, 46, LO["wood_lo"])
    s.poly([(8, 22), (24, 10), (40, 22), (24, 27)], LO["thatch"])
    s.poly([(24, 10), (40, 22), (24, 27)], LO["thatch_lo"])
    s.line([(14, 30), (34, 30)], LO["wood"], 2)
    s.line([(24, 30), (24, 39)], LO["wheat_hi"])
    s.rect(21, 38, 27, 43, LO["wood_hi"])
    return s.done()


def f_cabbages():
    s = Prop()
    s.ell(8, 47, 40, 62, LO["soil"])
    for x, y in ((14, 52), (24, 48), (33, 52), (19, 57), (29, 58)):
        s.ell(x - 5, y - 6, x + 5, y + 2, LO["hedge_lo"])
        s.ell(x - 4, y - 6, x + 3, y + 1, hx({"c": "7aa85a"})["c"])
        s.ell(x - 2, y - 5, x + 2, y - 1, hx({"c": "b0d890"})["c"])
    return s.done()


def f_sign():
    """NOTICE OF ACQUISITION, on the Board's good card."""
    s = Prop()
    s.rect(14, 30, 16, 59, LO["wood_lo"])
    s.rect(32, 30, 34, 59, LO["wood_lo"])
    s.rect(9, 20, 39, 42, LO["lime"])
    s.rect(9, 20, 39, 25, LO["red"])
    for y, w in ((29, 26), (32, 22), (35, 25)):
        s.line([(12, y), (11 + w, y)], LO["iron"])
    s.ell(31, 35, 37, 41, LO["red_hi"])
    return s.done()


def f_cow():
    """Duchess: black and white, a brass bell, an opinion."""
    s = Prop()
    for x in (12, 17, 29, 33):
        s.rect(x, 48, x + 2, 59, LO["lime_lo"])
        s.rect(x, 58, x + 2, 60, LO["pit_soil"])
    s.ell(8, 34, 37, 53, LO["lime"])
    s.ell(8, 44, 37, 53, LO["lime_lo"])
    s.ell(9, 36, 18, 47, LO["pit_soil"])
    s.ell(23, 34, 33, 43, LO["pit_soil"])
    s.line([(8, 40), (5, 46), (6, 53)], LO["lime_lo"], 2)
    s.dot(6, 54, LO["pit_soil"])
    s.ell(31, 27, 43, 40, LO["lime"])
    s.poly([(31, 28), (37, 27), (36, 36), (31, 35)], LO["pit_soil"])
    s.ell(35, 35, 45, 42, hx({"c": "e0a8a0"})["c"])
    s.dot(39, 38, LO["pit_soil"])
    s.dot(42, 38, LO["pit_soil"])
    s.dot(38, 32, LO["pit"])
    s.dot(39, 32, LO["pit"])
    s.line([(33, 27), (31, 23)], LO["stone_hi"], 2)
    s.line([(40, 27), (43, 23)], LO["stone_hi"], 2)
    s.line([(30, 28), (27, 30)], LO["pit_soil"], 2)
    s.line([(32, 41), (39, 43)], LO["red"], 2)
    s.rect(34, 43, 37, 47, hx({"c": "d8b040"})["c"])
    s.dot(35, 47, LO["pit"])
    return s.done()


# --- The Pumping Station ------------------------------------------------------------------------

# --- Ashgate --------------------------------------------------------------------------------------

def v_lamp(lit=True):
    """A gas lamp: a fluted iron post, a ladder bar for the lamplighter and a lantern with a crown."""
    s = Prop()
    s.box(2.4, 2.4, 3, AG["iron_hi"], AG["iron"], AG["iron"])
    s.rect(23, 18, 25, 54, AG["iron"])
    s.line([(23, 18), (23, 54)], AG["iron_hi"])
    s.line([(18, 21), (30, 21)], AG["iron"], 2)
    s.poly([(20, 16), (18, 6), (30, 6), (28, 16)], AG["lamp"] if lit else AG["navy"])
    s.poly([(22, 15), (21, 8), (26, 8), (25, 15)], AG["lamp_hi"] if lit else AG["navy_hi"])
    s.line([(24, 6), (24, 16)], AG["iron"])
    s.poly([(17, 6), (24, 1), (31, 6)], AG["iron"])
    s.line([(20, 16), (28, 16)], AG["iron_hi"])
    if lit:
        s.flames.append((0, -45))
    return s.done()


def v_lamp_off():
    """The same lamp, waiting for somebody with a pole (QuestLog look "gas_lamp")."""
    return v_lamp(False)


def v_bell():
    """A market bell on its post, with a rope to pull (QuestLog look "bell")."""
    s = Prop()
    s.box(3, 3, 3, AG["stone_hi"], AG["stone"], AG["stone_lo"])
    s.rect(19, 14, 21, 54, AG["wood"])
    s.line([(19, 14), (19, 54)], AG["wood_hi"])
    s.rect(17, 12, 35, 14, AG["wood_hi"])
    s.line([(21, 22), (28, 14)], AG["wood_lo"], 2)
    s.poly([(28, 17), (33, 17), (35, 27), (26, 27)], AG["brass"])
    s.line([(28, 18), (27, 26)], AG["brass_hi"])
    s.rect(25, 27, 36, 28, AG["hide"])
    s.ell(29, 28, 32, 31, AG["iron"])
    s.line([(31, 31), (31, 44)], AG["rope"])
    s.rect(30, 43, 32, 46, AG["red"])
    return s.done()


def _stall(col, col_hi, fruit, fruit_hi):
    s = Prop()
    for ix in (-7, 7):
        s.box(0.7, 0.7, 27, AG["wood_hi"], AG["wood"], AG["wood_lo"], ox=ix, oy=-4)
    p = s.box(8, 5, 8, AG["wood_hi"], AG["wood"], AG["wood_lo"])
    for i, ix in enumerate(range(-6, 7, 3)):
        for iy in (-2.5, 1.5):
            x, y = p(ix, iy, 9)
            s.ell(x - 2, y - 2, x + 2, y + 1, fruit if i % 2 else AG["leaf"])
            s.dot(round(x) - 1, round(y) - 1, fruit_hi if i % 2 else AG["leaf_hi"])
    q = s.box(9, 6, 1.5, col, AG["cream_lo"], AG["cream_lo"], z0=25)
    for k in range(-9, 9, 4):
        s.poly([q(k, -6, 1.5), q(k, 6, 1.5), q(k + 2, 6, 1.5), q(k + 2, -6, 1.5)], AG["cream"])
        x, y = q(k + 1, 6, 0)
        s.rect(round(x) - 1, round(y), round(x) + 1, round(y) + 2, col_hi)
    return s.done()


def v_stall_red():
    return _stall(AG["red"], AG["red_hi"], AG["red_hi"], AG["cream"])


def v_stall_blue():
    return _stall(AG["blue"], AG["blue_hi"], AG["amber"], AG["brass_hi"])


def v_trunks():
    """What people packed, and then were told they couldn't bring."""
    s = Prop()
    p = s.box(7, 5, 7, AG["hide_hi"], AG["hide"], AG["hide_lo"], ox=1, oy=1)
    for ix in (-4, 4):
        s.line([p(ix, 5, 0), p(ix, 5, 7), p(ix, -5, 7)], AG["brass"])
    s.box(5, 4, 5, AG["blue_hi"], AG["blue"], AG["navy"], z0=7, ox=-1)
    q = s.box(3, 2.5, 4, AG["red_hi"], AG["red"], AG["hide_lo"], z0=12, ox=1)
    x, y = q(0, 0, 4)
    s.line([(x - 2, y), (x - 2, y - 2), (x + 2, y - 2), (x + 2, y)], AG["iron"])
    x, y = p(6, 5, 4)
    s.rect(round(x) - 4, round(y), round(x) - 1, round(y) + 3, AG["paper"])
    return s.done()


def v_handcart():
    s = Prop()
    p = s.box(8, 5, 4, AG["wood_hi"], AG["wood"], AG["wood_lo"], z0=6)
    s.box(3.5, 3.5, 6, AG["hide_hi"], AG["hide"], AG["hide_lo"], z0=10, ox=-3)
    s.box(3, 3, 9, AG["cream"], AG["cream_lo"], AG["cream_lo"], z0=10, ox=4)                    # somebody's clock, under a sheet
    x, y = p(4, 3, 9)
    s.ell(x - 2, y - 3, x + 2, y + 1, AG["brass"])
    for ix in (-4, 5):
        x, y = p(ix, 6, -2)
        s.ell(x - 4, y - 4, x + 4, y + 4, AG["iron"])
        s.ell(x - 2, y - 2, x + 2, y + 2, AG["wood_hi"])
    s.line([p(-8, 4, 2), p(-14, 4, 5)], AG["wood_hi"], 2)
    return s.done()


def v_barricade():
    """The Board's: hazard stripes, two lamps and no way round."""
    s = Prop()
    for ix in (-6, 6):
        s.box(0.8, 3, 11, AG["wood_hi"], AG["wood"], AG["wood_lo"], ox=ix)
    for z in (5, 11):
        p = s.box(8, 0.8, 4, AG["cream"], AG["cream"], AG["cream_lo"], z0=z)
        for k in range(-8, 8, 4):
            s.poly([p(k, 0.8, 0), p(k + 2, 0.8, 0), p(k + 4, 0.8, 4), p(k + 2, 0.8, 4)], AG["red"])
    for ix in (-6, 6):
        x, y = s.box(1.2, 1.2, 3, AG["lamp_hi"], AG["lamp"], AG["amber"], z0=15, ox=ix)(0, 0, 3)
        s.flames.append((round(x) - 24, round(y) - 56))
    return s.done()


def v_notice():
    """EVACUATION: the whole ward is papered with it."""
    s = Prop()
    for ix in (-6, 6):
        s.box(0.8, 0.8, 25, AG["wood_hi"], AG["wood"], AG["wood_lo"], ox=ix)
    p = s.box(8, 0.8, 16, AG["wood_hi"], AG["wood"], AG["wood_lo"], z0=8)
    for a, b, z0, z1, c in ((-7, -1, 2, 14, AG["paper"]), (0, 7, 5, 15, AG["cream"]), (1, 6, 1, 4, AG["amber"])):
        s.poly([p(a, 0.8, z0), p(b, 0.8, z0), p(b, 0.8, z1), p(a, 0.8, z1)], c)
    s.line([p(-6, 0.8, 12), p(-2, 0.8, 12)], AG["red"], 2)
    s.line([p(1, 0.8, 13), p(6, 0.8, 13)], AG["red"], 2)
    for z in (9, 7, 5):
        s.line([p(-6, 0.8, z), p(-2, 0.8, z)], AG["ink"])
    for z in (10, 8):
        s.line([p(1, 0.8, z), p(6 - (z % 4), 0.8, z)], AG["ink"])
    return s.done()


def v_bollard():
    s = Prop()
    s.ell(19, 53, 29, 59, AG["iron"])
    s.rect(20, 41, 28, 56, AG["iron"])
    s.rect(20, 41, 22, 56, AG["iron_hi"])
    s.ell(18, 36, 30, 44, AG["iron"])
    s.ell(20, 37, 26, 41, AG["iron_hi"])
    for i in range(3):                                                                         # a rope somebody forgot
        s.line([(19, 48 + i * 2), (29, 49 + i * 2)], AG["rope"])
    s.line([(29, 52), (37, 57), (41, 56)], AG["rope"], 2)
    return s.done()


def v_crane():
    """A quay crane: a timber post, a jib and a hook with nothing on it."""
    s = Prop()
    s.box(5, 5, 6, AG["stone_hi"], AG["stone"], AG["stone_lo"])
    s.rect(22, 10, 26, 50, AG["wood"])
    s.rect(22, 10, 23, 50, AG["wood_hi"])
    s.line([(24, 32), (41, 9)], AG["wood"], 3)
    s.line([(24, 11), (41, 9)], AG["iron_hi"])
    s.line([(41, 9), (41, 27)], AG["rope"])
    s.line([(41, 27), (43, 30), (40, 32), (38, 30)], AG["iron_hi"], 2)
    s.ell(14, 34, 24, 44, AG["iron"])
    s.ell(16, 36, 22, 42, AG["iron_hi"])
    s.line([(19, 39), (12, 33)], AG["wood_hi"], 2)
    return s.done()


def v_crates():
    """Dockside: a cask, two crates and a coil of rope."""
    s = Prop()
    p = s.box(5, 5, 9, AG["wood_hi"], AG["wood"], AG["wood_lo"], ox=-2, oy=-2)
    s.line([p(-5, 5, 0), p(5, 5, 9)], AG["wood_hi"])
    s.line([p(5, 5, 0), p(5, -5, 9)], AG["wood"])
    s.box(3.5, 3.5, 6, AG["wood_hi"], AG["wood"], AG["wood_lo"], z0=9, ox=-3, oy=-3)
    s.ell(26, 40, 40, 58, AG["hide"])
    s.ell(27, 38, 39, 46, AG["hide_hi"])
    for y in (46, 53):
        s.line([(26, y), (33, y + 3), (40, y)], AG["iron_hi"])
    s.ell(9, 50, 25, 60, AG["rope"])
    s.ell(13, 52, 21, 57, AG["hide_lo"])
    return s.done()


def _railing(along_x):
    s = Prop()
    for i in range(-7, 9, 5):
        s.box(0.5, 0.5, 14, AG["iron_hi"], AG["iron"], AG["iron"], ox=i if along_x else 0, oy=0 if along_x else i)
    for z in (2, 11):
        s.box(8 if along_x else 0.4, 0.4 if along_x else 8, 0.6, AG["iron_hi"], AG["iron_hi"], AG["iron"], z0=z)
    return s.done()


def v_rail_x():
    return _railing(True)


def v_rail_y():
    return _railing(False)


def v_postbox():
    s = Prop()
    s.ell(16, 50, 32, 59, AG["iron"])
    s.rect(17, 26, 31, 54, AG["red"])
    s.rect(17, 26, 20, 54, AG["red_hi"])
    s.rect(28, 26, 31, 54, AG["hide_lo"])
    s.ell(15, 20, 33, 30, AG["red_hi"])
    s.ell(17, 19, 31, 26, AG["red"])
    s.rect(20, 32, 28, 34, AG["ink"])
    s.rect(21, 38, 27, 43, AG["paper"])
    s.line([(18, 30), (30, 31), (29, 28)], AG["paper"])                                        # stuffed
    return s.done()


def v_wagon():
    """A Board evacuation wagon: canvas, a number, and a bolt on the outside."""
    s = Prop()
    p = s.box(8.5, 6, 6, AG["navy_hi"], AG["navy"], AG["ink"], z0=6)
    q = s.box(8, 5.5, 14, AG["cream"], AG["cream_lo"], AG["cream_lo"], z0=12)
    s.poly([q(-8, 5.5, 10), q(-8, 0, 17), q(8, 0, 17), q(8, 5.5, 10)], AG["cream"])
    s.poly([q(8, -5.5, 10), q(8, 0, 17), q(8, 5.5, 10)], AG["cream_lo"])
    for ix in (-4, 0, 4):
        s.line([q(ix, 5.5, 0), q(ix, 5.5, 10)], AG["hide_lo"])
    s.poly([q(-6, 5.6, 2), q(4, 5.6, 2), q(4, 5.6, 5), q(-6, 5.6, 5)], AG["amber"])
    for ix in (-5, 5):
        x, y = p(ix, 7, -1)
        s.ell(x - 5, y - 5, x + 5, y + 5, AG["ink"])
        s.ell(x - 3, y - 3, x + 3, y + 3, AG["wood_hi"])
        s.ell(x - 1, y - 1, x + 1, y + 1, AG["ink"])
    return s.done()


def v_barge():
    """A narrowboat, roses on the cabin and somebody's washing on the roof. It stands in the water (maps/act3.py moor)."""
    s = Prop()
    s.box(17, 5, 4, AG["wood_lo"], AG["ink"], AG["ink"], z0=-2)
    s.box(16.5, 4.6, 1, AG["red_hi"], AG["red"], AG["hide_lo"], z0=2)
    p = s.box(11, 3.6, 7, AG["door_hi"], AG["door"], AG["iron"], z0=3, ox=2)
    s.box(11.6, 4, 1, AG["red_hi"], AG["red"], AG["red"], z0=10, ox=2)
    for ix in (-7, -1, 5):
        s.poly([p(ix, 3.7, 2), p(ix + 3, 3.7, 2), p(ix + 3, 3.7, 5), p(ix, 3.7, 5)], AG["window"])
        x, y = p(ix + 4.4, 3.7, 3.5)
        s.dot(round(x), round(y), AG["red_hi"])
        s.dot(round(x), round(y) + 1, AG["leaf_hi"])
    x, y = p(-6, 0, 8)
    s.rect(round(x), round(y) - 8, round(x) + 1, round(y), AG["iron"])
    s.line([(x, y - 8), (x + 1, y - 8)], AG["brass"])
    for k, c in enumerate(("cream", "blue_hi", "paper")):
        x, y = p(1 + k * 3, 0, 8)
        s.rect(round(x), round(y) - 4, round(x) + 2, round(y), AG[c])
    return s.done()


def v_fountain():
    s = Prop()
    s.box(9, 9, 5, AG["stone_hi"], AG["stone"], AG["stone_lo"])
    s.ell(10, 40, 38, 54, AG["water"])
    s.ell(14, 42, 34, 51, AG["water_hi"])
    s.rect(21, 24, 27, 48, AG["stone"])
    s.rect(21, 24, 23, 48, AG["stone_hi"])
    s.ell(14, 22, 34, 31, AG["stone"])
    s.ell(16, 22, 32, 28, AG["water_hi"])
    s.poly([(21, 24), (24, 9), (27, 24)], AG["leaf"])                                          # a fish, standing on its nose
    s.line([(22, 22), (24, 11)], AG["leaf_hi"])
    s.poly([(19, 7), (24, 12), (29, 7), (24, 9)], AG["leaf_hi"])
    return s.done()


def v_plinth():
    """FOUNDER, it says. There are two bolts and nobody on them."""
    s = Prop()
    s.box(9, 9, 4, AG["stone_hi"], AG["stone"], AG["stone_lo"])
    p = s.box(6.5, 6.5, 14, AG["stone_hi"], AG["stone"], AG["stone_lo"], z0=4)
    s.box(7.5, 7.5, 2, AG["stone_hi"], AG["stone"], AG["stone_lo"], z0=18)
    s.poly([p(-5, 6.5, 4), p(5, 6.5, 4), p(5, 6.5, 10), p(-5, 6.5, 10)], AG["brass"])
    s.line([p(-4, 6.5, 8), p(4, 6.5, 8)], AG["hide_lo"])
    s.line([p(-3, 6.5, 6), p(3, 6.5, 6)], AG["hide_lo"])
    for ix in (-3, 3):
        x, y = p(ix, 0, 16)
        s.ell(x - 2, y - 2, x + 2, y + 1, AG["leaf_hi"])
    return s.done()


def v_ledgers():
    """Ashgate, by name, in volumes."""
    s = Prop()
    p = s.box(8, 6, 7, AG["wood_hi"], AG["wood"], AG["wood_lo"])
    for k, (ix, h, c) in enumerate(((-5, 11, AG["red"]), (-1.5, 8, AG["blue"]), (2.5, 13, AG["leaf"]), (6, 6, AG["hide"]))):
        s.box(1.8, 4, h, AG["paper"], c, c, z0=7, ox=ix)
    x, y = p(-1, 3, 15)
    s.poly([(x - 7, y), (x, y - 3), (x + 7, y), (x, y + 4)], AG["paper"])
    s.line([(x, y - 3), (x, y + 4)], AG["cream_lo"])
    return s.done()


def v_desk():
    """A director's desk: leather, brass, one blotter and no papers."""
    s = Prop()
    p = s.box(8, 6, 10, AG["hide_hi"], AG["hide_lo"], AG["wood_lo"])
    s.poly([p(-6, -4, 10), p(6, -4, 10), p(6, 4, 10), p(-6, 4, 10)], AG["leaf"])
    for ix in (-5, 5):
        s.poly([p(ix - 2, 6, 2), p(ix + 2, 6, 2), p(ix + 2, 6, 8), p(ix - 2, 6, 8)], AG["hide"])
        x, y = p(ix, 6, 5)
        s.dot(round(x), round(y), AG["brass_hi"])
    x, y = p(-4, -1, 10)
    s.rect(round(x), round(y) - 8, round(x) + 1, round(y), AG["brass"])
    s.ell(x - 4, y - 12, x + 6, y - 7, AG["leaf_hi"])                                          # a banker's lamp
    s.line([(x - 3, y - 8), (x + 5, y - 8)], AG["lamp_hi"])
    s.flames.append((round(x) - 24, round(y) - 66 + 4))
    return s.done()


def p_pump():
    """A Board pump: a riveted cylinder, a brass band and a pressure dome, running flat out."""
    s = Prop()
    s.box(8, 8, 4, SW["metal_hi"], SW["metal"], SW["metal_lo"])
    s.rect(13, 22, 35, 50, LO["iron"])
    s.ell(13, 45, 35, 55, LO["iron"])
    s.rect(13, 22, 17, 49, LO["iron_hi"])
    s.rect(30, 22, 35, 49, hx({"c": "2e3038"})["c"])
    for y in (28, 42):
        s.rect(13, y, 35, y + 2, LAB["copper"])
        s.rect(13, y, 18, y + 2, LAB["copper_hi"])
    s.ell(13, 13, 35, 30, LAB["copper"])
    s.ell(15, 14, 26, 24, LAB["copper_hi"])
    s.rect(22, 8, 26, 14, LAB["copper_lo"])
    s.ell(19, 32, 27, 40, LO["lime"])
    s.line([(23, 36), (26, 34)], LO["red"])
    s.line([(35, 38), (42, 38), (42, 56)], SW["pipe_hi"], 3)
    return s.done()


def p_gauges():
    """The gauge board: twelve dials, all of them in the red."""
    s = Prop()
    p = s.box(8, 2, 26, SW["metal_hi"], SW["metal"], SW["metal_lo"], oy=-4)
    for i in range(3):
        for j in range(3):
            x, y = p(-5 + i * 5, 2, 21 - j * 7)
            s.ell(x - 3, y - 3, x + 3, y + 3, LAB["copper_lo"])
            s.ell(x - 2, y - 2, x + 2, y + 2, LO["lime"])
            s.line([(x, y), (x + 1, y - 2 + (i + j) % 2)], LO["red"])
    return s.done()


def p_locker():
    """The night shift's lockers. One name on all six."""
    s = Prop()
    p = s.box(8, 3, 24, SW["drum_hi"], SW["drum"], SW["drum_lo"], oy=-3)
    for a in (-2.6, 2.6):
        s.line([p(a, 3, 0), p(a, 3, 24)], SW["drum_lo"])
    for a in (-5.2, 0, 5.2):
        x, y = p(a, 3, 19)
        s.rect(round(x) - 1, round(y), round(x) + 1, round(y) + 1, LO["lime"])
        x, y = p(a + 1.4, 3, 11)
        s.dot(round(x), round(y), LAB["amber"])
    return s.done()


# --- Camps --------------------------------------------------------------------------------------

def t_tent():
    s = Prop()
    s.poly([(4, 52), (20, 22), (24, 60)], CANVAS["mid"])
    s.poly([(20, 22), (30, 18), (44, 48), (24, 60)], CANVAS["hi"])
    s.poly([(12, 55), (19, 32), (20, 58)], CANVAS["dark"])
    s.line([(20, 22), (24, 60)], CANVAS["lo"])
    s.line([(20, 22), (30, 18)], CANVAS["pole"], 2)
    s.line([(19, 24), (19, 18)], CANVAS["pole"], 2)
    s.line([(32, 28), (36, 51)], CANVAS["mid"])
    s.poly([(20, 18), (27, 15), (20, 13)], CANVAS["red"])
    return s.done()


def t_fire():
    """A campfire in a ring of stones, a kettle beside it."""
    s = Prop()
    s.ell(11, 47, 37, 61, CANVAS["ash"])
    s.line([(16, 56), (31, 50)], WW["bark"], 3)
    s.line([(17, 50), (31, 57)], WW["bark_hi"], 3)
    s.poly([(17, 53), (20, 43), (23, 47), (25, 36), (28, 45), (31, 42), (31, 53), (24, 56)], CANVAS["ember"])
    s.poly([(20, 53), (22, 47), (25, 42), (28, 48), (28, 53), (24, 55)], FLAME["flame"])
    s.poly([(23, 53), (25, 47), (26, 53)], FLAME["flame_hi"])
    s.flames.append((0, -14))
    for x, y in ((12, 53), (16, 58), (23, 60), (31, 58), (36, 53), (33, 49), (15, 49)):
        s.ell(x - 2, y - 2, x + 2, y + 1, GR["stone"])
    return s.done()


def t_sign():
    """A fingerpost: three ways, none of them recommended."""
    s = Prop()
    s.rect(23, 18, 25, 57, CANVAS["pole"])
    for y, pts in ((21, ((12, 21), (31, 21), (31, 27), (12, 27), (8, 24))), (29, ((17, 29), (36, 29), (40, 32), (36, 35), (17, 35))),
                   (37, ((14, 37), (30, 37), (30, 42), (14, 42), (10, 39.5)))):
        s.poly(list(pts), CANVAS["sign"])
        s.line([(16, y + 3), (28, y + 3)], CANVAS["sign_lo"])
    s.ell(19, 54, 29, 60, WW["dirt_lo"])
    return s.done()


def t_bed():
    """A camp cot with a grey blanket."""
    s = Prop()
    legs(s, 5, 7, 4, CANVAS["pole"])
    s.box(5.5, 7.5, 2.5, CANVAS["linen"], CANVAS["pole"], CANVAS["pole"], z0=4)
    s.box(5.7, 4.5, 2, CU["fabric"], CU["fabric_lo"], CU["fabric_lo"], z0=6, oy=3)
    s.box(3.5, 1.6, 2, CANVAS["linen"], CANVAS["linen_lo"], CANVAS["linen_lo"], z0=6.5, oy=-5)
    return s.done()


# --- Chairs for the other sets' tables ----------------------------------------------------------

def _chair(back_oy, seat, wood, wood_lo, height=16):
    """A plain chair: seat colour, frame colours. back_oy says which side its back is on."""
    s = Prop()

    def back():
        p = s.box(4, 0.8, height, wood, wood, wood_lo, oy=back_oy)
        s.poly([p(-2.8, 0.8, height - 6), p(2.8, 0.8, height - 6), p(2.8, 0.8, height - 2), p(-2.8, 0.8, height - 2)], seat)
    if back_oy < 0:
        back()
    for ox, oy in ((-3, -3), (3, -3), (-3, 3), (3, 3)):
        s.box(0.7, 0.7, 6, wood_lo, wood_lo, wood_lo, ox=ox, oy=oy)
    s.box(4, 4, 2, seat, wood, wood_lo, z0=6)
    if back_oy > 0:
        back()
    return s.done()


def _office_chair(back_oy):
    """A swivel chair on five castors. One of them works."""
    s = Prop()

    def back():
        p = s.box(4, 1, 11, CU["blue"], CU["blue"], CU["base"], z0=9, oy=back_oy)
        s.line([p(-4, 1, 11), p(4, 1, 11)], CU["trim_lo"])
    for ox, oy in ((-4, 0), (4, 0), (0, -4), (0, 4)):
        s.box(0.8, 0.8, 1.5, CU["metal_hi"], CU["metal"], CU["void"], ox=ox, oy=oy)
    s.box(1, 1, 6, CU["metal_hi"], CU["metal"], CU["metal"], z0=1)
    if back_oy < 0:
        back()
    s.box(4.5, 4.5, 2.5, CU["blue"], CU["fabric_lo"], CU["base"], z0=7)
    if back_oy > 0:
        back()
    return s.done()


def b_chair():
    return _office_chair(-4)


def b_chair_back():
    return _office_chair(4)


def s_chair():
    return _chair(-3.5, SR["blue"], SR["birch"], SR["birch_lo"])


def s_chair_back():
    return _chair(3.5, SR["blue"], SR["birch"], SR["birch_lo"])


def a_chair():
    return _chair(-3.5, AR["green_hi"], AR["cab_hi"], AR["cab_lo"], 18)


def a_chair_back():
    return _chair(3.5, AR["green_hi"], AR["cab_hi"], AR["cab_lo"], 18)


DRESSING = {f.__name__: f for f in (
    m_table, m_bookcase, m_armchair, m_piano, m_sideboard, m_horse,
    k_range, k_block, k_shelf, k_barrel, k_tub, k_sacks,
    i_ice, i_block, i_sledge, i_swan,
    o_tomb, o_urn, o_pew,
    a_cabinet, a_index, a_table, a_papers,
    c_scaffold, c_mixer, c_bricks, c_trestle, c_drum,
    s_bed, s_kitchen, s_wardrobe, s_trolley, s_bin,
    d_conveyor, d_canteen,
    b_table, b_server, b_vending,
    w_pipe, w_barrel, w_mushroom, w_junk,
    g_statue, g_bench, g_grave, g_planter,
    y_logs, y_stone, y_kennel, y_kiln, y_stump,
    l_vat, l_console, l_bench, l_turbine,
    f_haystack, f_cart, f_rail_x, f_rail_y, f_trough, f_stake, f_theodolite, f_well, f_cabbages, f_sign, f_cow,
    p_pump, p_gauges, p_locker,
    t_tent, t_fire, t_sign, t_bed,
    v_lamp, v_lamp_off, v_bell, v_stall_red, v_stall_blue, v_trunks, v_handcart, v_barricade, v_notice, v_bollard, v_crane, v_crates, v_rail_x, v_rail_y,
    v_postbox, v_wagon, v_barge, v_fountain, v_plinth, v_ledgers, v_desk,
    m_armchair_back, m_chair, m_chair_back, o_pew_back,
    b_chair, b_chair_back, s_chair, s_chair_back, a_chair, a_chair_back)}


if __name__ == "__main__":
    cols = 13
    rows = -(-len(DRESSING) // cols)
    sheet = Image.new("RGBA", (cols * 48, rows * 64), (70, 74, 82, 255))
    for i, make in enumerate(DRESSING.values()):
        sheet.alpha_composite(make().img, (i % cols * 48, i // cols * 64))
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(sys.argv[1])
