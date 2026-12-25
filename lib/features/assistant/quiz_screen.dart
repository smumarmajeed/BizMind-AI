import 'dart:convert';
import 'dart:io';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

typedef Question = ({String question, List<String> options, int answer});

Future<List<Question>> makeQuiz(String topic) async {
  final model = FirebaseAI.googleAI().generativeModel(
    model: 'gemini-3.5-flash-lite',
    generationConfig: GenerationConfig(
      responseMimeType: 'application/json',
      responseSchema: Schema.array(
        items: Schema.object(properties: {
          'question': Schema.string(),
          'options': Schema.array(items: Schema.string()),
          'answer': Schema.integer(description: 'Index 0 to 3 of the correct option'),
        }),
      ),
    ),
  );
  final response = await model.generateContent([
    Content.text('Write 10 multiple choice questions about this topic: "$topic". '
        'Each has exactly 4 options and one correct answer. Vary the answer position.'),
  ]).timeout(const Duration(seconds: 60));
  final quiz = <Question>[
    for (final q in jsonDecode(response.text ?? '[]') as List)
      (
        question: q['question'] as String,
        options: List<String>.from(q['options']),
        answer: q['answer'] as int,
      )
  ];
  if (quiz.length != 10 ||
      quiz.any((q) => q.options.length != 4 || q.answer < 0 || q.answer > 3)) {
    throw Exception('The AI returned an incomplete quiz. Please try again.');
  }
  return quiz;
}

Future<File> _resultsFile() async {
  final dir = await getApplicationDocumentsDirectory();
  final uid = FirebaseAuth.instance.currentUser!.uid;
  return File('${dir.path}/quiz_$uid.json');
}

Future<List<dynamic>> loadResults() async {
  final file = await _resultsFile();
  return await file.exists() ? jsonDecode(await file.readAsString()) : [];
}

Future<void> saveResult(String topic, int score) async {
  final results = await loadResults();
  results.insert(0, {
    'topic': topic,
    'score': score,
    'date': DateTime.now().toString().substring(0, 16),
  });
  await (await _resultsFile()).writeAsString(jsonEncode(results));
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final _topic = TextEditingController();
  late Future<List<dynamic>> _results = loadResults();
  bool _busy = false;

  Future<void> _generate() async {
    final topic = _topic.text.trim();
    if (topic.isEmpty) return;
    setState(() => _busy = true);
    try {
      final quiz = await makeQuiz(topic);
      if (!mounted) return;
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => QuestionsScreen(topic, quiz)));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _results = loadResults();
      });
    }
  }

  @override
  void dispose() {
    _topic.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quiz')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _topic,
            decoration: const InputDecoration(
                labelText: 'Topic, e.g. Digital marketing',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else
            FilledButton(
                onPressed: _generate, child: const Text('Generate 10 MCQs')),
          const SizedBox(height: 24),
          const Text('My results', style: TextStyle(fontWeight: FontWeight.bold)),
          FutureBuilder<List<dynamic>>(
            future: _results,
            builder: (context, snap) => Column(children: [
              for (final r in snap.data ?? [])
                Card(
                  child: ListTile(
                    title: Text(r['topic']),
                    subtitle: Text(r['date']),
                    trailing: Text('${r['score']}/10'),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

class QuestionsScreen extends StatefulWidget {
  const QuestionsScreen(this.topic, this.quiz, {super.key});
  final String topic;
  final List<Question> quiz;
  @override
  State<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends State<QuestionsScreen> {
  final _picked = <int, int>{};
  int? _score;

  Future<void> _submit() async {
    var score = 0;
    for (var i = 0; i < widget.quiz.length; i++) {
      if (_picked[i] == widget.quiz[i].answer) score++;
    }
    setState(() => _score = score);
    await saveResult(widget.topic, score);
  }

  @override
  Widget build(BuildContext context) {
    final done = _score != null;
    return Scaffold(
      appBar: AppBar(title: Text(done ? 'Score: $_score/10' : widget.topic)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final (i, q) in widget.quiz.indexed)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${i + 1}. ${q.question}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    for (final (j, option) in q.options.indexed)
                      ListTile(
                        leading: Icon(done && j == q.answer
                            ? Icons.check_circle
                            : done && _picked[i] == j
                                ? Icons.cancel
                                : _picked[i] == j
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off),
                        iconColor: done && j == q.answer
                            ? Colors.green
                            : done && _picked[i] == j
                                ? Colors.red
                                : null,
                        title: Text(option),
                        onTap: done ? null : () => setState(() => _picked[i] = j),
                      ),
                  ],
                ),
              ),
            ),
          if (!done)
            FilledButton(
              onPressed: _picked.length == widget.quiz.length ? _submit : null,
              child: Text('Submit (${_picked.length}/10 answered)'),
            ),
        ],
      ),
    );
  }
}
