#!/usr/bin/env python3
"""The title cold open's sound: generates game/assets/audio/sfx/cold_open.wav and title_sting.wav.

Usage:  python3 audio/cold_open.py

cold_open    7 s of Sewers under the scene: drips, the lamp's hum, things moving in the dark, lights out.
             Its times are ColdOpen's (game/ui/cold_open.gd): change both together.
title_sting  the lamp slams back on and the logo lands. Two bars at the title track's tempo and key (music.py
             "title": 120 bpm, B flat major): a hit per logo word, a brass run up, a held dominant, and a landing
             on beat 9, which is where ColdOpen starts the title track (SoundBank.TITLE_STING_LENGTH).
Outputs are generated: never hand-edit them, change this file and re-run.
"""
import os

import numpy as np

from music import INST, SND
from sfx import OUT_DIR, T, at, save
from synth import SR, clank, fade_edges, highpass, lowpass, mtof, noise, reverb

BEAT = 0.5
STING_BEATS = 8


def mono_buf(sec):
    return np.zeros(int(sec * SR))


def nz(sec, seed=1):
    return noise(int(sec * SR), seed)


def decay(sec, k):
    return np.exp(-T(sec) * k)


def sweep(f0, f1, sec):
    t = T(sec)
    return np.sin(2 * np.pi * np.cumsum(f0 + (f1 - f0) * t / sec) / SR)


def bellp(f, sec, k=6):
    t = T(sec)
    return sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * (k + 3 * i)) for i, (r, a) in enumerate([(1, 1), (2.01, .4), (3.02, .2)]))


def finish(x, peak):
    """Normalised without sfx.finish's long fade: the bed has to run at full level right up to the reveal."""
    x = fade_edges(highpass(fade_edges(np.asarray(x, dtype=float), 3), 25, 1), 4)
    return x * (peak / max(np.max(np.abs(x)), 1e-9))


def _skitter(buf, t0, steps, gain, seed):
    """Small wet feet: a run of clicks that speeds up."""
    t = t0
    for i in range(steps):
        tap = highpass(nz(0.03, seed + i), 1500) * decay(0.03, 150) + sweep(520 + 60 * (i % 3), 300, 0.03) * decay(0.03, 110) * .5
        at(buf, tap, t, gain * (0.6 + 0.4 * ((i * 7) % 5) / 4))
        t += 0.085 - 0.004 * min(i, 9)


def _hum(sec):
    t = T(sec)
    return (np.sin(2 * np.pi * 120 * t) + .5 * np.sin(2 * np.pi * 240 * t) + .25 * np.sin(2 * np.pi * 600 * t)) * .5


def cold_open():
    out = mono_buf(7.0)
    # the room: a low rumble that never stops
    room = lowpass(nz(7.0, 11), 180, 2)
    at(out, room / np.max(np.abs(room)) * np.minimum(1, T(7.0) / 0.8), 0, .16)
    wet = mono_buf(7.0)
    for t0, k in [(0.25, 0), (0.95, 3), (2.55, 1), (3.3, 5), (4.6, 2), (6.0, 4), (6.55, 1)]:
        at(wet, SND["drip"](k), t0, .3)
    # the lamp: two stutters, then on (1.5, 1.95, 2.4), and out (5.0, 5.4)
    for t0, sec in [(1.5, .1), (1.95, .15), (2.4, 2.6), (5.2, .2)]:
        at(out, _hum(sec) * np.minimum(1, (sec - T(sec)) / .02), t0, .11)
        at(wet, clank(2, 900), t0, .16)
    # company: left, then right, then everywhere
    _skitter(wet, 3.55, 8, .5, 200)
    _skitter(wet, 4.25, 10, .6, 230)
    # lights out: the breaker drops
    at(wet, sweep(120, 38, .5) * decay(.5, 9), 5.4, .45)
    at(wet, clank(5, 300), 5.4, .3)
    _skitter(wet, 5.7, 9, .45, 260)
    _skitter(wet, 5.95, 9, .5, 290)
    # a short breath in before the hit
    n = int(.75 * SR)
    suck = highpass(nz(.75, 31), 900)[:n] * (np.arange(n) / n) ** 3
    at(out, suck, 6.22, .3)
    return out + reverb(wet, 1.4, .35, seed=4, damp=3200)[:len(out)]


def _brass(buf, beat, notes, beats, gain, inst="brass"):
    for m in notes:
        n = int(beats * BEAT * SR + .12 * SR)
        s = INST[inst](mtof(m), n)
        s = s / np.max(np.abs(s))
        k = int(.1 * SR)
        s[-k:] *= np.linspace(1, 0, k)
        at(buf, s, beat * BEAT, gain)


def _hit(buf, beat, gain):
    at(buf, SND["kick_big"](0), beat * BEAT, gain)
    at(buf, SND["timp"](0), beat * BEAT, gain * .7)
    at(buf, SND["snare"](3), beat * BEAT, gain * .45)


def title_sting():
    out = mono_buf(STING_BEATS * BEAT + 1.6)
    # DUNGEON (beat 0), CRAWLER (beat 1): the tonic, then the subdominant
    at(out, clank(7, 240), 0, .55)
    at(out, SND["crash"](9), 0, .4)
    _hit(out, 0, .95)
    _brass(out, 0, [46, 58, 62, 65, 70], .8, .17)
    _hit(out, 1, .95)
    _brass(out, 1, [51, 58, 63, 67, 75], .8, .17)
    # the run up
    for i, m in enumerate([65, 70, 74, 77]):
        _brass(out, 2 + i * .5, [m, m - 12], .45, .2)
        at(out, SND["snare_soft"](i), (2 + i * .5) * BEAT, .3)
    _brass(out, 2, [43, 50], 1.9, .12, "lowbrass")
    # the held dominant, over a roll that opens up
    _hit(out, 4, .75)
    _brass(out, 4, [41, 53, 60, 65, 70], 1.9, .14)
    _brass(out, 6, [41, 53, 60, 63, 69], 1.8, .15)
    _brass(out, 4, [79], 1.4, .2)
    _brass(out, 5.5, [77], .45, .2)
    _brass(out, 6, [81], 1.8, .22)
    for i in range(16):
        at(out, SND["snare_soft"](i % 4), (6 + i * .125) * BEAT, .1 + .3 * i / 15)
    for i in range(4):
        at(out, bellp(mtof([82, 86, 89, 94][i]), .5, 7), (4 + i * .25) * BEAT, .08)
    # home, where the title track comes in
    _hit(out, 8, .8)
    at(out, SND["crash"](9), 8 * BEAT, .35)
    _brass(out, 8, [46, 58, 65, 70, 74, 82], .7, .15)
    out = np.tanh(out * 1.25) / 1.25
    return reverb(out, 1.5, .2, seed=3)[:len(out)]


if __name__ == "__main__":
    for name, x in (("cold_open", cold_open()), ("title_sting", title_sting())):
        # let the tail ring out to silence instead of stopping on the last sample
        k = int((.05 if name == "cold_open" else .9) * SR)
        x = np.array(x)
        x[-k:] *= np.linspace(1, 0, k) ** 1.5
        path = os.path.join(OUT_DIR, name + ".wav")
        save(path, finish(x, .8))
        print(f"{name}.wav  {len(x) / SR:.2f}s  {os.path.getsize(path) // 1024} KB")
