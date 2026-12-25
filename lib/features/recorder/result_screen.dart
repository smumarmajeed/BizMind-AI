import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'services.dart';
import 'speak_button.dart';

const languages = ['English', 'Urdu', 'Turkish', 'Chinese (Simplified)', 'French', 'Spanish'];

class ResultScreen extends StatefulWidget {
  const ResultScreen(this.recording, {super.key});
  final Recording recording;
  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final _player = AudioPlayer();
  late final Recording r = widget.recording;
  late String _source = r.source.isEmpty ? 'Auto detect' : r.source;
  late String _target = r.target;
  String? _busy, _error;

  @override
  void initState() {
    super.initState();
    _player.setFilePath(r.audioPath).then((_) {}, onError: (Object e) {
      if (mounted) setState(() => _error = 'Cannot play this audio: $e');
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _work(String label, Future<void> Function() job) async {
    setState(() {
      _busy = label;
      _error = null;
    });
    try {
      await job();
      await RecordingStore.save(r);
    } catch (e) {
      debugPrint('AI ERROR: $e');
      _error = '$e\nCheck your internet and tap the button to retry.';
    }
    if (mounted) setState(() => _busy = null);
  }

  Future<void> _translate() => _work('Working on your audio...', () async {
        if (r.original.isEmpty || r.source != _source) {
          r.original = await TranscriptionService().transcribe(r.audioPath, _source);
          r.source = _source;
          r.translated = r.notes = '';
          await RecordingStore.save(r);
        }
        r.translated = '';
        r.translated = _source == _target
            ? r.original
            : await TranslationService().translate(r.original, _target);
        r.target = _target;
        r.notes = '';
      });

  Future<void> _notes() async {
    if (r.notes.isEmpty) {
      await _work('Writing notes...', () async {
        r.notes = await NotesService().generate(r.original, _target);
      });
    }
    if (!mounted || r.notes.isEmpty) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => NotesScreen(r.notes)));
  }

  Widget _picker(String label, String value, List<String> items, ValueChanged<String> set) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          initialValue: value,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          items: [for (final l in items) DropdownMenuItem(value: l, child: Text(l))],
          onChanged: _busy != null ? null : (v) => setState(() => set(v!)),
        ),
      );

  Widget _card(String title, String text) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SelectableText(text,
                textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(text)
                    ? TextDirection.rtl
                    : TextDirection.ltr),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Transcript and translation'), actions: [
        if (r.original.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => SharePlus.instance.share(ShareParams(
                text: [r.original, r.translated, r.notes]
                    .where((t) => t.isNotEmpty)
                    .join('\n\n---\n\n'))),
          ),
      ]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<PlayerState>(
            stream: _player.playerStateStream,
            builder: (context, snap) {
              final done = snap.data?.processingState == ProcessingState.completed;
              final playing = (snap.data?.playing ?? false) && !done;
              return Card(
                child: ListTile(
                  leading: IconButton.filled(
                    icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                    onPressed: () async {
                      if (playing) {
                        await _player.pause();
                      } else {
                        if (done) await _player.seek(Duration.zero);
                        await _player.play();
                      }
                    },
                  ),
                  title: StreamBuilder<Duration>(
                    stream: _player.positionStream,
                    builder: (context, p) => Text(
                        '${clock(p.data?.inSeconds ?? 0)} / ${clock(r.seconds)}'),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          _picker('Spoken language', _source, ['Auto detect', ...languages],
              (v) => _source = v),
          _picker('Translate to', _target, languages, (v) => _target = v),
          if (_busy != null) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(_busy!, textAlign: TextAlign.center),
          ] else
            FilledButton.icon(
              onPressed: _translate,
              icon: const Icon(Icons.translate),
              label: const Text('Transcribe and translate'),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          if (r.original.isNotEmpty) _card('Original', r.original),
          if (r.translated.isNotEmpty) ...[
            _card('Translation', r.translated),
            SpeakButton(
              key: ValueKey('${r.target}:${r.translated}'),
              text: r.translated,
              language: r.target,
            ),
          ],
          if (r.original.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _busy != null ? null : _notes,
              icon: const Icon(Icons.auto_awesome),
              label: Text(r.notes.isEmpty ? 'Generate AI Notes' : 'View AI Notes'),
            ),
        ],
      ),
    );
  }
}

class NotesScreen extends StatelessWidget {
  const NotesScreen(this.notes, {super.key});
  final String notes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Notes'), actions: [
        IconButton(
          icon: const Icon(Icons.share),
          onPressed: () => SharePlus.instance.share(ShareParams(text: notes)),
        ),
      ]),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: SelectableText(notes, style: const TextStyle(fontSize: 16, height: 1.5)),
      ),
    );
  }
}
