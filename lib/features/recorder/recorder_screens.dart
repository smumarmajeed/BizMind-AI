import 'dart:async';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'result_screen.dart';
import 'services.dart';

class RecordingsScreen extends StatefulWidget {
  const RecordingsScreen({super.key});
  @override
  State<RecordingsScreen> createState() => _RecordingsScreenState();
}

class _RecordingsScreenState extends State<RecordingsScreen> {
  late Future<List<Recording>> _items = RecordingStore.all();

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) {
      setState(() {
        _items = RecordingStore.all();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My recordings')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const RecordScreen()),
        icon: const Icon(Icons.mic),
        label: const Text('New recording'),
      ),
      body: FutureBuilder<List<Recording>>(
        future: _items,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.isEmpty) {
            return const Center(child: Text('No recordings yet. Tap New recording.'));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            children: [
              for (final r in snap.data!)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.graphic_eq)),
                    title: Text(DateTime.fromMillisecondsSinceEpoch(int.parse(r.id))
                        .toString()
                        .substring(0, 16)),
                    subtitle: Text(clock(r.seconds)),
                    onTap: () => _open(ResultScreen(r)),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});
  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  static const maxSeconds = 30 * 60;
  final _recorder = AudioRecorder();
  final _bars = List<double>.filled(32, 4, growable: true);
  final _watch = Stopwatch();
  StreamSubscription<Amplitude>? _level;
  Timer? _timer;
  RecordState _state = RecordState.stop;
  String _id = '', _path = '';
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Recording error: $e')));
      }
    }
    _busy = false;
    if (mounted) setState(() {});
  }

  Future<void> _start() async {
    if (!await _recorder.hasPermission()) {
      throw 'Allow microphone access in your phone settings.';
    }
    final dir = await RecordingStore.folder();
    _id = '${DateTime.now().millisecondsSinceEpoch}';
    _path = '${dir.path}/$_id.m4a';
    await _recorder.start(
      const RecordConfig(
          encoder: AudioEncoder.aacLc, sampleRate: 16000, bitRate: 48000, numChannels: 1),
      path: _path,
    );
    await WakelockPlus.enable();
    _watch.start();
    _state = RecordState.record;
    _level = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 120))
        .listen((a) {
      if (_state != RecordState.record || !mounted) return;
      setState(() {
        _bars.removeAt(0);
        _bars.add(4 + (a.current + 50).clamp(0, 50) * 2);
      });
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_watch.elapsed.inSeconds >= maxSeconds) _run(_stop);
      if (mounted) setState(() {});
    });
  }

  Future<void> _togglePause() async {
    if (_state == RecordState.record) {
      await _recorder.pause();
      _watch.stop();
      _state = RecordState.pause;
    } else {
      await _recorder.resume();
      _watch.start();
      _state = RecordState.record;
    }
  }

  Future<void> _stop() async {
    await _recorder.stop();
    _watch.stop();
    _timer?.cancel();
    await _level?.cancel();
    await WakelockPlus.disable();
    final r = Recording(_id, _path, _watch.elapsed.inSeconds);
    await RecordingStore.save(r);
    _state = RecordState.stop;
    if (mounted) {
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => ResultScreen(r)));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _level?.cancel();
    _recorder.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final idle = _state == RecordState.stop;
    final paused = _state == RecordState.pause;
    return PopScope(
      canPop: idle,
      child: Scaffold(
        backgroundColor: const Color(0xFF14213D),
        appBar: AppBar(
            backgroundColor: Colors.transparent, foregroundColor: Colors.white),
        body: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Text(
                  idle ? 'Ready to record' : paused ? 'Paused' : 'Recording',
                  style: const TextStyle(color: Colors.white70, fontSize: 18)),
              Text(clock(_watch.elapsed.inSeconds),
                  style: const TextStyle(color: Colors.white, fontSize: 64)),
              SizedBox(
                height: 120,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final h in _bars)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        width: 4,
                        height: h,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        color: const Color(0xFFFFB703),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 16,
                children: idle
                    ? [
                        FilledButton.icon(
                            onPressed: () => _run(_start),
                            icon: const Icon(Icons.mic),
                            label: const Text('Start')),
                      ]
                    : [
                        FilledButton.tonalIcon(
                            onPressed: () => _run(_togglePause),
                            icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                            label: Text(paused ? 'Resume' : 'Pause')),
                        FilledButton.icon(
                            onPressed: () => _run(_stop),
                            icon: const Icon(Icons.stop),
                            label: const Text('Stop')),
                      ],
              ),
              const Text('Keep this screen open. Limit: 30 minutes.',
                  style: TextStyle(color: Colors.white54)),
            ],
          ),
        ),
      ),
    );
  }
}