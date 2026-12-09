// One conversation: its text messages and a box to write.
import 'package:flutter/material.dart';

import '../model.dart';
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

  Future<void> _send() async {
    final t = text.text;
    if (t.trim().isEmpty) return;
    text.clear();
    try {
      await widget.model.send(widget.chat, t);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not sent: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final me = widget.model.account?.uri;
        final l = widget.model.look;
        final msgs = widget.chat.messages.where((m) => m.kind == 'text/plain').toList().reversed.toList();
        return Scaffold(
          appBar: AppBar(title: Text(widget.model.title(widget.chat))),
          body: Column(children: [
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: msgs.length,
                itemBuilder: (context, i) {
                  final m = msgs[i];
                  final mine = m.author == me || m.author.isEmpty;
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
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
                            child: Text(m.text, style: TextStyle(color: l.bright, fontSize: 14.5)),
                          ),
                          const SizedBox(height: 2),
                          Text(when(m.timestamp), style: TextStyle(color: l.quiet, fontSize: 11)),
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
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(children: [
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
