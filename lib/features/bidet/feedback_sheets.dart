import '../../core/ui.dart';
import '../../data/models/bidet.dart';
import '../../widgets/common.dart';
import '../../widgets/water.dart';

Future<BidetRating?> showRatingSheet(BuildContext context, BidetRating? current) =>
    _show(context, _RatingSheet(current));

typedef ReportDraft = ({ReportKind kind, String note});

Future<ReportDraft?> showReportSheet(BuildContext context) =>
    _show(context, const _ReportSheet());

Future<T?> _show<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      // Above the dock.
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Insets.xl,
          0,
          Insets.xl,
          Insets.xl + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: child,
      ),
    );

class _RatingSheet extends StatefulWidget {
  const _RatingSheet(this.current);

  /// Starts from what this person said last time.
  final BidetRating? current;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  static const _labels = [
    'Cleanliness', 'Water pressure', 'Ease of access', 'Privacy', //
  ];

  late final List<int> _scores = [
    for (final v in [
      widget.current?.cleanliness,
      widget.current?.pressure,
      widget.current?.accessibility,
      widget.current?.privacy,
    ])
      v?.round() ?? 0,
  ];

  late final _comment = TextEditingController(text: widget.current?.comment);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final complete = _scores.every((s) => s > 0);
    final given = _scores.where((s) => s > 0);
    final average =
        given.isEmpty ? 0.0 : given.reduce((a, b) => a + b) / given.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // Fills as the stars are tapped.
            WaterOrb(level: average / 5, size: 88),
            const SizedBox(width: Insets.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How was it?', style: context.texts.headlineSmall),
                  Text(
                    given.isEmpty
                        ? 'Tap the stars to fill it up.'
                        : '${average.toStringAsFixed(1)} of 5 so far',
                    style: context.texts.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        for (var i = 0; i < 4; i++)
          StarInput(
            label: _labels[i],
            value: _scores[i],
            onChanged: (v) => setState(() => _scores[i] = v),
          ),
        const SizedBox(height: Insets.lg),
        TextField(
          controller: _comment,
          minLines: 2,
          maxLines: 5,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'What should others know? (optional)',
            helperText: 'Shown with your username once a moderator has '
                'checked it.',
          ),
        ),
        const SizedBox(height: Insets.md),
        FilledButton(
          onPressed: complete
              ? () => Navigator.pop(
                    context,
                    BidetRating(
                      cleanliness: _scores[0].toDouble(),
                      pressure: _scores[1].toDouble(),
                      accessibility: _scores[2].toDouble(),
                      privacy: _scores[3].toDouble(),
                      comment: _comment.text.trim(),
                    ),
                  )
              : null,
          child: Text(complete ? 'Save rating' : 'Rate all four to save'),
        ),
      ],
    );
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  ReportKind? _kind;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What is wrong?', style: context.texts.titleLarge),
          const SizedBox(height: Insets.sm),
          RadioGroup<ReportKind>(
            groupValue: _kind,
            onChanged: (k) => setState(() => _kind = k),
            child: Column(
              children: [
                for (final k in ReportKind.values)
                  RadioListTile<ReportKind>(
                    contentPadding: EdgeInsets.zero,
                    value: k,
                    title: Text(k.label),
                    subtitle: Text(k.hint),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Insets.sm),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Anything else? (optional)',
            ),
          ),
          const SizedBox(height: Insets.md),
          FilledButton(
            onPressed: _kind == null
                ? null
                : () => Navigator.pop(context, (kind: _kind!, note: _note.text)),
            child: const Text('Send report'),
          ),
        ],
      );
}
