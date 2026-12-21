#!/usr/bin/env python3
"""Dungeon Crawler sound effects: generates game/assets/audio/sfx/<cue>.wav (mono, 16-bit, 44.1 kHz).

Usage:  python3 audio/sfx.py            # every cue
        python3 audio/sfx.py hit buy    # some cues
Outputs are generated: never hand-edit them, change the cue functions below and re-run.
"""
import os
import sys
import time
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from synth import SR, mtof, osc, lowpass, highpass, noise, fade_edges, env, kick, snare, clank, crash  # noqa: E402

OUT_DIR = os.path.join(HERE, "..", "game", "assets", "audio", "sfx")


# ------------------------------------------------------------------ helpers
def T(sec):
    return np.arange(int(sec * SR)) / SR


def sweep(f0, f1, sec, kind="sine", curve=1.0):
    t = T(sec)
    f = f0 + (f1 - f0) * (t / sec) ** curve
    ph = 2 * np.pi * np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(ph)
    if kind == "square":
        return np.sign(np.sin(ph)) * 0.6 + np.sin(ph) * 0.4
    if kind == "saw":
        return sum(np.sin(k * ph) / k for k in range(1, 8))
    return np.sin(ph)


def tone(m, sec, kind="sine", decay=6, harm=12):
    n = int(sec * SR)
    x = osc(mtof(m), n, kind, harm)
    return x * np.exp(-np.arange(n) / SR * decay)


def at(buf, sig, t0, gain=1.0):
    i = int(t0 * SR)
    if i >= len(buf):
        return
    e = min(len(buf), i + len(sig))
    buf[i:e] += sig[: e - i] * gain


def mono_buf(sec):
    return np.zeros(int(sec * SR))


def nz(sec, seed=1):
    return noise(int(sec * SR), seed)


def decay(sec, k):
    return np.exp(-T(sec) * k)


def drive(x, amount):
    """Soft clipping: louder for its peak, with overtones."""
    return np.tanh(x / max(np.max(np.abs(x)), 1e-9) * amount)


def bellp(f, sec, k=6):
    t = T(sec)
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * (k + 3 * i)) for i, (r, a) in enumerate([(1, 1), (2.01, .4), (3.02, .2)]))


# ------------------------------------------------------------------ cues
def hit():
    t = T(0.16)
    body = sweep(260, 90, 0.16) * np.exp(-t * 28)
    snap = highpass(nz(0.16, 2), 1800) * np.exp(-t * 60)
    knock = sweep(620, 300, 0.16) * np.exp(-t * 35)  # carries on small speakers
    return drive(body + 0.6 * knock + 0.7 * snap, 2.5)


def hit_heavy():
    t = T(0.4)
    body = sweep(180, 45, 0.4) * np.exp(-t * 11)
    crack = highpass(nz(0.4, 3), 1200) * np.exp(-t * 28)
    ring = np.sin(2 * np.pi * 600 * t) * np.exp(-t * 30) * 0.3
    knock = sweep(480, 190, 0.4) * np.exp(-t * 16)
    return drive(body * 1.1 + knock * 0.7 + crack * 0.8 + ring, 2.5)


def player_hurt():
    t = T(0.35)
    thud = sweep(150, 55, 0.35) * np.exp(-t * 14)
    buzz = lowpass(sweep(190, 120, 0.35, "square"), 900) * np.exp(-t * 9) * np.minimum(1, t / 0.01) * 0.5
    grunt = lowpass(sweep(420, 230, 0.35, "saw"), 1500) * np.exp(-t * 11) * 0.5  # carries on small speakers
    return drive(thud + buzz + grunt + lowpass(nz(0.35, 4), 700) * np.exp(-t * 30) * 0.5, 1.8)


def enemy_die():
    pop = sweep(500, 120, 0.12) * decay(0.12, 35)
    out = mono_buf(0.5)
    at(out, pop, 0)
    crumble = highpass(lowpass(nz(0.45, 5), 4000), 400) * decay(0.45, 8)
    crumble *= (np.random.default_rng(6).random(len(crumble)) > 0.35)  # crunchy gating
    at(out, crumble, 0.03, 0.6)
    return out


def player_down():
    t = T(1.0)
    f = 440 * np.exp(-t * 1.8)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.6 + np.sign(np.sin(2 * np.pi * np.cumsum(f * 0.5) / SR)) * 0.2
    return lowpass(x, 1800) * np.minimum(1, t / 0.01) * (1 - t) ** 1.5


def revive():
    out = mono_buf(0.9)
    for i, m in enumerate([72, 76, 79, 84, 88, 91]):
        at(out, bellp(mtof(m), 0.6, 5), i * 0.07, 0.5)
    t = T(0.9)
    at(out, highpass(nz(0.9, 7), 4000) * np.sin(np.pi * t / t[-1]) * 0.2, 0)
    return out


def dodge():
    t = T(0.25)
    x = highpass(lowpass(nz(0.25, 8), 5000), 600)
    return x * np.sin(np.pi * (t / t[-1]) ** 0.7) ** 2


def cast():
    t = T(0.5)
    swoosh = lowpass(highpass(nz(0.5, 9), 800), 6000) * np.sin(np.pi * (t / t[-1]) ** 0.8) ** 2 * 0.6
    out = swoosh.copy()
    for i, m in enumerate([84, 88, 91, 96]):
        at(out, tone(m, 0.25, "sine", 12), 0.08 + i * 0.06, 0.25)
    return out


def pickup_gold():
    out = mono_buf(0.5)
    at(out, tone(83, 0.12, "square", 9, 6), 0, 0.5)
    at(out, tone(88, 0.4, "square", 7, 6), 0.07, 0.5)
    return out


def pickup_health():
    t = T(0.4)
    f = 300 + 700 * (t / t[-1]) ** 1.5
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / t[-1]) ** 0.5
    return x * 0.8 + 0.25 * np.sin(2 * np.pi * np.cumsum(f * 2) / SR) * decay(0.4, 6)


def pickup_xp():
    out = mono_buf(0.2)
    at(out, tone(96, 0.08, "sine", 25), 0, 0.6)
    at(out, tone(103, 0.12, "sine", 22), 0.04, 0.5)
    return out


def potion():
    out = mono_buf(0.6)
    for i, (f0, f1) in enumerate([(300, 700), (350, 800), (280, 650)]):
        t = T(0.1)
        b = np.sin(2 * np.pi * np.cumsum(f0 + (f1 - f0) * t / 0.1) / SR) * np.exp(-t * 25)
        at(out, b, 0.04 + i * 0.16, 0.7)
    at(out, lowpass(nz(0.5, 11), 900) * decay(0.5, 6) * 0.1, 0)
    return out


def level_up():
    out = mono_buf(1.3)
    for i, m in enumerate([60, 64, 67, 72, 76, 79, 84]):
        at(out, tone(m, 0.5 if i == 6 else 0.2, "square", 5 if i == 6 else 12, 8), i * 0.1, 0.4)
        at(out, tone(m + 12, 0.5 if i == 6 else 0.2, "sine", 6), i * 0.1, 0.3)
    return out


def stairs():
    out = mono_buf(0.8)
    for i in range(6):
        t0 = i * 0.1
        at(out, (lowpass(nz(0.06, 20 + i), 1200) * decay(0.06, 50) + np.sin(2 * np.pi * (140 - i * 6) * T(0.06)) * decay(0.06, 40) * .6), t0, 0.8 - i * 0.07)
    t = T(0.8)
    at(out, lowpass(nz(0.8, 30), 2500) * np.sin(np.pi * (t / t[-1]) ** 0.5) * 0.25, 0)
    return out


def trap():
    t = T(0.18)
    return highpass(nz(0.18, 12), 1500) * decay(0.18, 70) + np.sin(2 * np.pi * 1100 * t) * decay(0.18, 45) * 0.5 + clank(3, 900)[: len(t)] * 0.3


def prop_break():
    out = mono_buf(0.5)
    at(out, (lowpass(nz(0.12, 13), 1500) * decay(0.12, 40) + np.sin(2 * np.pi * 120 * T(0.12)) * decay(0.12, 35)), 0, 1.0)
    rng = np.random.default_rng(14)
    for i in range(10):
        n = rng.integers(0, 3)
        at(out, highpass(nz(0.03, 15 + i), 1500 + 400 * n) * decay(0.03, 80), 0.04 + i * 0.03 + rng.uniform(0, .015), 0.5)
    return out


def alert():
    out = mono_buf(0.3)
    at(out, tone(88, 0.12, "square", 14, 6), 0, 0.6)
    at(out, tone(95, 0.16, "square", 10, 6), 0.1, 0.6)
    return out


def boss_intro():
    t = T(2.0)
    brass = lowpass(osc(mtof(34), len(t), "brass", 14), 900) * env(len(t), 0.12, 0.5, 0.5, 0.5) * 0.6
    brass += lowpass(osc(mtof(41), len(t), "brass", 14), 900) * env(len(t), 0.12, 0.5, 0.4, 0.5) * 0.4
    hit_ = np.concatenate([sweep(100, 35, 1.6) * decay(1.6, 2.5), np.zeros(len(t) - int(1.6 * SR))])
    out = brass + hit_ * 1.2
    for dt in (0, 0.5):
        at(out, kick(0.4, 1.5), dt, 0.7)
    return drive(out, 3.0)  # the overtones carry it on small speakers


def boss_phase():
    out = mono_buf(1.5)
    t = T(0.9)
    riser = sweep(200, 1400, 0.9, "saw", 2) * (t / t[-1]) ** 2 * 0.5
    at(out, lowpass(riser, 3500), 0)
    at(out, highpass(nz(0.9, 40), 2000) * (t / t[-1]) ** 2 * 0.3, 0)
    at(out, sweep(120, 40, 0.6) * decay(0.6, 6), 0.9, 1.0)
    at(out, crash(5)[: int(0.6 * SR)], 0.9, 0.8)
    return out


def boss_die():
    t = T(2.5)
    boom = sweep(110, 28, 2.5, "sine", 0.4) * np.exp(-t * 2.2)
    rumble = lowpass(nz(2.5, 50), 500) * np.exp(-t * 2.0)
    deb = highpass(lowpass(nz(2.5, 51), 5000), 600) * np.exp(-t * 4) * 0.5
    return boom * 1.2 + rumble * 0.9 + deb


def victory():
    out = mono_buf(3.0)
    seq = [(0, 60, .2), (.18, 60, .2), (.36, 60, .2), (.54, 64, .5), (1.1, 62, .2), (1.3, 67, 1.6)]
    for t0, m, d in seq:
        for dm, g in ((0, .35), (4 if m != 67 else 4, .22), (7, .22)):
            n = int((d + .15) * SR)
            s = lowpass(osc(mtof(m + dm), n, "brass", 14, vib=0.004), 3000) * env(n, 0.02, 0.2, 0.8, 0.12)
            at(out, s, t0, g)
    return out


def defeat():
    out = mono_buf(3.0)
    for t0, m, d in [(0, 62, .6), (0.65, 61, .6), (1.3, 60, .6), (1.95, 59, 1.0)]:
        n = int((d + .2) * SR)
        f = mtof(m) * (1 + 0.012 * np.sin(2 * np.pi * 5 * np.arange(n) / SR))
        s = lowpass(sum(np.sin(k * 2 * np.pi * np.cumsum(f) / SR) / k ** 1.1 for k in range(1, 12)), 1600)
        at(out, s * env(n, 0.05, 0.3, 0.8, 0.2), t0, 0.5)
    # last note droops
    t = T(1.1)
    f = mtof(55) * (1 - 0.18 * (t / t[-1]) ** 2)
    s = lowpass(sum(np.sin(k * 2 * np.pi * np.cumsum(f) / SR) / k for k in range(1, 12)), 1200) * env(len(t), 0.05, 0.4, 0.7, 0.4)
    at(out, s, 1.95, 0.5)
    return out


def loot_box():
    out = mono_buf(1.0)
    t0, gap = 0.0, 0.07
    i = 0
    while t0 < 0.9:
        at(out, (highpass(nz(0.05, 60 + i), 900) * decay(0.05, 55) + np.sin(2 * np.pi * (200 + 8 * i) * T(0.05)) * decay(0.05, 50) * .5), t0, 0.4 + 0.5 * t0)
        t0 += gap
        gap *= 0.96
        i += 1
    return out


def unbox():
    out = mono_buf(1.0)
    for i, m in enumerate([79, 84, 88, 91]):
        at(out, bellp(mtof(m), 0.9, 4), i * 0.06, 0.45)
    at(out, highpass(nz(0.4, 61), 6000) * decay(0.4, 8) * 0.25, 0)
    return out


def finisher():
    out = mono_buf(1.5)
    at(out, hit_heavy(), 0, 1.0)
    at(out, sweep(90, 30, 0.6) * decay(0.6, 5), 0, 0.8)
    t = T(1.4)
    cym = highpass(nz(1.4, 62), 5000) * ((t / 1.4) ** 2 * np.exp(-(t / 1.4) * 2.5))
    at(out, cym / (cym.max() + 1e-9) * 0.5, 0.1)
    return out


def hype_up():
    t = T(0.45)
    f = 250 * 2 ** (t / t[-1] * 2.5)
    x = lowpass(sum(np.sin(k * 2 * np.pi * np.cumsum(f) / SR) / k for k in range(1, 6)), 4000)
    return x * np.sin(np.pi * (t / t[-1]) ** 0.7) ** 0.7


def achievement():
    out = mono_buf(0.8)
    at(out, bellp(mtof(79), 0.5, 5), 0, 0.5)
    at(out, bellp(mtof(86), 0.7, 4), 0.14, 0.55)
    return out


def secret():
    out = mono_buf(1.1)
    for i, m in enumerate([67, 70, 75]):  # minor-ish rise
        at(out, bellp(mtof(m), 0.8, 4) * 0.5 + np.pad(tone(m + 12, 0.5, "sine", 5), (0, int(0.3 * SR))) * 0.2, i * 0.22, 0.6)
    return out


def item_found():
    out = mono_buf(0.7)
    for i, m in enumerate([88, 93, 97, 100]):
        at(out, tone(m, 0.25, "sine", 12) * 0.6, i * 0.05, 0.7)
    at(out, highpass(nz(0.5, 63), 5000) * decay(0.5, 9) * 0.12, 0)
    return out


def buy():
    out = mono_buf(0.9)
    at(out, highpass(nz(0.06, 64), 2000) * decay(0.06, 60) + np.sin(2 * np.pi * 150 * T(0.06)) * decay(0.06, 50), 0, 0.5)
    at(out, bellp(2000, 0.5, 6) * 0.6, 0.12, 0.7)
    at(out, bellp(2640, 0.7, 5) * 0.6, 0.2, 0.7)
    return out


def ui_move():
    return tone(96, 0.04, "sine", 60)


def ui_confirm():
    out = mono_buf(0.2)
    at(out, tone(84, 0.07, "square", 20, 5), 0, 0.6)
    at(out, tone(91, 0.12, "square", 18, 5), 0.05, 0.6)
    return out


def ui_back():
    out = mono_buf(0.2)
    at(out, tone(91, 0.07, "square", 20, 5), 0, 0.6)
    at(out, tone(82, 0.12, "square", 18, 5), 0.05, 0.6)
    return out


def strike_warning():
    out = mono_buf(0.7)
    for t0 in (0, 0.28):
        n = int(0.2 * SR)
        s = (np.sin(2 * np.pi * 880 * np.arange(n) / SR) + 0.4 * np.sign(np.sin(2 * np.pi * 880 * np.arange(n) / SR)))
        at(out, fade_edges(s, 8), t0, 0.6)
    return out


def quest_step():
    out = mono_buf(0.5)
    at(out, bellp(mtof(79), 0.3, 8), 0, 0.5)
    at(out, bellp(mtof(84), 0.4, 6), 0.1, 0.5)
    return out


def story_sting():
    out = mono_buf(1.4)
    for t0, notes, d, g in [(0, [57, 64, 69], .25, .5), (0.3, [59, 66, 71], .25, .5), (0.6, [64, 71, 76], .8, .6)]:
        for m in notes:
            n = int((d + .2) * SR)
            s = lowpass(osc(mtof(m), n, "brass", 16), 3500) * env(n, 0.015, 0.1, 0.7, 0.15)
            at(out, s, t0, g)
    at(out, sweep(90, 45, 0.3) * decay(0.3, 12), 0.6, 0.5)
    return out


def door():
    out = mono_buf(0.9)
    t = T(0.6)
    f = 90 + 40 * np.sin(2 * np.pi * 3 * t) + 30 * t
    creak = lowpass(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.4, 1200) * np.sin(np.pi * t / t[-1]) ** 1.5
    creak *= 0.6 + 0.4 * np.sin(2 * np.pi * 22 * t)
    at(out, creak, 0, 0.7)
    at(out, sweep(110, 45, 0.25) * decay(0.25, 18) + lowpass(nz(0.25, 66), 600) * decay(0.25, 30), 0.6, 1.0)
    return out


def noise_rock():
    out = mono_buf(0.7)
    for i, t0 in enumerate([0, 0.11, 0.2, 0.27, 0.36, 0.42]):
        g = 1.0 / (1 + i * 0.35)
        at(out, (highpass(nz(0.05, 70 + i), 800 + 250 * i) * decay(0.05, 60) + np.sin(2 * np.pi * (400 + 90 * (i % 3)) * T(0.05)) * decay(0.05, 70) * .5), t0, g)
    return out


def swing():
    t = T(0.18)
    x = lowpass(highpass(nz(0.18, 80), 500), 2600)
    return x * np.sin(np.pi * (t / t[-1]) ** 0.6) ** 2


def bow():
    t = T(0.3)
    string = sum(np.sin(2 * np.pi * f * t) * a for f, a in ((196, 1), (394, .6), (791, .3))) * np.exp(-t * 24)
    whiff = highpass(nz(0.3, 81), 1500) * np.sin(np.pi * np.minimum(1, t / 0.16)) ** 2 * 0.3
    return string + whiff + highpass(nz(0.3, 82), 2500) * np.exp(-t * 120) * 0.5


def enemy_swing():
    t = T(0.22)
    x = lowpass(highpass(nz(0.22, 83), 250), 1300)
    return x * np.sin(np.pi * (t / t[-1]) ** 0.7) ** 2


def enemy_shot():
    t = T(0.22)
    return sweep(700, 260, 0.22, "square", 0.6) * np.exp(-t * 20) * 0.5 + lowpass(nz(0.22, 84), 2500) * np.exp(-t * 26) * 0.6


def boss_tell():
    t = T(0.5)
    growl = lowpass(sweep(110, 210, 0.5, "saw"), 1400) * (0.65 + 0.35 * np.sin(2 * np.pi * 27 * t))
    return drive(growl, 1.8) * np.sin(np.pi * (t / t[-1]) ** 1.6) ** 0.8


def gate():
    out = mono_buf(0.9)
    for i in range(7):
        c = clank(90 + i, 520 + 60 * (i % 3))
        at(out, c, i * 0.055, 0.3)
    at(out, sweep(180, 60, 0.35) * decay(0.35, 12) + sweep(420, 260, 0.35) * decay(0.35, 18) * 0.6, 0.42, 1.0)
    at(out, clank(97, 380), 0.42, 0.7)
    return out


def puzzle_step():
    out = mono_buf(0.4)
    at(out, sweep(300, 160, 0.12) * decay(0.12, 35) + highpass(nz(0.12, 85), 1500) * decay(0.12, 90) * 0.6, 0, 1.0)
    at(out, bellp(mtof(76), 0.32, 9), 0.06, 0.4)
    return out


def puzzle_fail():
    out = mono_buf(0.6)
    for t0, m in ((0, 58), (0.18, 52)):
        n = int(0.3 * SR)
        at(out, lowpass(osc(mtof(m), n, "square", 12), 1600) * env(n, 0.005, 0.1, 0.6, 0.1), t0, 0.6)
    return out


def blast():
    t = T(0.8)
    boom = sweep(190, 38, 0.8, "sine", 0.5) * np.exp(-t * 6)
    body = lowpass(nz(0.8, 86), 1400) * np.exp(-t * 8)
    return drive(boom + body * 1.2 + highpass(nz(0.8, 87), 1500) * np.exp(-t * 30) * 0.6, 2.2)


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
QUIET = {"ui_move", "ui_confirm", "ui_back"}  # UI sounds sit at ~0.5, everything else at ~0.8


def finish(x, peak):
    x = np.asarray(x, dtype=float)
    x = fade_edges(x, 3)
    x = highpass(x, 25, 1)  # kill DC / sub rumble so there are no clicks
    x = fade_edges(x, 4)
    x = x * (peak / max(np.max(np.abs(x)), 1e-9))
    return x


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
        x = finish(CUES[n](), 0.5 if n in QUIET else 0.8)
        p = os.path.join(OUT_DIR, n + ".wav")
        save(p, x)
        print(f"{n + '.wav':22s} {len(x) / SR:4.2f}s  {os.path.getsize(p) / 1024:5.0f} KB")
    print(f"done in {time.time() - t0:.0f}s")
