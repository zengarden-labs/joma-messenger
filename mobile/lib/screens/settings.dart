// Settings › Look: the theme (your desktop's, or one of Omarchy's) and the corners.
import 'package:flutter/material.dart';

import '../model.dart';
import '../theme/palette.dart';
import '../theme/palettes.g.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.model});
  final CopperModel model;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final l = model.look;
        final desktop = Palette.named(model.desktopTheme);
        Widget head(String t) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(t.toUpperCase(), style: TextStyle(color: l.quiet, fontSize: 12, letterSpacing: 1)),
            );
        Widget row(String choice, String title, Palette p, {String? subtitle}) => ListTile(
              leading: Swatch(p, rounded: l.rounded),
              title: Text(title),
              subtitle: subtitle == null ? null : Text(subtitle),
              trailing: model.themeChoice == choice ? Icon(Icons.check, color: l.accent) : null,
              onTap: () => model.setTheme(choice),
            );
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(children: [
            head('Theme'),
            row('desktop', 'Same as my desktop', desktop ?? Palette.standard,
                subtitle: desktop == null ? 'not heard from your desktop yet' : desktop.title),
            const Divider(),
            for (final p in palettes) ...[row(p.name, p.title, p), const Divider()],
            head('Corners'),
            SwitchListTile(
              tileColor: l.panel,
              title: const Text('Rounded corners'),
              subtitle: const Text('Your desktop sets this too'),
              value: model.corners == 'rounded',
              onChanged: (v) => model.setCorners(v ? 'rounded' : 'square'),
            ),
          ]),
        );
      },
    );
  }
}

/// A theme in four squares: background, panel, text, accent.
class Swatch extends StatelessWidget {
  const Swatch(this.p, {super.key, this.rounded = false});
  final Palette p;
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    Widget cell(int c) => Container(width: 14, height: 28, color: Color(c));
    return ClipRRect(
      borderRadius: BorderRadius.circular(rounded ? 6 : 0),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        cell(p.background),
        cell(p.darkBackground),
        cell(p.foreground),
        cell(p.accent),
      ]),
    );
  }
}
