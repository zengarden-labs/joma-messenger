// The chat list: conversations with their last text, newest first, rows on the panel's
// fill with hairlines between them (the desktop's list).
import 'package:flutter/material.dart';

import '../model.dart';
import 'conversation.dart';
import 'settings.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key, required this.model});
  final JomaModel model;

  @override
  Widget build(BuildContext context) {
    final chats = model.sorted;
    final me = model.account!;
    final l = model.look;
    return Scaffold(
      backgroundColor: l.panel,
      appBar: AppBar(
        title: Text(me.registeredName.isNotEmpty ? me.registeredName : 'Chats'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(model: model))),
          ),
        ],
      ),
      body: chats.isEmpty
          ? Center(child: Text('No conversations yet', style: TextStyle(color: l.quiet)))
          : ListView.separated(
              itemCount: chats.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) {
                final c = chats[i];
                final title = model.title(c);
                final last = c.last;
                return ListTile(
                  leading: Initial(title, model: model),
                  title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: last == null ? null : Text(preview(last), maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: last == null ? null : Text(when(last.timestamp)),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => ConversationScreen(model: model, chat: c))),
                );
              },
            ),
    );
  }
}

/// A name's first letter in a square (round with rounded corners), the accent on raised.
class Initial extends StatelessWidget {
  const Initial(this.name, {super.key, required this.model, this.size = 40});
  final String name;
  final JomaModel model;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = model.look;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: l.raised,
        borderRadius: BorderRadius.circular(l.rounded ? size / 2 : 0),
      ),
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: TextStyle(color: l.accent, fontWeight: FontWeight.w500, fontSize: size * 0.45)),
    );
  }
}

/// The desktop's times: 24-hour today, the date before.
String when(int seconds) {
  final t = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  if (t.year == now.year && t.month == now.month && t.day == now.day) return '${two(t.hour)}:${two(t.minute)}';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${months[t.month - 1]}';
}
