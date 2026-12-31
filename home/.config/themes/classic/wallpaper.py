#!/usr/bin/env python3
"""Draws wallpaper.png: quiet hills under a small moon. Run it again after changing anything here."""
from pathlib import Path
import math
import random
import cairo

W, H = 1920, 1080
s = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
c = cairo.Context(s)

def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

sky = cairo.LinearGradient(0, 0, 0, H * 0.8)
sky.add_color_stop_rgb(0, *rgb("000000"))
sky.add_color_stop_rgb(1, *rgb("12211f"))
c.set_source(sky)
c.paint()

c.set_source_rgb(*rgb("7cc9bf"))
c.arc(1400, 330, 58, 0, math.tau)
c.fill()

# Four hills, darker as they come closer
for base, height, length, shift, color in (
    (700, 46, 760, 0.4, "0f1a19"),
    (780, 58, 980, 2.1, "0b1413"),
    (870, 52, 1240, 4.0, "080d0d"),
    (965, 44, 1500, 5.4, "050505"),
):
    c.move_to(0, H)
    for x in range(0, W + 8, 8):
        y = base - height * math.sin(x / length * math.tau + shift) - height * 0.35 * math.sin(x / length * 2.3 * math.tau + shift * 2)
        c.line_to(x, y)
    c.line_to(W, H)
    c.close_path()
    c.set_source_rgb(*rgb(color))
    c.fill()

# Fine grain, which also hides steps in the sky's gradient
rnd = random.Random(7)
grain = cairo.ImageSurface(cairo.FORMAT_A8, 256, 256)
data, stride = grain.get_data(), grain.get_stride()
for y in range(256):
    for x in range(256):
        data[y * stride + x] = rnd.randrange(0, 11)
grain.mark_dirty()
noise = cairo.SurfacePattern(grain)
noise.set_extend(cairo.EXTEND_REPEAT)
c.set_source_rgb(1, 1, 1)
c.mask(noise)
s.write_to_png(str(Path(__file__).resolve().parent / "wallpaper.png"))
