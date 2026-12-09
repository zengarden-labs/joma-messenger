// The chat list: conversations with their last text, newest first.
import 'package:flutter/material.dart';

import '../model.dart';
import 'conversation.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key, required this.model});
  final JomaModel model;

  @override
  Widget build(BuildContext context) {
    final chats = model.sorted;
    final me = model.account!;
    return Scaffold(
      appBar: AppBar(title: Text(me.registeredName.isNotEmpty ? me.registeredName : 'Chats')),
      body: chats.isEmpty
          ? const Center(child: Text('No conversations yet'))
          : ListView.builder(
              itemCount: chats.length,
              itemBuilder: (context, i) {
                final c = chats[i];
                final title = model.title(c);
                final last = c.last;
                return ListTile(
                  leading: CircleAvatar(child: Text(title.isEmpty ? '?' : title.characters.first.toUpperCase())),
                  title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: last == null ? null : Text(last.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: last == null ? null : Text(_when(last.timestamp)),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => ConversationScreen(model: model, chat: c))),
                );
              },
            ),
    );
  }
}

String _when(int seconds) {
  final t = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  if (t.year == now.year && t.month == now.month && t.day == now.day) return '${two(t.hour)}:${two(t.minute)}';
  return '${t.day}/${t.month}';
}
