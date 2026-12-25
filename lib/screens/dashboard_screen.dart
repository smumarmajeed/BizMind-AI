import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../features/assistant/assistant_screen.dart';
import '../features/assistant/quiz_screen.dart';
import '../features/recorder/recorder_screens.dart';
import '../features/recorder/image_notes_screen.dart';

const ink = Color(0xFF14213D);
const gold = Color(0xFFFFB703);
const paper = Color(0xFFF4F6FB);

class Feature {
  const Feature(this.title, this.about, this.icon, this.color, this.actions);
  final String title, about;
  final IconData icon;
  final Color color;
  final List<String> actions;
}

const capture = Feature('Smart Session Capture',
    'Record audio and capture slides and whiteboards.', Icons.mic_rounded, Color(0xFFD62839),
    ['Record audio', 'Take photo', 'Translate audio', 'Explain in my language']);

const learn = [
  Feature('AI Session Understanding', 'Transcripts and key topics',
      Icons.graphic_eq_rounded, Color(0xFF4F46E5), ['Transcribe audio', 'Find important topics']),
  Feature('Smart Notes', 'Summaries and action points', Icons.article_rounded,
      Color(0xFF0F766E), ['Generate summary', 'Explain a concept', 'Show action points']),
  Feature('AI Assistant', 'Ask about your sessions', Icons.forum_rounded,
      Color(0xFF1D6FD8), ['Ask a question', 'Suggest practical uses']),
];

const grow = [
  Feature('Skill Assessment', 'Quizzes and progress', Icons.quiz_rounded,
      Color(0xFFC2620A), ['Start quiz', 'View weak areas', 'View progress']),
  Feature('Trainer Analytics', 'Performance and feedback', Icons.insights_rounded,
      Color(0xFF7E22CE), ['Participant performance', 'Learning gaps', 'Session feedback']),
  Feature('Growth Explorer', 'Careers and opportunities', Icons.trending_up_rounded,
      Color(0xFF15803D), ['Career paths', 'Useful skills', 'Emerging industries', 'Business ideas']),
];

const languages = ['English', 'Urdu', 'Sindhi', 'Arabic', 'Chinese'];

void open(BuildContext context, Feature f) => Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => switch (f.title) {
              'Smart Session Capture' => const RecordingsScreen(),
              'Smart Notes' => const ImageNotesScreen(),
              'AI Assistant' => const AssistantScreen(),
              'Skill Assessment' => const QuizScreen(),
              _ => FeatureScreen(f),
            }));

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final name = user?.displayName ?? user?.email ?? 'there';
    return Scaffold(
      backgroundColor: paper,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Text('BIZMIND AI',
                          style: TextStyle(color: gold, fontWeight: FontWeight.w800, fontSize: 18)),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Log out',
                        icon: const Icon(Icons.logout_rounded, color: Colors.white),
                        onPressed: () => FirebaseAuth.instance.signOut(),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Text('Hello, $name',
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('Ready to learn from your next session?',
                        style: TextStyle(color: Colors.white70, fontSize: 15)),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: ink),
                        onPressed: () => open(context, capture),
                        icon: const Icon(Icons.mic_rounded),
                        label: const Text('Capture a session',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          for (final group in const [('Learn', learn), ('Practise and grow', grow)]) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Text(group.$1,
                  style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            for (final f in group.$2) FeatureTile(f),
          ],
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class FeatureTile extends StatelessWidget {
  const FeatureTile(this.f, {super.key});
  final Feature f;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.all(12),
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: f.color.withAlpha(28),
            child: Icon(f.icon, color: f.color),
          ),
          title: Text(f.title, style: const TextStyle(color: ink, fontWeight: FontWeight.w700)),
          subtitle: Text(f.about),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => open(context, f),
        ),
      ),
    );
  }
}

class FeatureScreen extends StatefulWidget {
  const FeatureScreen(this.feature, {super.key});
  final Feature feature;

  @override
  State<FeatureScreen> createState() => _FeatureScreenState();
}

class _FeatureScreenState extends State<FeatureScreen> {
  String _language = languages.first;

  @override
  Widget build(BuildContext context) {
    final f = widget.feature;
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(title: Text(f.title), backgroundColor: ink, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: f.color.withAlpha(28),
            child: Icon(f.icon, size: 40, color: f.color),
          ),
          const SizedBox(height: 12),
          Text(f.about, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          if (f == capture) ...[
            DropdownButtonFormField<String>(
              initialValue: _language,
              decoration: const InputDecoration(
                  labelText: 'Translation language', border: OutlineInputBorder()),
              items: [for (final l in languages) DropdownMenuItem(value: l, child: Text(l))],
              onChanged: (v) => setState(() => _language = v!),
            ),
            const SizedBox(height: 16),
          ],
          for (final action in f.actions)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: ink, minimumSize: const Size.fromHeight(52)),
                onPressed: () {
                  if (f.title == 'AI Assistant') {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const AssistantScreen()));
                  } else if (f.title == 'Skill Assessment' && action == 'Start quiz') {
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const QuizScreen()));
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('$action is coming soon')));
                  }
                },
                child: Text(action),
              ),
            ),
        ],
      ),
    );
  }
}
