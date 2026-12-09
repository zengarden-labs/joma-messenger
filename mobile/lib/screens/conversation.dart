// One conversation: its text messages and a box to write.
import 'package:flutter/material.dart';

import '../model.dart';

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
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final me = widget.model.account?.uri;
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
                      decoration: BoxDecoration(
                        color: mine ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(m.text),
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: text,
                      key: const Key('composer'),
                      decoration: const InputDecoration(hintText: 'Message'),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  IconButton(onPressed: _send, icon: const Icon(Icons.send), tooltip: 'Send'),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}
