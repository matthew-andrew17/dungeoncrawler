#!/usr/bin/env python3
"""Dungeon Crawler sound effects: generates game/assets/audio/sfx/<cue>.wav (mono, 16-bit, 44.1 kHz).

Usage:  python3 audio/sfx.py            # every cue
        python3 audio/sfx.py hit buy    # some cues
Outputs are generated: never hand-edit them, change the cue functions below and re-run.

House style (Matt, 2026-12-21: the first set was "a little cartoony / cheesy"): sounds are made of things,
not notes. Build them from noise (air, cloth, grit), struck bodies (`struck`: metal, stone, wood, glass) and
weight (`thump`), then put them in a room (`room`). No square-wave beeps, no pitch slides you can hum, no
arpeggios or fanfares. A reward may ring one low bell or one open fifth, never a tune.
"""
import os
import sys
import time
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from synth import SR, mtof, osc, lowpass, highpass, noise, fade_edges, env  # noqa: E402

OUT_DIR = os.path.join(HERE, "..", "game", "assets", "audio", "sfx")

# Partials of struck things: (frequency ratio, level, decay ratio).
METAL = [(1, 1, 1), (1.47, .7, 1.2), (2.09, .8, 1.4), (2.56, .5, 1.8), (3.39, .5, 2.2), (4.61, .35, 3), (6.13, .25, 4)]
PLATE = [(1, 1, 1), (1.59, .8, 1.1), (2.14, .6, 1.3), (2.30, .6, 1.3), (2.65, .5, 1.6), (2.92, .4, 1.8), (3.6, .3, 2.4)]
WOOD = [(1, 1, 1), (2.57, .45, 1.8), (4.2, .22, 3), (6.1, .1, 4)]
STONE = [(1, 1, 1), (1.83, .7, 1.3), (2.71, .5, 1.6), (4.05, .3, 2.2)]
GLASS = [(1, 1, 1), (2.32, .5, 1.5), (4.25, .3, 2.4), (6.63, .15, 3.5)]
BELL = [(.5, .6, .6), (1, 1, 1), (1.19, .5, 1.3), (1.5, .3, 1.5), (2, .45, 1.8), (2.74, .2, 2.6), (3.76, .1, 3.5)]


# ------------------------------------------------------------------ building blocks
def T(sec):
    return np.arange(int(sec * SR)) / SR


def buf(sec):
    return np.zeros(int(sec * SR))


def at(out, sig, t0, gain=1.0):
    i = int(t0 * SR)
    if i < len(out):
        e = min(len(out), i + len(sig))
        out[i:e] += sig[: e - i] * gain


def unit(x):
    return x / max(np.max(np.abs(x)), 1e-9)


def drive(x, amount):
    """Soft clipping: louder for its peak, with overtones (they carry a low sound on small speakers)."""
    return np.tanh(unit(x) * amount)


def band(sec, lo, hi, seed):
    """Noise between two frequencies, peak 1."""
    return unit(lowpass(highpass(noise(int(sec * SR), seed), lo), hi))


def burst(sec, lo, hi, k, seed):
    """A noise hit that dies away: cloth, grit, a crack."""
    return band(sec, lo, hi, seed) * np.exp(-T(sec) * k)


def struck(freq, sec, k, partials, seed=0, spread=.015):
    """A struck object: inharmonic partials, the high ones dying first."""
    rng = np.random.default_rng(seed)
    t = T(sec)
    out = np.zeros(len(t))
    for r, a, d in partials:
        f = freq * r * (1 + rng.uniform(-spread, spread))
        if f < SR * .45:
            out += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t * k * d)
    return unit(out * np.minimum(1, t / .001))


def thump(freq, sec, k):
    """Weight: a low knock that settles a little as it lands (never a long slide)."""
    t = T(sec)
    return np.sin(2 * np.pi * np.cumsum(freq * (1 + .7 * np.exp(-t * 60))) / SR) * np.exp(-t * k)


def swell(sec, peak=.5, power=2.0):
    """0 -> 1 -> 0 with its top at `peak` (fraction of the length)."""
    u = T(sec) / sec
    return np.where(u < peak, (u / peak) ** power, np.maximum(0, 1 - (u - peak) / (1 - peak)) ** power)


def air(sec, lo, hi, seed, peak=.45, steps=6):
    """Air moving past: noise whose band climbs to the middle and falls again, like a real swing."""
    n = int(sec * SR)
    u = np.linspace(0, 1, n)
    where = np.interp(u, [0, peak, 1], [0, 1, .25]) * (steps - 1)
    out = np.zeros(n)
    for i in range(steps):
        c = lo * (hi / lo) ** (i / (steps - 1))
        out += band(sec, c * .7, c * 1.4, seed + i) * np.clip(1 - np.abs(where - i), 0, 1)
    return unit(out * swell(sec, peak, 1.7))


def room(x, tail=.35, mix=.2, damp=2600, seed=5):
    """A stone room around a sound: a short dark tail added after it (it lengthens the sound)."""
    n = int(tail * SR)
    ir = lowpass(noise(n, seed), damp) * np.exp(-6.9 * np.arange(n) / n)
    ir[: int(.006 * SR)] = 0
    ir /= np.sqrt(np.sum(ir ** 2))
    size = 1 << (len(x) + n).bit_length()
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[: len(x) + n]
    dry = np.concatenate([x, np.zeros(n)])
    return dry + wet * mix * np.max(np.abs(x)) / max(np.max(np.abs(wet)), 1e-9) * 1.6


def drone(notes, sec, cutoff, a=.1, r=.4):
    """Low strings holding a chord: dark, slightly out of tune."""
    n = int(sec * SR)
    out = np.zeros(n)
    for i, m in enumerate(notes):
        for det in (-.004, .0, .005):
            out += osc(mtof(m) * (1 + det), n, "saw", 16, vib=.002, vib_rate=4.3 + i, phase=i + det * 900)
    return unit(lowpass(out, cutoff) * env(n, a, .5, .7, r))


def debris(sec, count, lo, hi, k, seed, make):
    """Pieces landing: `count` small sounds, dense at first."""
    rng = np.random.default_rng(seed)
    out = buf(sec)
    for i in range(count):
        t0 = sec * .75 * rng.random() ** 1.7
        at(out, make(rng.uniform(lo, hi), .09, k, seed + i), t0, rng.uniform(.25, 1) * (1 - .7 * t0 / sec))
    return out


def chip(f, sec, k, seed):
    return struck(f, sec, k, STONE, seed, .05) * .7 + burst(sec, f, f * 4, k * 1.5, seed) * .5


def splinter(f, sec, k, seed):
    return struck(f, sec, k, WOOD, seed, .05) * .6 + burst(sec, f * 1.5, f * 6, k * 1.8, seed) * .7


# ------------------------------------------------------------------ fighting (v = which take)
def hit(v=0):
    out = buf(.2)
    at(out, thump(118 + 9 * v, .2, 28), 0, .6)
    at(out, burst(.12, 250, 1500, 48, 10 + v), 0, 1.0)      # leather and meat
    at(out, burst(.05, 1800, 6500, 110, 20 + v), .001, .45)  # the edge
    at(out, burst(.12, 300, 900, 40, 30 + v), .022 + .004 * v, .4)
    return room(drive(out, 2.2), .12, .12)


def hit_heavy(v=0):
    out = buf(.38)
    at(out, thump(80 + 5 * v, .38, 14), 0, .8)
    at(out, burst(.2, 260, 1500, 22, 40 + v), 0, 1.3)
    at(out, burst(.08, 1500, 7000, 60, 50 + v), 0, .6)
    at(out, struck(410 + 45 * v, .3, 22, PLATE, 60 + v), .004, .3)
    at(out, burst(.2, 400, 2500, 22, 70 + v), .05, .3)
    return room(drive(out, 2.6), .3, .2)


def player_hurt(v=0):
    out = buf(.32)
    at(out, thump(95 + 6 * v, .32, 17), 0, .7)
    at(out, burst(.22, 220, 1100, 20, 80 + v), 0, 1.0)
    at(out, struck(560 + 70 * v, .22, 26, METAL, 90 + v), .008, .28)  # buckles
    at(out, band(.24, 350, 1400, 95 + v) * swell(.24, .25, 1.5), .06, .35)  # breath knocked out
    return room(drive(out, 2.2), .2, .15)


def enemy_die(v=0):
    out = buf(.6)
    at(out, burst(.16, 250, 1800, 30, 100 + v), 0, .9)
    at(out, band(.3, 300, 1600, 110 + v) * swell(.3, .3, 1.6), .03, .3)
    at(out, thump(80 + 7 * v, .3, 16), .13, 1.0)              # knees
    at(out, burst(.2, 150, 900, 26, 120 + v), .13, .7)
    at(out, thump(62 + 5 * v, .3, 15), .25 + .02 * v, .8)     # the rest
    at(out, burst(.22, 200, 1400, 20, 130 + v), .25 + .02 * v, .5)
    return room(drive(out, 1.8), .25, .18)


def swing(v=0):
    return air(.2 + .015 * v, 420 + 40 * v, 2300 + 250 * v, 140 + 10 * v)


def enemy_swing(v=0):
    return air(.24 + .02 * v, 240 + 30 * v, 1300 + 150 * v, 170 + 10 * v)


def bow(v=0):
    out = buf(.3)
    at(out, struck(128 + 6 * v, .2, 34, WOOD, 200 + v), 0, .8)     # the limbs
    at(out, burst(.06, 900, 5000, 75, 210 + v), 0, .7)             # the string
    at(out, air(.22, 1400, 4200, 220 + 10 * v, .2), .012, .35)     # the arrow leaving
    return room(out, .12, .1)


def enemy_shot(v=0):
    out = buf(.26)
    at(out, burst(.1, 250, 1500, 40, 250 + v), 0, 1.0)
    at(out, thump(130 + 12 * v, .12, 34), 0, .6)
    at(out, air(.24, 600, 2400, 260 + 10 * v, .25), .01, .5)
    return room(out, .15, .12)


def cast(v=0):
    """Something catching fire: a breath in, a push of air, embers. No chime."""
    out = buf(.55)
    at(out, air(.3, 350, 2600, 300 + 10 * v, .7), 0, .7)
    at(out, thump(78 + 5 * v, .35, 13), .19, .8)
    at(out, burst(.36, 300, 2600, 11, 330 + v), .19, .7)
    at(out, struck(760 + 60 * v, .3, 13, GLASS, 340 + v), .2, .1)
    return room(drive(out, 1.5), .35, .22)


def dodge(v=0):
    out = air(.26, 300, 1500, 350 + 10 * v, .35)
    at(out, burst(.1, 200, 900, 45, 380 + v), .15, .45)  # a boot
    return out


def blast(v=0):
    out = buf(1.0)
    at(out, burst(.08, 800, 7000, 55, 400 + v), 0, .8)
    at(out, thump(52 + 4 * v, .9, 5.5), 0, 1.2)
    at(out, burst(.9, 90, 900, 6, 410 + v), 0, 1.0)
    at(out, debris(.8, 14, 500, 1800, 45, 420 + 20 * v, chip), .15, .22)
    return room(drive(out, 2.6), .6, .3, 1800)


def finisher():
    out = buf(1.5)
    at(out, air(.3, 250, 1800, 450, .85), 0, .5)
    at(out, hit_heavy(1), .24, 1.2)
    at(out, thump(44, 1.2, 4), .25, 1.2)
    at(out, burst(1.1, 80, 700, 5, 460), .25, .8)
    at(out, struck(196, 1.2, 4, PLATE, 461), .26, .25)
    return room(drive(out, 2.2), .9, .35, 2000)


def player_down():
    out = buf(1.3)
    at(out, thump(66, .5, 9), 0, 1.0)
    at(out, burst(.3, 180, 1000, 16, 470), 0, .7)
    at(out, struck(330, .4, 14, METAL, 471), .12, .18)  # the weapon lands
    for t0, g in ((.5, .8), (.68, .55)):                 # one heartbeat
        at(out, thump(50, .3, 16), t0, g)
        at(out, burst(.14, 90, 420, 30, 472), t0, g * .5)
    at(out, drone([33, 34], 1.3, 420, .3, .6), 0, .28)
    return room(drive(out, 1.8), .6, .28, 1600)


def revive():
    out = buf(1.1)
    at(out, air(.6, 300, 2000, 480, .85), 0, .6)
    at(out, thump(70, .5, 9), .5, .8)
    at(out, drone([45, 52], .9, 900, .25, .5), .2, .4)
    return room(drive(out, 1.4), .7, .3)


def alert(v=0):
    """A head coming up: a short rasp and a knock, not a beep."""
    out = buf(.3)
    t = T(.22)
    rasp = band(.22, 380, 1700, 490 + v) * (.55 + .45 * np.sign(np.sin(2 * np.pi * (46 + 5 * v) * t))) * swell(.22, .3, 1.2)
    at(out, lowpass(rasp, 2400), 0, 1.0)
    at(out, struck(300 + 25 * v, .12, 38, WOOD, 495 + v), 0, .5)
    return room(out, .25, .2)


# ------------------------------------------------------------------ bosses
def boss_tell(v=0):
    """A big chest filling before the blow."""
    t = T(.55)
    rate = 31 + 4 * v
    throat = np.sin(2 * np.pi * rate * t + 2.2 * np.sin(2 * np.pi * 7 * t))
    growl = band(.55, 110, 520, 500 + v) * (.5 + .5 * throat) + band(.55, 600, 1500, 505 + v) * (.5 + .5 * throat) * .4
    return room(drive(growl * swell(.55, .75, 1.4), 2.4), .3, .25, 1500)


def boss_intro():
    out = buf(2.2)
    for t0, g in ((0, 1), (.55, .8), (1.1, 1.1)):
        at(out, thump(46, .9, 6), t0, g)
        at(out, burst(.4, 90, 700, 13, 510), t0, g * .6)
    at(out, drone([28, 35, 36], 2.2, 520, .5, .8), 0, .5)
    at(out, struck(98, 1.1, 2.5, PLATE, 511), 1.1, .35)
    return room(drive(out, 2.4), .9, .35, 1500)


def boss_phase():
    out = buf(1.9)
    at(out, struck(131, .7, 3, PLATE, 520)[::-1] * swell(.7, .97, 2), 0, .5)
    at(out, air(.7, 150, 1300, 521, .95), 0, .5)
    at(out, thump(42, 1.1, 4.5), .68, 1.2)
    at(out, burst(.9, 90, 1100, 7, 531), .68, .9)
    at(out, struck(131, 1.2, 3, PLATE, 520), .68, .45)
    return room(drive(out, 2.4), .8, .3, 1800)


def boss_die():
    out = buf(2.6)
    at(out, burst(.4, 200, 1800, 12, 540), 0, .7)
    at(out, thump(58, .6, 8), .18, .9)
    at(out, thump(38, 1.8, 2.6), .55, 1.3)
    at(out, burst(1.8, 60, 600, 3.2, 541), .55, 1.0)
    at(out, debris(1.7, 30, 350, 1500, 40, 542, chip), .6, .3)
    return room(drive(out, 2.4), .9, .35, 1400)


# ------------------------------------------------------------------ the run
def victory():
    """Low brass and a drum opening onto one bright chord: relief, not a fanfare."""
    out = buf(3.0)
    at(out, drone([41, 48, 53], 1.2, 1100, .25, .4), 0, .5)
    at(out, drone([36, 48, 55, 60, 64], 2.1, 1900, .18, 1.2), .9, .8)
    for t0, g in ((.6, .4), (.75, .5), (.9, 1.0)):
        at(out, thump(55, .8, 7), t0, g)
    at(out, struck(mtof(60), 2.0, 2.2, BELL, 560), .9, .22)
    return room(out, .9, .3, 3000)


def defeat():
    """A cell door and a bell a long way off."""
    out = buf(3.0)
    at(out, thump(48, 1.0, 6), 0, 1.1)
    at(out, struck(150, .9, 6, PLATE, 570), 0, .5)
    at(out, burst(.5, 100, 900, 12, 571), 0, .6)
    at(out, drone([33, 34, 40], 2.8, 420, .4, 1.4), .1, .45)
    for t0, g in ((.9, .4), (2.0, .28)):
        at(out, struck(mtof(50), 1.9, 2.4, BELL, 572), t0, g)
    return room(drive(out, 1.5), 1.0, .4, 1600)


def level_up():
    out = buf(1.5)
    at(out, thump(62, .8, 7), 0, .9)
    at(out, burst(.3, 120, 900, 16, 580), 0, .4)
    at(out, struck(mtof(57), 1.4, 3.2, BELL, 581), 0, .4)
    at(out, struck(mtof(64), 1.3, 3.6, BELL, 582), .02, .28)
    at(out, drone([45, 52, 57], 1.4, 1200, .15, .8), 0, .4)
    return room(out, .8, .3)


def hype_up():
    out = buf(.6)
    for i, t0 in enumerate((0, .11, .2, .27)):  # a floor tom gathering
        at(out, thump(82, .3, 15), t0, .4 + .2 * i)
        at(out, burst(.1, 150, 1000, 40, 590 + i), t0, .2 + .12 * i)
    return room(drive(out, 1.6), .4, .25)


def achievement():
    """A rubber stamp and one small bell."""
    out = buf(.9)
    at(out, thump(98, .2, 26), 0, .7)
    at(out, burst(.09, 300, 2400, 50, 600), 0, .7)
    at(out, struck(mtof(69), .85, 5, BELL, 601), .07, .35)
    return room(out, .5, .22)


def quest_step():
    out = buf(.5)
    at(out, thump(110, .15, 32), 0, .5)
    at(out, burst(.08, 400, 2600, 55, 610), 0, .6)
    at(out, struck(mtof(64), .45, 8, BELL, 611), .03, .4)
    return room(out, .4, .2)


def story_sting():
    out = buf(1.5)
    at(out, thump(58, .7, 8), 0, .9)
    at(out, drone([38, 45, 50, 53], 1.5, 1000, .08, .9), 0, .8)
    return room(out, .7, .3, 2200)


def secret():
    """Stone giving way, then a low bell from the other side."""
    out = buf(1.3)
    grind = band(.7, 120, 900, 620) * (.6 + .4 * band(.7, 5, 30, 621)) * swell(.7, .5, 1.2)
    at(out, grind, 0, .8)
    at(out, thump(60, .4, 12), .55, .8)
    at(out, struck(mtof(52), .8, 4, BELL, 622), .58, .4)
    return room(drive(out, 1.4), .7, .3)


def strike_warning():
    """Two strokes on a wall bell with the damper on."""
    out = buf(.9)
    for t0 in (0, .32):
        at(out, struck(520, .5, 9, METAL, 630), t0, .8)
        at(out, struck(262, .5, 8, PLATE, 631), t0, .6)
        at(out, burst(.04, 1500, 6000, 90, 632), t0, .4)
    return room(out, .4, .2)


# ------------------------------------------------------------------ things in the world
def stairs():
    out = buf(.95)
    for i in range(4):
        t0, g = i * .21, 1 - i * .17
        at(out, thump(92 - 4 * i, .14, 34), t0, .7 * g)
        at(out, burst(.12, 250, 1700, 38, 640 + i), t0, .8 * g)
        at(out, burst(.09, 900, 3500, 40, 650 + i), t0 + .05, .22 * g)  # grit under the boot
    return room(out, .5, .3)


def trap():
    out = buf(.28)
    at(out, burst(.05, 1200, 7000, 90, 660), 0, .8)
    at(out, struck(690, .26, 24, METAL, 661), 0, .7)
    at(out, struck(240, .2, 30, PLATE, 662), .012, .7)
    at(out, thump(120, .14, 34), .01, .6)
    return room(drive(out, 1.8), .25, .18)


def prop_break(v=0):
    out = buf(.55)
    at(out, struck(170 + 15 * v, .2, 26, WOOD, 670 + v), 0, .9)
    at(out, burst(.12, 300, 3500, 38, 675 + v), 0, 1.0)
    at(out, thump(95, .18, 26), 0, .6)
    at(out, debris(.5, 11, 350, 1300, 48, 680 + 20 * v, splinter), .04, .5)
    return room(drive(out, 1.6), .25, .18)


def door():
    out = buf(.75)
    slide = band(.42, 160, 1300, 730) * swell(.42, .4, 1.1) * (.75 + .25 * band(.42, 8, 40, 731))
    at(out, slide, 0, .5)
    at(out, thump(78, .3, 16), .42, 1.0)
    at(out, struck(210, .25, 20, WOOD, 732), .42, .5)
    at(out, struck(480, .2, 24, METAL, 733), .44, .18)
    return room(drive(out, 1.6), .4, .28)


def gate():
    out = buf(.95)
    rng = np.random.default_rng(740)
    for i in range(9):  # chain running over a wheel
        at(out, struck(rng.uniform(500, 900), .1, 40, METAL, 741 + i), i * .05 + rng.uniform(0, .015), .22)
    at(out, band(.48, 200, 1400, 750) * swell(.48, .6, 1.2), 0, .25)
    at(out, thump(54, .5, 9), .48, 1.2)
    at(out, struck(165, .45, 9, PLATE, 751), .48, .7)
    at(out, burst(.2, 250, 3000, 24, 752), .48, .7)
    return room(drive(out, 2.0), .7, .32)


def noise_rock():
    out = buf(.6)
    for i, t0 in enumerate((0, .13, .22, .28, .32)):
        at(out, chip(620 + 70 * (i % 3), .1, 48, 760 + i), t0, 1 / (1 + .55 * i))
    return room(out, .5, .3)


def puzzle_step():
    out = buf(.4)
    at(out, burst(.2, 200, 1200, 14, 770), 0, .4)
    at(out, thump(90, .2, 22), .1, .9)
    at(out, chip(420, .15, 28, 771), .1, .8)
    return room(out, .4, .25)


def puzzle_fail():
    out = buf(.7)
    for i, (t0, g) in enumerate(((0, .6), (.11, .7), (.24, 1.1))):  # everything dropping back
        at(out, thump(84 - 12 * i, .3, 18), t0, g)
        at(out, chip(340 - 40 * i, .15, 26, 780 + i), t0, g * .7)
    at(out, band(.3, 150, 900, 785) * swell(.3, .3, 1.2), .25, .3)
    return room(drive(out, 1.6), .5, .28)


# ------------------------------------------------------------------ loot
def coin(f, seed, sec=.22, k=22):
    return struck(f, sec, k, METAL, seed, .03) + burst(sec, 3500, 9000, 120, seed) * .3


def pickup_gold(v=0):
    out = buf(.28)
    for i, (t0, g) in enumerate(((0, 1), (.045, .7), (.085, .5))):
        at(out, coin(2300 + 330 * ((i + v) % 3), 800 + 5 * v + i), t0, g)
    return room(out, .15, .1, 5000)


def pickup_xp(v=0):
    return room(struck(1250 + 90 * v, .1, 48, GLASS, 820 + v) * .8 + burst(.1, 1500, 5000, 90, 825 + v) * .4, .1, .1)


def pickup_health():
    out = buf(.5)
    at(out, air(.35, 250, 1100, 830, .5), 0, .6)
    at(out, struck(mtof(57), .45, 8, GLASS, 836), .08, .35)
    return room(out, .3, .2)


def potion():
    out = buf(.65)
    at(out, burst(.05, 500, 3000, 85, 840), 0, .7)            # cork
    at(out, struck(410, .06, 60, WOOD, 841), 0, .6)
    for i, t0 in enumerate((.14, .29, .43)):                  # swallows
        at(out, band(.11, 180, 620, 842 + i) * swell(.11, .4, 1.5), t0, .8)
        at(out, thump(125 - 8 * i, .1, 34), t0 + .03, .4)
    at(out, struck(1700, .12, 34, GLASS, 846), .56, .15)
    return room(out, .15, .12)


def item_found():
    """Leather and steel being picked up."""
    out = buf(.5)
    at(out, burst(.12, 300, 1800, 30, 850), 0, .6)
    at(out, struck(880, .45, 11, METAL, 851), .05, .45)
    at(out, air(.18, 1500, 4500, 852, .3), .04, .25)
    return room(out, .35, .2, 4000)


def loot_box():
    out = buf(.7)
    for i, t0 in enumerate((0, .16)):
        at(out, thump(88 - 10 * i, .22, 20), t0, .8 + .3 * i)
        at(out, struck(190, .2, 24, WOOD, 860 + i), t0, .7)
    at(out, struck(620, .25, 20, METAL, 862), .18, .3)         # the hasp
    at(out, burst(.12, 300, 2200, 34, 863), .16, .6)
    return room(drive(out, 1.5), .35, .22)


def unbox():
    out = buf(.95)
    at(out, struck(760, .12, 38, METAL, 870), 0, .6)           # the lock
    at(out, burst(.05, 900, 5000, 80, 871), 0, .5)
    at(out, band(.35, 220, 1300, 872) * swell(.35, .5, 1.2), .09, .4)  # the lid
    at(out, thump(84, .25, 18), .42, .7)
    at(out, struck(mtof(57), .5, 6, BELL, 873), .43, .28)
    return room(out, .6, .28)


def buy():
    out = buf(.45)
    at(out, thump(125, .1, 38), 0, .5)
    for i, t0 in enumerate((0, .06, .1, .17)):                 # coins on a counter
        at(out, coin(1900 + 260 * (i % 3), 880 + i, .24, 20), t0, .8 - .13 * i)
    at(out, struck(230, .14, 32, WOOD, 885), .01, .5)
    return room(out, .2, .14, 4500)


# ------------------------------------------------------------------ menus: small switches, not beeps
def ui_move():
    return struck(1150, .03, 160, WOOD, 900) * .7 + burst(.03, 1500, 5000, 220, 901) * .5


def ui_confirm():
    out = buf(.1)
    at(out, burst(.03, 1200, 5000, 180, 910), 0, .5)
    at(out, struck(520, .08, 62, WOOD, 911), .012, .8)
    at(out, thump(160, .06, 60), .012, .4)
    return out


def ui_back():
    out = buf(.1)
    at(out, struck(340, .08, 58, WOOD, 920), 0, .8)
    at(out, burst(.03, 800, 3000, 160, 921), .02, .4)
    return out


CUES = {
    "hit": hit, "hit_heavy": hit_heavy, "player_hurt": player_hurt, "enemy_die": enemy_die, "player_down": player_down,
    "revive": revive, "dodge": dodge, "cast": cast, "pickup_gold": pickup_gold, "pickup_health": pickup_health,
    "pickup_xp": pickup_xp, "potion": potion, "level_up": level_up, "stairs": stairs, "trap": trap, "prop_break": prop_break,
    "alert": alert, "boss_intro": boss_intro, "boss_phase": boss_phase, "boss_die": boss_die, "victory": victory,
    "defeat": defeat, "loot_box": loot_box, "unbox": unbox, "finisher": finisher, "hype_up": hype_up,
    "achievement": achievement, "secret": secret, "item_found": item_found, "buy": buy, "ui_move": ui_move,
    "ui_confirm": ui_confirm, "ui_back": ui_back, "strike_warning": strike_warning, "quest_step": quest_step,
    "story_sting": story_sting, "door": door, "noise": noise_rock,
    "swing": swing, "bow": bow, "enemy_swing": enemy_swing, "enemy_shot": enemy_shot, "boss_tell": boss_tell, "gate": gate,
    "puzzle_step": puzzle_step, "puzzle_fail": puzzle_fail, "blast": blast,
}
# Cues heard over and over get this many takes (<cue>.wav, <cue>_2.wav, ...). SoundBank.CUES "takes" must match.
TAKES = {"hit": 4, "hit_heavy": 3, "player_hurt": 3, "enemy_die": 3, "swing": 3, "enemy_swing": 3, "bow": 3, "enemy_shot": 3,
         "cast": 3, "dodge": 2, "blast": 2, "alert": 2, "boss_tell": 3, "prop_break": 3, "pickup_gold": 3, "pickup_xp": 3}
LEAN = .68
QUIET = {"ui_move", "ui_confirm", "ui_back"}  # UI sounds sit at ~0.5, everything else at ~0.8


def finish(x, peak):
    x = highpass(fade_edges(np.asarray(x, dtype=float), 1), 30, 1)  # kill DC / sub rumble so there are no clicks
    # Lean off the lows: weight you feel on headphones must not use up the level that small speakers can play.
    x = x - LEAN * lowpass(x, 170, 1)
    k = int(len(x) * .15)
    x[-k:] *= np.linspace(1, 0, k)
    return fade_edges(x, 1) * (peak / max(np.max(np.abs(x)), 1e-9))


def save(path, x):
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


if __name__ == "__main__":
    names = sys.argv[1:] or list(CUES)
    for n in names:
        if n not in CUES:
            sys.exit(f"unknown cue {n}; known: {', '.join(CUES)}")
    os.makedirs(OUT_DIR, exist_ok=True)
    t0 = time.time()
    for n in names:
        for v in range(TAKES.get(n, 1)):
            x = finish(CUES[n](v) if n in TAKES else CUES[n](), 0.5 if n in QUIET else 0.8)
            p = os.path.join(OUT_DIR, n + (f"_{v + 1}" if v else "") + ".wav")
            save(p, x)
            print(f"{os.path.basename(p):22s} {len(x) / SR:4.2f}s  {os.path.getsize(p) / 1024:5.0f} KB")
    print(f"done in {time.time() - t0:.0f}s")
