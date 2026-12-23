import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/app_settings.dart';
import '../../domain/errors.dart';
import '../../domain/language.dart';
import '../../domain/recording/recording_analysis.dart';
import '../file_exchange.dart';
import '../settings_controller.dart';
import '../text_sharing.dart';
import '../theme.dart';
import '../widgets/large_title_bar.dart';
import '../widgets/segmented_pills.dart';
import '../widgets/send_bar.dart';
import 'recording_report.dart';
import 'report_card.dart';

/// Raport dla podopiecznego: obraz albo wiadomość, z komentarzem trenera.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.analysis,
    required this.sharing,
  });

  static Route<void> route({
    required RecordingAnalysis analysis,
    required TextSharing sharing,
  }) => MaterialPageRoute(
    builder: (_) => ReportScreen(analysis: analysis, sharing: sharing),
  );

  final RecordingAnalysis analysis;
  final TextSharing sharing;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late final List<ReportSection> _available = RecordingReport.sectionsOf(
    widget.analysis,
  );
  late Set<ReportSection> _sections = _available.toSet();
  final _comment = TextEditingController();

  /// Obraz do wysłania powstaje z tego, co widać w podglądzie.
  final _image = GlobalKey();
  bool _isImage = true;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _toggle(ReportSection section) => setState(() {
    _sections = _sections.contains(section)
        ? ({..._sections}..remove(section))
        : {..._sections, section};
  });

  RecordingReport _reportFor(AppSettings settings) => RecordingReport(
    widget.analysis,
    sections: _sections,
    comment: _comment.text,
    author: settings.authorName,
  );

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context).current;
    final report = _reportFor(settings);
    return Scaffold(
      appBar: LargeTitleBar(title: tr('Raport', 'Report')),
      // Cały raport musi powstać naraz, bo z podglądu robi się obraz.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(screenPadding, 4, screenPadding, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            SegmentedPills(
              labels: [tr('Obraz', 'Image'), tr('Wiadomość', 'Message')],
              selected: _isImage ? 0 : 1,
              onSelected: (index) => setState(() => _isImage = index == 0),
            ),
            if (_available.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final section in _available)
                    // Wykresu w wiadomości nie ma.
                    if (_isImage || section != ReportSection.chart)
                      FilterChip(
                        label: Text(section.label),
                        selected: _sections.contains(section),
                        onSelected: (_) => _toggle(section),
                      ),
                ],
              ),
            TextField(
              controller: _comment,
              minLines: 1,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr('Komentarz (opcjonalnie)', 'Comment (optional)'),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_isImage)
              _ImagePreview(report, settings: settings, imageKey: _image)
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: SelectableText(
                    report.message,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _isImage
          ? _ImageBar(
              canSend: FilesScope.of(context).canSend,
              onSend: () => _sendImage(report),
            )
          : SendBar(
              onSend: widget.sharing.canSend ? () => _sendText(report) : null,
              onCopy: () => _copy(report),
            ),
    );
  }

  Future<void> _sendImage(RecordingReport report) async {
    final files = FilesScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final day = report.analysis.recording.hasDate
        ? '-${report.analysis.recording.start.toLocal()}'.split(' ').first
        : '';
    try {
      final isDone = await files.sendImage(
        '${tr('trening', 'workout')}$day.png',
        await _renderImage(),
      );
      if (!isDone || files.canSend) return;
      messenger.showSnackBar(
        SnackBar(content: Text(tr('Obraz jest zapisany.', 'Image saved.'))),
      );
    } on AppException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } on Exception {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Nie udało się przygotować obrazu. Wyślij raport jako '
                  'wiadomość.',
              'Could not prepare the image. Send the report as a message.',
            ),
          ),
        ),
      );
    }
  }

  Future<Uint8List> _renderImage() async {
    final boundary =
        _image.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // Bardzo wysokiego obrazu telefon nie narysuje w pełnej gęstości.
    final density = math.min(3.0, 4000 / boundary.size.height);
    final image = await boundary.toImage(pixelRatio: density);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _sendText(RecordingReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.sharing.send(
        report.message,
        subject: [report.title, ?report.date].join(', '),
      );
    } on Exception {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Nie udało się otworzyć udostępniania. Skopiuj wiadomość.',
              'Could not open sharing. Copy the message instead.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _copy(RecordingReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    String result;
    try {
      await widget.sharing.copy(report.message);
      result = tr('Skopiowano raport.', 'Report copied.');
    } on Exception {
      result = tr(
        'Nie udało się skopiować. Zezwól na dostęp do schowka i spróbuj '
            'ponownie.',
        'Could not copy. Allow clipboard access and try again.',
      );
    }
    messenger.showSnackBar(SnackBar(content: Text(result)));
  }
}

/// Podgląd dokładnie tego obrazu, który zostanie wysłany. Jest zawsze jasny,
/// bo tak najłatwiej go przeczytać i wydrukować.
class _ImagePreview extends StatelessWidget {
  const _ImagePreview(
    this.report, {
    required this.settings,
    required this.imageKey,
  });

  final RecordingReport report;
  final AppSettings settings;
  final GlobalKey imageKey;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(cardRadius),
    child: FittedBox(
      fit: BoxFit.fitWidth,
      child: Theme(
        data: buildTheme(
          AppStyle.light,
          actions: settings.actions,
          timer: settings.timer,
        ),
        child: MediaQuery.withNoTextScaling(
          child: IgnorePointer(
            child: RepaintBoundary(key: imageKey, child: ReportCard(report)),
          ),
        ),
      ),
    ),
  );
}

class _ImageBar extends StatelessWidget {
  const _ImageBar({required this.canSend, required this.onSend});

  final bool canSend;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.all(screenPadding),
    child: FilledButton.icon(
      onPressed: onSend,
      style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
      icon: Icon(canSend ? Icons.ios_share_rounded : Icons.download_rounded),
      label: Text(
        canSend
            ? tr('Wyślij obraz…', 'Send the image…')
            : tr('Zapisz obraz', 'Save the image'),
      ),
    ),
  );
}
