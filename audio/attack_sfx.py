"""The sounds of the attacks: every class's swing, spell, dodge and buff, every mob's blow and shot, every boss
routine. sfx.py renders them with the rest (`python3 audio/sfx.py swing_lance mob_bite`); which attack plays
which is game/systems/audio/attack_sounds.gd.

House style as in sfx.py: things, not notes. Each one is built from what the attack is made of (a chair, a
lute's body, wet paper), so you can tell them apart with your eyes shut, and none of them can be hummed.
`v` is which take.
"""
import numpy as np

from synth import SR, lowpass
from foley import (BELL, GLASS, METAL, PLATE, STONE, WOOD, T, air, at, band, buf, burst, chip, debris, drive, drone,
                   room, splinter, struck, swell, thump, unit)


# ------------------------------------------------------------------ more building blocks
def grind(sec, lo, hi, seed, rough=24, peak=.5):
    """Something heavy dragged: noise that catches and lets go."""
    return band(sec, lo, hi, seed) * (.45 + .55 * np.abs(band(sec, 4, rough, seed + 1))) * swell(sec, peak, 1.2)


def growl(sec, rate, seed, lo=120, hi=700, peak=.4):
    """A throat: noise chopped by an uneven flutter."""
    t = T(sec)
    flap = .5 + .5 * np.sin(2 * np.pi * rate * t + 2 * np.sin(2 * np.pi * 6 * t))
    return unit((band(sec, lo, hi, seed) + .35 * band(sec, hi, hi * 2.6, seed + 1)) * flap * swell(sec, peak, 1.3))


def strings(freqs, sec, k, seed):
    """Slack gut strings slapped over a wooden box: more box than string."""
    out = np.zeros(int(sec * SR))
    for i, f in enumerate(freqs):
        at(out, struck(f, sec, k, [(1, 1, 1), (2, .6, 1.4), (3, .4, 1.9), (4, .22, 2.6), (5, .12, 3.2)], seed + i, .006), i * .009, .8)
    return unit(out)


def rustle(sec, count, lo, hi, seed, peak=.4):
    """Paper or leaves: many small dry flicks inside one movement."""
    rng = np.random.default_rng(seed)
    out = np.zeros(int(sec * SR))
    shape = swell(sec, peak, 1.2)
    for i in range(count):
        t0 = rng.random() * sec * .9
        at(out, burst(.035, lo * rng.uniform(.8, 1.3), hi, 110, seed + i), t0, .3 + .7 * shape[int(t0 * SR)])
    return unit(out + .35 * band(sec, lo, hi, seed + 99) * shape)


def splat(sec, seed, lo=180, hi=1300):
    """Something wet arriving."""
    out = buf(sec)
    at(out, burst(sec * .7, lo, hi, 24, seed), 0, 1.0)
    rng = np.random.default_rng(seed)
    for i in range(7):  # it comes apart
        at(out, band(.05, lo * 1.5, hi * 1.6, seed + 10 + i) * swell(.05, .3, 1.5), .02 + rng.random() * sec * .6, rng.uniform(.2, .55))
    return unit(out)


def rattle(sec, count, f, partials, k, seed, bunch=1.3):
    """Loose parts knocking together."""
    rng = np.random.default_rng(seed)
    out = buf(sec)
    for i in range(count):
        t0 = sec * .8 * rng.random() ** bunch
        at(out, struck(f * rng.uniform(.75, 1.35), .09, k, partials, seed + i), t0, rng.uniform(.3, 1) * (1 - .6 * t0 / sec))
    return unit(out)


def whoosh(sec, lo, hi, seed, body=0.0, body_f=90, **kw):
    """A swing with some weight behind it."""
    out = air(sec, lo, hi, seed, **kw)
    if body:
        at(out, thump(body_f, sec * .7, 18), sec * .3, body)
    return out


# ------------------------------------------------------------------ class swings (AttackLook.KINDS)
def swing_chair(v=0):
    out = buf(.34)
    at(out, air(.24, 260, 1500, 1000 + 10 * v), 0, .8)
    at(out, rattle(.26, 7, 640 + 40 * v, METAL, 34, 1005 + 20 * v), .05, 1.0)   # the hinges
    return room(out, .12, .1)


def swing_fist(v=0):
    out = buf(.18)
    at(out, air(.14, 500, 1900, 1050 + 10 * v, .5), 0, .7)
    at(out, burst(.07, 250, 1600, 60, 1056 + v), .06, .7)                      # a sleeve snapping straight
    return out


def swing_hammer(v=0):
    out = buf(.42)
    at(out, whoosh(.36, 130, 850, 1070 + 10 * v, .8, 70, peak=.6), 0, 1.0)
    at(out, struck(210 + 12 * v, .14, 34, WOOD, 1076 + v), .02, .25)            # the haft in your hands
    return drive(out, 1.4)


def swing_broad(v=0):
    out = buf(.36)
    at(out, air(.28, 330, 1900, 1090 + 10 * v, .5), 0, 1.0)
    at(out, struck(930 + 60 * v, .32, 11, METAL, 1096 + v), .04, .24)           # a long blade, singing a little
    return room(out, .14, .1)


def swing_cleave(v=0):
    out = buf(.46)
    at(out, air(.42, 200, 2300, 1110 + 10 * v, .6), 0, 1.0)
    at(out, thump(78, .24, 15), .16, .6)
    at(out, struck(610 + 40 * v, .3, 12, METAL, 1116 + v), .12, .16)
    return room(drive(out, 1.5), .18, .14)


def swing_reave(v=0):
    out = buf(.34)
    for i in range(3):                                                         # three ragged edges
        at(out, air(.2, 420 + 160 * i, 2600 + 300 * i, 1130 + 10 * v + i * 3, .5), i * .035, .6)
    at(out, burst(.16, 300, 2600, 22, 1145 + v) * (.5 + .5 * band(.16, 20, 90, 1148 + v)), .08, .6)
    return drive(out, 1.5)


def swing_flourish(v=0):
    out = buf(.34)
    at(out, air(.16, 900, 3800, 1160 + 10 * v, .4), 0, .7)                     # silk
    at(out, air(.2, 600, 3000, 1166 + 10 * v, .5), .09, .9)                    # and then the blade
    at(out, struck(1500 + 120 * v, .18, 20, METAL, 1172 + v), .12, .1)
    return out


def swing_finale(v=0):
    out = buf(.6)
    at(out, air(.42, 180, 2600, 1180 + 10 * v, .75), 0, .9)
    at(out, thump(62, .3, 11), .3, 1.0)
    at(out, burst(.2, 300, 3000, 22, 1186 + v), .3, .7)
    at(out, struck(520, .28, 11, PLATE, 1188 + v), .3, .22)
    return room(drive(out, 1.7), .3, .2)


def swing_lance(v=0):
    out = buf(.24)
    at(out, air(.17, 1100, 4200, 1200 + 10 * v, .2), 0, .9)
    at(out, struck(1180 + 90 * v, .2, 20, METAL, 1206 + v), .01, .2)
    at(out, burst(.07, 250, 1200, 50, 1208 + v), .03, .4)                      # the boot behind it
    return out


def swing_fang(v=0):
    out = buf(.17)
    at(out, air(.13, 1300, 5000, 1220 + 10 * v, .35), 0, .9)
    at(out, burst(.05, 2200, 7500, 90, 1226 + v), .04, .35)
    return out


def swing_backstab(v=0):
    out = buf(.36)
    at(out, air(.2, 250, 900, 1240 + 10 * v, .8), 0, .5)                       # the step in
    at(out, air(.1, 1200, 5200, 1246 + 10 * v, .3), .16, 1.0)
    at(out, struck(1650, .16, 26, METAL, 1252 + v), .18, .2)
    return out


def swing_shade(v=0):
    out = buf(.3)
    dark = lowpass(air(.28, 300, 1500, 1260 + 10 * v, .5), 1400)
    at(out, dark, 0, 1.0)
    at(out, air(.09, 1800, 4600, 1266 + 10 * v, .4), .08, .35)
    return room(out, .3, .28, 1500)


def swing_filch(v=0):
    out = buf(.24)
    at(out, air(.13, 900, 3400, 1280 + 10 * v, .4), 0, .8)
    at(out, rattle(.14, 4, 2300 + 150 * v, METAL, 40, 1286 + 9 * v), .06, .6)  # somebody else's change
    at(out, burst(.08, 500, 2200, 50, 1290 + v), .05, .4)
    return out


def swing_kick(v=0):
    out = buf(.3)
    at(out, whoosh(.26, 280, 1700, 1300 + 10 * v, .35, 105, peak=.55), 0, .9)
    at(out, burst(.09, 300, 1900, 42, 1306 + v) * .8, .11, .7)                  # trouser leg
    return out


def swing_palm(v=0):
    out = buf(.36)
    at(out, air(.3, 170, 1300, 1320 + 10 * v, .35), 0, 1.0)
    at(out, thump(96 + 5 * v, .18, 22), .08, .6)
    at(out, burst(.2, 400, 1800, 18, 1326 + v), .09, .35)
    return room(out, .2, .16)


def swing_flurry(v=0):
    out = buf(.15)
    at(out, air(.1, 700, 2500, 1340 + 10 * v, .5), 0, .6)
    at(out, burst(.05, 400, 2600, 85, 1346 + v), .04, .9)
    return out


def swing_iron(v=0):
    out = buf(.32)
    at(out, air(.2, 200, 1000, 1360 + 10 * v, .7), 0, .8)
    at(out, thump(84 + 5 * v, .2, 19), .12, .9)
    at(out, struck(270 + 18 * v, .18, 26, PLATE, 1366 + v), .12, .35)           # a fist like a flat iron
    return drive(out, 1.6)


def swing_slosh(v=0):
    out = buf(.4)
    at(out, air(.24, 300, 1400, 1380 + 10 * v, .5), 0, .7)
    for i, t0 in enumerate((.06, .17, .25)):                                   # the bottle comes too
        at(out, band(.12, 260, 900 + 90 * v, 1386 + i + 5 * v) * swell(.12, .35, 1.6), t0, .8 - .15 * i)
    at(out, struck(1350 + 60 * v, .1, 38, GLASS, 1396 + v), .1, .16)
    return out


def swing_needle(v=0):
    out = buf(.13)
    at(out, air(.08, 2200, 6800, 1400 + 10 * v, .3), 0, .8)
    at(out, burst(.035, 700, 3200, 120, 1406 + v), .03, .6)
    return out


def swing_lute(v=0):
    out = buf(.5)
    at(out, air(.18, 280, 1500, 1420 + 10 * v, .6), 0, .6)
    at(out, struck(168 + 10 * v, .22, 24, WOOD, 1426 + v), .08, .9)             # the box
    at(out, strings([98, 146.8, 147.9 + v, 207], .42, 9, 1430 + 7 * v), .08, .5)
    at(out, burst(.05, 900, 5000, 80, 1440 + v), .08, .4)
    return room(drive(out, 1.7), .25, .18)


def swing_drum(v=0):
    out = buf(.46)
    at(out, burst(.03, 700, 4000, 120, 1450 + v), .03, .5)
    at(out, thump(88 + 5 * v, .4, 10), .03, 1.0)                               # skin
    at(out, struck(176 + 9 * v, .26, 17, [(1, 1, 1), (1.59, .7, 1.2), (2.14, .5, 1.5), (2.65, .3, 1.9)], 1456 + v), .03, .6)
    at(out, burst(.14, 300, 1900, 22, 1460 + v), .03, .9)
    return room(drive(out, 2.6), .3, .22)


# ------------------------------------------------------------------ spells and throws
def cast_arcane(v=0):
    """Pressure, not sparkle: the air in the room moves over by an inch."""
    out = buf(.5)
    at(out, air(.2, 500, 3200, 1500 + 10 * v, .85), 0, .6)
    at(out, thump(92 + 6 * v, .26, 16), .16, .8)
    at(out, struck(415 + 30 * v, .32, 12, GLASS, 1506 + v, .04), .16, .28)
    at(out, burst(.26, 900, 4800, 16, 1510 + v), .16, .5)
    return room(drive(out, 1.4), .3, .22)


def cast_grave(v=0):
    out = buf(.65)
    at(out, lowpass(air(.5, 220, 1100, 1520 + 10 * v, .4), 1300), 0, .8)        # a breath from under a lid
    at(out, growl(.4, 19 + 2 * v, 1526 + 10 * v, 160, 620), .06, .4)
    at(out, struck(196 + 9 * v, .3, 14, STONE, 1530 + v), .1, .4)
    return room(drive(out, 1.4), .6, .35, 1500)


def cast_stone(v=0):
    out = buf(.5)
    at(out, grind(.22, 160, 1100, 1540 + 10 * v, peak=.8), 0, .5)
    at(out, thump(74 + 5 * v, .3, 14), .17, 1.0)
    at(out, chip(330 + 35 * v, .22, 20, 1546 + v), .17, .8)
    at(out, debris(.3, 7, 500, 1500, 50, 1550 + 10 * v, chip), .2, .4)
    return room(drive(out, 1.7), .3, .22)


def cast_note(v=0):
    """A lute body used as a weapon: a choked chord and the air it shoves."""
    out = buf(.55)
    at(out, strings([110 + 2 * v, 164.8, 220 + 3 * v, 233], .48, 8, 1560 + 7 * v), 0, .55)
    at(out, struck(190 + 12 * v, .14, 32, WOOD, 1570 + v), 0, .6)
    at(out, thump(100, .24, 18), .02, .7)
    at(out, air(.3, 300, 1700, 1574 + 10 * v, .25), .02, .45)
    return room(drive(out, 2.0), .35, .22)


def cast_page(v=0):
    out = buf(.34)
    at(out, burst(.09, 900, 5200, 42, 1590 + v) * (.4 + .6 * np.abs(band(.09, 40, 160, 1592 + v))), 0, 1.0)  # torn out
    at(out, rustle(.24, 9, 1100, 5200, 1595 + 20 * v, .3), .07, .6)
    return room(out, .14, .1)


def cast_chi(v=0):
    out = buf(.5)
    at(out, air(.2, 180, 900, 1610 + 10 * v, .9), 0, .6)
    at(out, thump(66 + 4 * v, .32, 12), .17, 1.0)
    at(out, air(.3, 220, 1500, 1616 + 10 * v, .15), .17, .9)
    return room(drive(out, 1.5), .35, .24)


def cast_coins(v=0):
    out = buf(.7)
    at(out, thump(84, .24, 16), .02, .8)
    at(out, burst(.12, 400, 2600, 34, 1630), .02, .6)
    at(out, rattle(.6, 16, 2100, METAL, 26, 1634, 1.6), .03, .7)
    return room(out, .3, .16, 4500)


def cast_blood(v=0):
    out = buf(.46)
    at(out, air(.3, 260, 2100, 1650 + 10 * v, .5), 0, .9)
    at(out, splat(.28, 1656 + 20 * v, 220, 1500), .13, .7)
    return room(drive(out, 1.4), .2, .16)


def throw(v=0):
    out = buf(.26)
    at(out, burst(.08, 300, 1700, 45, 1670 + v), 0, .6)                        # the arm
    at(out, air(.24, 350, 1500, 1674 + 10 * v, .35), .02, .9)
    return out


def throw_knife(v=0):
    out = buf(.24)
    at(out, struck(1900 + 150 * v, .16, 26, METAL, 1690 + v), 0, .22)
    at(out, air(.2, 1500, 5200, 1694 + 10 * v, .2), .01, .9)
    return out


def set_trap(v=0):
    out = buf(.5)
    for i, t0 in enumerate((0, .07, .14, .2)):                                 # a spring being wound back
        at(out, struck(820 + 50 * i, .05, 60, METAL, 1710 + i), t0, .3 + .08 * i)
    at(out, struck(300, .22, 22, PLATE, 1716), .27, .7)
    at(out, thump(100, .18, 26), .27, .7)
    at(out, burst(.1, 300, 1800, 40, 1718), .27, .4)
    return room(out, .2, .15)


def scry(v=0):
    out = buf(.8)
    at(out, lowpass(air(.7, 350, 1700, 1730, .6), 2000), 0, .8)
    at(out, struck(330, .5, 7, GLASS, 1736, .04), .3, .22)
    return room(out, .7, .35, 2200)


def call_beasts(v=0):
    """A bin lid, and what lives in it."""
    out = buf(.75)
    at(out, struck(240, .4, 11, PLATE, 1750), 0, .7)
    at(out, burst(.08, 500, 3500, 50, 1751), 0, .6)
    for i in range(7):                                                         # claws on metal
        at(out, struck(900 + 130 * (i % 3), .05, 70, METAL, 1754 + i), .16 + i * .06, .35)
    at(out, growl(.32, 38, 1764, 260, 1200), .3, .55)
    return room(drive(out, 1.5), .3, .2)


# ------------------------------------------------------------------ buffs (AttackLook.AURAS)
def aura_roar():
    out = buf(.85)
    at(out, growl(.7, 27, 1800, 150, 900, .35), 0, .9)
    for t0 in (0, .2):                                                         # fist on breastplate
        at(out, thump(72, .3, 13), t0, 1.0)
        at(out, struck(300, .2, 20, PLATE, 1804), t0, .35)
    return room(drive(out, 2.0), .5, .28, 2000)


def aura_scope():
    out = buf(.6)
    creak = band(.4, 240, 1100, 1820) * (.5 + .5 * np.sign(np.sin(2 * np.pi * np.cumsum(np.linspace(18, 44, int(.4 * SR))) / SR)))
    at(out, lowpass(creak, 1500) * swell(.4, .7, 1.2), 0, .7)                   # the bow, drawn slowly
    at(out, struck(150, .16, 26, WOOD, 1824), .4, .6)
    return room(out, .2, .15)


def aura_blood():
    out = buf(.85)
    for t0, g in ((0, 1), (.16, .7), (.46, 1), (.62, .7)):
        at(out, thump(58, .26, 16), t0, g)
        at(out, burst(.12, 110, 600, 32, 1840), t0, g * .7)
    at(out, air(.5, 250, 1300, 1842, .6), .1, .3)
    return room(drive(out, 2.0), .3, .2, 1600)


def aura_stone():
    out = buf(.75)
    at(out, grind(.45, 130, 900, 1860, peak=.7), 0, .6)
    at(out, thump(58, .4, 11), .4, 1.0)
    at(out, chip(240, .3, 16, 1864), .4, .7)
    return room(drive(out, 1.7), .4, .25, 1900)


def aura_ward():
    out = buf(.75)
    at(out, air(.4, 400, 2200, 1880, .8), 0, .5)
    at(out, struck(233, .5, 7, GLASS, 1884, .05), .26, .45)
    at(out, struck(156, .45, 9, PLATE, 1886), .26, .3)
    at(out, thump(80, .3, 13), .26, .7)
    return room(drive(out, 1.3), .5, .3)


def aura_breath():
    """In, and out."""
    out = buf(1.05)
    at(out, air(.42, 350, 1500, 1900, .6), 0, .45)
    at(out, lowpass(air(.6, 220, 1000, 1906, .25), 1500), .42, .8)
    return room(out, .5, .28, 2000)


def aura_lamp():
    out = buf(.6)
    at(out, struck(420, .16, 28, METAL, 1920), 0, .6)                          # the breaker
    at(out, thump(82, .26, 16), .01, .9)
    at(out, burst(.1, 400, 3200, 45, 1922), 0, .6)
    hum = sum(np.sin(2 * np.pi * 100 * k * T(.45)) / k for k in (1, 2, 3, 5, 7))
    at(out, unit(hum) * swell(.45, .2, 1.4), .06, .16)
    return room(drive(out, 1.5), .5, .3)


def aura_smoke():
    out = buf(.8)
    at(out, thump(110, .14, 30), 0, .7)
    at(out, burst(.1, 400, 2600, 40, 1940), 0, .7)
    at(out, band(.75, 700, 3600, 1942) * np.exp(-T(.75) * 5) * np.minimum(1, T(.75) / .05), .02, .5)
    return room(out, .3, .2)


def aura_wind():
    out = buf(.6)
    at(out, air(.5, 350, 2400, 1960, .4), 0, .9)
    for i in range(3):
        at(out, burst(.07, 250, 1300, 50, 1966 + i), .08 + i * .11, .45)
    return room(out, .2, .15)


def aura_venom():
    out = buf(.65)
    at(out, struck(1500, .08, 44, GLASS, 1980), 0, .25)
    for i, t0 in enumerate((.05, .17, .26, .38)):
        at(out, band(.1, 350, 1500, 1982 + i) * swell(.1, .3, 1.8), t0, .7 - .1 * i)
    at(out, burst(.45, 2200, 6500, 7, 1990), .1, .22)                          # it doesn't agree with the arrowheads
    return room(out, .2, .14)


def aura_song():
    out = buf(1.1)
    at(out, strings([110, 164.8, 220], .9, 4, 2000), 0, .4)
    at(out, struck(175, .16, 28, WOOD, 2006), 0, .5)
    at(out, thump(72, .4, 10), 0, .7)
    at(out, drone([45, 52, 57], 1.0, 1100, .2, .5), .05, .4)
    return room(out, .6, .3)


# ------------------------------------------------------------------ dodges and dashes (AttackLook.WAKES)
def dodge_wind(v=0):
    return air(.3, 260, 2000, 2100 + 10 * v, .3)


def dodge_leaves(v=0):
    out = buf(.36)
    at(out, air(.26, 280, 1400, 2110 + 10 * v, .35), 0, .7)
    at(out, rustle(.32, 14, 900, 4200, 2116 + 30 * v, .4), .02, .6)
    return out


def dodge_shade(v=0):
    return room(lowpass(air(.32, 250, 1300, 2130 + 10 * v, .7), 1300), .35, .35, 1400)


def dodge_arcane(v=0):
    out = buf(.42)
    at(out, air(.16, 500, 3600, 2140 + 10 * v, .95), 0, .8)                    # gone
    at(out, thump(98, .18, 22), .18, .7)                                       # and there
    at(out, burst(.18, 700, 4200, 24, 2146 + v), .18, .6)
    return room(out, .3, .25)


def dodge_fire(v=0):
    out = buf(.5)
    at(out, air(.18, 350, 2600, 2160 + 10 * v, .9), 0, .7)
    at(out, burst(.36, 220, 2200, 9, 2166 + v) * (.7 + .3 * band(.36, 10, 40, 2168 + v)), .14, .9)
    at(out, thump(76, .24, 15), .14, .7)
    return room(drive(out, 1.4), .3, .2)


def dodge_stone(v=0):
    out = buf(.36)
    at(out, thump(74, .26, 15), 0, 1.0)
    at(out, grind(.3, 180, 1300, 2180 + 10 * v, peak=.3), .02, .7)
    return room(drive(out, 1.5), .2, .16)


def dodge_coins(v=0):
    out = buf(.36)
    at(out, air(.24, 320, 1600, 2200 + 10 * v, .35), 0, .5)
    at(out, rattle(.28, 8, 2200, METAL, 30, 2206 + 10 * v), .05, .9)
    return out


def dodge_notes(v=0):
    out = buf(.38)
    at(out, air(.24, 320, 1700, 2220 + 10 * v, .35), 0, .8)
    at(out, struck(210 + 20 * v, .12, 34, WOOD, 2226 + v), .12, .35)            # the lute bumps your back
    at(out, strings([147 + 6 * v, 196], .24, 14, 2228 + 5 * v), .12, .2)
    return out


def dodge_paper(v=0):
    out = buf(.32)
    at(out, air(.2, 400, 2000, 2240 + 10 * v, .4), 0, .5)
    at(out, rustle(.3, 13, 1300, 5600, 2246 + 30 * v, .35), 0, .8)
    return out


def dodge_steel(v=0):
    out = buf(.34)
    at(out, air(.22, 420, 2300, 2260 + 10 * v, .35), 0, .8)
    at(out, rattle(.24, 8, 1150, METAL, 34, 2266 + 10 * v), .04, .85)            # mail
    return out


def dodge_slosh(v=0):
    out = buf(.42)
    at(out, burst(.12, 200, 900, 34, 2280 + v), .05, .7)                       # a stagger
    at(out, burst(.12, 200, 900, 36, 2282 + v), .22, .5)
    for i, t0 in enumerate((.1, .2)):
        at(out, band(.13, 260, 950, 2284 + i + 5 * v) * swell(.13, .35, 1.6), t0, .7)
    return out


def dodge_heavy(v=0):
    out = buf(.42)
    at(out, air(.32, 180, 1000, 2300 + 10 * v, .5), 0, .8)
    for i, t0 in enumerate((0, .13, .25)):                                     # running at somebody
        at(out, thump(86, .13, 26), t0, .8)
        at(out, burst(.09, 220, 1200, 42, 2306 + i), t0, .6)
    return drive(out, 1.5)


# ------------------------------------------------------------------ mobs: what a blow is made of (MobFx.STRIKES)
def mob_bite(v=0):
    out = buf(.24)
    at(out, growl(.13, 44 + 4 * v, 2400 + 10 * v, 260, 1100, .7), 0, .6)
    at(out, struck(640 + 60 * v, .06, 62, WOOD, 2406 + v), .11, .9)             # teeth meeting
    at(out, burst(.05, 900, 4200, 80, 2408 + v), .11, .6)
    return room(out, .12, .1)


def mob_claw(v=0):
    out = buf(.26)
    for i in range(3):
        at(out, air(.12, 800 + 200 * i, 3600, 2420 + 10 * v + 4 * i, .5), .03 * i, .7)
    at(out, burst(.14, 700, 3600, 30, 2434 + v) * np.abs(band(.14, 30, 140, 2436 + v)), .06, .6)
    return out


def mob_sting(v=0):
    out = buf(.24)
    t = T(.2)
    wings = lowpass(np.sign(np.sin(2 * np.pi * (165 + 14 * v) * t)), 1800) * (.6 + .4 * band(.2, 20, 80, 2450 + v))
    at(out, unit(wings) * swell(.2, .6, 1.3), 0, .3)
    at(out, air(.18, 1200, 4600, 2454 + 10 * v, .7), 0, .6)
    at(out, burst(.03, 1600, 6000, 130, 2460 + v), .14, .6)
    return out


def mob_stab(v=0):
    out = buf(.24)
    at(out, air(.16, 700, 3200, 2470 + 10 * v, .3), 0, .9)
    at(out, struck(980 + 80 * v, .16, 26, METAL, 2476 + v), .03, .24)
    return room(out, .1, .08)


def mob_slash(v=0):
    out = buf(.36)
    at(out, air(.3, 260, 2200, 2490 + 10 * v, .5), 0, 1.0)
    at(out, struck(700 + 55 * v, .26, 15, METAL, 2496 + v), .08, .18)
    return room(out, .16, .12)


def mob_blunt(v=0):
    out = buf(.32)
    at(out, air(.22, 200, 1000, 2510 + 10 * v, .6), 0, .8)
    at(out, struck(230 + 20 * v, .15, 28, WOOD, 2516 + v), .12, .6)
    at(out, thump(92 + 6 * v, .18, 22), .12, .7)
    return room(drive(out, 1.4), .14, .12)


def mob_stone(v=0):
    out = buf(.46)
    at(out, grind(.2, 150, 900, 2530 + 10 * v, peak=.8), 0, .5)
    at(out, thump(66 + 4 * v, .3, 13), .14, 1.0)
    at(out, chip(270 + 25 * v, .24, 18, 2536 + v), .14, .9)
    return room(drive(out, 1.8), .25, .2)


def mob_wood(v=0):
    out = buf(.36)
    at(out, air(.18, 240, 1200, 2550 + 10 * v, .6), 0, .6)
    at(out, struck(190 + 18 * v, .22, 20, WOOD, 2556 + v), .1, 1.0)
    at(out, splinter(520 + 50 * v, .14, 32, 2560 + v), .1, .5)
    return room(drive(out, 1.5), .18, .15)


def mob_leaves(v=0):
    out = buf(.38)
    at(out, rustle(.34, 20, 700, 4000, 2570 + 40 * v, .45), 0, 1.0)
    at(out, air(.26, 240, 1300, 2576 + 10 * v, .5), .02, .7)
    at(out, struck(340 + 30 * v, .06, 56, WOOD, 2580 + v), .16, .4)             # a twig
    return out


def mob_paper(v=0):
    out = buf(.32)
    at(out, rustle(.2, 10, 1000, 5000, 2590 + 40 * v, .6), 0, .7)
    at(out, burst(.09, 450, 3200, 46, 2596 + v), .12, 1.0)                     # a ream, edge on
    at(out, thump(120, .1, 36), .12, .4)
    return room(out, .12, .1)


def mob_ooze(v=0):
    out = buf(.38)
    at(out, lowpass(air(.2, 180, 800, 2610 + 10 * v, .7), 1000), 0, .6)
    at(out, splat(.3, 2616 + 20 * v, 160, 1100), .08, 1.0)
    at(out, thump(88 + 6 * v, .16, 24), .08, .6)
    return room(drive(out, 1.5), .16, .14)


def mob_ember(v=0):
    out = buf(.36)
    at(out, air(.2, 300, 1900, 2630 + 10 * v, .5), 0, .7)
    at(out, burst(.3, 260, 2400, 12, 2636 + v), .05, .8)
    at(out, debris(.34, 14, 1400, 3600, 90, 2640 + 12 * v, splinter), .04, 1.1)    # it spits
    return room(out, .15, .12)


def mob_spirit(v=0):
    out = buf(.46)
    at(out, lowpass(air(.42, 300, 1700, 2660 + 10 * v, .5), 1900), 0, 1.0)
    at(out, struck(270 + 21 * v, .34, 10, GLASS, 2666 + v, .06), .12, .16)
    return room(out, .5, .4, 1700)


# what a blow does besides
def mob_slam(v=0):
    """Something heavy meets the floor."""
    out = buf(.55)
    at(out, thump(54 + 4 * v, .5, 9), 0, 1.2)
    at(out, burst(.28, 140, 1300, 15, 2680 + v), 0, 1.0)
    at(out, debris(.4, 8, 450, 1500, 48, 2684 + 14 * v, chip), .06, .28)
    return room(drive(out, 2.2), .35, .24, 2000)


def mob_run(v=0):
    """Feet, coming your way."""
    out = buf(.62)
    for i in range(5):
        t0 = i * .105 + (.012 if i % 2 else 0)
        at(out, thump(80 + 6 * (i % 2), .14, 25), t0, .6 + .1 * i)
        at(out, burst(.1, 200, 1300, 38, 2700 + i + 7 * v), t0, .4 + .09 * i)
    at(out, air(.55, 200, 1100, 2712 + 10 * v, .8), 0, .4)
    return drive(out, 1.6)


def mob_whirl(v=0):
    """Round and round: four passes of the same thing."""
    out = buf(1.05)
    for i in range(4):
        at(out, air(.3, 260, 1700 - 120 * i, 2720 + 10 * v + 3 * i, .5), i * .23, .95 - .12 * i)
    at(out, grind(.9, 140, 700, 2736 + 5 * v, peak=.3), 0, .3)
    return out


def mob_dig(v=0):
    """Claws into the floor, and then something heavy going along under it."""
    out = buf(.95)
    for i in range(4):
        at(out, burst(.09, 260, 1900, 34, 3300 + i + 9 * v), i * .07, .75 - .08 * i)
    at(out, grind(.78, 60, 420, 3310 + v, 30, .35), .16, .95)
    at(out, debris(.6, 9, 300, 1500, 60, 3320 + 11 * v, chip), .2, .35)
    return out


def mob_flap(v=0):
    """Several pairs of wings, close to the ear."""
    out = buf(.62)
    for i in range(6):
        at(out, air(.13, 240, 1500 + 90 * (i % 3), 3330 + i + 11 * v, .35), i * .075 + (.02 if i % 2 else 0), .95 - .08 * i)
    at(out, rustle(.5, 9, 900, 3600, 3350 + 7 * v), .03, .25)
    return out


def mob_scuttle(v=0):
    """Too many feet."""
    return rattle(.42, 17 + 2 * v, 640, WOOD, 70, 3360 + 13 * v, 1.0)


def shot_sinkhole(v=0):
    """The floor giving way, slowly, then all at once."""
    out = buf(1.7)
    at(out, grind(1.3, 50, 380, 3370 + v, 18, .85), 0, .8)
    at(out, debris(1.2, 14, 250, 1300, 50, 3380 + 9 * v, chip), .1, .4)
    at(out, thump(52, .4, 9), 1.25, 1.0)
    at(out, splat(.35, 3390 + v, 120, 900), 1.27, .6)
    return out


def mob_slide(v=0):
    out = buf(.62)
    at(out, band(.56, 500, 2600, 2750 + v) * np.exp(-T(.56) * 4.5), 0, .6)
    at(out, rattle(.4, 5, 420, PLATE, 30, 2754 + 9 * v), .02, .5)
    at(out, splat(.2, 2766 + v, 300, 1700), .3, .3)
    return room(out, .15, .12)


def mob_chain(v=0):
    out = buf(.5)
    at(out, air(.24, 450, 2300, 2780, .3), 0, .7)
    at(out, rattle(.36, 13, 780, METAL, 42, 2786, 1.0), .02, .7)
    at(out, struck(520, .2, 20, METAL, 2802), .3, .6)
    return room(drive(out, 1.4), .2, .16)


def mob_whistle(v=0):
    """Two fingers in the mouth, across a yard: more spit than note."""
    out = buf(.5)
    for t0, sec, g in ((0, .12, .7), (.16, .3, 1.0)):
        t = T(sec)
        breath = band(sec, 1700, 2500, 2810 + int(t0 * 100))
        edge = np.sin(2 * np.pi * (2050 * t + 6 * np.sin(2 * np.pi * 23 * t) / 23)) * .35
        at(out, (breath + edge) * swell(sec, .3, .8), t0, g * .7)
    return room(out, .5, .3, 3200)


# ------------------------------------------------------------------ mobs: what they throw (ShotArt.KINDS and styles)
def shot_paper(v=0):
    out = buf(.28)
    at(out, burst(.05, 900, 5000, 70, 2900 + v), 0, .8)
    at(out, rustle(.24, 9, 1200, 5400, 2904 + 30 * v, .3), .01, .8)
    return out


def shot_cloth(v=0):
    out = buf(.34)
    for i in range(3):
        at(out, burst(.08, 250, 1500, 42, 2920 + i + 5 * v), i * .07, .9 - .2 * i)
    at(out, air(.28, 280, 1300, 2930 + 10 * v, .3), 0, .6)
    return out


def shot_wet(v=0):
    out = buf(.38)
    at(out, growl(.14, 30 + 3 * v, 2940 + 10 * v, 180, 760, .7), 0, .6)         # from quite far down
    at(out, splat(.22, 2946 + 20 * v, 230, 1500), .11, .9)
    at(out, thump(120 + 8 * v, .12, 32), .11, .5)
    return out


def shot_web(v=0):
    out = buf(.34)
    at(out, burst(.26, 1500, 6000, 13, 2960 + v), .02, .6)
    at(out, burst(.07, 350, 1700, 55, 2962 + v), 0, .9)
    at(out, struck(1250, .05, 80, WOOD, 2964 + v), 0, .4)
    return out


def shot_wood(v=0):
    out = buf(.3)
    at(out, splinter(460 + 45 * v, .14, 30, 2970 + v), 0, .9)
    at(out, air(.26, 450, 2200, 2974 + 10 * v, .25), .01, .7)
    return room(out, .1, .08)


def shot_crate(v=0):
    out = buf(.38)
    at(out, struck(150 + 14 * v, .2, 24, WOOD, 2990 + v), 0, .9)
    at(out, thump(98, .18, 22), 0, .7)
    at(out, burst(.12, 260, 1700, 34, 2992 + v), 0, .6)
    at(out, air(.3, 220, 1000, 2996 + 10 * v, .3), .03, .6)
    return drive(out, 1.4)


def shot_plate(v=0):
    out = buf(.36)
    at(out, struck(880 + 90 * v, .3, 15, PLATE, 3010 + v), 0, .5)
    at(out, burst(.03, 1500, 6000, 110, 3012 + v), 0, .5)
    at(out, air(.28, 500, 2300, 3014 + 10 * v, .3), .01, .8)
    return room(out, .14, .1)


def shot_coal(v=0):
    out = buf(.44)
    at(out, burst(.38, 260, 2300, 9, 3030 + v) * (.65 + .35 * band(.38, 9, 40, 3032 + v)), 0, .9)
    at(out, thump(88, .2, 20), 0, .7)
    at(out, debris(.36, 8, 1500, 3800, 95, 3034 + 12 * v, splinter), .03, .35)
    return room(drive(out, 1.3), .2, .15)


def shot_sting(v=0):
    out = buf(.36)
    for i in range(5):
        at(out, air(.09, 1600, 5600, 3050 + 7 * v + 3 * i, .25), i * .035, .8 - .1 * i)
    at(out, struck(420, .1, 40, WOOD, 3070 + v), 0, .5)
    return out


def shot_spark(v=0):
    """A cable end finding a wall."""
    out = buf(.36)
    rng = np.random.default_rng(3080 + v)
    for i in range(9):
        at(out, burst(.03, 1200, 8000, 150, 3082 + 11 * v + i), rng.random() ** 1.5 * .24, rng.uniform(.4, 1))
    buzz = lowpass(np.sign(np.sin(2 * np.pi * 100 * T(.26))), 2600) * np.abs(band(.26, 12, 60, 3096 + v)) * np.exp(-T(.26) * 8)
    at(out, unit(buzz), 0, .5)
    at(out, thump(110, .1, 36), 0, .5)
    return drive(out, 1.5)


def shot_wisp(v=0):
    return room(lowpass(air(.6, 280, 1500, 3110 + 10 * v, .35), 1700) * (.75 + .25 * np.sin(2 * np.pi * 7 * T(.6))), .5, .4, 1700)


def shot_moth(v=0):
    out = buf(.46)
    t = T(.42)
    flutter = np.clip(np.sin(2 * np.pi * (27 + 3 * v) * t), 0, 1) ** 1.5
    at(out, unit(band(.42, 350, 2200, 3130 + v) * flutter * swell(.42, .35, 1.2)), 0, 1.0)
    return out


def shot_shred(v=0):
    """The motor catches the page: 1.2 s, as long as it sprays."""
    sec = 1.25
    t = T(sec)
    motor = lowpass(np.sign(np.sin(2 * np.pi * 74 * t + .6 * np.sin(2 * np.pi * 9 * t))), 900)
    teeth = band(sec, 900, 4800, 3150) * (.35 + .65 * np.abs(np.sin(2 * np.pi * 26 * t)))
    shape = np.minimum(1, t / .05) * np.minimum(1, (sec - t) / .25)
    return room(drive((unit(motor) * .5 + unit(teeth) * .8) * shape, 1.4), .15, .12)


def shot_nails(v=0):
    out = buf(.62)
    for i in range(7):                                                         # one for each nail, 75 ms apart
        at(out, burst(.045, 500, 5200, 85, 3170 + i), i * .075, .9)
        at(out, struck(560 + 18 * (i % 3), .06, 60, METAL, 3180 + i), i * .075, .5)
        at(out, thump(135, .06, 60), i * .075, .5)
    return room(drive(out, 1.5), .15, .12)


def shot_bell(v=0):
    """A cracked chapel bell, rung in anger."""
    out = buf(1.3)
    at(out, struck(174, 1.25, 3.4, BELL, 3200, .03), 0, .9)
    at(out, struck(367, .9, 5, PLATE, 3202), 0, .8)                             # the crack
    at(out, burst(.05, 500, 3500, 70, 3204), 0, .6)
    at(out, thump(66, .4, 10), 0, .6)
    return room(drive(out, 1.5), .6, .3, 2200)


# ------------------------------------------------------------------ bosses
def boss_swing(v=0):
    out = buf(.5)
    at(out, air(.42, 140, 1300, 3300 + 10 * v, .6), 0, 1.0)
    at(out, thump(60 + 4 * v, .3, 12), .2, .8)
    at(out, burst(.2, 200, 1500, 20, 3306 + v), .2, .5)
    return room(drive(out, 1.7), .25, .2, 2000)


def boss_slam(v=0):
    out = buf(.95)
    at(out, thump(43 + 3 * v, .9, 5.5), 0, 1.3)
    at(out, burst(.5, 110, 1100, 9, 3320 + v), 0, 1.0)
    at(out, burst(.06, 900, 6000, 70, 3322 + v), 0, .5)
    at(out, debris(.75, 14, 380, 1500, 42, 3324 + 20 * v, chip), .06, .3)
    return room(drive(out, 2.5), .6, .3, 1700)


def boss_charge(v=0):
    out = buf(.85)
    for i in range(6):
        at(out, thump(56 + 5 * (i % 2), .2, 17), i * .125, .8 + .06 * i)
        at(out, burst(.13, 150, 1100, 28, 3340 + i), i * .125, .6)
    at(out, air(.8, 130, 900, 3350, .75), 0, .5)
    return room(drive(out, 2.0), .3, .2, 1700)


def boss_throw(v=0):
    out = buf(.45)
    at(out, air(.4, 160, 1200, 3360 + 10 * v, .4), 0, 1.0)
    at(out, thump(72, .24, 15), .04, .7)
    at(out, burst(.14, 220, 1500, 28, 3366 + v), .04, .6)
    return room(drive(out, 1.5), .2, .16)


# The VP's slide deck.
def sig_slide(v=0):
    """A carousel projector moving on: clack, drop, fan."""
    out = buf(.55)
    at(out, struck(520, .1, 44, METAL, 3400), 0, .7)
    at(out, grind(.14, 400, 1800, 3402, 60), .04, .4)
    at(out, struck(300, .16, 30, PLATE, 3404), .2, .8)
    at(out, thump(105, .14, 30), .2, .6)
    at(out, lowpass(band(.35, 200, 900, 3406), 800) * swell(.35, .3, 1), .18, .18)
    return room(out, .3, .22)


def sig_slide_hit(v=0):
    out = buf(.6)
    at(out, thump(52 + 3 * v, .5, 9), 0, 1.2)
    at(out, burst(.22, 200, 2200, 19, 3420 + v), 0, 1.0)
    at(out, struck(240 + 15 * v, .3, 14, PLATE, 3422 + v), 0, .4)
    return room(drive(out, 2.2), .4, .25)


# The Dock Master's freight.
def sig_freight(v=0):
    """A wall of crates on rollers, crossing the room."""
    sec = 2.3
    t = T(sec)
    shape = np.minimum(1, t / .3) * np.minimum(1, (sec - t) / .6)
    out = band(sec, 90, 700, 3440) * (.5 + .5 * np.abs(band(sec, 5, 22, 3441))) * shape * .8
    rng = np.random.default_rng(3442)
    for i in range(26):
        t0 = i * .085 + rng.uniform(0, .02)
        g = .35 * min(1, t0 / .3, max(.05, (sec - t0) / .6))
        at(out, struck(rng.uniform(150, 260), .1, 34, WOOD, 3444 + i), t0, g)
        at(out, struck(rng.uniform(500, 760), .06, 50, METAL, 3480 + i), t0 + .03, g * .5)
    return room(drive(out, 1.9), .3, .2, 1900)


# Gordon's reach truck.
def sig_truck(v=0):
    """Forks down, foot down."""
    sec = .75
    t = T(sec)
    revs = np.cumsum(np.interp(t / sec, [0, .4, 1], [38, 62, 50])) / SR
    motor = lowpass(np.sign(np.sin(2 * np.pi * revs)) + .5 * np.sign(np.sin(2 * np.pi * revs * 2.02)), 750)
    out = unit(motor) * swell(sec, .4, .8) * .6
    at(out, rattle(.6, 9, 340, PLATE, 30, 3510 + 20 * v), .03, .4)              # the forks
    at(out, burst(.3, 700, 2800, 10, 3530 + v), .02, .3)                       # tyres
    return room(drive(out, 1.7), .25, .18)


def sig_flat_pack(v=0):
    out = buf(.6)
    at(out, thump(60 + 4 * v, .4, 11), 0, 1.0)
    at(out, struck(135 + 9 * v, .3, 17, WOOD, 3540 + v), 0, 1.0)
    at(out, burst(.16, 260, 2600, 28, 3542 + v), 0, .8)
    at(out, rattle(.35, 6, 1500, METAL, 48, 3544 + 9 * v), .08, .22)            # the bag of screws
    return room(drive(out, 2.0), .3, .22)


# Lady Hollowmere's signature.
def sig_pen(v=0):
    """A steel nib on parchment, 2.7 s: long strokes, a lift, more strokes."""
    sec = 2.7
    out = buf(sec)
    rng = np.random.default_rng(3560)
    t0, i = 0.0, 0
    while t0 < sec - .3:
        s = rng.uniform(.12, .32)
        stroke = band(s, 900, 4600, 3561 + i) * (.45 + .55 * np.abs(band(s, 25, 110, 3600 + i))) * swell(s, rng.uniform(.2, .7), 1.1)
        at(out, stroke, t0, rng.uniform(.6, 1))
        at(out, struck(1400, .03, 110, WOOD, 3640 + i), t0, .25)
        t0 += s + rng.uniform(.0, .06)
        i += 1
    return room(out, .25, .18)


def sig_witness(v=0):
    """Wax, and the seal coming down on it."""
    out = buf(.9)
    at(out, thump(48, .7, 7), 0, 1.2)
    at(out, struck(150, .5, 10, PLATE, 3660), 0, .5)
    at(out, burst(.2, 180, 1900, 22, 3662), 0, 1.0)
    at(out, splat(.4, 3664, 260, 1500), .04, .5)
    return room(drive(out, 2.2), .6, .3, 1800)


# The Curator's clock.
def sig_clockwork(v=0):
    """An escapement the size of a room, 3.6 s."""
    sec = 3.6
    out = band(sec, 110, 480, 3680) * .1 * np.minimum(1, T(sec) / .3)
    for i in range(15):
        t0 = i * .24
        hi = i % 2 == 0
        at(out, struck(420 if hi else 330, .16, 30, METAL, 3682 + i % 2), t0, .8)
        at(out, struck(1300 if hi else 1050, .05, 80, METAL, 3686 + i % 2), t0, .5)
        at(out, thump(96 if hi else 82, .12, 32), t0, .6)
    return room(drive(out, 1.5), .35, .24, 2200)


def sig_strike(v=0):
    """It strikes, and the spring slips."""
    out = buf(1.5)
    at(out, struck(98, 1.4, 2.6, BELL, 3700, .02), 0, .7)
    at(out, struck(262, 1.2, 4, PLATE, 3701, .03), 0, .6)
    at(out, thump(46, .8, 6), 0, .7)
    at(out, burst(.08, 400, 3500, 50, 3702), 0, .6)
    at(out, rattle(.5, 14, 700, METAL, 40, 3704, 1.0), .3, .4)
    return room(drive(out, 1.8), .8, .32, 2000)


# The Topiary Dragon's hedges.
def sig_thorns(v=0):
    out = buf(1.3)
    at(out, thump(58, .4, 11), 0, .9)
    at(out, grind(.8, 120, 800, 3720 + 10 * v, 30, .25), 0, .6)                 # roots through soil
    at(out, rustle(1.2, 46, 600, 3800, 3724 + 60 * v, .3), .03, .8)
    rng = np.random.default_rng(3790 + v)
    for i in range(9):
        at(out, struck(rng.uniform(260, 520), .07, 50, WOOD, 3792 + i), .05 + rng.random() * .9, .4)
    return room(drive(out, 1.5), .25, .18)


# The Gravy.
def sig_drain(v=0):
    """The last of the washing-up going down."""
    sec = .95
    out = buf(sec)
    rng = np.random.default_rng(3810)
    t0, i = 0.0, 0
    while t0 < sec - .14:
        gulp = band(.13, 150, 620 - 260 * t0 / sec, 3811 + i) * swell(.13, .35, 1.5)
        at(out, unit(gulp), t0, .5 + .5 * t0 / sec)
        t0 += .085 - .03 * t0 / sec + rng.uniform(0, .012)
        i += 1
    at(out, lowpass(air(.5, 200, 1100, 3830, .8), 1200), .4, .4)
    return room(drive(out, 1.7), .3, .25, 1500)


def sig_spout(v=0):
    out = buf(.95)
    at(out, thump(50 + 3 * v, .6, 8), 0, 1.2)
    at(out, splat(.55, 3850 + 20 * v, 150, 1400), 0, 1.0)
    at(out, burst(.5, 400, 2600, 8, 3870 + v), .03, .4)
    for i, t1 in enumerate((.42, .55, .66, .74)):                              # and down it comes again
        at(out, splat(.16, 3880 + 9 * i + v, 220, 1500), t1, .5 - .08 * i)
    return room(drive(out, 2.0), .35, .22, 1900)


# The Clerk's form.
def sig_stamp(v=0):
    out = buf(.4)
    at(out, thump(84 + 5 * v, .24, 18), 0, 1.0)
    at(out, burst(.08, 300, 2600, 55, 3900 + v), 0, .9)
    at(out, struck(260 + 14 * v, .14, 30, WOOD, 3902 + v), 0, .7)
    return room(drive(out, 1.8), .3, .22)


def sig_denied(v=0):
    """The same stamp, the size of the floor."""
    out = buf(1.2)
    at(out, thump(40, 1.0, 5), 0, 1.4)
    at(out, burst(.12, 250, 3200, 36, 3920), 0, 1.0)
    at(out, burst(.7, 90, 800, 7, 3922), 0, .9)
    at(out, struck(118, .6, 8, WOOD, 3924), 0, .8)
    at(out, rustle(.7, 22, 900, 4200, 3926, .2), .1, .25)
    return room(drive(out, 2.6), .8, .32, 1700)


# The Great File.
def sig_pages_out(v=0):
    out = buf(.95)
    at(out, thump(78, .3, 14), 0, .8)
    at(out, burst(.1, 400, 3600, 42, 3950), 0, .8)
    at(out, rustle(.9, 44, 900, 5200, 3952 + 60 * v, .15), .02, 1.0)
    return room(drive(out, 1.4), .3, .2)


def sig_pages_back(v=0):
    """All copies, returning at once, and the drawer."""
    out = buf(1.15)
    at(out, rustle(.88, 50, 900, 5200, 4020 + 60 * v, .9), 0, 1.0)
    at(out, air(.88, 250, 1800, 4080 + 10 * v, .92), 0, .6)
    at(out, struck(165, .3, 16, PLATE, 4090 + v), .87, .7)
    at(out, thump(64, .28, 14), .87, .9)
    return room(drive(out, 1.5), .3, .2)


# Warden Ashby's hounds.
def sig_hound(v=0):
    out = buf(.85)
    at(out, growl(.6, 33 + 3 * v, 4100 + 10 * v, 170, 850, .5), 0, .9)
    for i in range(8):                                                         # flat out, in pairs
        t0 = (i // 2) * .19 + (i % 2) * .055
        at(out, thump(92, .1, 34), t0, .6)
        at(out, burst(.07, 250, 1700, 50, 4110 + i + 9 * v), t0, .5)
    return room(drive(out, 1.6), .25, .18, 2200)


def sig_pack(v=0):
    out = buf(1.2)
    for i in range(5):
        at(out, sig_hound(i % 3), i * .05, .6)
    at(out, thump(48, .8, 6), 0, .6)
    return room(drive(out, 1.9), .4, .25, 2000)


# The Regional Manager's meeting.
def sig_memos(v=0):
    out = buf(.75)
    at(out, thump(80 + 5 * v, .26, 17), 0, 1.0)                                # both palms on the desk
    at(out, struck(195 + 10 * v, .2, 24, WOOD, 4200 + v), 0, .8)
    at(out, rustle(.65, 26, 1000, 5200, 4204 + 40 * v, .2), .05, .8)
    return room(drive(out, 1.6), .3, .2)


# The Threshing Engine's reels.
def sig_reap(v=0):
    """Both reels going round a swath, 1.7 s: bats through straw, over an engine that needs a service."""
    sec = 1.7
    out = grind(sec, 90, 420, 4300 + 10 * v, 18, .4) * .5
    at(out, rustle(1.6, 60, 900, 4600, 4310 + 70 * v, .4), .02, .8)
    for i in range(14):
        t0 = i * .115
        at(out, burst(.07, 350, 2200, 48, 4400 + i + 20 * v), t0, .55 + .25 * (i % 2))  # a bat goes by
        if i % 3 == 0:
            at(out, thump(66 + 5 * v, .16, 26), t0, .7)
            at(out, struck(410, .1, 42, PLATE, 4440 + i), t0 + .03, .3)
    return room(drive(out, 1.8), .3, .2)


# Head Keeper Penstock's pipework.
def sig_valves(v=0):
    """Every wheel in the building, a quarter turn, and the pipes notice."""
    sec = 1.2
    out = buf(sec)
    for i, t0 in enumerate((0, .17, .36)):
        at(out, grind(.26, 700 + 160 * i, 2400, 4500 + 3 * i, 60, .6), t0, .5)
        at(out, struck(240 + 35 * i, .3, 18, PLATE, 4510 + i), t0 + .22, .6)
    at(out, thump(52, .5, 9), .62, 1.0)
    at(out, rattle(.5, 9, 300, METAL, 26, 4520), .64, .5)
    return room(drive(out, 1.8), .6, .28, 2000)


def sig_joint(v=0):
    """The knock gets to a joint and the joint gives."""
    out = buf(.7)
    at(out, struck(165 + 12 * v, .4, 13, METAL, 4540 + v), 0, .9)
    at(out, thump(70 + 5 * v, .25, 17), 0, .9)
    at(out, burst(.55, 1600, 6500, 7, 4550 + v), .03, .6)                      # steam
    at(out, splat(.3, 4560 + 20 * v, 250, 1500), .05, .4)
    return room(drive(out, 1.7), .4, .24, 2200)


# The Founder's ribbons.
def sig_scissors(v=0):
    """Scissors as long as a man, at a run: two blades past each other, five times, along silk."""
    out = buf(1.0)
    for i in range(5):
        t0 = i * .16
        at(out, grind(.13, 1500 + 90 * i, 5200, 4600 + i + 20 * v, 90, .7), t0, .5)
        at(out, struck(980 + 60 * v + 25 * i, .16, 30, PLATE, 4610 + i), t0 + .1, .55)
    at(out, burst(.8, 2200, 7000, 5, 4620 + v), 0, .25)
    return room(drive(out, 1.4), .3, .2)


def sig_opening(v=0):
    """The square opens."""
    out = buf(1.5)
    at(out, thump(44, .9, 6), 0, 1.0)
    at(out, burst(.25, 300, 2200, 14, 4630), 0, .8)
    at(out, grind(1.1, 60, 380, 4632, 16, .5), .04, .8)
    at(out, rattle(.9, 14, 260, WOOD, 20, 4634), .12, .5)
    return room(drive(out, 2.2), .7, .3, 1800)


# Chair Calloway's notices.
def sig_notice(v=0):
    """A board going in at every plot: one mallet, a row of posts."""
    out = buf(.8)
    for i in range(4):
        at(out, struck(210 + 22 * i + 8 * v, .16, 26, WOOD, 4640 + i + 10 * v), i * .11, .7)
        at(out, thump(88, .12, 30), i * .11, .6)
    return room(drive(out, 1.5), .3, .2)


def sig_vacant(v=0):
    """The floor of one plot leaves, and is heard to arrive."""
    out = buf(1.2)
    at(out, burst(.12, 500, 3000, 34, 4660 + v), 0, .8)
    at(out, air(.6, 900, 160, 4664 + v, .3), .04, .7)
    at(out, thump(50 + 4 * v, .5, 9), .5, .9)
    at(out, rattle(.5, 10, 240, WOOD, 24, 4668 + v), .5, .45)
    return room(drive(out, 1.8), .6, .28, 1900)


# ------------------------------------------------------------------ the list
_ONE = [aura_roar, aura_scope, aura_blood, aura_stone, aura_ward, aura_breath, aura_lamp, aura_smoke, aura_wind, aura_venom,
        aura_song, cast_coins, set_trap, scry, call_beasts, mob_chain, mob_whistle, shot_shred, shot_nails, shot_bell, boss_charge,
        sig_slide, sig_freight, sig_pen, sig_witness, sig_clockwork, sig_strike, sig_drain, sig_denied, sig_pack, sig_valves, sig_opening]
_TWO = [swing_cleave, swing_finale, swing_backstab, cast_stone, cast_chi, cast_page, cast_blood, throw, throw_knife,
        dodge_wind, dodge_leaves, dodge_shade, dodge_arcane, dodge_fire, dodge_stone, dodge_coins, dodge_notes, dodge_paper,
        dodge_steel, dodge_slosh, dodge_heavy, mob_sting, mob_stab, mob_slash, mob_blunt, mob_stone, mob_wood, mob_leaves,
        mob_paper, mob_ooze, mob_ember, mob_spirit, mob_slam, mob_run, mob_whirl, mob_slide, mob_dig, mob_flap, mob_scuttle, shot_sinkhole, shot_paper, shot_cloth, shot_wet,
        shot_web, shot_wood, shot_crate, shot_plate, shot_coal, shot_sting, shot_spark, shot_wisp, shot_moth, boss_swing,
        boss_slam, boss_throw, sig_slide_hit, sig_truck, sig_flat_pack, sig_thorns, sig_spout, sig_stamp, sig_pages_out,
        sig_pages_back, sig_memos, sig_reap, sig_joint, sig_scissors, sig_notice, sig_vacant]
_THREE = [swing_chair, swing_fist, swing_hammer, swing_broad, swing_reave, swing_flourish, swing_lance, swing_fang, swing_shade,
          swing_filch, swing_kick, swing_palm, swing_flurry, swing_iron, swing_slosh, swing_needle, swing_lute, swing_drum,
          cast_arcane, cast_grave, cast_note, mob_bite, mob_claw, sig_hound]
ATTACK_CUES = {f.__name__: f for f in _ONE + _TWO + _THREE}
# How many versions of each (SoundBank.CUES "takes" must match).
ATTACK_TAKES = {**{f.__name__: 2 for f in _TWO}, **{f.__name__: 3 for f in _THREE}}
