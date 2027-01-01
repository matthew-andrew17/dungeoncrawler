#!/usr/bin/env python3
"""Dungeon Crawler music: generates game/assets/audio/music/<id>_calm.ogg + <id>_fight.ogg.

Usage:  python3 audio/music.py                 # every track
        python3 audio/music.py sewers kitchens # some tracks

Each track is two stems of identical length that loop seamlessly. `calm` is the exploration layer, `fight`
is mixed on top of it during combat (for bosses: calm = phase 1, fight = the phase-2 layer).
Outputs are generated: never hand-edit them, change the specs below and re-run.
"""
import os
import subprocess
import sys
import tempfile
import time
from bisect import bisect_right
from multiprocessing import Pool

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from synth import *  # noqa: E402,F401

OUT_DIR = os.path.join(HERE, "..", "game", "assets", "audio", "music")

MODES = {"major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10], "dorian": [0, 2, 3, 5, 7, 9, 10],
         "mixolydian": [0, 2, 4, 5, 7, 9, 10]}
QUAL = {"M": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "M7": [0, 4, 7, 11],
        "dim": [0, 3, 6], "sus": [0, 5, 7], "5": [0, 7, 12]}


# =============================================================== instruments
def _fade(s, ms=8):
    k = min(int(ms * SR / 1000), len(s) // 2)
    if k:
        s[-k:] *= np.linspace(1, 0, k)
    return s


def addpluck(f, n, p=1.0, d0=3.0, dk=1.0, K=20, odd=False, att=0.002):
    t = np.arange(n) / SR
    ks = np.arange(1, K + 1)
    ks = ks[f * ks < SR * 0.45]
    amps = 1 / ks ** p
    if odd:
        amps = amps * (ks % 2)
    dec = np.exp(-t[None, :] * (d0 + dk * ks[:, None]))
    s = (amps[:, None] * np.sin(2 * np.pi * f * ks[:, None] * t[None, :]) * dec).sum(0)
    return s * np.minimum(1, t / att)


def partials(f, n, ratios, decays, amps=None, tremolo=0.0, trate=5.0):
    t = np.arange(n) / SR
    amps = amps or [1.0] * len(ratios)
    s = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * d) for r, d, a in zip(ratios, decays, amps) if f * r < SR * 0.45)
    if tremolo:
        s = s * (1 - tremolo * (0.5 + 0.5 * np.sin(2 * np.pi * trate * t)))
    return s * np.minimum(1, t / 0.002)


def drawbars(f, n, ratios, weights, a=0.02, r=0.08):
    t = np.arange(n) / SR
    s = sum(w * np.sin(2 * np.pi * f * k * t) for k, w in zip(ratios, weights) if f * k < SR * 0.45)
    return s * env(n, a, 0.1, 0.9, r)


def _dsaw(f, n, harm, dets, vib=0.0, rate=5.0):
    return sum(osc(f * (1 + d), n, "saw", harm, vib=vib, vib_rate=rate, phase=i * 1.7) for i, d in enumerate(dets)) / len(dets)


def _breath(n, level, seed=3, lo=2000, hi=6500):
    return lowpass(highpass(noise(n, seed), lo), hi) * level


def i_epiano(f, n):
    t = np.arange(n) / SR
    s = np.sin(2 * np.pi * f * t) + 0.4 * np.sin(4 * np.pi * f * t) * np.exp(-t * 5) + 0.18 * np.sin(2 * np.pi * f * 7 * t) * np.exp(-t * 28)
    return s * env(n, 0.004, 0.5, 0.3, 0.12) * (1 - 0.1 * (0.5 + 0.5 * np.sin(2 * np.pi * 5 * t)))


def i_rhodes(f, n):
    t = np.arange(n) / SR
    s = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t) * np.exp(-t * 4) + 0.1 * np.sin(2 * np.pi * f * 5 * t) * np.exp(-t * 12)
    return s * env(n, 0.006, 0.8, 0.35, 0.15) * (1 - 0.18 * (0.5 + 0.5 * np.sin(2 * np.pi * 4.3 * t)))


def i_vibes(f, n):
    return partials(f, n, [1, 4.0, 10.0], [2.2, 9, 20], [1, 0.3, 0.08], tremolo=0.3, trate=5.5)


def i_bellarp(f, n):
    return partials(f, n, [1, 2, 3.01], [4, 8, 14], [1, 0.4, 0.2])


def i_bell(f, n):
    return partials(f, n, [1, 2.76, 5.4, 8.93], [2.2, 3.5, 5, 7], [1, 0.6, 0.35, 0.2])


def i_tubular(f, n):
    return partials(f, n, [1, 2.45, 3.9, 5.8], [1.0, 1.6, 2.4, 3.4], [1, 0.6, 0.4, 0.25])


def i_xylo(f, n):
    return partials(f, n, [1, 3.98], [9, 30], [1, 0.35])


def i_sawpluck(f, n):
    return addpluck(f, n, 1.0, 10, 2.2, 18)


def i_pluck(f, n):  # bright synth pluck
    return addpluck(f, n, 1.0, 6, 0.9, 18)


def i_harpsi(f, n):
    a = addpluck(f, n, 0.8, 4.5, 0.5, 24)
    return a + 0.4 * addpluck(f * 2, n, 0.8, 5.5, 0.6, 12)


def i_pizz(f, n):
    return addpluck(f, n, 1.3, 7, 0.7, 10)


def i_upright(f, n):
    return addpluck(f, n, 1.7, 4.5, 0.9, 8, att=0.004)


def i_tri(f, n):
    return osc(f, n, "tri", 15) * env(n, 0.004, 0.18, 0.35, 0.05)


def i_pulsebass(f, n):
    return osc(f, n, "pulse", 14, duty=0.3) * env(n, 0.003, 0.12, 0.55, 0.03)


def i_sawbass(f, n):
    return osc(f, n, "saw", 16) * env(n, 0.003, 0.1, 0.5, 0.03)


def i_sinbass(f, n):
    return (osc(f, n, "sine") + 0.25 * osc(f * 2, n, "sine")) * env(n, 0.01, 0.2, 0.8, 0.05)


def i_organ(f, n):
    return drawbars(f, n, [0.5, 1, 2, 3, 4, 6, 8], [0.5, 1, 0.7, 0.5, 0.35, 0.2, 0.15])


def i_pipe(f, n):
    return drawbars(f, n, [0.5, 1, 2, 3, 4, 5, 6, 8], [0.7, 1, 0.8, 0.55, 0.5, 0.3, 0.25, 0.15], a=0.015)


def i_choir(f, n):
    return _dsaw(f, n, 8, [-0.004, 0.004], 0.005, 5) * 0.4 + osc(f, n, "clar", 10, vib=0.006) * 0.6 * env(n, 0.25, 0.5, 0.8, 0.3)


def i_strings(f, n):
    return _dsaw(f, n, 14, [-0.005, 0, 0.005], 0.003, 5) * env(n, 0.12, 0.3, 0.85, 0.15)


def i_pad(f, n):
    return _dsaw(f, n, 10, [-0.007, 0, 0.007]) * env(n, 0.3, 0.8, 0.8, 0.3)


def i_flute(f, n):
    t = np.arange(n) / SR
    s = osc(f, n, "sine", vib=0.004) + 0.12 * np.sin(4 * np.pi * f * t) + 0.05 * np.sin(6 * np.pi * f * t)
    return s * env(n, 0.06, 0.3, 0.85, 0.08) + _breath(n, 0.05) * env(n, 0.03, 0.1, 0.5, 0.05)


def i_recorder(f, n):
    t = np.arange(n) / SR
    s = np.sin(2 * np.pi * f * t * (1 + 0.003 * np.sin(2 * np.pi * 5 * t))) + 0.06 * np.sin(6 * np.pi * f * t) + 0.02 * np.sin(10 * np.pi * f * t)
    return s * env(n, 0.04, 0.2, 0.85, 0.06) + _breath(n, 0.02) * env(n, 0.02, 0.1, 0.4, 0.04)


def i_fiddle(f, n):
    return lowpass(osc(f, n, "saw", 16, vib=0.007, vib_rate=5.8), 3500) * env(n, 0.05, 0.2, 0.8, 0.08)


def i_brass(f, n):
    return osc(f, n, "brass", 18, vib=0.004) * env(n, 0.025, 0.2, 0.8, 0.08)


def i_stab(f, n):
    return osc(f, n, "brass", 16) * env(n, 0.01, 0.1, 0.3, 0.08)


def i_muted(f, n):
    return lowpass(osc(f, n, "brass", 12, vib=0.005), 1700) * env(n, 0.04, 0.2, 0.75, 0.08)


def i_lowbrass(f, n):
    return lowpass(osc(f, n, "brass", 14, vib=0.003), 1400) * env(n, 0.05, 0.25, 0.8, 0.1)


def i_bassoon(f, n):
    return osc(f, n, "brass", 12, vib=0.003) * env(n, 0.02, 0.15, 0.6, 0.06)


def i_clar(f, n):
    return osc(f, n, "clar", 14, vib=0.004) * env(n, 0.03, 0.2, 0.75, 0.07)


def i_arp(f, n):
    return osc(f, n, "pulse", 20, duty=0.25) * env(n, 0.002, 0.06, 0.3, 0.02)


def i_square(f, n):
    return osc(f, n, "square", 15) * env(n, 0.01, 0.1, 0.6, 0.05)


def i_synlead(f, n):
    return lowpass(_dsaw(f, n, 20, [-0.006, 0.006], 0.003, 5.5), 4500) * env(n, 0.02, 0.15, 0.75, 0.08)


def i_gtr(f, n):
    return lowpass(np.tanh(_dsaw(f, n, 30, [-0.006, 0.006]) * 4) * 0.25, 3800) * env(n, 0.002, 0.08, 0.25, 0.03)


def i_drone(f, n):
    return (osc(f, n, "saw", 6) * 0.5 + osc(f * 0.5, n, "sine") + osc(f * 1.5, n, "sine") * 0.2) * env(n, 0.8, 1, 0.9, 0.8)


INST = {k[2:]: v for k, v in dict(globals()).items() if k.startswith("i_") and callable(v)}
TAILS = {"epiano": 0.5, "rhodes": 0.6, "vibes": 0.8, "bellarp": 0.4, "bell": 1.2, "tubular": 2.0, "xylo": 0.3,
         "sawpluck": 0.1, "pluck": 0.3, "harpsi": 0.4, "pizz": 0.2, "upright": 0.2, "tri": 0.05, "pulsebass": 0.05,
         "bell_": 0}
_cache = {}


def voice(name, midi, dur):
    key = (name, int(midi), round(dur, 3))
    if key not in _cache:
        n = int((dur + TAILS.get(name, 0.06)) * SR)
        s = INST[name](mtof(midi), n)
        s = _fade(s / (np.max(np.abs(s)) + 1e-9))
        _cache[key] = s
    return _cache[key]


def put(T, buf, beat, dur, inst, midi, gain):
    T.place(buf, voice(inst, midi, dur * T.spb), beat, gain)


# =============================================================== drums / textures
SND = {
    "kick": lambda s: kick(), "kick_soft": lambda s: kick(0.25, 0.7), "kick_big": lambda s: kick(0.4, 1.4),
    "snare": lambda s: snare(seed=s), "snare_soft": lambda s: snare(0.18, s, 170) * 0.7,
    "gsnare": lambda s: gsnare(s), "clap": lambda s: clap(s),
    "hat": lambda s: hat(seed=s), "ohat": lambda s: hat(seed=s, open_=True), "rim": lambda s: rim(s),
    "shaker": lambda s: shaker(s), "brush": lambda s: brush(s), "crash": lambda s: crash(s),
    "clank": lambda s: clank(s, 380 if s % 2 else 300), "clank_hi": lambda s: clank(s, 560),
    "clink": lambda s: clink(s, 1500 + 350 * (s % 3)), "stamp": lambda s: stamp(), "tick": lambda s: tick(1900),
    "tock": lambda s: tick(1300), "hammer": lambda s: hammer(s), "anvil": lambda s: anvil(s, 700),
    "tom_hi": lambda s: tom(180, 0.3), "tom_mid": lambda s: tom(130, 0.35), "tom_lo": lambda s: tom(90, 0.45),
    "timp": lambda s: tom(70, 0.9, 4), "ratchet": lambda s: ratchet(s),
    "drip": lambda s: drip(1100 + 150 * (s % 7)), "phone": lambda s: phone(), "keys": lambda s: _keys(s),
    "beep": lambda s: np.concatenate([beep(1250), np.zeros(int(0.07 * SR)), beep(1250)]),
    "cricket": lambda s: cricket(), "owl": lambda s: owl(), "chirp": lambda s: np.concatenate([chirp(s), np.zeros(int(.05 * SR)), chirp(s + 1)]),
    "ding": lambda s: ding(2400),
}
_scache = {}


def _keys(seed):
    out = np.zeros(int(0.5 * SR))
    rng = np.random.default_rng(seed)
    pos = 0.0
    for _ in range(rng.integers(4, 8)):
        i = int(pos * SR)
        c = keyclick(int(rng.integers(0, 99)))
        out[i:i + len(c)] += c
        pos += rng.uniform(0.04, 0.09)
    return out


def snd(name, seed):
    key = (name, seed % 6)
    if key not in _scache:
        _scache[key] = SND[name](seed % 6)
    return _scache[key]


def eighths(a, b=None, bl=4):
    b = a if b is None else b
    return [(k / 2, a if k % 2 == 0 else b) for k in range(int(2 * bl))]


def sixteenths(a, b=None, bl=4):
    b = a if b is None else b
    return [(k / 4, a if k % 4 == 0 else b) for k in range(int(4 * bl))]


def drums(T, bufs, grid, bar, bl, scale=1.0, fill=False):
    """grid: {sound: [(beat, gain)]} or [gridA, gridB] alternating by bar."""
    if isinstance(grid, list):
        grid = grid[bar % len(grid)]
    for name, hits in grid.items():
        b = bufs.setdefault(name if name in ("kick", "snare") else "kit", T.buf())
        for k, (bt, g) in enumerate(hits):
            T.place(b, snd(name, bar * 7 + k), bar * bl + bt, g * scale)
    if fill and bar % 4 == 3:
        b = bufs.setdefault("kit", T.buf())
        for i, bt in enumerate([bl - 1, bl - 0.75, bl - 0.5, bl - 0.25] if bl == 4 else [bl - 1, bl - 0.5]):
            T.place(b, snd(["tom_hi", "tom_mid", "tom_lo", "tom_lo"][i % 4], bar), bar * bl + bt, 0.5 * scale)


def textures(T, bufs, tex, bar, bl, rng):
    for k, tx in enumerate(tex):
        if (bar - tx.get("offset", 0)) % tx.get("every", 1):
            continue
        b = bufs.setdefault("tex%d" % k, T.buf())
        if "beats" in tx:
            pos = tx["beats"]
        else:
            lo, hi = tx["n"]
            g = tx.get("grid", 0.5)
            pos = [rng.integers(0, int(bl / g)) * g for _ in range(int(rng.integers(lo, hi + 1)))]
        for bt in pos:
            T.place(b, snd(tx["snd"], int(rng.integers(0, 50))), bar * bl + bt, tx["gain"])
        bufs["_pan_tex%d" % k] = tx.get("pan", 0.0)


# =============================================================== composition helpers
class Harmony:
    def __init__(self, spec, bars, bl):
        self.spec, self.bl = spec, bl
        self.segs = []
        t = 0.0
        prog = spec["prog"]
        total = bars * bl
        i = 0
        while t < total - 1e-6:
            off, q, nb = prog[i % len(prog)]
            self.segs.append((t, t + nb * bl, spec["tonic"] + off, QUAL[q]))
            t += nb * bl
            i += 1
        self.starts = [s[0] for s in self.segs]

    def at(self, beat):
        return self.segs[min(bisect_right(self.starts, beat + 1e-6) - 1, len(self.segs) - 1)]

    def tones(self, beat, lo, hi):
        _, _, r, iv = self.at(beat)
        pcs = {(r + i) % 12 for i in iv}
        return [m for m in range(lo, hi + 1) if m % 12 in pcs]


def fold(m, lo):
    return lo + (m - lo) % 12


RHYTHMS = {
    (4, "sparse"): [[(0, 1.5), (1.5, .5), (2, 2), (4, 1), (5, 1), (6, 2)], [(0, 2), (2, 1), (3, 1), (4, 1.5), (5.5, .5), (6, 2)]],
    (4, "mid"): [[(0, 1), (1, .5), (1.5, .5), (2, 1.5), (3.5, .5), (4, 1), (5, .5), (5.5, .5), (6, 2)],
                 [(0, .5), (.5, .5), (1, 1), (2, 1.5), (3.5, .5), (4, 1.5), (5.5, .5), (6, 1), (7, 1)],
                 [(0, 1.5), (1.5, .5), (2, .5), (2.5, .5), (3, 1), (4, 1), (5, 1), (6, 1.5), (7.5, .5)]],
    (4, "lively"): [[(0, .5), (.5, .5), (1, .5), (1.5, .5), (2, 1), (3, 1), (4, .5), (4.5, .5), (5, .5), (5.5, .5), (6, 2)],
                    [(0, .75), (.75, .75), (1.5, .5), (2, 1), (3, .5), (3.5, .5), (4, .75), (4.75, .75), (5.5, .5), (6, 1), (7, 1)]],
    (3, "sparse"): [[(0, 2), (2, 1), (3, 1.5), (4.5, .5), (5, 1)], [(0, 1), (1, 1), (2, 2), (4, 2)]],
    (3, "mid"): [[(0, 1.5), (1.5, .5), (2, 1), (3, 1), (4, .5), (4.5, .5), (5, 1)], [(0, 1), (1, .5), (1.5, .5), (2, 1), (3, 1.5), (4.5, .5), (5, 1)]],
    (3, "lively"): [[(0, .5), (.5, .5), (1, 1), (2, 1), (3, .5), (3.5, .5), (4, .5), (4.5, .5), (5, 1)]],
}


def gen_motif(rng, rhythm, center, up, nlen):
    idx = center + int(rng.integers(-2, 3))
    out = [idx]
    d = 1 if up else -1
    for i in range(1, len(rhythm)):
        if i == len(rhythm) // 2:
            d = -d
        if abs(idx - center) > 4:
            d = -1 if idx > center else 1
        step = int(rng.choice([0, 1, 1, 1, 2, 2, 3]))
        idx = int(np.clip(idx + d * step, 0, nlen - 1))
        out.append(idx)
    return out


def compose_melody(spec, H, bars, bl, rng):
    """Returns [(beat, dur, midi, pass)] : motif A A' B A'' per 8 bars, varied per pass."""
    lo, hi = spec["range"]
    pcs = {(spec["tonic"] + i) % 12 for i in MODES[spec["mode"]]}
    sc = [m for m in range(lo, hi + 1) if m % 12 in pcs]
    center = int(np.argmin([abs(m - (lo + hi) / 2) for m in sc]))
    tonics = [i for i, m in enumerate(sc) if m % 12 == spec["tonic"] % 12]
    tonic_i = min(tonics, key=lambda i: abs(i - center))
    rh = RHYTHMS[(bl, spec.get("density", "mid"))]
    rA = rh[int(rng.integers(0, len(rh)))]
    rB = rh[int(rng.integers(0, len(rh)))]
    A = gen_motif(rng, rA, center, True, len(sc))
    B = gen_motif(rng, rB, center + 2, False, len(sc))
    notes = []
    npass = bars // 8
    for p in range(npass):
        A1 = A[:-2] + [min(len(sc) - 1, A[-2] + 1 + p), min(len(sc) - 1, A[-1] + 2)]
        A2 = A[:-1] + [tonic_i if p == npass - 1 else A[-1]]
        Bp = [int(np.clip(i + p, 0, len(sc) - 1)) for i in B]
        for j, (idxs, rr) in enumerate([(A, rA), (A1, rA), (Bp, rB), (A2, rA)]):
            base = (p * 8 + j * 2) * bl
            for k, ((bt, dur), ix) in enumerate(zip(rr, idxs)):
                beat = base + bt
                m = sc[ix]
                strong = (bt % bl == 0) or (bl == 4 and bt % 2 == 0 and dur >= 1) or k == len(rr) - 1
                if strong:
                    ct = H.tones(beat, lo, hi)
                    if j == 3 and k == len(rr) - 1 and p == npass - 1:
                        m = sc[tonic_i]
                    else:
                        m = min(ct, key=lambda x: abs(x - m))
                notes.append((beat, dur, m, p))
    return notes


def bass_line(style, bl, r, f, nxt, bar):
    """[(beat, dur, midi)] for one bar. r = root (bass register), f = fifth, nxt = next root."""
    if style == "walk":
        app = nxt + (1 if nxt > r else -1) if bar % 2 else r + 4
        return [(0, .9, r), (1, .9, f), (2, .9, r + 12), (3, .9, app)]
    if style == "pulse8":
        return [(k / 2, .42, r + o) for k, o in enumerate([0, 0, 12, 0, 0, 7, 12, 0])]
    if style == "bossa":
        return [(0, 1.4, r), (1.5, .9, f), (2.5, 0.4, f), (3, .9, r + 12 if bar % 2 else f)]
    if style == "rootfifth":
        return [(0, 1.8, r), (2, 1.8, f)]
    if style == "sync":
        return [(k / 2, .4, r + o) for k, o in enumerate([0, 12, 0, 12, 0, 12, 7, 12])]
    if style == "bounce":
        return [(0, .3, r), (1, .3, f), (1.5, .3, r + 12), (2, .3, r), (3, .3, f), (3.5, .3, r + 12)]
    if style == "drone":
        return [(0, bl, r)]
    if style == "minuet":
        return [(0, 1.2, r), (2, .8, f)]
    if style == "march":
        return [(0, .8, r), (1, .8, f), (2, .8, r), (3, .5, f), (3.5, .4, nxt)]
    if style == "eighths":
        return [(k / 2, .45, r) for k in range(8)]
    if style == "gallop":
        return [(k / 2, .3, r + (12 if k % 4 == 3 else 0)) for k in range(8)]
    if style == "triplet3":
        return [(0, .9, r), (1, .45, f), (1.5, .45, r + 12), (2, .9, f)]
    if style == "half":
        return [(0, 1.9, r), (2, 1.9, r)]
    raise KeyError(style)


COMP = {
    "bossa": [(0, .9), (1.5, .9), (2.5, .9), (3.5, .4)],
    "offbeat": [(.5, .4), (1.5, .4), (2.5, .4), (3.5, .4)],
    "funk": [(0, .4), (.75, .3), (2, .4), (2.5, .4), (3.25, .3)],
    "eighths": [(k / 2, .4) for k in range(8)],
    "quarters": [(0, .6), (1, .6), (2, .6), (3, .6)],
    "dotted": [(0, 1.4), (1.5, 1.4), (3, .9)],
    "min3": [(1, .5), (2, .5)],
    "pickup": [(0, 1.0), (2, .9), (3.5, .4)],
    "stomp": [(0, .5), (1, .5), (2, .5), (3, .5)],
    "backbeat": [(1, .8), (3, .8)],
    "sustain": None,
}


def voicing(H, beat, lo, n=3):
    _, _, r, iv = H.at(beat)
    ts = sorted(fold(r + i, lo) for i in iv)
    return ts


def comp_layer(T, buf, H, spec, bars, bl, rng):
    c = spec["comp"]
    inst, pat, g, lo = c["inst"], c["pat"], c["gain"], c.get("lo", 55)
    if pat == "sustain":
        for (s, e, r, iv) in H.segs:
            for m in voicing(H, s, lo):
                put(T, buf, s, e - s, inst, m, g)
        return
    if pat.startswith("arp"):
        step = c.get("step", .5)
        for bar in range(bars):
            for k in range(int(bl / step)):
                b = bar * bl + k * step
                ts = voicing(H, b, lo)
                seq = ts + [ts[1] + 12]
                m = seq[[0, 1, 2, 3, 2, 1][k % 6] % len(seq)] if pat == "arp" else seq[k % len(seq)]
                put(T, buf, b, step * .9, inst, m, g * (1.0 if k % 2 == 0 else .75))
        return
    shape = COMP[pat]
    for bar in range(bars):
        for k, (bt, d) in enumerate(shape):
            if bt >= bl:
                continue
            b = bar * bl + bt
            for m in voicing(H, b, lo):
                put(T, buf, b, d, inst, m, g)


def bass_layer(T, buf, H, bl, bars, inst, style, gain, lo=34):
    for bar in range(bars):
        b0 = bar * bl
        _, _, r, iv = H.at(b0)
        nxt = H.at(b0 + bl)[2]
        rb = fold(r, lo)
        fb = rb + 7 if rb + 7 < lo + 14 else rb - 5
        nb = fold(nxt, lo)
        for bt, d, m in bass_line(style, bl, rb, fb, nb, bar):
            if bt < bl:
                put(T, buf, b0 + bt, d, inst, m, gain)


def build(spec):
    """Compose one track from its spec -> (calm, fight) stereo float arrays (not normalised)."""
    bl = spec.get("bl", 4)
    bars = spec.get("bars", 16)
    T = Track(spec["bpm"], bars, bl, spec.get("swing", 0.5))
    H = Harmony(spec, bars, bl)
    rng = np.random.default_rng(spec.get("seed", 1))
    calm, fight = {}, {}

    # --- calm
    calm["bass"] = T.buf()
    bs = spec["bass"]
    bass_layer(T, calm["bass"], H, bl, bars, bs["inst"], bs["style"], bs["gain"], bs.get("lo", 34))
    if "comp" in spec:
        calm["comp"] = T.buf()
        comp_layer(T, calm["comp"], H, spec, bars, bl, rng)
    if "pad" in spec:
        calm["pad"] = T.buf()
        p = spec["pad"]
        for (s, e, r, iv) in H.segs:
            for m in voicing(H, s, p.get("lo", 60)):
                put(T, calm["pad"], s, e - s, p["inst"], m, p["gain"])
    mel = compose_melody(spec, H, bars, bl, rng)
    calm["lead"] = T.buf()
    calm["lead2"] = T.buf()
    leads = spec["lead"]
    for (beat, dur, m, p) in mel:
        inst = leads[min(p, len(leads) - 1)]
        put(T, calm["lead"], beat, dur * .95, inst, m, spec.get("lead_gain", .2))
        if "double" in spec and p >= 1:
            di, off, dg = spec["double"]
            put(T, calm["lead2"], beat, dur * .9, di, m + off, dg)
    textures_bufs = {}
    kit = {}
    for bar in range(bars):
        if "perc" in spec:
            drums(T, kit, spec["perc"], bar, bl, fill=spec.get("perc_fill", False))
        textures(T, textures_bufs, spec.get("tex", []), bar, bl, rng)
    pans = spec.get("pans", {})
    stems_calm = [(calm[k], pans.get(k, {"bass": 0, "comp": -.25, "lead": .15, "lead2": .3, "pad": 0}.get(k, 0))) for k in calm]
    stems_calm += [(kit[k], pans.get("kit", .05)) for k in kit]
    for k, v in textures_bufs.items():
        if not k.startswith("_"):
            stems_calm.append((v, textures_bufs.get("_pan_" + k, 0.0)))

    # --- fight
    F = spec["fight"]
    fb = {}
    for bar in range(bars):
        drums(T, fb, F["drums"], bar, bl, fill=F.get("fill", False))
        if F.get("crash_every") and bar % F["crash_every"] == 0:
            fb.setdefault("crash", T.buf())
            T.place(fb["crash"], snd("crash", bar), bar * bl, F.get("crash_gain", .35))
    stems_fight = [(v, -.2 if k == "crash" else (0 if k in ("kick", "snare") else .3)) for k, v in fb.items()]
    if "arp" in F:
        a = F["arp"]
        buf = T.buf()
        step = a.get("step", .25)
        for bar in range(bars):
            for k in range(int(bl / step)):
                b = bar * bl + k * step
                ts = voicing(H, b, a.get("lo", 60))
                seq = ts + [ts[0] + 12, ts[1] + 12]
                m = seq[[0, 1, 2, 3, 2, 1, 4, 3][k % 8] % len(seq)] if a.get("pat", "up") == "updown" else seq[k % len(seq)]
                put(T, buf, b, step * .9, a["inst"], m, a["gain"] * (1 if k % 2 == 0 else .8))
        stems_fight.append((buf, -.3))
    if "bass" in F:
        b = F["bass"]
        buf = T.buf()
        bass_layer(T, buf, H, bl, bars, b["inst"], b["style"], b["gain"], b.get("lo", 34))
        if b.get("drive"):
            buf = np.tanh(buf * b["drive"]) * .35
        stems_fight.append((buf, 0))
    if "stab" in F:
        s = F["stab"]
        buf = T.buf()
        for bar in range(bars):
            for bt, d in s["pat"]:
                if bt < bl:
                    for m in voicing(H, bar * bl + bt, s.get("lo", 60)):
                        put(T, buf, bar * bl + bt, d, s["inst"], m, s["gain"])
        stems_fight.append((buf, .1))
    if "pad" in F:
        buf = T.buf()
        p = F["pad"]
        for (st, e, r, iv) in H.segs:
            for m in voicing(H, st, p.get("lo", 60)):
                put(T, buf, st, e - st, p["inst"], m, p["gain"])
        stems_fight.append((buf, 0))
    if "counter" in F:  # echo of the melody an interval away in a second voice
        c = F["counter"]
        buf = T.buf()
        for (beat, dur, m, p) in mel:
            put(T, buf, beat + c.get("delay", 0), dur * .9, c["inst"], m + c["off"], c["gain"])
        stems_fight.append((buf, .25))
    return T, mix(stems_calm, spec.get("verb", (1.6, .2))), mix(stems_fight, spec.get("fverb", (1.0, .12)))


def mix(stems, verb):
    tot = None
    for buf, p in stems:
        s = pan(buf, p)
        tot = s if tot is None else tot + s
    tot = np.tanh(tot * 1.3) / 1.3  # gentle soft clip: tames drum transients so the loop sits louder
    return np.stack([reverb(tot[:, i], verb[0], verb[1], seed=i + 3) for i in range(2)], 1)


# =============================================================== ports of the v3 songs (trimmed to 16 bars)
def _xylo_note(T, b, beat, midi, gain=.12):
    T.place(b, voice("xylo", midi, 0.2), beat, gain * 1.6)


def sewers():
    T = Track(108, 16, swing=0.6)
    prog = [(50, "m"), (46, "M"), (43, "m"), (45, "M")]

    def chord(root, q):
        return [root, root + (3 if q == "m" else 4), root + 7]

    melody = [(0, .5, 69), (.5, .5, 65), (1, .5, 62), (1.5, .5, 65), (2, 1, 69), (3, .5, 67), (3.5, .5, 65),
              (4, 1.5, 64), (5.5, .5, 62), (6, .5, 64), (6.5, .5, 65), (7, 1, 64),
              (8, .5, 74), (8.5, .5, 70), (9, .5, 65), (9.5, .5, 70), (10, 1, 74), (11, .5, 72), (11.5, .5, 70),
              (12, 1.5, 69), (13.5, .5, 67), (14, .5, 69), (14.5, .5, 70), (15, 1, 69),
              (16, .5, 67), (16.5, .5, 70), (17, .5, 74), (17.5, .5, 70), (18, 1, 67), (19, .5, 69), (19.5, .5, 70),
              (20, 1, 72), (21, .5, 70), (21.5, .5, 69), (22, 1, 67), (23, 1, 65),
              (24, .5, 64), (24.5, .5, 67), (25, 1, 73), (26, .5, 76), (26.5, .5, 74), (27, 1, 73)]
    end_a = [(28, 2, 69), (30, .5, 64), (30.5, .5, 65), (31, .5, 67), (31.5, .5, 69)]
    calm = {k: T.buf() for k in ["bass", "clar", "bassoon", "pad", "perc", "drip", "hat", "beat", "xylo"]}
    fight = {k: T.buf() for k in ["kick", "snare", "hat", "arp", "bass", "stab", "crash"]}
    rng = np.random.default_rng(7)
    for bar in range(16):
        b0 = bar * 4
        root, q = prog[(bar // 2) % 4]
        c = chord(root, q)
        second = bar % 2
        walk = [(0, c[0] - 12), (1, c[2] - 12), (2, c[0]), (3, (c[1] - 12) if not second else c[2] - 12)]
        if second:
            nxt = prog[((bar + 1) // 2) % 4][0]
            walk[3] = (3, nxt - 12 + (1 if nxt > root else -1))
        for bt, m in walk:
            T.note(calm["bass"], b0 + bt, .9, m, "tri", gain=.55, a=.004, d=.18, s=.35, r=.05, harm=15)
        if not second:
            for m in c:
                T.note(calm["pad"], b0, 8, m + 12, "saw", gain=.035, a=.8, d=1, s=.8, r=.8, harm=8, detune=.004)
        T.place(calm["perc"], clank(seed=bar, base=380 if bar % 4 else 300), b0 + 3, .35)
        if bar % 2 == 0:
            T.place(calm["perc"], clank(seed=bar + 50, base=520), b0 + 1.5, .18)
        for _ in range(rng.integers(1, 3)):
            T.place(calm["drip"], drip(rng.uniform(1100, 2000)), b0 + rng.integers(0, 8) / 2, .25)
        for k in range(4):
            T.place(calm["hat"], hat(seed=k), b0 + k + .5, .12)
        for bt in [0, 2.5] if second else [0, 2]:
            T.place(calm["beat"], kick(.25, .7), b0 + bt, .32)
        for bt in [1, 3]:
            T.place(calm["beat"], rim(bar), b0 + bt, .18)
        for k in range(8):
            T.place(calm["beat"], shaker(k), b0 + k / 2, .07 if k % 2 else .04)
        for bt in [0, 1.5, 2, 3.5] if second else [0, 2, 2.5]:
            T.place(fight["kick"], kick(), b0 + bt, .9)
        for bt in [1, 3]:
            T.place(fight["snare"], snare(seed=bar), b0 + bt, .55)
        for k in range(16):
            T.place(fight["hat"], hat(seed=k + 20, open_=(k == 14)), b0 + k / 4, .06 if k % 2 else .1)
        arp = [c[0] + 12, c[1] + 12, c[2] + 12, c[1] + 24]
        for k in range(16):
            T.note(fight["arp"], b0 + k / 4, .22, arp[k % 4], "pulse", gain=.09, duty=.25, a=.002, d=.06, s=.3, r=.02, harm=20)
        for k in range(8):
            m = c[0] - 12 if k % 2 == 0 else c[0]
            T.note(fight["bass"], b0 + k / 2, .45, m, "saw", gain=.22, a=.003, d=.1, s=.5, r=.03, harm=18)
        for m in c:
            if second:
                T.note(fight["stab"], b0 + 2.5, .35, m + 12, "brass", gain=.08, a=.01, d=.1, s=.3, r=.08, harm=16)
            else:
                T.note(fight["stab"], b0, .5, m + 12, "brass", gain=.11, a=.01, d=.12, s=.3, r=.1, harm=16)
        if bar % 8 == 0:
            T.place(fight["crash"], crash(bar), b0, .35)
    for phrase, voice_ in [(0, "xylo"), (1, "clar")]:
        for bt, dur, m in melody + end_a:
            beat = phrase * 32 + bt
            if voice_ == "xylo":
                _xylo_note(T, calm["xylo"], beat, m + 12, .09)
            else:
                T.note(calm["clar"], beat, dur * .95, m, "clar", gain=.2, a=.03, d=.2, s=.75, r=.07, harm=14, vib=.004)
                T.note(calm["bassoon"], beat, dur * .9, m - 12, "brass", gain=.08, a=.02, d=.15, s=.6, r=.06, harm=12, vib=.003)
    fight["bass"] = np.tanh(fight["bass"] * 2.5) * .35
    cm = (pan(calm["bass"], 0) + pan(calm["clar"], .2) + pan(calm["bassoon"], -.2) + pan(calm["pad"], 0)
          + pan(calm["perc"], -.35) + pan(calm["beat"], .05) + pan(calm["xylo"], .3) + pan(calm["drip"], .45) + pan(calm["hat"], .25))
    fm = (pan(fight["kick"], 0) + pan(fight["snare"], 0) + pan(fight["hat"], .3) + pan(fight["arp"], -.3)
          + pan(fight["bass"], 0) + pan(fight["stab"], .1) + pan(fight["crash"], -.2))
    cm = np.stack([reverb(cm[:, i], 1.8, .22, seed=i) for i in range(2)], 1)
    fm = np.stack([reverb(fm[:, i], 1.0, .12, seed=i + 5) for i in range(2)], 1)
    return T, cm, fm


def boss_velocorp():
    T = Track(148, 16, swing=0.5)
    prog = [(40, "m"), (36, "M"), (38, "M"), (35, "M")]
    mel = [(0, 1.5, 76), (1.5, .5, 74), (2, 1, 76), (3, 1, 79), (4, 1.5, 79), (5.5, .5, 78), (6, 1, 76), (7, 1, 72),
           (8, 1.5, 74), (9.5, .5, 76), (10, 1, 78), (11, 1, 81), (12, 2, 78), (14, 1, 75), (15, 1, 71)]
    mel2 = mel[:12] + [(12, 1, 78), (13, 1, 79), (14, 2, 76)]
    p1 = {k: T.buf() for k in ["kick", "snare", "hat", "gtr", "bass", "lead", "crash"]}
    p2 = {k: T.buf() for k in ["arp", "choir", "ride", "counter", "tom"]}
    for bar in range(16):
        b0 = bar * 4
        root, q = prog[bar % 4]
        third = root + (3 if q == "m" else 4)
        for bt in [0, .75, 1.5, 2, 2.75, 3.5]:
            T.place(p1["kick"], kick(punch=1.3), b0 + bt, .85)
        for bt in [1, 3]:
            T.place(p1["snare"], snare(seed=bar, tone=210), b0 + bt, .7)
        for k in range(8):
            T.place(p1["hat"], hat(seed=k + 40), b0 + k / 2, .1)
        for m in [root + 12, root + 19, root + 24]:
            T.note(p1["gtr"], b0 + 3.75, .2, m, "saw", gain=.1, a=.002, d=.06, s=.25, r=.02, harm=30, detune=.006)
        for k in range(8):
            dur = .45 if k else .9
            for m in [root + 12, root + 19, root + 24]:
                T.note(p1["gtr"], b0 + k / 2, dur, m, "saw", gain=.12, a=.002, d=.08 if k else .4, s=.25 if k else .6,
                       r=.03, harm=30, detune=.006)
        for k in range(8):
            T.note(p1["bass"], b0 + k / 2, .45, root, "saw", gain=.3, a=.003, d=.1, s=.6, r=.03, harm=12)
        if bar % 8 == 0:
            T.place(p1["crash"], crash(bar), b0, .45)
        arp = [root + 24, third + 24, root + 31, third + 36]
        for k in range(16):
            T.note(p2["arp"], b0 + k / 4, .2, arp[k % 4], "pulse", gain=.07, duty=.125, a=.002, d=.05, s=.3, r=.02, harm=24)
        for m in [root + 24, third + 24, root + 31]:
            T.note(p2["choir"], b0, 4, m, "clar", gain=.05, a=.25, d=.5, s=.8, r=.3, harm=10, vib=.006, detune=.005)
        for k in range(8):
            T.place(p2["ride"], hat(seed=k + 70, open_=True), b0 + k / 2, .04)
        if bar % 4 == 3:
            for bt in [3, 3.25, 3.5, 3.75]:
                T.place(p2["tom"], kick(.3, punch=.4), b0 + bt, .6)
    for phrase in [0, 1]:
        for rep, notes in enumerate([mel, mel2]):
            for bt, dur, m in notes:
                beat = phrase * 32 + rep * 16 + bt
                T.note(p1["lead"], beat, dur * .95, m, "brass", gain=.2, a=.02, d=.2, s=.8, r=.08, harm=20, vib=.005, detune=.003)
                T.note(p2["counter"], beat, dur * .9, m - 12, "square", gain=.07, a=.01, d=.1, s=.6, r=.05, harm=15)
    p1["gtr"] = lowpass(np.tanh(p1["gtr"] * 4) * .25, 3800)
    p1["bass"] = np.tanh(p1["bass"] * 1.8) * .4
    ph1 = (pan(p1["kick"], 0) + pan(p1["snare"], 0) + pan(p1["hat"], .3) + pan(p1["gtr"], -.4) + pan(p1["gtr"], .4) * .9
           + pan(p1["bass"], 0) + pan(p1["lead"], .05) + pan(p1["crash"], -.25))
    ph2 = pan(p2["arp"], -.35) + pan(p2["choir"], 0) + pan(p2["ride"], .35) + pan(p2["counter"], .25) + pan(p2["tom"], -.15)
    ph1 = np.stack([reverb(ph1[:, i], 1.3, .14, seed=i + 11) for i in range(2)], 1)
    ph2 = np.stack([reverb(ph2[:, i], 2.2, .3, seed=i + 13) for i in range(2)], 1)
    return T, ph1, ph2 * 2.5  # phase 2 has to be heard over an already full phase 1


# =============================================================== the specs
K = lambda a, b=None: eighths(a, b)  # noqa: E731

SPECS = {}


def spec(id_, **kw):
    SPECS[id_] = kw


# --- Velocorp -------------------------------------------------------------------------------------------
spec("cubicle_farm", bpm=100, tonic=41, mode="major", swing=0.54, seed=11, range=(65, 86), density="mid",
     prog=[(0, "M7", 1), (9, "m7", 1), (2, "m7", 1), (7, "7", 1), (0, "M7", 1), (5, "M7", 1), (2, "m7", 1), (7, "7", 1)],
     bass=dict(inst="upright", style="bossa", gain=.5, lo=34),
     comp=dict(inst="epiano", pat="bossa", gain=.11, lo=55),
     pad=dict(inst="strings", gain=.025, lo=58),
     lead=["vibes", "vibes"], lead_gain=.26, double=("flute", 0, .07),
     perc={"shaker": eighths(.07, .04), "rim": [(0, .13), (1.5, .1), (3, .13)], "kick_soft": [(0, .18), (2.5, .12)],
           "brush": [(1, .12), (3, .12)]},
     tex=[dict(snd="phone", gain=.12, every=4, offset=2, beats=[3.0], pan=.45),
          dict(snd="keys", gain=.1, every=2, offset=1, n=(1, 2), grid=.5, pan=-.4),
          dict(snd="ding", gain=.05, every=8, offset=7, beats=[3.5], pan=.2)],
     fight=dict(drums=[{"kick": [(0, .8), (1.5, .6), (2.5, .7)], "snare": [(1, .4), (3, .45)], "hat": sixteenths(.08, .04)},
                       {"kick": [(0, .8), (2, .6), (3.5, .5)], "snare": [(1, .4), (3, .45), (3.75, .2)], "hat": sixteenths(.08, .04)}],
                fill=True, crash_every=8,
                arp=dict(inst="bellarp", gain=.1, step=.5, lo=65, pat="updown"),
                bass=dict(inst="pulsebass", style="bounce", gain=.2),
                stab=dict(inst="muted", gain=.07, pat=[(1.5, .4), (3.5, .4)], lo=60)))

spec("loading_docks", bpm=114, tonic=40, mode="minor", swing=0.5, seed=21, range=(64, 83), density="sparse",
     prog=[(0, "m", 2), (8, "M", 1), (10, "M", 1), (0, "m", 2), (7, "m", 1), (3, "M", 1)],
     bass=dict(inst="pulsebass", style="pulse8", gain=.5, lo=36),
     comp=dict(inst="sawpluck", pat="funk", gain=.1, lo=52),
     pad=dict(inst="pad", gain=.025, lo=55),
     lead=["fiddle", "brass"], lead_gain=.17, double=("pluck", 12, .06),
     perc={"kick": [(0, .6), (2, .6), (2.5, .35)], "clank": [(1, .3), (3, .3)], "hat": [(k / 2, .06) for k in range(1, 8, 2)],
           "rim": [(1.5, .1), (3.5, .1)]},
     tex=[dict(snd="beep", gain=.09, every=4, offset=1, beats=[2.5], pan=.5),
          dict(snd="clank_hi", gain=.08, every=2, offset=1, beats=[0.5], pan=-.4)],
     fight=dict(drums=[{"kick": [(0, .9), (.75, .5), (2, .9), (2.75, .5)], "snare": [(1, .6), (3, .6)], "hat": sixteenths(.09, .05),
                        "clank": [(1, .25), (3, .25)]}], fill=True, crash_every=8,
                arp=dict(inst="arp", gain=.07, step=.25, lo=64),
                bass=dict(inst="sawbass", style="gallop", gain=.2, drive=2.4),
                stab=dict(inst="stab", gain=.07, pat=[(0, .4), (1.5, .3), (3, .4)], lo=60)))

spec("showroom", bpm=112, tonic=45, mode="major", swing=0.5, seed=31, range=(69, 93), density="lively",
     prog=[(0, "M", 1), (7, "M", 1), (9, "m", 1), (5, "M", 1), (0, "M", 1), (7, "M", 1), (5, "M", 1), (7, "7", 1)],
     bass=dict(inst="sinbass", style="sync", gain=.25, lo=33),
     comp=dict(inst="pluck", pat="eighths", gain=.07, lo=57),
     pad=dict(inst="pad", gain=.07, lo=57),
     lead=["bellarp", "synlead"], lead_gain=.3, double=("bell", 12, .05),
     perc={"kick": [(0, .5), (1, .5), (2, .5), (3, .5)], "clap": [(1, .35), (3, .35)], "hat": [(k / 2 + .5 * 0, .06) for k in range(1, 8, 2)]},
     tex=[dict(snd="ding", gain=.06, every=4, offset=3, beats=[1.5], pan=.4)],
     fight=dict(drums=[{"kick": [(0, .9), (1, .8), (2, .9), (3, .8)], "gsnare": [(1, .65), (3, .65)], "hat": sixteenths(.09, .05)}],
                fill=True, crash_every=8,
                arp=dict(inst="bell", gain=.07, step=.25, lo=69),
                bass=dict(inst="sawbass", style="sync", gain=.2, drive=2.0),
                stab=dict(inst="synlead", gain=.07, pat=[(0, .5), (2.5, .4)], lo=64),
                pad=dict(inst="pad", gain=.04, lo=64)))

# --- Gravemark -----------------------------------------------------------------------------------------
spec("hollowmere_manor", bpm=96, bl=3, bars=24, tonic=45, mode="minor", swing=0.5, seed=41, range=(69, 88), density="mid",
     prog=[(0, "m", 1), (0, "m", 1), (7, "7", 1), (0, "m", 1), (5, "M", 1), (2, "dim", 1), (7, "7", 1), (0, "m", 1)],
     bass=dict(inst="upright", style="minuet", gain=.4, lo=33),
     comp=dict(inst="harpsi", pat="min3", gain=.08, lo=57),
     pad=dict(inst="strings", gain=.05, lo=57),
     lead=["harpsi", "harpsi", "fiddle"], lead_gain=.25, double=("strings", 0, .05),
     perc={"tick": [(0, .1), (2, .07)], "tock": [(1, .08)]},
     tex=[dict(snd="ding", gain=.06, every=8, offset=7, beats=[0], pan=.3), dict(snd="tick", gain=.05, every=1, beats=[0.5, 1.5, 2.5], pan=-.4)],
     fight=dict(drums=[{"timp": [(0, .5)], "snare": [(2, .25)], "hat": [(1, .06), (2, .06)]}], crash_every=8, crash_gain=.25,
                arp=dict(inst="harpsi", gain=.09, step=.5, lo=60, pat="updown"),
                bass=dict(inst="tri", style="eighths", gain=.35),
                stab=dict(inst="strings", gain=.08, pat=[(1, .9)], lo=60),
                counter=dict(inst="recorder", off=-12, gain=.1, delay=1.5)))

spec("grounds", bpm=92, tonic=43, mode="minor", swing=0.55, seed=51, range=(67, 86), density="sparse",
     prog=[(0, "m", 2), (8, "M", 1), (10, "M", 1), (5, "m", 2), (7, "m", 1), (7, "7", 1)],
     bass=dict(inst="upright", style="rootfifth", gain=.4, lo=31),
     comp=dict(inst="pizz", pat="offbeat", gain=.1, lo=55),
     pad=dict(inst="strings", gain=.05, lo=55),
     lead=["flute", "flute"], lead_gain=.28, double=("recorder", 12, .04),
     perc={"tom_lo": [(0, .14), (2.5, .1)], "brush": [(1, .1), (3, .1)], "shaker": [(1.5, .05), (3.5, .05)]},
     tex=[dict(snd="cricket", gain=.07, every=1, n=(1, 2), grid=.5, pan=-.5), dict(snd="owl", gain=.08, every=8, offset=5, beats=[1.0], pan=.5),
          dict(snd="cricket", gain=.05, every=2, offset=1, n=(1, 1), grid=1, pan=.45)],
     fight=dict(drums=[{"kick": [(0, .7), (2.5, .5)], "snare": [(1, .35), (3, .4)], "hat": eighths(.07, .04)}], fill=True, crash_every=8,
                arp=dict(inst="pizz", gain=.1, step=.5, lo=62, pat="updown"),
                bass=dict(inst="tri", style="bounce", gain=.3),
                stab=dict(inst="strings", gain=.07, pat=[(0, 1.8), (2, 1.8)], lo=58)))

spec("kitchens", bpm=120, tonic=36, mode="minor", swing=0.58, seed=61, range=(60, 80), density="lively",
     prog=[(0, "m", 1), (0, "m", 1), (8, "M", 1), (7, "7", 1), (0, "m", 1), (5, "m", 1), (8, "M", 1), (7, "7", 1)],
     bass=dict(inst="bassoon", style="bounce", gain=.28, lo=36),
     comp=dict(inst="pizz", pat="offbeat", gain=.14, lo=55),
     lead=["bassoon", "pizz"], lead_gain=.22, double=("clar", 12, .07),
     perc={"clink": [(1, .2), (2.5, .13), (3, .2)], "tick": [(0, .12), (2, .12)], "kick_soft": [(0, .25), (2, .2)],
           "shaker": eighths(.04, .07)},
     tex=[dict(snd="clink", gain=.12, every=1, n=(0, 2), grid=.5, pan=.4), dict(snd="clank_hi", gain=.07, every=4, offset=3, beats=[3.5], pan=-.4)],
     fight=dict(drums=[{"kick": [(0, .8), (2, .8), (3.5, .5)], "snare": [(1, .5), (3, .55)], "hat": eighths(.1, .06), "clink": [(1.5, .2), (3.5, .2)]}],
                fill=True, crash_every=8,
                arp=dict(inst="pizz", gain=.1, step=.25, lo=60),
                bass=dict(inst="sawbass", style="bounce", gain=.2, drive=2.0),
                stab=dict(inst="clar", gain=.07, pat=[(0, .4), (1.5, .3), (2.5, .3)], lo=58)))

spec("ossuary_set", bpm=84, tonic=37, mode="minor", swing=0.5, seed=71, range=(60, 79), density="sparse",
     prog=[(0, "m", 2), (8, "M", 1), (7, "m", 1), (0, "m", 2), (5, "m", 1), (7, "7", 1)],
     bass=dict(inst="sinbass", style="half", gain=.3, lo=25),
     comp=dict(inst="organ", pat="sustain", gain=.075, lo=52),
     pad=dict(inst="drone", gain=.03, lo=40),
     lead=["tubular", "tubular"], lead_gain=.32, double=("choir", 0, .045),
     perc={"tom_lo": [(0, .22), (2, .14)], "tick": [(1, .06), (3, .06)], "brush": [(2.5, .08)]},
     tex=[dict(snd="ding", gain=.05, every=4, offset=3, beats=[2.5], pan=.5), dict(snd="drip", gain=.06, every=2, n=(0, 1), grid=.5, pan=-.4)],
     fight=dict(drums=[{"timp": [(0, .6), (2, .4)], "snare": [(3, .3)], "hat": [(k / 2, .05) for k in range(1, 8, 2)]}], crash_every=8, crash_gain=.25,
                arp=dict(inst="tubular", gain=.08, step=.5, lo=60, pat="updown"),
                bass=dict(inst="sawbass", style="eighths", gain=.15, drive=1.8),
                stab=dict(inst="choir", gain=.08, pat=[(0, 1.8), (2, 1.8)], lo=58)))

# --- Bureau of Spectacle ---------------------------------------------------------------------------------
spec("archive", bpm=104, tonic=34, mode="major", swing=0.52, seed=81, range=(58, 80), density="mid",
     prog=[(0, "M", 1), (7, "M", 1), (9, "m", 1), (5, "M", 1), (0, "M", 1), (5, "M", 1), (7, "7", 1), (0, "M", 1)],
     bass=dict(inst="pizz", style="march", gain=.55, lo=34),
     comp=dict(inst="pizz", pat="quarters", gain=.1, lo=53),
     lead=["bassoon", "clar"], lead_gain=.22, double=("xylo", 12, .1),
     perc={"stamp": [(0, .4)], "tick": [(1, .1), (3, .1)], "tock": [(2, .08)], "brush": eighths(.07, .04)},
     tex=[dict(snd="keys", gain=.09, every=1, n=(0, 2), grid=.5, pan=-.4), dict(snd="ding", gain=.1, every=4, offset=3, beats=[3.5], pan=.4)],
     fight=dict(drums=[{"kick": [(0, .6), (2, .5)], "snare": [(1, .5), (3, .55), (3.5, .3)], "hat": eighths(.08, .05), "stamp": [(0, .3)]}],
                fill=True, crash_every=8,
                arp=dict(inst="xylo", gain=.1, step=.5, lo=65, pat="updown"),
                bass=dict(inst="tri", style="eighths", gain=.35),
                stab=dict(inst="stab", gain=.07, pat=[(1, .4), (3, .4)], lo=58)))

spec("condemned_wing", bpm=112, tonic=42, mode="minor", swing=0.5, seed=91, range=(54, 77), density="sparse",
     prog=[(0, "m", 2), (8, "M", 1), (7, "m", 1), (0, "m", 2), (3, "M", 1), (2, "dim", 1)],
     bass=dict(inst="sawbass", style="gallop", gain=.3, lo=30),
     comp=dict(inst="lowbrass", pat="dotted", gain=.09, lo=48),
     pad=dict(inst="drone", gain=.035, lo=42),
     lead=["lowbrass", "muted"], lead_gain=.22, double=("bell", 12, .05),
     perc={"hammer": [(0, .35), (1.5, .2), (2, .3)], "anvil": [(3, .1)], "ratchet": [(3.5, .2)], "kick": [(0, .6), (2, .5)]},
     tex=[dict(snd="anvil", gain=.1, every=2, offset=1, beats=[1.0], pan=.4), dict(snd="ratchet", gain=.12, every=4, offset=3, beats=[3.0], pan=-.4)],
     fight=dict(drums=[{"kick": [(0, .9), (.75, .5), (2, .9)], "snare": [(1, .6), (3, .6)], "hammer": [(0.5, .25), (2.5, .25)],
                        "hat": sixteenths(.08, .04)}], fill=True, crash_every=8,
                arp=dict(inst="arp", gain=.07, step=.25, lo=54),
                bass=dict(inst="sawbass", style="eighths", gain=.2, drive=2.6),
                stab=dict(inst="stab", gain=.08, pat=[(0, .4), (1.5, .3), (2.5, .5)], lo=54)))

# --- campaign / hub ---------------------------------------------------------------------------------------
spec("wychwood", bpm=100, tonic=40, mode="dorian", swing=0.5, seed=101, range=(64, 86), density="mid",
     prog=[(0, "m", 2), (10, "M", 2), (5, "M", 1), (0, "m", 1), (10, "M", 1), (0, "m", 1)],
     bass=dict(inst="upright", style="rootfifth", gain=.4, lo=28),
     comp=dict(inst="pizz", pat="pickup", gain=.1, lo=52),
     pad=dict(inst="strings", gain=.035, lo=55),
     lead=["recorder", "fiddle"], lead_gain=.24, double=("fiddle", 0, .05),
     perc={"tom_mid": [(0, .35), (2, .22), (2.5, .15), (3.5, .15)], "tick": [(1, .06), (3, .06)], "shaker": eighths(.04, .06)},
     tex=[dict(snd="chirp", gain=.07, every=1, n=(0, 1), grid=.5, pan=.5), dict(snd="chirp", gain=.05, every=3, offset=1, n=(1, 1), grid=1, pan=-.5)],
     fight=dict(drums=[{"tom_lo": [(0, .8), (1.5, .5), (2, .8), (3, .4)], "tom_mid": [(1, .4), (3.5, .4)], "hat": eighths(.07, .05), "clap": [(1, .25), (3, .25)]}],
                fill=True, crash_every=8,
                arp=dict(inst="pluck", gain=.08, step=.5, lo=60, pat="updown"),
                bass=dict(inst="tri", style="gallop", gain=.3),
                stab=dict(inst="fiddle", gain=.07, pat=[(0, .9), (1.5, .4), (2, .9)], lo=60)))

spec("lowfield", bpm=108, tonic=43, mode="mixolydian", swing=0.56, seed=151, range=(62, 86), density="mid",
     prog=[(0, "M", 2), (10, "M", 1), (5, "M", 1), (0, "M", 1), (10, "M", 1), (5, "M", 1), (0, "M", 1)],
     bass=dict(inst="upright", style="rootfifth", gain=.42, lo=30),
     comp=dict(inst="pluck", pat="pickup", gain=.1, lo=55),
     pad=dict(inst="strings", gain=.03, lo=55),
     lead=["fiddle", "recorder"], lead_gain=.23, double=("recorder", 12, .04),
     perc={"tom_mid": [(0, .28), (2, .2)], "tick": [(1, .07), (3, .07)], "shaker": eighths(.05, .03)},
     tex=[dict(snd="chirp", gain=.05, every=2, n=(0, 1), grid=.5, pan=-.5)],
     fight=dict(drums=[{"tom_lo": [(0, .8), (1, .4), (2, .8), (3.5, .5)], "tom_mid": [(1.5, .4), (3, .4)], "hat": eighths(.07, .05), "clap": [(1, .28), (3, .28)]}],
                fill=True, crash_every=8,
                arp=dict(inst="pizz", gain=.09, step=.5, lo=60, pat="updown"),
                bass=dict(inst="tri", style="gallop", gain=.3),
                stab=dict(inst="fiddle", gain=.075, pat=[(0, .9), (1.5, .5), (2.5, .7)], lo=62)))

# Ashgate, being emptied: a slow night tune on a clarinet, a clock somewhere, water under everything. The fight layer marches.
spec("ashgate", bpm=94, tonic=45, mode="dorian", swing=0.58, seed=173, range=(62, 84), density="mid",
     prog=[(0, "m7", 2), (5, "7", 1), (0, "m7", 1), (3, "M7", 1), (10, "M", 1), (5, "7", 1), (7, "7", 1)],
     bass=dict(inst="upright", style="walk", gain=.42, lo=33),
     comp=dict(inst="gtr", pat="pickup", gain=.12, lo=52),
     pad=dict(inst="strings", gain=.034, lo=57),
     lead=["clar", "muted"], lead_gain=.22, double=("vibes", 12, .04),
     perc={"brush": [(1, .12), (3, .12), (2.5, .06)], "tick": [(k, .05) for k in range(4)], "kick_soft": [(0, .16), (2.5, .1)]},
     tex=[dict(snd="drip", gain=.06, every=1, n=(0, 1), grid=.5, pan=.5), dict(snd="ding", gain=.05, every=8, offset=7, beats=[0], pan=-.4),
          dict(snd="clink", gain=.04, every=4, offset=2, n=(1, 1), grid=.5, pan=.3)],
     fight=dict(drums=[{"snare": [(0, .35), (.75, .2), (1, .42), (2, .35), (2.75, .2), (3, .45), (3.5, .25)], "tom_lo": [(0, .8), (2, .8), (3.5, .4)], "hat": eighths(.06, .05)}],
                fill=True, crash_every=8,
                arp=dict(inst="pizz", gain=.09, step=.5, lo=60, pat="updown"),
                bass=dict(inst="tri", style="gallop", gain=.3),
                stab=dict(inst="lowbrass", gain=.075, pat=[(0, .8), (1.5, .4), (2, .8)], lo=52)))

# The camp by the gatehouse: a fire, a guitar, people who made it this far. Warm, but nobody is celebrating.
spec("camp", bpm=88, tonic=38, mode="dorian", swing=0.56, seed=153, range=(62, 81), density="mid",
     prog=[(0, "m", 1), (5, "M", 1), (10, "M", 1), (0, "m", 1), (3, "M", 1), (10, "M", 1), (5, "M", 1), (0, "m", 1)],
     bass=dict(inst="upright", style="rootfifth", gain=.34, lo=38),
     comp=dict(inst="gtr", pat="arp", gain=.17, lo=50),
     pad=dict(inst="strings", gain=.03, lo=57),
     lead=["clar", "fiddle"], lead_gain=.2, double=("recorder", 12, .035),
     perc={"tom_mid": [(0, .16), (2.5, .1)], "brush": [(1, .12), (3, .12)], "shaker": eighths(.035, .055), "rim": [(3.5, .06)]},
     tex=[dict(snd="cricket", gain=.05, every=2, n=(1, 1), grid=.5, pan=-.5), dict(snd="clink", gain=.05, every=4, offset=2, n=(1, 1), grid=.5, pan=.45),
          dict(snd="owl", gain=.05, every=8, offset=6, beats=[2.0], pan=.5)],
     fight=dict(drums=[{"tom_lo": [(0, .7), (1.5, .4), (2, .6)], "tom_mid": [(3, .4), (3.5, .3)], "clap": [(1, .25), (3, .28)], "hat": eighths(.06, .04)}],
                fill=True, crash_every=8, crash_gain=.25,
                arp=dict(inst="pluck", gain=.08, step=.5, lo=62, pat="updown"),
                bass=dict(inst="tri", style="bounce", gain=.28, lo=38),
                stab=dict(inst="fiddle", gain=.07, pat=[(0, .9), (2, .9)], lo=60)))

# Doctor Vask's rooms: curious, tidy, a bit unwell. Valves and glass ticking over in the dark.
spec("vask_lab", bpm=104, tonic=39, mode="minor", swing=0.5, seed=167, range=(63, 84), density="mid",
     prog=[(0, "m7", 2), (8, "M7", 1), (2, "dim", 1), (0, "m7", 1), (5, "m7", 1), (8, "M7", 1), (7, "7", 1)],
     bass=dict(inst="tri", style="bossa", gain=.32, lo=36),
     comp=dict(inst="rhodes", pat="arp", gain=.13, lo=53),
     pad=dict(inst="choir", gain=.022, lo=58),
     lead=["vibes", "clar"], lead_gain=.22, double=("bellarp", 12, .05),
     perc={"tick": [(k / 2, .08 if k % 2 == 0 else .05) for k in range(8)], "tock": [(1.5, .08), (3.5, .08)], "kick_soft": [(0, .24), (2.5, .16)],
           "rim": [(1, .1), (3, .12)], "shaker": eighths(.03, .045)},
     tex=[dict(snd="drip", gain=.07, every=1, n=(0, 1), grid=.5, pan=.45), dict(snd="ratchet", gain=.08, every=4, offset=3, beats=[2.0], pan=-.45),
          dict(snd="clink", gain=.05, every=2, offset=1, n=(1, 1), grid=.5, pan=-.3)],
     fight=dict(drums=[{"kick": [(0, .8), (1.5, .5), (2.5, .7)], "snare": [(1, .4), (3, .48)], "hat": sixteenths(.07, .04)}],
                fill=True, crash_every=8, crash_gain=.3,
                arp=dict(inst="arp", gain=.07, step=.25, lo=63),
                bass=dict(inst="sawbass", style="pulse8", gain=.15, drive=1.9, lo=36),
                stab=dict(inst="muted", gain=.08, pat=[(0, .4), (1.5, .3), (2.5, .4)], lo=58)))

spec("lot", bpm=96, tonic=36, mode="major", swing=0.6, seed=111, range=(64, 84), density="mid",
     prog=[(0, "M7", 1), (9, "m7", 1), (2, "m7", 1), (7, "7", 1), (0, "M7", 1), (5, "M7", 1), (2, "m7", 1), (7, "7", 1)],
     bass=dict(inst="upright", style="walk", gain=.55, lo=33),
     comp=dict(inst="rhodes", pat="pickup", gain=.1, lo=55),
     lead=["muted", "muted"], lead_gain=.22, double=("vibes", 12, .05),
     perc={"brush": [(1, .12), (3, .12), (1.5, .08), (3.5, .08)], "shaker": eighths(.04, .06), "kick_soft": [(0, .1)]},
     tex=[dict(snd="ding", gain=.04, every=8, offset=7, beats=[3.5], pan=.4)],
     fight=dict(drums=[{"rim": [(1, .12), (3, .12)], "brush": eighths(.07, .04)}],
                arp=dict(inst="vibes", gain=.07, step=.5, lo=65, pat="updown"),
                stab=dict(inst="rhodes", gain=.05, pat=[(1.5, .5), (3.5, .5)], lo=60)))

spec("title", bpm=120, tonic=34, mode="major", swing=0.5, seed=121, range=(65, 89), density="lively",
     prog=[(0, "M", 1), (5, "M", 1), (7, "M", 1), (0, "M", 1), (9, "m", 1), (5, "M", 1), (7, "7", 1), (7, "7", 1)],
     bass=dict(inst="pulsebass", style="sync", gain=.4, lo=34),
     comp=dict(inst="strings", pat="dotted", gain=.07, lo=55),
     pad=dict(inst="pad", gain=.03, lo=58),
     lead=["brass", "brass"], lead_gain=.26, double=("bell", 12, .06),
     perc={"timp": [(0, .5), (2.5, .35)], "snare_soft": [(1, .3), (3, .3)], "hat": eighths(.07, .04)},
     tex=[dict(snd="ding", gain=.06, every=4, offset=0, beats=[0], pan=.4)],
     verb=(2.0, .24),
     fight=dict(drums=[{"kick": [(0, .8), (2, .8)], "snare": [(1, .55), (3, .55)], "tom_mid": [(1.5, .3), (3.5, .3)], "hat": sixteenths(.08, .04)}],
                fill=True, crash_every=4, crash_gain=.4,
                arp=dict(inst="bellarp", gain=.08, step=.25, lo=65, pat="updown"),
                stab=dict(inst="stab", gain=.1, pat=[(0, .4), (1.5, .4), (3, .4)], lo=58),
                counter=dict(inst="brass", off=-5, gain=.1, delay=0)))

# --- bosses: calm = phase 1 (already intense), fight = phase 2 layer -------------------------------------
spec("boss_gravemark", bpm=140, tonic=38, mode="minor", swing=0.5, seed=131, range=(62, 86), density="lively",
     prog=[(0, "m", 1), (0, "m", 1), (8, "M", 1), (7, "7", 1), (0, "m", 1), (10, "M", 1), (8, "M", 1), (7, "7", 1)],
     bass=dict(inst="pipe", style="eighths", gain=.4, lo=26),
     comp=dict(inst="pipe", pat="sustain", gain=.08, lo=50),
     pad=dict(inst="choir", gain=.05, lo=58),
     lead=["pipe", "brass"], lead_gain=.2, double=("tubular", 12, .06),
     perc={"timp": [(0, .5), (1.5, .3), (2, .45), (3.5, .3)], "snare": [(1, .4), (3, .45)], "hat": eighths(.05, .03)},
     tex=[dict(snd="ding", gain=.06, every=4, offset=3, beats=[3.5], pan=.4)],
     verb=(2.4, .26), perc_fill=True,
     fight=dict(drums=[{"kick": [(0, .8), (.75, .5), (2, .8), (2.75, .5)], "tom_hi": [(1.5, .3), (3.5, .3)], "ohat": [(k / 2 + .5, .04) for k in range(0, 8, 2)]}],
                fill=True, crash_every=4, crash_gain=.4,
                arp=dict(inst="pipe", gain=.07, step=.25, lo=62, pat="updown"),
                stab=dict(inst="tubular", gain=.09, pat=[(0, 1.5), (2, 1.5)], lo=62),
                counter=dict(inst="choir", off=7, gain=.06, delay=0)))

spec("boss_bureau", bpm=132, tonic=43, mode="minor", swing=0.5, seed=141, range=(60, 84), density="mid",
     prog=[(0, "m", 1), (0, "m", 1), (5, "m", 1), (7, "7", 1), (0, "m", 1), (3, "M", 1), (8, "M", 1), (7, "7", 1)],
     bass=dict(inst="sawbass", style="march", gain=.3, lo=31),
     comp=dict(inst="stab", pat="stomp", gain=.07, lo=55),
     pad=dict(inst="lowbrass", gain=.05, lo=50),
     lead=["brass", "brass"], lead_gain=.22, double=("xylo", 12, .08),
     perc={"kick": [(0, .8), (1, .5), (2, .8), (3, .5)], "snare": [(1, .55), (3, .55), (3.5, .35), (3.75, .3)],
           "stamp": [(0, .5), (2, .35)], "hat": eighths(.05, .04)},
     tex=[dict(snd="stamp", gain=.2, every=4, offset=0, beats=[0], pan=-.2), dict(snd="keys", gain=.07, every=2, offset=1, n=(1, 1), grid=1, pan=.4)],
     perc_fill=True,
     fight=dict(drums=[{"snare": [(k / 4, .22 if k % 4 == 0 else .15) for k in range(8, 16)],
                        "stamp": [(0, .4), (1, .3), (2, .4), (3, .3)]}],
                crash_every=4, crash_gain=.4,
                arp=dict(inst="arp", gain=.07, step=.25, lo=58),
                bass=dict(inst="sawbass", style="gallop", gain=.18, drive=2.2),
                stab=dict(inst="stab", gain=.09, pat=[(0, .5), (1, .5), (2, .5), (3, .5)], lo=58),
                counter=dict(inst="muted", off=-12, gain=.1, delay=0)))

ORDER = ["sewers", "cubicle_farm", "loading_docks", "showroom", "hollowmere_manor", "grounds", "kitchens", "ossuary_set",
         "archive", "condemned_wing", "wychwood", "lowfield", "ashgate", "camp", "vask_lab", "lot", "title", "boss_velocorp", "boss_gravemark", "boss_bureau"]


def render(tid):
    t0 = time.time()
    if tid == "sewers":
        T, c, f = sewers()
    elif tid == "boss_velocorp":
        T, c, f = boss_velocorp()
    else:
        T, c, f = build(SPECS[tid])
    assert c.shape == f.shape == (T.n, 2), (c.shape, f.shape, T.n)
    s = 0.89 / max(np.max(np.abs(c + f)), 1e-9)  # norm_pair: the stems sum to a 0.89 peak
    c, f = c * s, f * s
    tmp = tempfile.mkdtemp(prefix="dcmusic_")
    res = []
    for name, x in (("calm", c), ("fight", f)):
        wav = os.path.join(tmp, f"{tid}_{name}.wav")
        save_wav(wav, x)
        ogg = os.path.join(OUT_DIR, f"{tid}_{name}.ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "2", "-ar", "44100", "-ac", "2", ogg], check=True)
        os.remove(wav)
        res.append((ogg, os.path.getsize(ogg)))
    os.rmdir(tmp)
    return tid, res, time.time() - t0, T.n / SR


if __name__ == "__main__":
    ids = sys.argv[1:] or ORDER
    for i in ids:
        if i not in ORDER:
            sys.exit(f"unknown track {i}; known: {', '.join(ORDER)}")
    os.makedirs(OUT_DIR, exist_ok=True)
    t0 = time.time()
    with Pool(min(4, len(ids))) as pool:
        for tid, res, dt, secs in pool.imap_unordered(render, ids):
            for path, size in res:
                print(f"{os.path.relpath(path, os.path.join(HERE, '..'))}  {size / 1024:.0f} KB")
            print(f"  ({tid}: {secs:.1f}s of music, rendered in {dt:.0f}s)", flush=True)
    print(f"done in {time.time() - t0:.0f}s")
