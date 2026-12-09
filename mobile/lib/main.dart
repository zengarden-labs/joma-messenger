// Joma on the phones (D-29): Flutter screens on Joma's Rust crates.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'model.dart';
import 'screens/chats.dart';
import 'screens/restore.dart';
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // iOS: the Rust library is linked into the app (plugins/joma_native); Android: a .so.
  await RustLib.init(
      externalLibrary: Platform.isIOS ? ExternalLibrary.process(iKnowHowToUseIt: true) : null);
  final model = JomaModel();
  runApp(JomaApp(model: model));
  await model.start();
}

class JomaApp extends StatelessWidget {
  const JomaApp({super.key, required this.model});
  final JomaModel model;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Joma',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF7AA2F7), brightness: Brightness.dark),
      home: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          if (model.error != null) {
            return Scaffold(body: Center(child: Text('Joma could not start: ${model.error}')));
          }
          if (!model.started) return const Scaffold(body: Center(child: CircularProgressIndicator()));
          if (model.account == null) return RestoreScreen(model: model);
          return ChatsScreen(model: model);
        },
      ),
    );
  }
}
