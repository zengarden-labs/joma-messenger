#!/usr/bin/env python3
"""Make Joma's icons from the v3 logo (drawn in Joma's Draw, user 2026-12-01).

The drawing is 10 by 10 cells: white shapes on a dark ground, the dot inside. Cropped
(the top row and the right column off) to 9 by 9, then on a grid twice as fine and
shifted half a cell right, so an empty column stays on each side: an 18-unit square.
The white stays white, the rest is transparent, and the dot takes the status colour
(the icons here: lavender, online; the tray changes it).

Writes assets/joma-logo-v3.png, assets/icon/joma.svg and joma-<size>.png, and the
Android drawables that show the logo (android/overlay/joma/res/drawable*/). The tray draws
the same rectangles (tray.rs: MARK, DOT).

Needs `rsvg-convert`. Run: python3 -I scripts/icon.py
"""

import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "assets" / "icon"
DRAWABLE = REPO / "android" / "overlay" / "joma" / "res"
MARK = "#ffffff"
DOT = "#b193f7"
SIZES = [32, 48, 64, 128, 256, 512]
N = 18  # units across

# The white shapes, outlines in units (x right, y down): the top-left hook and the
# right-hand corner. A drawing cell (c, r) of the 9 by 9 crop is x 2c+1..2c+3, y 2r..2r+2.
SHAPES = [
    [(1, 0), (11, 0), (11, 4), (5, 4), (5, 12), (1, 12)],
    [(13, 0), (17, 0), (17, 18), (1, 18), (1, 14), (13, 14)],
]
DOT_RECT = (7, 6, 11, 12)  # x0, y0, x1, y1


def scaled(size):
    u = size / N
    shapes = [[(x * u, y * u) for x, y in sh] for sh in SHAPES]
    x0, y0, x1, y1 = DOT_RECT
    return shapes, (x0 * u, y0 * u, (x1 - x0) * u, (y1 - y0) * u)


def svg(size):
    shapes, d = scaled(size)
    polys = "\n  ".join(f'<polygon points="{" ".join(f"{x:.2f},{y:.2f}" for x, y in sh)}" fill="{MARK}"/>' for sh in shapes)
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" width="{size}" height="{size}">
  <!-- Joma: the logo drawn in Joma (white shapes, the dot in the status colour), on transparent. Made by scripts/icon.py. -->
  {polys}
  <rect x="{d[0]:.2f}" y="{d[1]:.2f}" width="{d[2]:.2f}" height="{d[3]:.2f}" fill="{DOT}"/>
</svg>
"""


def path(rects):
    return "".join(f"M{x:.2f},{y:.2f}h{w:.2f}v{h:.2f}h{-w:.2f}z" for x, y, w, h in rects)


def outline(points):
    return "M" + "L".join(f"{x:.2f},{y:.2f}" for x, y in points) + "Z"


def paths(indent, size=512):
    """The shapes and the dot as Android vector paths on a `size` grid."""
    shapes, d = scaled(size)
    sp = " " * indent
    out = "".join(f'{sp}<path android:fillColor="#FFFFFFFF"\n{sp}    android:pathData="{outline(sh)}" />\n' for sh in shapes)
    return out + f'{sp}<path android:fillColor="{DOT.upper()}"\n{sp}    android:pathData="{path([d])}" />\n'


def android():
    logo = f"""<?xml version="1.0" encoding="utf-8"?>
<!-- joma: the logo (scripts/icon.py), white shapes and the lavender dot. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="100dp" android:height="100dp"
    android:viewportWidth="512" android:viewportHeight="512">
{paths(4)}</vector>
"""
    for f in ["drawable/jami_full_logo.xml", "drawable/ic_jami_full_logo.xml", "drawable-night/jami_full_logo.xml"]:
        (DRAWABLE / f).write_text(logo)
    (DRAWABLE / "drawable/ic_launcher_foreground.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<!-- joma: the logo (assets/icon/joma.svg), the 512 grid mapped onto the 72 dp an adaptive
     icon shows of its 108. Made by scripts/icon.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <group android:translateX="18" android:translateY="18"
        android:scaleX="0.140625" android:scaleY="0.140625">
{paths(8)}    </group>
</vector>
""")
    (DRAWABLE / "drawable/ic_jami.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<!-- joma: Jami's logo slot shows joma's icon (assets/icon/joma.svg). Made by scripts/icon.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="116dp" android:height="116dp"
    android:viewportWidth="512" android:viewportHeight="512">
{paths(4)}</vector>
""")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "joma.svg").write_text(svg(512))
    for size in SIZES:
        out = OUT / f"joma-{size}.png"
        subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(out)], input=svg(size).encode(), check=True)
    android()
    subprocess.run(["rsvg-convert", "-w", "1024", "-h", "1024", "-o", str(REPO / "assets" / "joma-logo-v3.png")], input=svg(1024).encode(), check=True)


if __name__ == "__main__":
    main()
