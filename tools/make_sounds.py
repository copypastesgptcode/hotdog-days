"""Makes every sound in the game from scratch. Run: python tools/make_sounds.py"""
import os
import sys
import wave
import zlib

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
rng = np.random.default_rng(3)      # reset for each sound at the bottom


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

def mouth(f, sec, shape, rasp=0.35):
    """The one throat behind every noise it makes: soft, round and hollow.
    f is the pitch over time; shape is how far the mouth is open, 0 to 1."""
    src = tone(f, [1 / n ** 1.05 for n in range(1, 16)])
    src *= 1 + rasp * np.sin(2 * np.pi * np.cumsum(f / 2) / SR)
    src += 0.12 * band(noise(sec), 300, 1500)
    closed = band(src, 150, 480)
    opened = band(src, 260, 900) + 0.25 * band(src, 900, 1500)
    return closed / np.max(np.abs(closed)) * (1 - 0.6 * shape) + opened / np.max(np.abs(opened)) * shape


def whale_note(points, sec, flutter):
    f = curve(points, sec) * (1 + 0.012 * np.sin(2 * np.pi * 5.3 * t(sec)))
    shape = curve([(0, 0.1), (sec * 0.3, 1), (sec * 0.65, 0.7), (sec, 0)], sec)
    x = mouth(f, sec, shape) + 0.3 * mouth(f * 1.493, sec, shape)      # a sour second voice
    return x * (0.65 + 0.35 * np.sin(2 * np.pi * flutter * t(sec)))


def call(pitch=1.0, distant=False):
    out = np.zeros(1)
    # Pulses climb, then a long moan falls away
    for i, at in enumerate([0.0, 0.24, 0.45, 0.63]):
        f = (78 + i * 17) * pitch
        n = whale_note([(0, f), (0.07, f * 1.5), (0.17, f * 1.15)], 0.17, 38 + i * 7)
        out = add(out, fade(n, 0.015, 0.06), at, 0.7 + i * 0.1)
    moan = whale_note([(0, 150 * pitch), (0.25, 262 * pitch), (0.6, 205 * pitch), (1.35, 62 * pitch)], 1.35, 21)
    moan *= curve([(0, 0), (0.08, 1), (0.8, 0.9), (1.35, 0)], 1.35)
    out = add(out, moan, 0.84, 1.15)
    out = np.tanh(1.3 * out / np.max(np.abs(out)))
    out = 0.2 * digitise(out, 5200, 6) + 0.9 * out
    if distant:
        return echo(band(out, 60, 750), 3.4, 0.95, 60, 900)
    return echo(band(out, 32, 3000), 2.2, 0.5, 60, 2200)


def round_bark(f0, sec):
    """More 'owrp' than 'arf': the mouth opens, then closes."""
    f = curve([(0, f0 * 0.78), (sec * 0.22, f0 * 1.22), (sec * 0.6, f0 * 1.05), (sec, f0 * 0.66)], sec)
    shape = curve([(0, 0.1), (sec * 0.3, 1), (sec * 0.65, 0.7), (sec, 0)], sec)
    env = curve([(0, 0), (min(0.03, sec * 0.15), 1), (sec * 0.5, 0.85), (sec * 0.8, 0.4), (sec, 0)], sec)
    return np.tanh(1.3 * mouth(f, sec, shape)) * env


def barks():
    out = np.zeros(1)
    at = 0.0
    for f0, sec, gap in [(163, 0.14, 0.17), (179, 0.13, 0.15), (199, 0.14, 0.21), (189, 0.13, 0.14), (232, 0.24, 0.2)]:
        out = add(out, round_bark(f0, sec), at)
        out = add(out, round_bark(f0 * 0.5, sec), at, 0.6)     # something much bigger underneath
        at += gap
    out = 0.15 * digitise(out, 7500, 7) + 0.9 * out
    return echo(out, 1.1, 0.38, 120, 3000)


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
    """A growl winding up before the leg comes down."""
    s = 0.8
    f = curve([(0, 70), (0.55, 215), (s, 240)], s) * (1 + 0.015 * np.sin(2 * np.pi * 27 * t(s)))
    x = mouth(f, s, curve([(0, 0), (0.65, 1), (s, 0.6)], s), 0.5)
    x *= 0.75 + 0.25 * np.sin(2 * np.pi * np.cumsum(f / 7) / SR)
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


def ding():
    """A sale."""
    out = np.zeros(1)
    for at, f in [(0, 1319), (0.09, 1760)]:
        s = 0.7
        out = add(out, fade(tone(np.full(int(SR * s), float(f)), [1, 0.15, 0.3]) * np.exp(-7 * t(s)), 0.002, 0.05), at)
    return out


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


def birds():
    s = 9.0
    x = 0.02 * circular(s, 300, 2500)
    for who, base in enumerate([3100, 4200, 2500, 3600]):     # four birds, each with its own phrase
        at = 0.3 + who * 0.7
        while at < s - 1.0:
            for k in range(rng.integers(2, 6)):
                d = 0.05 + 0.05 * rng.random()
                f = curve([(0, base * 1.2), (d * 0.5, base * (0.85 + 0.1 * who % 2)), (d, base * 1.1)], d)
                chirp = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t(d) / d) ** 2
                i = int(SR * (at + k * (0.1 + 0.02 * who)))
                x[i:i + len(chirp)] += chirp * [0.5, 0.25, 0.4, 0.2][who]
            at += 1.6 + 1.8 * rng.random()
    return x


# The tune for the game this pretends to be. One line per bar, eight half-beats:
# a note, "-" to hold it, "." to rest.
TUNE = """
C  E5 G5 - E5 C5 - D5 E5
Am A4 C5 - E5 - D5 C5 -
F  F5 - A5 F5 E5 - C5 -
G  D5 - B4 D5 G5 - - .
C  E5 G5 - E5 C6 - B5 G5
Am A5 - E5 - C5 D5 E5 -
F  F5 E5 D5 C5 A4 - C5 -
G  B4 D5 G5 F5 D5 - - .
F  A5 - - F5 A5 - C6 -
G  B5 - - G5 D5 - G5 -
Em G5 - E5 - B4 E5 G5 -
Am A5 G5 E5 C5 A4 - - .
F  F5 - A5 - C6 - A5 F5
G  G5 - B5 - D6 - B5 G5
C  C6 - G5 E5 C5 E5 G5 -
C  C6 - C6 - C6 - - .
"""
CHORDS = {"C": [48, 64, 67, 72], "Am": [45, 64, 69, 72], "F": [41, 65, 69, 72], "G": [43, 62, 67, 71], "Em": [40, 64, 67, 71]}


def tune():
    half = 60 / 138 / 2
    bars = [line.split() for line in TUNE.strip().splitlines()]
    out = np.zeros(int(round(len(bars) * 8 * half * SR)))
    hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    midi = lambda n: {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[n[0]] + 12 * int(n[1]) + 12
    pulse = lambda duty: [np.sin(np.pi * n * duty) / n for n in range(1, 24)]

    def put(at, x, gain):
        i = int(at * half * SR)
        x = x[:len(out) - i]
        out[i:i + len(x)] += x * gain

    def blip(m, sec, duty, decay, wobble=0.0):
        f = hz(m) * (1 + wobble * np.sin(2 * np.pi * 6 * t(sec)) * np.clip(t(sec) * 5 - 0.6, 0, 1))
        return fade(tone(np.broadcast_to(f, t(sec).shape), pulse(duty)) * np.exp(-decay * t(sec)), 0.003, 0.012)

    for b, (chord, *notes) in enumerate(bars):
        for k, n in enumerate(notes):
            at = b * 8 + k
            if n not in "-.":
                hold = 1
                while k + hold < 8 and notes[k + hold] == "-":
                    hold += 1
                put(at, blip(midi(n), hold * half * 0.94, 0.25, 1.6, 0.006), 0.42)
            root, *upper = CHORDS[chord]
            bass = root + (0 if k % 4 == 0 else 12 if k % 2 else 7)
            s = half * 0.8
            put(at, fade(2 * np.abs(2 * ((hz(bass) * t(s)) % 1) - 1) - 1, 0.003, 0.02), 0.42)
            for j in range(2):      # quick broken chords underneath
                put(at + j * 0.5, blip(upper[(k * 2 + j) % 3], half * 0.45, 0.125, 9), 0.17)
            s = 0.05 if k % 2 else 0.03
            put(at, noise(s) * np.exp(-90 * t(s)), 0.08)
            if k in (2, 6):
                put(at, band(noise(0.12), 900, 7000) * np.exp(-32 * t(0.12)), 0.4)
            if k in (0, 3, 4):
                put(at, fade(np.sin(2 * np.pi * np.cumsum(curve([(0, 190), (0.05, 60), (0.12, 45)], 0.12)) / SR) * np.exp(-18 * t(0.12))), 0.6)
    return digitise(np.tanh(1.1 * out), 22050, 6)


def dirge():
    """The same tune over the ruined city: slow, in the minor, with the band gone home."""
    half = 60 / 72 / 2
    bars = [line.split() for line in TUNE.strip().splitlines()]
    out = np.zeros(int(round(len(bars) * 8 * half * SR)))
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    hz = lambda m: 440 * 2 ** ((m - 3 - 69) / 12)      # the whole thing sits a little lower
    pulse = lambda duty: [np.sin(np.pi * n * duty) / n for n in range(1, 24)]

    def put(at, x, gain):      # anything past the end rings on into the start of the loop
        i = int(at * half * SR)
        np.add.at(out, np.arange(i, i + len(x)) % len(out), x * gain)

    def blip(m, sec, duty, decay, wobble=0.0):
        f = hz(m) * (1 + wobble * np.sin(2 * np.pi * 4.2 * t(sec)) * np.clip(t(sec) * 2 - 0.5, 0, 1))
        return fade(tone(np.broadcast_to(f, t(sec).shape), pulse(duty)) * np.exp(-decay * t(sec)), 0.012, 0.06)

    for b, (chord, *notes) in enumerate(bars):
        # Major to minor: E, A and B come down a step. B stays up where G pulls back home.
        flat = (4, 9) if b in (7, 13) else (4, 9, 11)
        minor = lambda m: m - (m % 12 in flat)
        for k, n in enumerate(notes):
            at = b * 8 + k
            if n not in "-.":
                hold = 1
                while k + hold < 8 and notes[k + hold] == "-":
                    hold += 1
                put(at, blip(minor(names[n[0]] + 12 * int(n[1]) + 12), hold * half + 0.12, 0.25, 1.0, 0.009), 0.4)
            root, *upper = [minor(m) for m in CHORDS[chord]]
            put(at, blip(upper[k % 3], half * 0.9, 0.125, 3.5), 0.13)
            if k % 4 == 0:
                s = half * 3.9
                low = 2 * np.abs(2 * ((hz(root + (7 if k else 0)) * t(s)) % 1) - 1) - 1
                put(at, fade(low * np.exp(-0.5 * t(s)), 0.02, 0.2), 0.45)
            if k in (0, 1):      # a slow heartbeat
                put(at, fade(np.sin(2 * np.pi * np.cumsum(curve([(0, 110), (0.08, 52), (0.3, 40)], 0.3)) / SR) * np.exp(-11 * t(0.3))), 0.55 if k == 0 else 0.35)
    wet = sum(np.roll(out, int(n * 1.5 * half * SR)) * 0.34 ** n for n in (1, 2, 3))
    return digitise(np.tanh(0.9 * (out + wet)), 22050, 6)


def wheels():
    s = 1.0
    x = circular(s, 120, 900)
    x *= 0.7 + 0.3 * np.sin(2 * np.pi * 9 * t(s))
    for i in range(9):      # rattling bits
        d = 0.05
        tick = tone(np.full(int(SR * d), 900.0 + 600 * rng.random()), [1, 0.4, 0.3]) * np.exp(-90 * t(d))
        x = add(x, fade(tick, 0.001, 0.01), i / 9 + 0.02 * rng.random(), np.std(x) * 2.2)
    return x[:int(SR * s)]


SOUNDS = {
    "call": (lambda: call(), 0.89),
    "call_far": (lambda: call(0.86, True), 0.75),
    "barks": (lambda: barks(), 0.85),
    "bark": (lambda: one_bark(), 0.85),
    "bark_far": (lambda: one_bark(True), 0.7),
    "footfall": (lambda: footfall(), 0.8),
    "slam": (lambda: slam(), 0.95),
    "rear_up": (lambda: rear_up(), 0.6),
    "snatch": (lambda: snatch(), 0.65),
    "splat": (lambda: splat(), 0.9),
    "caught": (lambda: caught(), 0.8),
    "spill": (lambda: spill(), 0.7),
    "step": (lambda: step(), 0.5),
    "wind": (lambda: wind(), 0.5),
    "ding": (lambda: ding(), 0.5),
    "birds": (lambda: birds(), 0.5),
    "tune": (lambda: tune(), 0.6),
    "dirge": (lambda: dirge(), 0.6),
    "wheels": (lambda: wheels(), 0.45),
}

# Give names to remake only those: python tools/make_sounds.py call barks
for name in sys.argv[1:] or SOUNDS:
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    make, peak = SOUNDS[name]
    save(name, make(), peak)
