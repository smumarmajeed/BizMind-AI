import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

const _codes = {
  'English': 'en-US',
  'Urdu': 'ur-PK',
  'Turkish': 'tr-TR',
  'Chinese (Simplified)': 'zh-CN',
  'French': 'fr-FR',
  'Spanish': 'es-ES',
};

class SpeakButton extends StatefulWidget {
  const SpeakButton({super.key, required this.text, required this.language});
  final String text, language;

  @override
  State<SpeakButton> createState() => _SpeakButtonState();
}

class _SpeakButtonState extends State<SpeakButton> {
  final _tts = FlutterTts();
  bool _speaking = false;
  int _run = 0; // changes on every start or stop

  /// Android limits how much text one request can speak, so split it.
  List<String> _parts(String text) {
    final parts = <String>[''];
    for (final m in RegExp(r'[^.!?。！？۔؟\n]+[.!?。！？۔؟\n]*').allMatches(text)) {
      var s = m[0]!;
      while (s.length > 1000) {
        parts.add(s.substring(0, 1000));
        s = s.substring(1000);
      }
      if (parts.last.length + s.length > 1000) parts.add('');
      parts.last += s;
    }
    return parts.where((p) => p.trim().isNotEmpty).toList();
  }

  Future<void> _toggle() async {
    final run = ++_run;
    if (_speaking) {
      setState(() => _speaking = false);
      await _tts.stop();
      return;
    }
    setState(() => _speaking = true);
    try {
      final code = _codes[widget.language]!;
      if (await _tts.isLanguageAvailable(code) != true) {
        throw '${widget.language} voice is not installed on this phone.';
      }
      await _tts.setLanguage(code);
      await _tts.setSpeechRate(0.45);
      await _tts.awaitSpeakCompletion(true);
      for (final part in _parts(widget.text)) {
        if (!mounted || run != _run) return;
        await _tts.speak(part);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    if (mounted && run == _run) setState(() => _speaking = false);
  }

  @override
  void dispose() {
    _run++;
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: _toggle,
      icon: Icon(_speaking ? Icons.stop : Icons.volume_up),
      label: Text(_speaking ? 'Stop' : 'Listen in ${widget.language}'),
    );
  }
}
