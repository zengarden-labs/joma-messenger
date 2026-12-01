#!/usr/bin/env python3
"""Make Joma's icons from the v3 logo (assets/joma-logo-v3.png, drawn in Joma's Draw).

The logo is a pixel drawing, 8 by 9 cells: a blocky mark (a stem, a frame round the dot,
a base) and the dot inside the frame. Its cells are written here as rectangles and drawn
in Joma's colours on a black tile: the mark pale blue-grey, the dot lavender.

Writes assets/icon/joma.svg and joma-<size>.png, and the Android drawables that show the
logo (android/overlay/joma/res/drawable*/). The tray draws the same cells (tray.rs: CELLS).

Needs `rsvg-convert`. Run: python3 -I scripts/icon.py
"""

import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "assets" / "icon"
DRAWABLE = REPO / "android" / "overlay" / "joma" / "res"
MARK = "#c8d5e5"
DOT = "#b193f7"
TILE = "#000000"
SIZES = [32, 48, 64, 128, 256, 512]

# In cells of the logo (x0, y0, x1, y1), x right, y down; the mark is 6 by 7 cells.
W, H = 6, 7
MARK_CELLS = [(5, 0, 6, 7), (2, 2, 5, 3), (2, 3, 3, 6), (0, 6, 5, 7)]
DOT_CELL = (3, 3, 5, 6)
# The mark's outline with the dot's cells filled (the dot is drawn over it): one shape,
# so no seams between its rectangles.
OUTLINE = [(5, 0), (6, 0), (6, 7), (0, 7), (0, 6), (2, 6), (2, 2), (5, 2)]


def shapes(size):
    """The mark and the dot as rectangles in pixels of a `size` tile: the logo about 62% of
    the tile's height, centred."""
    cell = size * 0.62 / H
    ox = (size - W * cell) / 2
    oy = (size - H * cell) / 2

    def px(r):
        x0, y0, x1, y1 = r
        return (ox + x0 * cell, oy + y0 * cell, (x1 - x0) * cell, (y1 - y0) * cell)

    return [(ox + x * cell, oy + y * cell) for x, y in OUTLINE], px(DOT_CELL)


def svg(size):
    mark, dot = shapes(size)
    rect = lambda r, c: f'<rect x="{r[0]:.2f}" y="{r[1]:.2f}" width="{r[2]:.2f}" height="{r[3]:.2f}" fill="{c}"/>'
    m = size / 32  # tile margin
    poly = f'<polygon points="{" ".join(f"{x:.2f},{y:.2f}" for x, y in mark)}" fill="{MARK}"/>'
    body = f"{poly}\n  {rect(dot, DOT)}"
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" width="{size}" height="{size}">
  <!-- Joma: the blocky mark with its lavender dot, on black. Made by scripts/icon.py. -->
  <rect x="{m:.2f}" y="{m:.2f}" width="{size - 2 * m:.2f}" height="{size - 2 * m:.2f}" rx="{size * 0.2:.2f}" fill="{TILE}"/>
  {body}
</svg>
"""


def path(rects):
    return "".join(f"M{x:.2f},{y:.2f}h{w:.2f}v{h:.2f}h{-w:.2f}z" for x, y, w, h in rects)


def outline(points):
    return "M" + "L".join(f"{x:.2f},{y:.2f}" for x, y in points) + "Z"


def paths(indent):
    """The mark and the dot as Android vector paths on the 512 grid."""
    mark, dot = shapes(512)
    sp = " " * indent
    return (
        f'{sp}<path android:fillColor="{MARK.upper()}"\n{sp}    android:pathData="{outline(mark)}" />\n'
        f'{sp}<path android:fillColor="{DOT.upper()}"\n{sp}    android:pathData="{path([dot])}" />\n'
    )


def android():
    mark, _ = shapes(512)
    # The logo alone, cropped to its shapes in a 320 viewport.
    x0, x1 = min(p[0] for p in mark), max(p[0] for p in mark)
    y0, y1 = min(p[1] for p in mark), max(p[1] for p in mark)
    tx, ty = 160 - (x0 + x1) / 2, 160 - (y0 + y1) / 2
    logo = f"""<?xml version="1.0" encoding="utf-8"?>
<!-- joma: the logo (assets/joma-logo-v3.png), cropped to its shapes. Made by scripts/icon.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="100dp" android:height="100dp"
    android:viewportWidth="320" android:viewportHeight="320">
    <group android:translateX="{tx:.2f}" android:translateY="{ty:.2f}">
{paths(8)}    </group>
</vector>
"""
    for f in ["drawable/jami_full_logo.xml", "drawable/ic_jami_full_logo.xml", "drawable-night/jami_full_logo.xml"]:
        (DRAWABLE / f).write_text(logo)
    (DRAWABLE / "drawable/ic_launcher_foreground.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<!-- joma: the blocky mark with its lavender dot (assets/icon/joma.svg), the 512 grid mapped
     onto the 72 dp an adaptive icon shows of its 108. Made by scripts/icon.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <group android:translateX="18" android:translateY="18"
        android:scaleX="0.140625" android:scaleY="0.140625">
{paths(8)}    </group>
</vector>
""")
    (DRAWABLE / "drawable/ic_jami.xml").write_text(f"""<?xml version="1.0" encoding="utf-8"?>
<!-- joma: Jami's logo slot shows joma's icon (assets/icon/joma.svg as it is). Made by scripts/icon.py. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="116dp" android:height="116dp"
    android:viewportWidth="512" android:viewportHeight="512">
    <path android:fillColor="#FF000000"
        android:pathData="M118.4,16h275.2a102.4,102.4 0 0 1 102.4,102.4v275.2a102.4,102.4 0 0 1 -102.4,102.4h-275.2a102.4,102.4 0 0 1 -102.4,-102.4v-275.2a102.4,102.4 0 0 1 102.4,-102.4z" />
{paths(4)}</vector>
""")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "joma.svg").write_text(svg(512))
    for size in SIZES:
        out = OUT / f"joma-{size}.png"
        subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(out)], input=svg(size).encode(), check=True)
    android()


if __name__ == "__main__":
    main()
