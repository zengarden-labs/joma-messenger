// The app's state, fed by libjami's signals (the desktop's model.rs rules, the few the
// first screens need): accounts, conversations with their last message, peers' names.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'src/rust/api/joma.dart' as joma;
import 'theme/palette.dart';

class Chat {
  Chat(this.id, this.title, this.peers);
  final String id;
  String title;
  List<String> peers;
  final List<joma.Message> messages = [];
  bool loaded = false;

  joma.Message? get last {
    for (final m in messages.reversed) {
      if (m.kind == 'text/plain') return m;
    }
    return null;
  }
}

class JomaModel extends ChangeNotifier {
  List<joma.Account> accounts = [];
  final Map<String, Chat> chats = {};
  final Map<String, String> names = {};
  String? error;
  bool started = false;
  StreamSubscription<joma.JomaEvent>? _events;
  final _asked = <String>{};

  joma.Account? get account => accounts.isEmpty ? null : accounts.first;

  /// The theme: "desktop" (the one your desktop Joma sends, the default) or a theme's name.
  String themeChoice = 'desktop';
  String desktopTheme = '';

  /// Square or rounded corners, as your desktop's option says ("square", "rounded").
  String corners = 'square';
  File? _settings;

  Look get look {
    final wanted = themeChoice == 'desktop' ? desktopTheme : themeChoice;
    return Look(Palette.named(wanted) ?? Palette.standard, rounded: corners == 'rounded');
  }

  /// The account message your desktop Joma sends its devices (crates/joma: THEME_MIME).
  static const themeMime = 'application/x-joma-theme+json';

  Future<void> _loadSettings(Directory support) async {
    _settings = File('${support.path}/joma-settings.json');
    try {
      final v = jsonDecode(await _settings!.readAsString()) as Map<String, dynamic>;
      themeChoice = v['theme'] as String? ?? themeChoice;
      desktopTheme = v['desktopTheme'] as String? ?? desktopTheme;
      corners = v['corners'] as String? ?? corners;
    } catch (_) {}
  }

  void _saveSettings() {
    _settings?.writeAsString(jsonEncode({'theme': themeChoice, 'desktopTheme': desktopTheme, 'corners': corners}));
  }

  void setTheme(String choice) {
    themeChoice = choice;
    _saveSettings();
    notifyListeners();
  }

  void setCorners(String c) {
    corners = c;
    _saveSettings();
    notifyListeners();
  }

  /// Start libjami in the app's folders: Application Support/jami (config in it) and
  /// the cache's jami, as on iOS.
  Future<void> start() async {
    final support = await getApplicationSupportDirectory();
    final cache = await getApplicationCacheDirectory();
    await _loadSettings(support);
    notifyListeners();
    final paths = joma.AppPaths(
      files: '${support.path}/jami',
      config: '${support.path}/jami/config',
      cache: '${cache.path}/jami',
      device: Platform.localHostname == 'localhost' ? 'Joma phone' : Platform.localHostname,
    );
    _events = joma.events().listen(_on);
    try {
      await joma.start(paths: paths);
    } catch (e) {
      error = '$e';
      notifyListeners();
      return;
    }
    started = true;
    await refresh();
  }

  Future<String> scratch() async => '${(await getApplicationCacheDirectory()).path}/restore';

  Future<void> refresh() async {
    accounts = await joma.accounts();
    final a = account;
    if (a != null) {
      for (final n in await joma.names(account: a.id)) {
        names[n.uri] = n.name;
      }
      for (final c in await joma.conversations(account: a.id)) {
        final chat = chats[c.id] ??= Chat(c.id, c.title, c.peers);
        chat
          ..title = c.title
          ..peers = c.peers;
        if (!chat.loaded) {
          chat.loaded = true;
          await joma.load(account: a.id, conversation: c.id, n: 30);
        }
        for (final p in c.peers) {
          _askName(a.id, p);
        }
      }
    }
    notifyListeners();
  }

  void _askName(String account, String uri) {
    if (_asked.add(uri)) joma.lookup(account: account, uri: uri);
  }

  /// A conversation's name: its title, else its peers' usernames (or short ids).
  String title(Chat c) {
    if (c.title.isNotEmpty) return c.title;
    if (c.peers.isEmpty) return 'Just you';
    return c.peers.map(name).join(', ');
  }

  String name(String uri) {
    if (uri == account?.uri) return account!.registeredName.isNotEmpty ? account!.registeredName : 'You';
    return names[uri] ?? (uri.length > 8 ? '${uri.substring(0, 8)}…' : uri);
  }

  /// Chats with the newest message first.
  List<Chat> get sorted {
    final l = chats.values.toList();
    int t(Chat c) => c.last?.timestamp ?? 0;
    l.sort((a, b) => t(b).compareTo(t(a)));
    return l;
  }

  void _on(joma.JomaEvent e) {
    switch (e) {
      case joma.JomaEvent_AccountsChanged():
        refresh();
        return;
      case joma.JomaEvent_ConversationReady(:final conversation):
        // Its history arrived (a restored account clones it from the other devices).
        chats[conversation]?.loaded = false;
        refresh();
        return;
      case joma.JomaEvent_ConversationRemoved(:final conversation):
        chats.remove(conversation);
        refresh();
        return;
      case joma.JomaEvent_Registration(:final state):
        // Lookups asked before the account was on the network got no answer.
        if (state == 'REGISTERED') _asked.clear();
        refresh();
        return;
      case joma.JomaEvent_ConversationRequest():
        return;
      case joma.JomaEvent_Loaded(:final conversation, :final messages):
        final c = chats[conversation];
        if (c == null) return;
        final known = c.messages.map((m) => m.id).toSet();
        // libjami gives the newest first.
        c.messages.insertAll(0, messages.reversed.where((m) => !known.contains(m.id)));
      case joma.JomaEvent_Message(:final conversation, :final message):
        final c = chats[conversation];
        if (c == null) {
          refresh();
          return;
        }
        if (!c.messages.any((m) => m.id == message.id)) c.messages.add(message);
      case joma.JomaEvent_NameFound(:final address, :final name):
        // A vCard's name wins over a username.
        names.putIfAbsent(address, () => name);
      case joma.JomaEvent_Profile(:final uri, :final name):
        names[uri] = name;
      case joma.JomaEvent_AccountMessage(:final from, :final payloads):
        final json = payloads[themeMime];
        if (from != account?.uri || json == null) return;
        try {
          final v = jsonDecode(json) as Map<String, dynamic>;
          final name = v['name'];
          if (name is String && Palette.named(name) != null) desktopTheme = name;
          final c = v['corners'];
          if (c is String && c.isNotEmpty) corners = c;
          _saveSettings();
        } catch (_) {
          return;
        }
    }
    notifyListeners();
  }

  Future<void> send(Chat c, String text) async {
    final a = account;
    if (a == null) return;
    await joma.send(account: a.id, conversation: c.id, text: text);
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }
}
