// One Omarchy theme's colours by role (palettes.g.dart, from android/themes) and the
// roles the screens use, as on iOS (ios/app/Sources/Copper/Theme.swift) and Android
// (android/tools/brand.py): flat fills, hairlines, the accent for state and the main
// action, your bubbles a little accent, theirs the panel's fill.
import 'dart:ui';

import 'palettes.g.dart';

class Palette {
  const Palette({
    required this.name,
    required this.dark,
    required this.background,
    required this.darkBackground,
    required this.darkerBackground,
    required this.lighterBackground,
    required this.foreground,
    required this.brightForeground,
    required this.darkForeground,
    required this.accent,
    required this.red,
  });

  final String name;
  final bool dark;
  final int background, darkBackground, darkerBackground, lighterBackground;
  final int foreground, brightForeground, darkForeground, accent, red;

  /// The desktop's fallback (crates/copper-theme: Palette::default).
  static const fallback = 'tokyo-night';

  static Palette? named(String name) {
    for (final p in palettes) {
      if (p.name == name) return p;
    }
    return null;
  }

  static Palette get standard => named(fallback)!;

  /// "tokyo-night" → "Tokyo Night".
  String get title => name.split('-').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
}

/// The colours in use.
class Look {
  const Look(this.p, {this.rounded = false});
  final Palette p;

  /// The desktop's "rounded corners" option; square otherwise (Omarchy's look).
  final bool rounded;

  Color get background => Color(p.background);

  /// Lists and their rows (the desktop's dark_background).
  Color get panel => Color(p.darkBackground);

  /// Bars (darker_background).
  Color get bar => Color(p.darkerBackground);
  Color get raised => Color(p.lighterBackground);
  Color get foreground => Color(p.foreground);
  Color get bright => Color(p.brightForeground);
  Color get quiet => Color(p.darkForeground);
  Color get accent => Color(p.accent);
  Color get red => Color(p.red);

  /// Where two areas of one fill meet.
  Color get hair => Color(_mix(p.background, p.foreground, 0.07));

  /// Your messages: the desktop's `sent`.
  Color get mine => Color(_mix(p.darkBackground, p.accent, 0.10));

  double get radius => rounded ? 8 : 0;

  static int _mix(int a, int b, double t) {
    int ch(int s) {
      final x = (a >> s) & 0xff, y = (b >> s) & 0xff;
      return ((x + (y - x) * t).round() & 0xff) << s;
    }

    return 0xff000000 | ch(16) | ch(8) | ch(0);
  }
}
