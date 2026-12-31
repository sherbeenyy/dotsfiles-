#!/usr/bin/env python3
"""Draws wallpaper.png: a still lake at night, with pines, mist and a low moon. Run it again after changing anything here."""
from pathlib import Path
import math
import random
import cairo

W, H = 1920, 1080
SHORE = 730               # where the water starts
MOON = (1330, 330, 50)    # x, y, radius
rnd = random.Random(11)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def glow(c, x, y, radius, color, strength):
    g = cairo.RadialGradient(x, y, 0, x, y, radius)
    for i in range(9):
        t = i / 8
        g.add_color_stop_rgba(t, *rgb(color), strength * (1 - t) ** 2.4)
    c.set_source(g)
    c.paint()


def ridge(c, base, height, rough, color, seed):
    """A mountain line made by splitting a line again and again."""
    r = random.Random(seed)
    pts = [r.uniform(-0.3, 0.6) for _ in range(6)]
    amp = 0.5
    while len(pts) < 500:
        new = []
        for a, b in zip(pts, pts[1:]):
            new += [a, (a + b) / 2 + r.uniform(-amp, amp)]
        pts = new + [pts[-1]]
        amp *= rough
    c.move_to(0, SHORE)
    for i, p in enumerate(pts):
        c.line_to(W * i / (len(pts) - 1), min(SHORE, base - height * p))
    c.line_to(W, SHORE)
    c.close_path()
    c.set_source_rgb(*rgb(color))
    c.fill()


def mist(c, y, spread, color, strength):
    g = cairo.LinearGradient(0, y - spread, 0, y + spread)
    for i in range(11):
        t = i / 10
        g.add_color_stop_rgba(t, *rgb(color), strength * math.sin(t * math.pi) ** 2)
    c.set_source(g)
    c.rectangle(0, y - spread, W, spread * 2)
    c.fill()


def pine(c, x, foot, tall, r):
    half = tall * r.uniform(0.15, 0.2)
    steps = max(7, int(tall / 9))
    left, right = [], []
    for i in range(1, steps + 1):
        t = i / steps
        y = foot - tall * (1 - t * 0.94)
        w = half * t ** 0.85
        for side in (left, right):
            side.append((w * r.uniform(0.75, 1.1), y + tall * 0.018))
            side.append((w * 0.5, y))
    c.move_to(x, foot - tall)
    for w, y in right:
        c.line_to(x + w, y)
    c.line_to(x + tall * 0.012, foot + 3)
    c.line_to(x - tall * 0.012, foot + 3)
    for w, y in reversed(left):
        c.line_to(x - w, y)
    c.close_path()
    c.fill()


def forest(c, color, small, big, gap, seed):
    """Pines along the shore: tall at both sides of the screen, low in the middle."""
    r = random.Random(seed)
    c.set_source_rgb(*rgb(color))
    x = -20
    while x < W + 20:
        side = abs(x / W - 0.56) / 0.56
        tall = (small + (big - small) * min(1, side) ** 2.2) * r.uniform(0.65, 1.15)
        pine(c, x, SHORE, tall, r)
        x += gap * r.uniform(0.5, 1.4)
    c.rectangle(0, SHORE - 5, W, 6)
    c.fill()


# Everything above the water
land = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
c = cairo.Context(land)
sky = cairo.LinearGradient(0, 0, 0, SHORE)
sky.add_color_stop_rgb(0, *rgb("030606"))
sky.add_color_stop_rgb(0.55, *rgb("0a1716"))
sky.add_color_stop_rgb(1, *rgb("1b3a37"))
c.set_source(sky)
c.paint()

for _ in range(330):
    x, y = rnd.uniform(0, W), SHORE * 0.8 * rnd.random() ** 1.4
    if math.hypot(x - MOON[0], y - MOON[1]) < 130:
        continue
    bright = rnd.random() ** 3
    c.set_source_rgba(*rgb("d5ebe7"), (0.15 + 0.7 * bright) * (1 - y / SHORE))
    c.arc(x, y, 0.6 + 0.9 * bright, 0, math.tau)
    c.fill()

glow(c, MOON[0], MOON[1], 520, "45b8ac", 0.26)
glow(c, MOON[0], MOON[1], 170, "a5ddd5", 0.28)
c.set_source_rgb(*rgb("cfe9e4"))
c.arc(*MOON, 0, math.tau)
c.fill()

ridge(c, 560, 150, 0.52, "16302d", 4)
mist(c, 660, 110, "3b7a73", 0.30)
ridge(c, 650, 105, 0.50, "0f2321", 9)
mist(c, 710, 80, "3b7a73", 0.34)
forest(c, "0a1817", 26, 120, 15, 3)
mist(c, 722, 42, "3b7a73", 0.22)
forest(c, "040909", 14, 235, 25, 8)
land.flush()

# The water: the land upside down, moved sideways a little on each line as ripples
s = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
c = cairo.Context(s)
c.set_source_surface(land)
c.paint()
for y in range(SHORE, H):
    d = y - SHORE
    ripple = (0.6 + d * 0.022) * (math.sin(d * 0.55 + 2 * math.sin(d * 0.07)) + 0.5 * math.sin(d * 0.21 + 1))
    source = SHORE - 1 - d * 1.35
    c.save()
    c.rectangle(0, y, W, 1)
    c.clip()
    c.set_source_surface(land, ripple, y - int(source))
    c.get_source().set_extend(cairo.EXTEND_PAD)
    c.paint()
    c.restore()

shade = cairo.LinearGradient(0, SHORE, 0, H)
shade.add_color_stop_rgba(0, *rgb("061110"), 0.30)
shade.add_color_stop_rgba(1, *rgb("030606"), 0.72)
c.set_source(shade)
c.rectangle(0, SHORE, W, H - SHORE)
c.fill()

# Moonlight on the water, in short soft strokes
c.set_line_cap(cairo.LINE_CAP_ROUND)
for _ in range(210):
    d = rnd.uniform(6, H - SHORE)
    x = MOON[0] + rnd.gauss(0, 12 + d * 0.11)
    long = rnd.uniform(5, 16 + d * 0.11)
    c.set_source_rgba(*rgb("a5ddd5"), rnd.uniform(0.04, 0.2))
    c.set_line_width(rnd.uniform(0.8, 1.8))
    c.move_to(x - long, SHORE + d)
    c.line_to(x + long, SHORE + d)
    c.stroke()
mist(c, SHORE + 2, 26, "4a918a", 0.20)

# Fine grain, which also hides steps in the gradients
grain = cairo.ImageSurface(cairo.FORMAT_A8, 256, 256)
data, stride = grain.get_data(), grain.get_stride()
for y in range(256):
    for x in range(256):
        data[y * stride + x] = rnd.randrange(0, 9)
grain.mark_dirty()
noise = cairo.SurfacePattern(grain)
noise.set_extend(cairo.EXTEND_REPEAT)
c.set_source_rgb(1, 1, 1)
c.mask(noise)
s.write_to_png(str(Path(__file__).resolve().parent / "wallpaper.png"))
