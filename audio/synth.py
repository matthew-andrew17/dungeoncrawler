"""Tiny additive synth for Dungeon Crawler audio: music stems and sound effects from code (numpy only)."""
import numpy as np, wave

SR = 44100


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env(n, a=0.005, d=0.1, s=0.6, r=0.08, dur=None):
    """ADSR over n samples; release happens at the end."""
    t = np.arange(n) / SR
    a = max(a, 1e-4)
    e = np.where(t < a, t / a, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel = int(r * SR)
    if rel > 0 and rel < n:
        e[-rel:] *= np.linspace(1, 0, rel)
    return e


def osc(freq, n, kind="saw", harm=24, vib=0.0, vib_rate=5.5, duty=0.5, phase=0.0):
    """Band-limited additive oscillator."""
    t = np.arange(n) / SR
    f = freq * (1 + vib * np.sin(2 * np.pi * vib_rate * t))
    ph = 2 * np.pi * np.cumsum(f) / SR + phase
    out = np.zeros(n)
    nyq = SR / 2
    for k in range(1, harm + 1):
        if freq * k > nyq * 0.9:
            break
        if kind == "saw":
            a = 1 / k
        elif kind == "square":
            a = (1 / k) if k % 2 else 0
        elif kind == "tri":
            a = (1 / k ** 2) * (1 if (k // 2) % 2 == 0 else -1) if k % 2 else 0
        elif kind == "pulse":
            a = np.sin(np.pi * k * duty) / k
        elif kind == "clar":  # odd-heavy, soft rolloff
            a = (1 / k ** 1.3) if k % 2 else 0.12 / k
        elif kind == "brass":
            a = 1 / k ** 0.9 * np.exp(-k / 9)
        elif kind == "sine":
            a = 1.0 if k == 1 else 0
        else:
            a = 0
        if a:
            out += a * np.sin(k * ph)
    return out


def lowpass(x, cutoff, order=2):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 / np.sqrt(1 + (f / cutoff) ** (2 * order))
    return np.fft.irfft(X, len(x))


def highpass(x, cutoff, order=2):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    f[0] = 1e-6
    X *= 1 / np.sqrt(1 + (cutoff / f) ** (2 * order))
    return np.fft.irfft(X, len(x))


def reverb(x, seconds=1.6, mix=0.25, seed=1, damp=4000):
    rng = np.random.default_rng(seed)
    n = int(seconds * SR)
    ir = rng.standard_normal(n) * np.exp(-6.9 * np.arange(n) / n)
    ir = lowpass(ir, damp)
    ir /= np.sqrt(np.sum(ir ** 2))
    L = len(x) + n
    size = 1 << (L - 1).bit_length()
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[: len(x) + n]
    # fold the tail back onto the start so the loop stays seamless
    out = wet[: len(x)].copy()
    out[: n] += wet[len(x):]
    return x * (1 - mix) + out * mix * 1.0


class Track:
    def __init__(self, bpm, bars, beats_per_bar=4, swing=0.5):
        self.bpm = bpm
        self.spb = 60 / bpm
        self.beats = bars * beats_per_bar
        self.n = int(round(self.beats * self.spb * SR))
        self.swing = swing

    def t(self, beat):
        # swing: offbeat 8ths pushed late
        whole = np.floor(beat)
        frac = beat - whole
        if abs(frac - 0.5) < 1e-6:
            frac = self.swing
        return (whole + frac) * self.spb

    def buf(self):
        return np.zeros(self.n)

    def place(self, b, sig, beat, gain=1.0):
        i = int(round(self.t(beat) * SR))
        i %= self.n
        end = i + len(sig)
        if end <= self.n:
            b[i:end] += sig * gain
        else:  # wrap around for seamless loops
            k = self.n - i
            b[i:] += sig[:k] * gain
            b[: end - self.n] += sig[k:] * gain

    def note(self, b, beat, dur, midi, kind="saw", gain=0.3, a=0.005, d=0.15, s=0.6, r=0.06,
             harm=24, vib=0.0, duty=0.5, tail=0.0, detune=0.0):
        n = int((dur * self.spb + tail) * SR)
        sig = osc(mtof(midi), n, kind, harm, vib=vib, duty=duty)
        if detune:
            sig = 0.5 * sig + 0.5 * osc(mtof(midi) * (1 + detune), n, kind, harm, vib=vib, duty=duty, phase=1.3)
        sig *= env(n, a, d, s, r)
        self.place(b, sig, beat, gain)


# ---- drums ----
def kick(n=0.35, punch=1.0):
    N = int(n * SR)
    t = np.arange(N) / SR
    f = 45 + 110 * np.exp(-t * 28) * punch
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 9) + 0.15 * np.sin(ph * 2) * np.exp(-t * 30)


def snare(n=0.25, seed=3, tone=190):
    N = int(n * SR)
    t = np.arange(N) / SR
    rng = np.random.default_rng(seed)
    noise = highpass(rng.standard_normal(N), 1200) * np.exp(-t * 18)
    body = np.sin(2 * np.pi * tone * t) * np.exp(-t * 25)
    return 0.55 * noise + 0.6 * body


def hat(n=0.06, seed=5, open_=False):
    N = int((0.3 if open_ else n) * SR)
    t = np.arange(N) / SR
    rng = np.random.default_rng(seed)
    x = highpass(rng.standard_normal(N), 7000, 3)
    return x * np.exp(-t * (10 if open_ else 60)) * 0.5


def clank(seed=0, base=420):
    """Metallic pipe hit: inharmonic partials."""
    N = int(0.7 * SR)
    t = np.arange(N) / SR
    rng = np.random.default_rng(seed)
    ratios = [1.0, 2.76, 5.4, 8.93, 13.34]
    x = sum(np.sin(2 * np.pi * base * r * (1 + rng.uniform(-0.01, 0.01)) * t) * np.exp(-t * (4 + 3 * i)) / (1 + i)
            for i, r in enumerate(ratios))
    return x * 0.5


def drip(pitch=1400):
    N = int(0.12 * SR)
    t = np.arange(N) / SR
    f = pitch * (1 + 2.2 * t / 0.12)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 45) * 0.6


def crash(seed=9):
    N = int(1.6 * SR)
    t = np.arange(N) / SR
    rng = np.random.default_rng(seed)
    return highpass(rng.standard_normal(N), 4000, 2) * np.exp(-t * 2.6) * 0.35


def save_wav(path, x):
    x = np.clip(x, -1, 1)
    st = np.stack([x, x], 1) if x.ndim == 1 else x
    data = (st * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def pan(x, p):
    """p in [-1, 1] -> stereo (N, 2), constant power."""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1)


# ---- more percussion / texture one-shots (used by music.py and sfx.py) ----
def noise(n, seed=0):
    return np.random.default_rng(seed).standard_normal(n)


def fade_edges(x, ms=4):
    k = min(int(ms * SR / 1000), len(x) // 2)
    if k > 0:
        x = x.copy()
        x[:k] *= np.linspace(0, 1, k)
        x[-k:] *= np.linspace(1, 0, k)
    return x


def shaker(seed=1, n=0.07, level=0.4):
    N = int(n * SR)
    t = np.arange(N) / SR
    x = highpass(noise(N, seed), 5000, 2)
    return x * np.sin(np.pi * t / t[-1]) ** 2 * level


def rim(seed=1):
    N = int(0.08 * SR)
    t = np.arange(N) / SR
    return (np.sin(2 * np.pi * 820 * t) * 0.6 + highpass(noise(N, seed), 2500) * 0.5) * np.exp(-t * 60)


def brush(seed=1, n=0.14):
    N = int(n * SR)
    t = np.arange(N) / SR
    x = highpass(noise(N, seed), 3500, 2)
    return x * np.sin(np.pi * (t / t[-1]) ** 0.6) ** 2 * 0.35


def tom(pitch=110, n=0.4, decay=9):
    N = int(n * SR)
    t = np.arange(N) / SR
    f = pitch * (1 + 0.8 * np.exp(-t * 30))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay)


def clink(seed=0, base=1800):
    """Small pot/pan/cutlery clink."""
    N = int(0.35 * SR)
    t = np.arange(N) / SR
    rng = np.random.default_rng(seed)
    x = sum(np.sin(2 * np.pi * base * r * (1 + rng.uniform(-0.02, 0.02)) * t) * np.exp(-t * (16 + 9 * i)) / (1 + 0.5 * i)
            for i, r in enumerate([1, 2.53, 4.11, 6.3]))
    return x * 0.35


def stamp():
    """Rubber stamp thump."""
    N = int(0.22 * SR)
    t = np.arange(N) / SR
    f = 95 * np.exp(-t * 10) + 45
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 16)
    sl = lowpass(noise(N, 4), 900) * np.exp(-t * 45) * 0.8
    return body + sl


def keyclick(seed=0):
    N = int(0.02 * SR)
    t = np.arange(N) / SR
    return (highpass(noise(N, seed), 2500) * 0.6 + np.sin(2 * np.pi * 1300 * t) * 0.3) * np.exp(-t * 220)


def ding(base=2400):
    N = int(0.6 * SR)
    t = np.arange(N) / SR
    return (np.sin(2 * np.pi * base * t) + 0.3 * np.sin(2 * np.pi * base * 2.01 * t)) * np.exp(-t * 6) * 0.4


def phone():
    """Two-tone office phone trill."""
    out = []
    for k in range(8):
        n = int(0.03 * SR)
        t = np.arange(n) / SR
        out.append(np.sin(2 * np.pi * (1400 if k % 2 == 0 else 1750) * t) * np.sin(np.pi * t / t[-1]))
    return np.concatenate(out + [np.zeros(int(0.05 * SR))] + out) * 0.3


def beep(f=1250, n=0.07):
    N = int(n * SR)
    t = np.arange(N) / SR
    return fade_edges(np.sign(np.sin(2 * np.pi * f * t)) * 0.25 + np.sin(2 * np.pi * f * t) * 0.3, 3)


def hammer(seed=0):
    N = int(0.25 * SR)
    t = np.arange(N) / SR
    return lowpass(noise(N, seed), 1200) * np.exp(-t * 30) + np.sin(2 * np.pi * 160 * t) * np.exp(-t * 30) * 0.8


def anvil(seed=0, base=700):
    return clank(seed, base)


def ratchet(seed=0, beats_sec=0.45):
    N = int(beats_sec * SR)
    out = np.zeros(N)
    pos, gap = 0.0, 0.09
    while pos < beats_sec - 0.02:
        i = int(pos * SR)
        c = keyclick(seed + int(pos * 100))
        c = np.concatenate([c, np.zeros(1)]) * 1.4
        out[i:i + len(c)] += c[: N - i]
        pos += gap
        gap *= 0.8
    return out * 0.7


def cricket():
    out = np.zeros(int(0.5 * SR))
    for k in range(4):
        n = int(0.025 * SR)
        t = np.arange(n) / SR
        p = np.sin(2 * np.pi * 4300 * t) * np.sin(np.pi * t / t[-1]) ** 2
        i = int(k * 0.06 * SR)
        out[i:i + n] += p
    return out * 0.35


def owl():
    out = np.zeros(int(0.9 * SR))
    for k, f in enumerate([400, 330]):
        n = int(0.25 * SR)
        t = np.arange(n) / SR
        p = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.01 * np.sin(2 * np.pi * 6 * t))) / SR) * np.sin(np.pi * t / t[-1]) ** 1.5
        i = int(k * 0.35 * SR)
        out[i:i + n] += p * 0.5
    return out


def chirp(seed=0):
    rng = np.random.default_rng(seed)
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    f0 = rng.uniform(2400, 3600)
    f = f0 * (1 + 0.5 * np.sin(2 * np.pi * rng.uniform(10, 18) * t) * 0.2 + 0.6 * t / 0.09)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / t[-1]) * 0.4


def tick(f=1900):
    N = int(0.04 * SR)
    t = np.arange(N) / SR
    return (np.sin(2 * np.pi * f * t) * 0.6 + highpass(noise(N, 8), 3000) * 0.3) * np.exp(-t * 110)


def gsnare(seed=3):
    """Gated-reverb snare: big noise body, chopped off hard."""
    N = int(0.22 * SR)
    t = np.arange(N) / SR
    x = (highpass(noise(N, seed), 1000) * 0.7 + np.sin(2 * np.pi * 200 * np.exp(-t * 4) * t) * 0.5) * np.exp(-t * 6)
    gate = np.where(t < 0.16, 1.0, np.clip(1 - (t - 0.16) / 0.01, 0, 1))
    return x * gate


def clap(seed=2):
    N = int(0.2 * SR)
    t = np.arange(N) / SR
    x = highpass(noise(N, seed), 1500) * (np.exp(-t * 25) + 0.6 * np.exp(-((t - 0.012) * 300) ** 2) + 0.5 * np.exp(-((t - 0.024) * 300) ** 2))
    return x * 0.6
