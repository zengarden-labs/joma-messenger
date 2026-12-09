#!/usr/bin/env python3
"""Omarchy's themes for the Flutter app: android/themes/*.toml (the files Android and iOS
use) become mobile/lib/theme/palettes.g.dart, each theme's colours by role. Run it again
when a theme is added there.

Usage: mobile/tools/themes.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROLES = ["background", "dark_background", "darker_background", "lighter_background",
         "foreground", "bright_foreground", "dark_foreground", "accent", "red"]


def dart_name(role: str) -> str:
    head, *rest = role.split("_")
    return head + "".join(w.capitalize() for w in rest)


def main() -> None:
    rows = []
    for f in sorted((ROOT / "android/themes").glob("*.toml")):
        values = dict(re.findall(r'^\s*(\w+)\s*=\s*"([^"]*)"', f.read_text(), re.M))
        missing = [r for r in ROLES if not values.get(r, "").startswith("#")]
        assert not missing, (f.name, missing)
        dark = values.get("mode", "dark") != "light"
        colours = ", ".join(f"{dart_name(r)}: 0xff{values[r][1:7].lower()}" for r in ROLES)
        rows.append(f"  Palette(name: '{f.stem}', dark: {str(dark).lower()}, {colours}),")
    out = ROOT / "mobile/lib/theme/palettes.g.dart"
    out.write_text(
        "// Made by mobile/tools/themes.py from android/themes/*.toml: do not edit.\n"
        "import 'palette.dart';\n\n"
        "const palettes = <Palette>[\n" + "\n".join(rows) + "\n];\n")
    print(f"{out.relative_to(ROOT)}: {len(rows)} themes")


if __name__ == "__main__":
    main()
