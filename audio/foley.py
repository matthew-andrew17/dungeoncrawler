"""Building blocks for the sound effects (sfx.py, attack_sfx.py): things being struck, moved and dropped.

House style: see sfx.py. Everything here returns a mono float array at SR.
"""
import numpy as np

from synth import SR, mtof, osc, lowpass, highpass, noise, env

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
