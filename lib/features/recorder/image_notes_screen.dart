import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'result_screen.dart' show languages;
import 'services.dart';

/// Draws the text with Flutter so Urdu and Chinese look correct in the PDF.
Future<void> savePdf(String text) async {
  const width = 595.0, height = 842.0, margin = 40.0, scale = 2.0;
  final rtl = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
  final painter = TextPainter(
    text: TextSpan(
        text: text,
        style: const TextStyle(color: Colors.black, fontSize: 12, height: 1.6)),
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
  )..layout(minWidth: width - margin * 2, maxWidth: width - margin * 2);

  // Break pages between lines, never through one.
  final pages = <(double, double)>[];
  var start = 0.0, end = 0.0;
  for (final line in painter.computeLineMetrics()) {
    final bottom = end + line.height;
    if (bottom - start > height - margin * 2) {
      pages.add((start, end));
      start = end;
    }
    end = bottom;
  }
  pages.add((start, end));

  final doc = pw.Document();
  for (final (top, bottom) in pages) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..drawColor(Colors.white, BlendMode.src)
      ..clipRect(Rect.fromLTWH(0, margin, width, bottom - top))
      ..translate(margin, margin - top);
    painter.paint(canvas, Offset.zero);
    final picture = recorder.endRecording();
    final image =
        await picture.toImage((width * scale).toInt(), (height * scale).toInt());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final page = pw.MemoryImage(png!.buffer.asUint8List());
    doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(page)));
    image.dispose();
    picture.dispose();
  }
  painter.dispose();
  await Printing.layoutPdf(name: 'BizMind notes', onLayout: (_) => doc.save());
}

class ImageNotesScreen extends StatefulWidget {
  const ImageNotesScreen({super.key});
  @override
  State<ImageNotesScreen> createState() => _ImageNotesScreenState();
}

class _ImageNotesScreenState extends State<ImageNotesScreen> {
  XFile? _file;
  Uint8List? _bytes;
  String _language = 'English';
  String _notes = '';
  String? _error;
  bool _busy = false;

  Future<void> _pick(ImageSource source) async {
    final file = await ImagePicker()
        .pickImage(source: source, maxWidth: 2000, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _file = file;
      _bytes = bytes;
      _notes = '';
      _error = null;
    });
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await job();
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final mime = _file?.path.toLowerCase().endsWith('.png') == true
        ? 'image/png'
        : 'image/jpeg';
    return Scaffold(
      appBar: AppBar(title: const Text('Notes from a photo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                  onPressed: _busy ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Camera')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Gallery')),
            ),
          ]),
          if (_bytes != null) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(_bytes!, height: 220, fit: BoxFit.cover),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _language,
              decoration: const InputDecoration(
                  labelText: 'Explain in', border: OutlineInputBorder()),
              items: [
                for (final l in languages) DropdownMenuItem(value: l, child: Text(l))
              ],
              onChanged: _busy ? null : (v) => setState(() => _language = v!),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                        _notes = await ImageNotesService()
                            .generate(_bytes!, mime, _language);
                      }),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Make notes'),
            ),
          ],
          if (_busy) const Padding(
              padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          if (_notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(_notes,
                    textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(_notes)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    style: const TextStyle(height: 1.5)),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _run(() => savePdf(_notes)),
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Download PDF'),
            ),
          ],
        ],
      ),
    );
  }
}
