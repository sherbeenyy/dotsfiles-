#!/usr/bin/env python3
"""Draws wallpaper.png: a striped sun setting over a neon grid. Run it again after changing anything here."""
from pathlib import Path
import math
import random
import cairo

W, H, HORIZON = 1920, 1080, 660
rnd = random.Random(1986)
s = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
c = cairo.Context(s)

def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

def gradient(y0, y1, stops):
    g = cairo.LinearGradient(0, y0, 0, y1)
    for at, color in stops:
        g.add_color_stop_rgb(at, *rgb(color))
    return g

def neon(color, width, strength=1.0):
    """Stroke the current path as a glowing tube."""
    for w, a in ((9, 0.06), (5, 0.12), (2.6, 0.25)):
        c.set_source_rgba(*rgb(color), a * strength)
        c.set_line_width(width * w)
        c.stroke_preserve()
    c.set_source_rgba(*rgb(color), 0.95 * strength)
    c.set_line_width(width)
    c.stroke()

# Sky and stars
c.set_source(gradient(0, HORIZON, [(0, "090318"), (0.45, "1d0b40"), (0.78, "4a1568"), (1, "a32a7f")]))
c.rectangle(0, 0, W, HORIZON)
c.fill()
for _ in range(260):
    x, y = rnd.uniform(0, W), rnd.uniform(0, HORIZON * 0.75)
    c.set_source_rgba(1, 0.92, 1, rnd.uniform(0.15, 0.9) * (1 - y / HORIZON))
    c.arc(x, y, rnd.choice((0.7, 0.9, 1.2, 1.7)), 0, math.tau)
    c.fill()

# Sun: a halo, then the disc cut by stripes that get thicker toward the bottom
X, Y, R = W / 2, 440, 265
halo = cairo.RadialGradient(X, Y, R * 0.8, X, Y, R * 2.3)
halo.add_color_stop_rgba(0, *rgb("ff2e97"), 0.45)
halo.add_color_stop_rgba(1, *rgb("ff2e97"), 0)
c.set_source(halo)
c.rectangle(0, 0, W, HORIZON)
c.fill()
c.save()
top, gap = Y - 20, 5
c.rectangle(0, 0, W, top)
while top < Y + R:
    c.rectangle(0, top + gap, W, 34)
    top += 34 + gap
    gap += 3.2
c.clip()
c.arc(X, Y, R, 0, math.tau)
c.set_source(gradient(Y - R, Y + R, [(0, "ffe14d"), (0.4, "ff8a3c"), (0.75, "ff2e97"), (1, "c0209a")]))
c.fill()
c.restore()

# Mountains on both sides, leaving the sun free
def ridge(x0, x1, peak):
    points, x = [(x0, HORIZON)], x0
    n = 11
    for i in range(1, n):
        x = x0 + (x1 - x0) * i / n
        lift = math.sin(math.pi * i / n) ** 0.8
        points.append((x, HORIZON - peak * lift * rnd.uniform(0.55, 1.0)))
    return points + [(x1, HORIZON)]

for x0, x1, peak in ((-160, 700, 190), (1220, 2080, 190)):
    p = ridge(x0, x1, peak)
    c.move_to(*p[0])
    for q in p[1:]:
        c.line_to(*q)
    c.close_path()
    c.set_source(gradient(HORIZON - peak, HORIZON, [(0, "1a0a3a"), (1, "0d0524")]))
    c.fill()
    for a, b in zip(p, p[1:]):                 # facets down to the ground
        c.move_to(*a)
        c.line_to((a[0] + b[0]) / 2, HORIZON)
        c.line_to(*b)
    c.set_source_rgba(*rgb("2de2e6"), 0.22)
    c.set_line_width(1)
    c.stroke()
    c.move_to(*p[0])
    for q in p[1:]:
        c.line_to(*q)
    neon("2de2e6", 1.5, 0.75)

# Ground: a grid running to the horizon
c.set_source(gradient(HORIZON, H, [(0, "3a0f5c"), (0.25, "1a0838"), (1, "0a0319")]))
c.rectangle(0, HORIZON, W, H - HORIZON)
c.fill()
c.save()
c.rectangle(0, HORIZON, W, H - HORIZON)
c.clip()
for i in range(-34, 35):
    c.move_to(X + i * 26, HORIZON)
    c.line_to(X + i * 215, H + 60)
    neon("ff2e97", 1.3, 0.6)
for i in range(1, 17):
    y = HORIZON + (H - HORIZON) * (i / 15) ** 2.3
    c.move_to(0, y)
    c.line_to(W, y)
    neon("ff2e97", 1.3, 0.35 + 0.35 * i / 16)
c.restore()
c.move_to(0, HORIZON)
c.line_to(W, HORIZON)
neon("ff8ad0", 2)
s.write_to_png(str(Path(__file__).resolve().parent / "wallpaper.png"))
