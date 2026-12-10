// One conversation: its texts, photos and files, and a box to write or attach.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../model.dart';
import '../src/rust/api/joma.dart' as joma;
import '../theme/palette.dart';
import 'chats.dart' show when;

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key, required this.model, required this.chat});
  final JomaModel model;
  final Chat chat;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final text = TextEditingController();

  void _say(String s) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _send() async {
    final t = text.text;
    if (t.trim().isEmpty) return;
    text.clear();
    try {
      await widget.model.send(widget.chat, t);
    } catch (e) {
      _say('Not sent: $e');
    }
  }

  /// Photo library, camera or any file, then sent as it is.
  Future<void> _attach() async {
    final l = widget.model.look;
    final how = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: l.bar,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(l.radius))),
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (key, icon, label) in [
            ('photo', Icons.photo_outlined, 'Photo'),
            ('camera', Icons.photo_camera_outlined, 'Camera'),
            ('file', Icons.insert_drive_file_outlined, 'File'),
          ])
            ListTile(
              tileColor: l.bar,
              leading: Icon(icon, color: l.accent),
              title: Text(label),
              onTap: () => Navigator.pop(context, key),
            ),
        ]),
      ),
    );
    if (how == null) return;
    try {
      final picked = <(String, String)>[];
      if (how == 'file') {
        for (final f in await FilePicker.pickFiles()) {
          if (f.path != null) picked.add((f.path!, f.name));
        }
      } else {
        // A size set makes iOS's picker write a JPEG (else HEIC, which the desktop cannot
        // show); turned upright and compressed once, in Rust.
        final x = await ImagePicker().pickImage(
          source: how == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 4096,
          maxHeight: 4096,
        );
        if (x != null) picked.add((x.path, _photoName('photo.jpg')));
      }
      for (final (path, name) in picked) {
        await widget.model.sendFile(widget.chat, path, name, photo: how != 'file');
      }
    } catch (e) {
      _say('Not sent: $e');
    }
  }

  /// "IMG_20261210_101500.jpg" for a photo, as cameras name them.
  static String _photoName(String picked) {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final ext = picked.contains('.') ? picked.split('.').last.toLowerCase() : 'jpg';
    return 'IMG_${t.year}${two(t.month)}${two(t.day)}_${two(t.hour)}${two(t.minute)}${two(t.second)}.$ext';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final model = widget.model;
        final me = model.account?.uri;
        final l = model.look;
        final msgs = widget.chat.messages.where(shown).toList().reversed.toList();
        return Scaffold(
          appBar: AppBar(title: Text(model.title(widget.chat))),
          body: Column(children: [
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: msgs.length,
                itemBuilder: (context, i) {
                  final m = msgs[i];
                  final mine = m.author == me || m.author.isEmpty;
                  final f = m.file;
                  final photo = f != null && isImage(f.name);
                  if (f != null) model.showing(widget.chat, m);
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: photo ? const EdgeInsets.all(3) : const EdgeInsets.fromLTRB(10, 7, 10, 5),
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
                      decoration: BoxDecoration(
                        color: mine ? l.mine : l.panel,
                        border: Border.all(color: l.hair),
                        borderRadius: BorderRadius.circular(l.radius),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1,
                            child: f == null
                                ? Text(m.text, style: TextStyle(color: l.bright, fontSize: 14.5))
                                : photo
                                    ? _Photo(model: model, chat: widget.chat, message: m)
                                    : _File(model: model, chat: widget.chat, message: m),
                          ),
                          const SizedBox(height: 2),
                          Padding(
                            padding: photo ? const EdgeInsets.fromLTRB(0, 0, 6, 2) : EdgeInsets.zero,
                            child: Text(when(m.timestamp), style: TextStyle(color: l.quiet, fontSize: 11)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              decoration: BoxDecoration(color: l.bar, border: Border(top: BorderSide(color: l.hair))),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                  child: Row(children: [
                    IconButton(onPressed: _attach, icon: Icon(Icons.add, color: l.bright), tooltip: 'Attach'),
                    Expanded(
                      child: TextField(
                        controller: text,
                        key: const Key('composer'),
                        decoration: const InputDecoration(hintText: 'Message'),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    IconButton(onPressed: _send, icon: Icon(Icons.send, color: l.accent), tooltip: 'Send'),
                  ]),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// "1.2 MB".
String size(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var v = bytes / 1024;
  var u = 0;
  while (v >= 1024 && u < units.length - 1) {
    v /= 1024;
    u++;
  }
  return '${v.toStringAsFixed(v < 10 ? 1 : 0)} ${units[u]}';
}

/// Open a file in another app, or save it to Files (the system's share sheet).
Future<void> share(BuildContext context, String path) async {
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(ShareParams(
    files: [XFile(path)],
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  ));
}

/// A photo in the conversation: shown once here, tap for the whole of it.
class _Photo extends StatelessWidget {
  const _Photo({required this.model, required this.chat, required this.message});
  final JomaModel model;
  final Chat chat;
  final joma.Message message;

  @override
  Widget build(BuildContext context) {
    final l = model.look;
    final f = message.file!;
    final path = model.pathOf(f);
    final radius = BorderRadius.circular(l.rounded ? l.radius - 2 : 0);
    if (path == null) {
      final state = model.stateOf(f);
      return InkWell(
        onTap: () => model.download(chat, message),
        child: Container(
          width: 220,
          height: 160,
          decoration: BoxDecoration(color: l.raised, borderRadius: radius),
          alignment: Alignment.center,
          child: switch (state) {
            FileState.going => SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2, color: l.accent)),
            FileState.failed => Text('did not arrive · tap to retry', style: TextStyle(color: l.red, fontSize: 12)),
            _ => Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.download, color: l.accent),
                Text('${f.name} · ${size(f.size.toInt())}', style: TextStyle(color: l.quiet, fontSize: 12)),
              ]),
          },
        ),
      );
    }
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PhotoScreen(look: l, path: path, name: f.name))),
      child: ClipRRect(
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320, minWidth: 120),
          child: Image.file(File(path),
              cacheWidth: 900,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('file · ${f.name}', style: TextStyle(color: l.bright)),
                  )),
        ),
      ),
    );
  }
}

/// Any other file: its name and size; tap to fetch it, then to open or save it.
class _File extends StatelessWidget {
  const _File({required this.model, required this.chat, required this.message});
  final JomaModel model;
  final Chat chat;
  final joma.Message message;

  @override
  Widget build(BuildContext context) {
    final l = model.look;
    final f = message.file!;
    final path = model.pathOf(f);
    final state = model.stateOf(f);
    final Widget icon = switch (state) {
      FileState.going => SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: l.accent)),
      FileState.done => Icon(Icons.insert_drive_file_outlined, color: l.accent),
      FileState.failed => Icon(Icons.error_outline, color: l.red),
      FileState.remote => Icon(Icons.download, color: l.accent),
    };
    final note = switch (state) {
      FileState.going => 'downloading…',
      FileState.failed => 'did not arrive · tap to retry',
      FileState.remote => '${size(f.size.toInt())} · tap to download',
      FileState.done => size(f.size.toInt()),
    };
    return InkWell(
      onTap: () => path != null ? share(context, path) : model.download(chat, message),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        icon,
        const SizedBox(width: 10),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(f.name, style: TextStyle(color: l.bright, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
            Text(note, style: TextStyle(color: state == FileState.failed ? l.red : l.quiet, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}

/// A photo on its own: pinch to zoom, share to save or send it elsewhere.
class PhotoScreen extends StatelessWidget {
  const PhotoScreen({super.key, required this.look, required this.path, required this.name});
  final Look look;
  final String path;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        shape: const Border(),
        title: Text(name, style: const TextStyle(color: Colors.white, fontSize: 14)),
        actions: [
          Builder(
            builder: (context) => IconButton(
              tooltip: 'Share or save',
              icon: const Icon(Icons.ios_share),
              onPressed: () => share(context, path),
            ),
          ),
        ],
      ),
      body: InteractiveViewer(
        maxScale: 6,
        child: Center(child: Image.file(File(path))),
      ),
    );
  }
}
