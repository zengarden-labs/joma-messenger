#!/usr/bin/env python3
"""Omarchy's themes for copper on iOS: android/themes/*.toml (the same files Android cooks
in) become ios/app/Sources/Copper/Themes.swift, a table of each theme's colours by role.
Run it again when a theme is added there.

Usage: ios/tools/themes.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROLES = ["background", "dark_background", "darker_background", "lighter_background",
         "foreground", "bright_foreground", "dark_foreground", "accent", "red"]


def swift_name(role: str) -> str:
    head, *rest = role.split("_")
    return head + "".join(w.capitalize() for w in rest)


def main() -> None:
    rows = []
    for f in sorted((ROOT / "android/themes").glob("*.toml")):
        text = f.read_text()
        values = dict(re.findall(r'^\s*(\w+)\s*=\s*"([^"]*)"', text, re.M))
        missing = [r for r in ROLES if not values.get(r, "").startswith("#")]
        assert not missing, (f.name, missing)
        dark = values.get("mode", "dark") != "light"
        colours = ", ".join(f"{swift_name(r)}: 0x{values[r][1:7]}" for r in ROLES)
        rows.append(f'        Palette(name: "{f.stem}", dark: {str(dark).lower()}, {colours}),')
    out = ROOT / "ios/app/Sources/Copper/Themes.swift"
    out.write_text(
        "// Made by ios/tools/themes.py from android/themes/*.toml: do not edit.\n\n"
        "extension Palette {\n"
        "    static let all: [Palette] = [\n" + "\n".join(rows) + "\n    ]\n}\n")
    print(f"{out.relative_to(ROOT)}: {len(rows)} themes")


if __name__ == "__main__":
    main()
