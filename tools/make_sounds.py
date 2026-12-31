"""Makes every sound in the game from scratch. Run: python tools/make_sounds.py"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
rng = np.random.default_rng(3)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def noise(sec):
    return rng.standard_normal(int(SR * sec))


def band(x, low, high, soft=0.35):
    """Band-pass with gentle edges."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    lf = np.log2(np.maximum(f, 1.0))
    up = 1 / (1 + np.exp(-(lf - np.log2(max(low, 1.0))) / (soft * 0.35)))
    down = 1 / (1 + np.exp((lf - np.log2(high)) / (soft * 0.35)))
    return np.fft.irfft(np.fft.rfft(x) * up * down, len(x))


def curve(points, sec):
    xs, ys = zip(*points)
    return np.interp(t(sec), xs, ys)


def tone(freq, harmonics):
    """Harmonic series following a changing pitch."""
    phase = 2 * np.pi * np.cumsum(freq) / SR
    out = np.zeros_like(phase)
    for n, amp in enumerate(harmonics, 1):
        out += amp * np.sin(n * phase) * (freq * n < SR * 0.45)
    return out


def digitise(x, rate, bits):
    """Cheap-converter grit: hold samples and round them off."""
    step = SR / rate
    held = x[(np.floor(np.arange(len(x)) / step) * step).astype(int)]
    peak = np.max(np.abs(x)) or 1.0
    q = 2 ** (bits - 1)
    return np.round(held / peak * q) / q * peak


def echo(x, sec, amount, low=80, high=3500):
    """Reverb: smear through a fading wash of noise."""
    tail = band(noise(sec), low, high) * np.exp(-5.5 * t(sec) / sec)
    n = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)
    wet *= np.max(np.abs(x)) / np.max(np.abs(wet))
    dry = np.pad(x, (0, len(tail)))
    return dry * (1 - amount * 0.5) + wet * amount


def add(base, x, at, gain=1.0):
    i = int(at * SR)
    if i + len(x) > len(base):
        base = np.pad(base, (0, i + len(x) - len(base)))
    base[i:i + len(x)] += x * gain
    return base


def fade(x, a=0.004, r=0.02):
    n, m = int(a * SR), int(r * SR)
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-m:] *= np.linspace(1, 0, m)
    return x


def save(name, x, peak):
    x = x - np.mean(x)
    x = x / np.max(np.abs(x)) * peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)))
    print(f"{name:10s} {len(x) / SR:5.2f}s  peak {20 * np.log10(peak):5.1f} dB  average {rms:5.1f} dB")


# --- The machine's voice -------------------------------------------------

def whale_note(points, sec, flutter):
    f = curve(points, sec) * (1 + 0.012 * np.sin(2 * np.pi * 5.3 * t(sec)))
    x = tone(f, [1, 0.95, 0.8, 0.62, 0.5, 0.38, 0.3, 0.24, 0.18, 0.14])
    x += 0.5 * tone(f * 1.493, [0.6, 0.4, 0.3, 0.2])      # a sour second voice
    gate = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * flutter * t(sec)))
    gate = np.convolve(gate, np.ones(220) / 220, "same")
    return x * (0.25 + 0.75 * gate)


def call(pitch=1.0, distant=False):
    out = np.zeros(1)
    # Pulses climb, then a long moan falls away
    for i, at in enumerate([0.0, 0.24, 0.45, 0.63]):
        f = (78 + i * 17) * pitch
        n = whale_note([(0, f), (0.07, f * 1.5), (0.17, f * 1.15)], 0.17, 38 + i * 7)
        out = add(out, fade(n, 0.006, 0.05), at, 0.7 + i * 0.1)
    moan = whale_note([(0, 150 * pitch), (0.25, 262 * pitch), (0.6, 205 * pitch), (1.35, 62 * pitch)], 1.35, 21)
    moan *= curve([(0, 0), (0.08, 1), (0.8, 0.9), (1.35, 0)], 1.35)
    out = add(out, moan, 0.84, 1.15)
    ring = out * np.sin(2 * np.pi * 47 * np.arange(len(out)) / SR)
    out = np.tanh(1.7 * (out / np.max(np.abs(out)) + 0.5 * ring / np.max(np.abs(ring))))
    out = 0.55 * digitise(out, 5200, 5) + 0.6 * out
    out = add(out, fade(tone(np.full(int(SR * 2.1), 39.0 * pitch), [1, 0.4]), 0.3, 0.7), 0.1, 0.13)
    if distant:
        return echo(band(out, 60, 750), 3.4, 0.95, 60, 900)
    return echo(band(out, 32, 4200), 2.2, 0.5, 60, 2200)


def bark(f0, sec):
    f = curve([(0, f0 * 0.8), (sec * 0.25, f0 * 1.35), (sec, f0 * 0.75)], sec)
    src = tone(f, [1 / n ** 0.55 for n in range(1, 24)])
    src *= 1 + 0.75 * np.sin(2 * np.pi * np.cumsum(f / 2) / SR)       # throaty rasp
    src += 0.9 * band(noise(sec), 500, 4000)
    voiced = band(src, 420, 820) + 0.9 * band(src, 1000, 1500) + 0.4 * band(src, 2300, 3200)
    env = curve([(0, 0), (0.012, 1), (sec * 0.55, 0.75), (sec, 0)], sec)
    return np.tanh(2.0 * voiced / np.max(np.abs(voiced))) * env


def barks():
    out = np.zeros(1)
    at = 0.0
    for f0, sec, gap in [(205, 0.13, 0.17), (225, 0.12, 0.15), (250, 0.12, 0.21), (238, 0.12, 0.14), (292, 0.19, 0.2)]:
        out = add(out, bark(f0, sec), at)
        out = add(out, bark(f0 * 0.5, sec), at, 0.55)     # something much bigger underneath
        at += gap
    out = 0.35 * digitise(out, 7500, 6) + 0.75 * out
    return echo(out, 1.1, 0.38, 120, 3000)


def round_bark(f0, sec):
    """Lower and longer, more 'owrp' than 'arf': the mouth opens, then closes."""
    f = curve([(0, f0 * 0.78), (sec * 0.22, f0 * 1.22), (sec * 0.6, f0 * 1.05), (sec, f0 * 0.66)], sec)
    src = tone(f, [1 / n ** 1.05 for n in range(1, 16)])
    src *= 1 + 0.35 * np.sin(2 * np.pi * np.cumsum(f / 2) / SR)
    src += 0.12 * band(noise(sec), 300, 1500)
    closed = band(src, 150, 480)
    opened = band(src, 260, 900) + 0.25 * band(src, 900, 1500)
    mouth = curve([(0, 0.1), (sec * 0.3, 1), (sec * 0.65, 0.7), (sec, 0)], sec)
    voiced = closed / np.max(np.abs(closed)) * (1 - 0.6 * mouth) + opened / np.max(np.abs(opened)) * mouth
    env = curve([(0, 0), (0.03, 1), (sec * 0.5, 0.85), (sec * 0.8, 0.4), (sec, 0)], sec)
    return np.tanh(1.3 * voiced) * env


def one_bark(distant=False):
    out = round_bark(208, 0.36)
    out = add(out, round_bark(104, 0.38), 0.0, 0.6)
    out = 0.15 * digitise(out, 7500, 7) + 0.9 * out
    if distant:      # blurred and dulled by a mile of streets
        return echo(band(out, 150, 1150), 2.6, 0.9, 120, 1300)
    return echo(out, 1.2, 0.4, 120, 3000)


# --- The machine's body --------------------------------------------------

def footfall():
    s = 0.7
    boom = np.sin(2 * np.pi * np.cumsum(curve([(0, 92), (0.1, 48), (s, 34)], s)) / SR) * np.exp(-9 * t(s))
    grit = band(noise(s), 250, 2600) * np.exp(-32 * t(s))
    # A knock higher up, so small speakers have something to play
    knock = np.sin(2 * np.pi * np.cumsum(curve([(0, 330), (0.06, 190), (s, 150)], s)) / SR) * np.exp(-20 * t(s))
    return echo(fade(boom + 0.6 * grit + 0.65 * knock), 0.8, 0.3, 40, 900)


def slam():
    s = 1.1
    boom = np.sin(2 * np.pi * np.cumsum(curve([(0, 150), (0.08, 55), (s, 28)], s)) / SR) * np.exp(-4.5 * t(s))
    crack = band(noise(s), 400, 6500) * np.exp(-26 * t(s))
    rubble = band(noise(s) * (rng.random(int(SR * s)) > 0.985) * 6, 600, 5000) * np.exp(-4.5 * t(s))
    metal = tone(np.full(int(SR * s), 173.0), [0.3, 0, 0.5, 0.2, 0, 0.4, 0.3]) * np.exp(-8 * t(s))
    return echo(fade(np.tanh(1.8 * (0.8 * boom + 1.2 * crack + 0.6 * rubble + 0.25 * metal))), 1.4, 0.35, 40, 2000)


def rear_up():
    """Joints winding up before the leg comes down."""
    s = 0.8
    f = curve([(0, 70), (0.55, 215), (s, 240)], s) * (1 + 0.03 * np.sign(np.sin(2 * np.pi * 27 * t(s))))
    x = band(tone(f, [1 / n for n in range(1, 18)]), 180, 2600)
    x += 0.5 * band(noise(s), 900, 3200) * (np.sin(2 * np.pi * np.cumsum(f / 7) / SR) > 0.6)
    return echo(x * curve([(0, 0), (0.1, 0.5), (0.65, 1), (s, 0)], s), 0.6, 0.3)


def snatch():
    """Glass goes, then the whip of the tentacle."""
    s = 0.75
    out = band(noise(s), 2500, 9500) * np.exp(-20 * t(s)) * 0.8
    for _ in range(16):
        d = 0.09 + 0.12 * rng.random()
        ping = np.sin(2 * np.pi * (2200 + 5200 * rng.random()) * t(d)) * np.exp(-38 * t(d))
        out = add(out, fade(ping, 0.001, 0.01), 0.34 * rng.random() ** 1.5, 0.3)
    w = 0.3
    whip = noise(w) * np.sin(np.pi * t(w) / w) ** 2
    out = add(out, band(whip, 350, 1600), 0.16, 1.2)
    return echo(out, 0.5, 0.22, 400, 6000)


# --- People and the cart -------------------------------------------------

def splat():
    s = 0.6
    thud = np.sin(2 * np.pi * np.cumsum(curve([(0, 170), (0.05, 66), (s, 45)], s)) / SR) * np.exp(-17 * t(s))
    wet = band(noise(s), 250, 2300) * np.exp(-15 * t(s)) * (0.6 + 0.4 * np.sin(2 * np.pi * curve([(0, 46), (s, 14)], s) * t(s)))
    out = 0.8 * thud + 1.5 * wet
    for _ in range(9):
        d = 0.05
        drop = np.sin(2 * np.pi * np.cumsum(curve([(0, 420 + 500 * rng.random()), (d, 220)], d)) / SR) * np.exp(-70 * t(d))
        out = add(out, fade(drop, 0.001, 0.008), 0.08 + 0.38 * rng.random(), 0.16)
    return fade(out)


def caught():
    """Canvas takes the weight and springs back."""
    s = 0.45
    flap = band(noise(s), 180, 1500) * np.exp(-20 * t(s))
    spring = np.sin(2 * np.pi * np.cumsum(curve([(0, 130), (0.07, 105), (0.2, 260), (s, 330)], s)) / SR)
    return fade(flap + 0.55 * spring * np.exp(-9 * t(s)))


def spill():
    out = np.zeros(int(SR * 1.0))
    for at in [0, 0.04, 0.13, 0.27, 0.36, 0.5, 0.61]:
        s = 0.11
        f = 280 + 900 * rng.random()
        knock = tone(np.full(int(SR * s), f), [1, 0, 0.5, 0.35, 0, 0.3]) * np.exp(-42 * t(s))
        out = add(out, fade(knock + 0.5 * band(noise(s), 800, 5000) * np.exp(-60 * t(s)), 0.001, 0.01), at, 0.9 - at)
    s = 0.42      # mustard
    squirt = band(noise(s), 500, 2400) * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(curve([(0, 60), (s, 24)], s)) / SR))
    return fade(add(out, squirt * curve([(0, 0), (0.05, 1), (s, 0)], s), 0.1, 0.8))


def step():
    s = 0.09
    return fade(band(noise(s), 160, 1300) * np.exp(-55 * t(s)) + 0.5 * np.sin(2 * np.pi * 95 * t(s)) * np.exp(-60 * t(s)), 0.001, 0.01)


# --- Loops: made on a circle, so the end meets the start --------------------

def circular(sec, low, high):
    return band(noise(sec), low, high)      # filtering by FFT already wraps round


def wind():
    s = 8.0
    slow = 1 + 0.45 * np.sin(2 * np.pi * t(s) * 2 / s) + 0.25 * np.sin(2 * np.pi * t(s) * 5 / s + 1)
    howl = 1 + 0.8 * np.sin(2 * np.pi * t(s) * 3 / s + 2)
    drone = np.sin(2 * np.pi * 41 * t(s)) + 0.6 * np.sin(2 * np.pi * 61.5 * t(s))
    x = circular(s, 60, 420) * slow
    x /= np.std(x)
    h = circular(s, 480, 640) * howl
    h /= np.std(h)
    return x + 0.22 * h + 0.28 * drone


def wheels():
    s = 1.0
    x = circular(s, 120, 900)
    x *= 0.7 + 0.3 * np.sin(2 * np.pi * 9 * t(s))
    for i in range(9):      # rattling bits
        d = 0.05
        tick = tone(np.full(int(SR * d), 900.0 + 600 * rng.random()), [1, 0.4, 0.3]) * np.exp(-90 * t(d))
        x = add(x, fade(tick, 0.001, 0.01), i / 9 + 0.02 * rng.random(), np.std(x) * 2.2)
    return x[:int(SR * s)]


save("call", call(), 0.89)
save("call_far", call(0.86, True), 0.75)
save("barks", barks(), 0.85)
save("bark", one_bark(), 0.85)
save("bark_far", one_bark(True), 0.7)
save("footfall", footfall(), 0.8)
save("slam", slam(), 0.95)
save("rear_up", rear_up(), 0.6)
save("snatch", snatch(), 0.65)
save("splat", splat(), 0.9)
save("caught", caught(), 0.8)
save("spill", spill(), 0.7)
save("step", step(), 0.5)
save("wind", wind(), 0.5)
save("wheels", wheels(), 0.45)
