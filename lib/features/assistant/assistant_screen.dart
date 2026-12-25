import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _messages = <({bool me, String text})>[];
  late final ChatSession _chat = FirebaseAI.googleAI()
      .generativeModel(
        model: 'gemini-3.5-flash-lite',
        systemInstruction: Content.system(
            'You are the BizMind study assistant. Answer clearly and briefly in the '
            'language of the question, in plain text without markdown symbols.'),
      )
      .startChat();
  bool _busy = false;

  Future<void> _send() async {
    final question = _input.text.trim();
    if (question.isEmpty || _busy) return;
    _input.clear();
    setState(() {
      _busy = true;
      _messages.add((me: true, text: question));
      _messages.add((me: false, text: ''));
    });
    var answer = '';
    try {
      final stream = _chat
          .sendMessageStream(Content.text(question))
          .timeout(const Duration(seconds: 45));
      await for (final chunk in stream) {
        answer += chunk.text ?? '';
        if (!mounted) return;
        setState(() => _messages.last = (me: false, text: answer));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _messages.last = (me: false, text: '$answer\nError: $e'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('AI Assistant')),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: _messages.isEmpty
                ? const Center(child: Text('Ask me anything.'))
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[_messages.length - 1 - i];
                      return Align(
                        alignment:
                            m.me ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                              maxWidth: MediaQuery.sizeOf(context).width * 0.82),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: m.me
                                ? colors.primaryContainer
                                : colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: SelectableText(
                              m.text.isEmpty ? 'Thinking...' : m.text),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      hintText: 'Type your question',
                      border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                  onPressed: _busy ? null : _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}