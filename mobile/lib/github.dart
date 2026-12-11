// Copper's GitHub App (crates/copper/github-app.json): the device flow and the backup
// repository's files, as Android's CopperRestoreActivity and iOS's GitHub.swift do it. The
// token stays in memory.
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const clientId = 'Iv23liiV6E1tE6ePUfr7';
const installUrl = 'https://github.com/apps/copper-messenger/installations/new';
const backupRepo = 'copper-backup';
const _agent = 'copper-flutter';

class GitHubFailure implements Exception {
  GitHubFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The backup's repository is not visible: the App sees only the repositories it was given.
class NoRepo implements Exception {
  NoRepo(this.login);
  final String login;
}

class DeviceCode {
  DeviceCode(this.device, this.user, this.uri, this.interval, this.expires);
  final String device;
  final String user;
  final Uri uri;
  final int interval;
  final DateTime expires;
}

class BackupEntry {
  BackupEntry(this.jami, this.label, this.file);
  final String jami;
  final String label;
  final String file;
}

Future<Map<String, dynamic>> _post(String url, Map<String, String> form) async {
  final r = await http.post(Uri.parse(url),
      headers: {'Accept': 'application/json', 'User-Agent': _agent}, body: form);
  final v = jsonDecode(r.body);
  return v is Map<String, dynamic> ? v : {};
}

String _explain(Map<String, dynamic> r) => switch (r['error'] as String? ?? '') {
      'device_flow_disabled' => "Copper's GitHub App has the device flow off (its settings: Enable Device Flow).",
      'access_denied' => 'You cancelled the sign-in on GitHub.',
      'expired_token' => 'The code expired. Ask for a new one.',
      final e => 'GitHub: $e ${r['error_description'] ?? ''}'.trim(),
    };

Future<DeviceCode> deviceCode() async {
  final r = await _post('https://github.com/login/device/code', {'client_id': clientId});
  if (r['error'] != null) throw GitHubFailure(_explain(r));
  final device = r['device_code'], user = r['user_code'], uri = r['verification_uri'];
  if (device is! String || user is! String || uri is! String) {
    throw GitHubFailure('GitHub answered without a code');
  }
  final interval = (r['interval'] as int? ?? 5).clamp(5, 60);
  final expires = DateTime.now().add(Duration(seconds: r['expires_in'] as int? ?? 900));
  return DeviceCode(device, user, Uri.parse(uri), interval, expires);
}

/// Waits until the code is typed on GitHub; the token.
Future<String> token(DeviceCode code) async {
  var every = code.interval;
  while (DateTime.now().isBefore(code.expires)) {
    await Future<void>.delayed(Duration(seconds: every));
    final Map<String, dynamic> r;
    try {
      r = await _post('https://github.com/login/oauth/access_token', {
        'client_id': clientId,
        'device_code': code.device,
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
      });
    } on SocketException {
      // The phone dropped the connection while you typed the code in the browser.
      continue;
    } on http.ClientException {
      continue;
    }
    final t = r['access_token'];
    if (t is String) return t;
    switch (r['error']) {
      case 'authorization_pending':
        continue;
      case 'slow_down':
        every = r['interval'] as int? ?? every + 5;
      default:
        throw GitHubFailure(_explain(r));
    }
  }
  throw GitHubFailure('The code expired. Ask for a new one.');
}

/// GET `api.github.com/<path>`; null on 404.
Future<List<int>?> api(String path, String token, {bool raw = false}) async {
  final r = await http.get(Uri.parse('https://api.github.com/$path'), headers: {
    'Authorization': 'Bearer $token',
    'Accept': raw ? 'application/vnd.github.raw' : 'application/vnd.github+json',
    'User-Agent': _agent,
  });
  return switch (r.statusCode) {
    >= 200 && < 300 => r.bodyBytes,
    404 => null,
    401 => throw GitHubFailure('GitHub signed you out. Sign in again.'),
    final c => throw GitHubFailure('GitHub answered $c'),
  };
}

/// Your login and the accounts in index.json of `<login>/copper-backup`.
Future<(String, List<BackupEntry>)> backups(String token) async {
  final user = await api('user', token);
  final login = user == null ? null : (jsonDecode(utf8.decode(user)) as Map)['login'];
  if (login is! String) throw GitHubFailure('GitHub did not say who you are');
  final index = await api('repos/$login/$backupRepo/contents/index.json', token, raw: true);
  if (index == null) throw NoRepo(login);
  final accounts = ((jsonDecode(utf8.decode(index)) as Map)['accounts'] as List? ?? [])
      .whereType<Map>()
      .where((a) => a['jami'] is String && a['file'] is String)
      .map((a) => BackupEntry(a['jami'], a['label'] as String? ?? '', a['file']))
      .toList();
  return (login, accounts);
}

/// One backup file of the repository.
Future<List<int>> backupFile(String login, String file, String token) async {
  final data = await api('repos/$login/$backupRepo/contents/$file', token, raw: true);
  if (data == null) throw GitHubFailure('$file is in the index but not in the repository');
  return data;
}
