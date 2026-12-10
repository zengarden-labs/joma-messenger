// Joma on the phones (D-29): Flutter screens on Joma's Rust crates.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'model.dart';
import 'screens/chats.dart';
import 'screens/restore.dart';
import 'src/rust/frb_generated.dart';
import 'theme/look.dart';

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
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) => MaterialApp(
        title: 'Joma',
        debugShowCheckedModeBanner: false,
        theme: themeOf(model.look),
        // Its own listener: the Navigator keeps the first page it built, so the app's
        // rebuild alone does not reach it (names that arrive later, requests).
        home: ListenableBuilder(listenable: model, builder: (context, _) => _home()),
      ),
    );
  }

  Widget _home() {
    if (model.error != null) {
      return Scaffold(body: Center(child: Text('Joma could not start: ${model.error}')));
    }
    if (!model.started) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (model.account == null) return RestoreScreen(model: model);
    return ChatsScreen(model: model);
  }
}
