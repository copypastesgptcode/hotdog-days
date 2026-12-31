"""Draws the city seen in the ending, in depth layers so things can walk between
the buildings. Run: python tools/make_city_art.py"""
import math
import os
import struct
import zlib

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W, H = 640, 360
F, HZ, CAM = 500.0, 88.0, 190.0           # lens, horizon, eye height. Same in scripts/city.gd
TURN = math.radians(33)                   # how far the street grid is turned
PU, PV, ROAD = 150.0, 104.0, 24.0         # block spacing and street width
CUTS = [950.0, 620.0, 440.0]              # where one layer ends and the next begins
rng = np.random.default_rng(12)
DITHER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


SKY = [rgb(c) for c in ["5d3038", "7c4038", "9c503a", "bd683a", "d98442", "eba354", "f6c070"]]
HAZE = rgb("b5693f")
INK = rgb("21151f")
WALLS = [[rgb(a), rgb(b), rgb(c)] for a, b, c in [
    ("5f4247", "46303a", "5a4149"), ("6b4a45", "4c3338", "634a4a"), ("574452", "3f303f", "564858"), ("70524a", "523a3c", "66504e")]]
LIT = [rgb("ffd27a"), rgb("f7b356"), rgb("ffe3a0")]


def proj(x, y, d):
    return 320 + F * x / d, HZ + F * (CAM - y) / d


def world(u, v):
    return u * math.cos(TURN) - v * math.sin(TURN), u * math.sin(TURN) + v * math.cos(TURN)


def grid(x, d):
    return x * math.cos(TURN) + d * math.sin(TURN), -x * math.sin(TURN) + d * math.cos(TURN)


def far(col, d, most=0.86):
    k = np.clip((d - 420) / 1300.0, 0, 1) ** 0.85 * most
    return col * (1 - k) + HAZE * k


class Layer:
    def __init__(self):
        self.c = np.zeros((H, W, 3))
        self.a = np.zeros((H, W), bool)

    def poly(self, pts, col):
        p = np.array(pts, float)
        x0, y0 = np.maximum(np.floor(p.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(p.max(0)).astype(int) + 1, [W, H])
        if x0 >= x1 or y0 >= y1:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1] + 0.5
        q = np.roll(p, -1, 0)
        side = [(b[0] - a[0]) * (yy - a[1]) - (b[1] - a[1]) * (xx - a[0]) for a, b in zip(p, q)]
        inside = np.all([s >= -1e-6 for s in side], 0) | np.all([s <= 1e-6 for s in side], 0)
        self.c[y0:y1, x0:x1][inside] = col
        self.a[y0:y1, x0:x1][inside] = True

    def line(self, a, b, col, w=1):
        n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]), 1)) + 1
        for x, y in zip(np.linspace(a[0], b[0], n), np.linspace(a[1], b[1], n)):
            self.box(x, y, w, 1 if w == 1 else w, col)

    def box(self, x, y, w, h, col):
        x0, y0 = max(int(math.floor(x)), 0), max(int(math.floor(y)), 0)
        x1, y1 = min(int(math.floor(x)) + int(w), W), min(int(math.floor(y)) + int(h), H)
        if x1 > x0 and y1 > y0:
            self.c[y0:y1, x0:x1] = col
            self.a[y0:y1, x0:x1] = True

    def blob(self, x, y, r, light, base, dark, squash=1.0):
        for yy in range(int(y - r * squash) - 1, int(y + r * squash) + 2):
            for xx in range(int(x - r) - 1, int(x + r) + 2):
                dx, dy = (xx + 0.5 - x) / r, (yy + 0.5 - y) / (r * squash)
                if dx * dx + dy * dy <= 1 and 0 <= xx < W and 0 <= yy < H:
                    k = dx * 0.5 - dy * 0.8       # sun low on the right
                    self.c[yy, xx] = light if k > 0.45 else (base if k > -0.3 else dark)
                    self.a[yy, xx] = True

    def save(self, name):
        px = np.zeros((H, W, 4), np.uint8)
        px[..., :3] = np.clip(self.c, 0, 255)
        px[..., 3] = self.a * 255
        raw = b"".join(b"\0" + row.tobytes() for row in px)
        chunk = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
        with open(os.path.join(ROOT, "art", name), "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


layers = [Layer() for _ in range(4)]
items = []      # (depth, how to draw it)


def layer_at(d):
    return layers[sum(d < c for c in CUTS)]


def in_water(x, d):
    return (d > 700) & (x > 235 - (d - 700) * 0.12 + 14 * np.sin(d * 0.012))


# --- Sky, skyline and ground ----------------------------------------------

def sky():
    L = layers[0]
    yy, xx = np.mgrid[0:H, 0:W]
    glow = np.maximum(0, 1 - np.hypot((xx - 462) / 1.7, yy - 80) / 130) * 2.0
    v = np.minimum(yy / 100.0 * 4.6 + glow, len(SKY) - 1.001)
    i = v.astype(int)
    up = (v - i) > DITHER[yy % 4, xx % 4]
    L.c[:] = np.array(SKY)[np.minimum(i + up, len(SKY) - 1)]
    L.a[:] = True
    for r, c in [(19, "f9cf86"), (16, "ffe6ae")]:
        disc = np.hypot(xx - 462, yy - 74) <= r
        L.c[disc & ((yy < 78) | (yy % 4 != 0))] = rgb(c)
    for _ in range(26):
        x, y = rng.integers(-40, 620), rng.integers(4, 66)
        tone = SKY[max(int(y / 22) - 0, 0)] * 0.9
        for k in range(rng.integers(2, 4)):
            L.box(x + rng.integers(-14, 24), y + k * 2, rng.integers(26, 110), 1 + k % 2, tone)
    for tone, lo, hi, n in [("c2733f", 5, 20, 100), ("a65f3f", 4, 15, 120)]:
        for _ in range(n):
            x = rng.integers(-5, W)
            tall = rng.integers(lo, hi) * (1.7 if 60 < x < 330 and rng.random() < 0.35 else 1)
            L.box(x, 92 - tall, rng.integers(4, 11), tall + 6, rgb(tone))
            if rng.random() < 0.15:
                L.box(x + 2, 92 - tall - 6, 1, 7, rgb(tone))


def ground():
    L = layers[0]
    yy, xx = np.mgrid[91:H, 0:W]
    d = F * CAM / (yy + 0.5 - HZ)
    x = (xx + 0.5 - 320) * d / F
    u, v = grid(x, d)
    mu, mv = np.mod(u + ROAD / 2, PU), np.mod(v + ROAD / 2, PV)
    road_u, road_v = mu < ROAD, mv < ROAD
    walk = (mu < ROAD + 5) | (mu > PU - 5) | (mv < ROAD + 5) | (mv > PV - 5)
    c = np.zeros(yy.shape + (3,))
    c[:] = rgb("3d2b33")
    c[walk] = rgb("6a4b48")
    c[road_u | road_v] = rgb("37272f")
    dash = (road_u & ~road_v & (np.abs(mu - ROAD / 2) < 0.8) & (np.mod(v, 14) < 7)) | (road_v & ~road_u & (np.abs(mv - ROAD / 2) < 0.8) & (np.mod(u, 14) < 7))
    c[dash & (d < 800)] = rgb("8a6a58")
    # Pools of lamplight at the corners
    pu, pv = np.minimum(np.abs(mu - ROAD), np.abs(mu)), np.minimum(np.abs(mv - ROAD), np.abs(mv))
    lamp = np.clip(1 - np.hypot(pu, pv) / 17, 0, 1)[..., None] * 0.6
    c = c * (1 - lamp) + rgb("e0924a") * lamp
    k = (np.clip((d - 420) / 1300.0, 0, 1) ** 0.85 * 0.86)[..., None]
    c = c * (1 - k) + HAZE * k
    wet = in_water(x, d)
    shine = np.clip(1 - np.abs(xx - 462 - 4 * np.sin(yy * 1.7)) / (10 + (yy - 91) * 0.35), 0, 1)
    ripple = (np.sin(xx * 0.35 + yy * 2.9) + np.sin(xx * 0.11 - yy * 5.1)) > 0.7
    w = rgb("c0713f") * (1 - ((yy - 91) / 80.0)[..., None].clip(0, 1)) + rgb("6b4146") * ((yy - 91) / 80.0)[..., None].clip(0, 1)
    w = np.where(ripple[..., None], w * 1.14, w)
    w = np.where((shine > DITHER[yy % 4, xx % 4])[..., None], rgb("fbcb7e"), w)
    c[wet] = w[wet]
    shore = wet & ~np.roll(wet, 1, 1)
    c[shore] = rgb("4a3038")
    L.c[91:H] = c


# --- Things that stand on it ---------------------------------------------

def block(u0, v0, u1, v1, h, pal, base=0.0, lit=0.27, plain=False):
    cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
    x, d = world(cu, cv)
    if d < 235:
        return
    sx = proj(x, 0, d)[0]
    if sx < -90 or sx > W + 90:
        return
    items.append((d, lambda: _block(u0, v0, u1, v1, h, pal, base, lit, plain, x, d)))


def _block(u0, v0, u1, v1, h, pal, base, lit, plain, cx, cd):
    L = layer_at(cd)
    s = F / cd
    ring = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    pts = [world(*p) for p in ring]
    for n in range(4):
        a, b = pts[n], pts[(n + 1) % 4]
        nx, nd = b[1] - a[1], -(b[0] - a[0])           # outward
        mx, md = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        if nx * -mx + nd * -md <= 0:
            continue
        col = far(pal[0] if nx > 0 else pal[1], cd)
        L.poly([proj(a[0], base, a[1]), proj(b[0], base, b[1]), proj(b[0], base + h, b[1]), proj(a[0], base + h, a[1])], col)
        if plain:
            continue
        span = math.hypot(b[0] - a[0], b[1] - a[1])
        cols, rows = max(int(span / 8.5), 1), max(int(h / 9.5), 1)
        for r in range(rows):
            for k in range(cols):
                on = rng.random() < (lit * (1.9 if r == 0 else 1.0))
                if s < 0.55 and not on and (k + r) % 2:
                    continue
                w = far(LIT[rng.integers(3)], cd, 0.5) if on else far(pal[1] * 0.62, cd)
                lo, hi = (k + 0.27) / cols, (k + 0.73) / cols
                y0, y1 = base + r * h / rows + 2.2, base + r * h / rows + 7.6
                at = lambda t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                p, q = at(lo), at(hi)
                if s < 0.62:
                    L.box(*proj(p[0], y1, p[1]), 1, 1 if s < 0.42 else 2, w)
                else:
                    L.poly([proj(p[0], y0, p[1]), proj(q[0], y0, q[1]), proj(q[0], y1, q[1]), proj(p[0], y1, p[1])], w)
    top = [proj(p[0], base + h, p[1]) for p in pts]
    L.poly(top, far(pal[2], cd))
    # Sun on the far edges of the roof, shadow on the near ones
    order = sorted(range(4), key=lambda n: -(pts[n][1] + pts[(n + 1) % 4][1]))
    for rank, n in enumerate(order):
        L.line(top[n], top[(n + 1) % 4], far(rgb("d98a52") if rank < 2 else pal[1] * 0.8, cd))
    if s > 0.5 and not plain and h < 60 and base == 0:
        for _ in range(rng.integers(1, 3)):       # vents and stairheads
            u, v = rng.uniform(u0 + 5, u1 - 11), rng.uniform(v0 + 5, v1 - 11)
            _block(u, v, u + 6, v + 6, 5, pal, h, 0, True, cx, cd)


def tree(u, v, r):
    x, d = world(u, v)
    def go():
        L, s = layer_at(d), F / d
        px, py = proj(x, 0, d)
        L.box(px, py - 4 * s, max(1, 2 * s), 4 * s, far(rgb("3a2930"), d))
        L.blob(px, py - (4 + r) * s, max(r * s, 1.2), far(rgb("85724a"), d), far(rgb("4f4a3c"), d), far(rgb("353630"), d))
    items.append((d, go))


def city():
    parks, church = {(3, 2)}, (5, 1)
    for i in range(-22, 44):
        for j in range(-26, 44):
            u, v = i * PU + ROAD / 2 + 5, j * PV + ROAD / 2 + 5
            uw, vw = PU - ROAD - 10, PV - ROAD - 10
            x, d = world(u + uw / 2, v + vw / 2)
            if d < 200 or d > 3300 or abs(x) > d * 0.8 + 120:
                continue
            if in_water(x + 40, d):
                continue
            if (i, j) in parks:
                park(u, v, uw, vw)
                continue
            if (i, j) == church:
                steeple(u, v, uw, vw)
                continue
            if abs(x + 520) < 130 and abs(d - 1010) < 110:
                continue        # the stadium
            downtown = max(0.0, 1 - math.hypot((x + 90) / 420, (d - 1350) / 420))
            n = 4 if rng.random() < 0.7 else 3
            for a in range(n):
                for b in range(2):
                    if rng.random() < 0.06:
                        tree(u + (a + .5) * uw / n, v + (b + .5) * vw / 2, 7)
                        continue
                    h = rng.choice([20, 24, 29, 29, 34, 39]) + rng.uniform(-1, 1)
                    if rng.random() < downtown * 1.1:
                        h = rng.uniform(70, 100 + 190 * downtown)
                    p = WALLS[rng.integers(4)]
                    g = rng.uniform(0.3, 1.6)
                    block(u + a * uw / n + g, v + b * vw / 2 + g, u + (a + 1) * uw / n - g, v + (b + 1) * vw / 2 - g, h, p)


def park(u, v, uw, vw):
    x, d = world(u + uw / 2, v + vw / 2)
    def lawn():
        L = layers[0]
        L.poly([proj(p[0], 0, p[1]) for p in [world(u, v), world(u + uw, v), world(u + uw, v + vw), world(u, v + vw)]], far(rgb("4d463a"), d))
        for a, b in [((u, v + vw / 2), (u + uw, v + vw / 2)), ((u + uw / 2, v), (u + uw / 2, v + vw))]:
            pa, pb = world(*a), world(*b)
            L.line(proj(pa[0], 0, pa[1]), proj(pb[0], 0, pb[1]), rgb("9a7258"), 2)
        px, py = proj(x, 0, d)
        L.blob(px, py, 9, rgb("f0c98a"), rgb("a88068"), rgb("a88068"), 0.45)
        L.box(px - 1, py - 8, 2, 8, rgb("e6c9a0"))
    items.append((9999, lawn))
    for _ in range(26):
        a, b = rng.uniform(4, uw - 4), rng.uniform(4, vw - 4)
        if math.hypot(a - uw / 2, (b - vw / 2) * 1.3) > 24:
            tree(u + a, v + b, rng.uniform(5, 8))


def steeple(u, v, uw, vw):
    pal = [rgb("80604f"), rgb("5a403e"), rgb("6b4f4b")]
    block(u + 30, v + 24, u + 84, v + 48, 24, pal, lit=0.5)
    block(u + 14, v + 26, u + 30, v + 44, 48, pal, lit=0.2)
    x, d = world(u + 22, v + 35)
    def spire():
        L = layer_at(d - 1)
        a = [proj(*(lambda w: (w[0], 48, w[1]))(world(*c))) for c in [(u + 14, v + 26), (u + 30, v + 26), (u + 30, v + 44), (u + 14, v + 44)]]
        tip = proj(x, 96, d)
        for n, tone in [(2, "4a333a"), (3, "4a333a"), (0, "3a2830"), (1, "6d4c48")]:
            L.poly([a[n], a[(n + 1) % 4], tip], rgb(tone))
        L.line(tip, (tip[0], tip[1] - 5), rgb("e0a060"))
    items.append((d - 14, spire))


def stadium():
    x, d = -520.0, 1010.0
    def go():
        L, (px, py) = layer_at(d), proj(x, 0, d)
        L.blob(px, py - 6, 58, far(rgb("8a6660"), d), far(rgb("5b4048"), d), far(rgb("4a343e"), d), 0.36)
        L.blob(px, py - 12, 54, far(rgb("d9a070"), d), far(rgb("94706a"), d), far(rgb("6f525a"), d), 0.33)
        # Something has grown out of it
        g = [far(rgb(c), d, 0.6) for c in ("a08a86", "655a66", "3f3542")]
        for lean, tall, wide in [(-30, 34, 7), (34, 30, 7), (-17, 58, 9), (20, 50, 8), (3, 84, 11)]:
            for t in np.linspace(0, 1, 60):       # leaning horns, thick at the root
                L.blob(px + lean * (0.55 + 0.45 * t) + 5 * math.sin(t * 5 + lean), py - 8 - tall * t, wide * (1 - t) ** 0.8 + 0.8, *g)
        for bx, by, r in [(-22, -13, 12), (22, -12, 11), (0, -16, 17), (-9, -26, 9), (10, -25, 8)]:
            L.blob(px + bx, py + by, r, *g, 0.8)
        for k in range(11):
            a = math.pi * (k + 0.3) / 11
            p = (px + 12 * math.cos(a), py - 14)
            for t in np.linspace(0, 1, 40):
                L.box(p[0] + 62 * math.cos(a) * t, p[1] - 9 * math.sin(math.pi * t) + (26 * math.sin(a) - 4) * t, 2 if t < 0.6 else 1, 2 if t < 0.5 else 1, g[1] if t < 0.7 else g[2])
        for bx, by in [(-20, -14), (-7, -21), (6, -14), (19, -12), (-1, -31)]:
            L.blob(px + bx, py + by, 2.2, INK, INK, INK, 1.4)
    items.append((d, go))


def viaduct():
    v = 5 * PV
    deck = 25.0
    for k in range(-30, 90):
        u = k * 20.0
        (xa, da), (xb, db) = world(u, v - 4), world(u + 20, v - 4)
        (xc, dc), (xe, de) = world(u + 20, v + 4), world(u, v + 4)
        if min(da, db, dc, de) < 240 or da > 1500 or in_water(xa, da):
            continue
        def go(xa=xa, da=da, xb=xb, db=db, xc=xc, dc=dc, xe=xe, de=de, k=k):
            L = layer_at(da)
            if k % 2 == 0:
                L.line(proj(xa, 0, da), proj(xa, deck, da), far(rgb("33232c"), da), max(1, int(3 * F / da)))
            L.poly([proj(xa, deck, da), proj(xb, deck, db), proj(xc, deck, dc), proj(xe, deck, de)], far(rgb("5a4146"), da))
            L.poly([proj(xa, deck - 4, da), proj(xb, deck - 4, db), proj(xb, deck, db), proj(xa, deck, da)], far(rgb("33232c"), da))
            L.line(proj(xe, deck, de), proj(xc, deck, dc), far(rgb("c97f4e"), da))
        items.append((da, go))


def harbour():
    def ship(px, py, n, d):
        def go():
            L = layers[0]
            c = far(rgb("33222b"), d, 0.5)
            L.poly([(px, py), (px + n, py), (px + n - 5, py + n * 0.09 + 2), (px + 5, py + n * 0.09 + 2)], c)
            L.line((px, py), (px + n, py), rgb("e09a5c"))
            L.box(px + n * 0.74, py - n * 0.11, n * 0.13, n * 0.11, far(rgb("7a5a56"), d))
            for k in range(int(n / 8)):
                L.box(px + 6 + k * 6, py - 3 - k % 2 * 2, 5, 3 + k % 2 * 2, far(WALLS[k % 4][0], d))
        items.append((d, go))
    ship(486, 118, 46, 1500)
    ship(560, 106, 30, 1900)
    ship(538, 141, 78, 1050)
    def cranes():
        L = layers[0]
        for px, py, s in [(404, 158, 0.9), (416, 172, 1.1), (424, 189, 1.4), (580, 209, 1.7), (618, 206, 1.7)]:
            c = far(rgb("2f2029"), 900, 0.6)
            for dx in (0, 8):
                L.line((px + dx * s, py), (px + dx * s, py - 20 * s), c)
            L.line((px - 12 * s, py - 20 * s), (px + 16 * s, py - 20 * s), c)
            L.line((px + 4 * s, py - 29 * s), (px - 12 * s, py - 20 * s), c)
            L.line((px + 4 * s, py - 29 * s), (px + 16 * s, py - 20 * s), c)
    items.append((960, cranes))


sky()
ground()
city()
stadium()
viaduct()
harbour()
for _, go in sorted(items, key=lambda it: -it[0]):
    go()
for n, layer in enumerate(layers):
    layer.save("city_%d.png" % n)
print("city drawn,", len(items), "things in it")
