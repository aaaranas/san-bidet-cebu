import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/bidet_repository.dart';
import '../../data/models/bidet.dart';
import '../../domain/geo.dart';
import '../../domain/relative_time.dart';
import '../../services/gis_export_service.dart';
import '../../widgets/bidet_bits.dart';
import '../../widgets/common.dart';
import '../community/review_card.dart';
import '../map/base_map.dart';

/// Moderation: the queue, open reports, and everything already published.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: context.session,
        // The router guards this page. Until the role is known, load nothing.
        builder: (context, _) => context.session.isAdmin
            ? const _ReviewBody()
            : const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
}

class _ReviewBody extends StatefulWidget {
  const _ReviewBody();

  @override
  State<_ReviewBody> createState() => _ReviewBodyState();
}

class _ReviewBodyState extends State<_ReviewBody> {
  static const _gis = GisExportService();

  List<Bidet> _pending = const [];
  List<Bidet> _live = const [];
  List<Review> _comments = const [];
  Map<String, List<BidetReport>> _reports = const {};
  final Set<String> _busy = {};
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.repo;
    try {
      final (pending, live, reports, comments) = await (
        repo.fetchPending(),
        repo.fetchApproved(),
        repo.fetchOpenReports(),
        // The rest of the page must work on a database without migration 0006.
        repo.fetchPendingReviews().catchError((_) => <Review>[]),
      ).wait;
      if (!mounted) return;
      final grouped = <String, List<BidetReport>>{};
      for (final r in reports) {
        (grouped[r.bidetId] ??= []).add(r);
      }
      setState(() {
        _pending = pending;
        _live = live;
        _comments = comments;
        _reports = grouped;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// Runs one moderation action. The card stays put, disabled, until the
  /// server agrees, so nothing looks done when it is not.
  Future<void> _act(
    String id,
    Future<void> Function() action,
    String done,
  ) async {
    setState(() => _busy.add(id));
    try {
      await action();
      if (mounted) toast(context, done);
      await _load();
    } catch (e) {
      if (mounted) {
        toast(context, e is BidetFailure ? e.message : 'That did not work.');
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  void _approve(Bidet b) {
    final repo = context.repo;
    _act(b.id, () => repo.approve(b.id), '${b.placeName} is on the map.');
  }

  Future<void> _reject(Bidet b) async {
    final repo = context.repo;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(bidet: b),
    );
    if (reason == null || !mounted) return;
    _act(b.id, () => repo.reject(b.id, reason),
        'Sent back with your reason.');
  }

  void _dismissReports(Bidet b) {
    final repo = context.repo;
    _act(b.id, () => repo.resolveReports(b.id), 'Reports closed.');
  }

  void _judge(Review r, {required bool approve}) {
    final repo = context.repo;
    _act(r.id, () => repo.moderateReview(r, approve: approve),
        approve ? 'Comment published.' : 'Comment kept off the site.');
  }

  Future<void> _edit(Bidet b) async {
    await context.push(Routes.editBidet(b.id));
    if (mounted) _load();
  }

  Future<void> _export(GisFormat format) async {
    try {
      final all = await context.repo.fetchAll();
      final name = await _gis.export(all, format);
      if (mounted) toast(context, 'Exported ${all.length} bidets to $name.');
    } catch (_) {
      if (mounted) toast(context, 'Could not export. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final reported = [
      for (final b in _live)
        if (_reports.containsKey(b.id)) b,
    ]..sort((a, b) => _reports[b.id]!.length - _reports[a.id]!.length);

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Review'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: _load,
            ),
            PopupMenuButton<GisFormat>(
              tooltip: 'Export map data',
              icon: const Icon(Icons.download_outlined),
              onSelected: _export,
              itemBuilder: (_) => [
                for (final f in GisFormat.values)
                  PopupMenuItem(
                    value: f,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(f.label),
                      subtitle: Text(f.hint),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: Insets.sm),
          ],
          bottom: TabBar(
            isScrollable: !context.isWide,
            tabAlignment: context.isWide ? null : TabAlignment.start,
            tabs: [
              Tab(text: 'Queue (${_pending.length})'),
              Tab(text: 'Reports (${reported.length})'),
              Tab(text: 'Comments (${_comments.length})'),
              Tab(text: 'Live (${_live.length})'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed
                ? EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load submissions',
                    message: 'Check your connection and try again.',
                    action: FilledButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  )
                : TabBarView(
                    children: [
                      _list(
                        _pending,
                        (b) => _QueueCard(
                          b,
                          busy: _busy.contains(b.id),
                          onApprove: () => _approve(b),
                          onReject: () => _reject(b),
                          onEdit: () => _edit(b),
                        ),
                        const EmptyState(
                          icon: Icons.task_alt,
                          title: 'All caught up',
                          message: 'New submissions will appear here.',
                        ),
                      ),
                      _list(
                        reported,
                        (b) => _ReportCard(
                          b,
                          reports: _reports[b.id]!,
                          busy: _busy.contains(b.id),
                          onDismiss: () => _dismissReports(b),
                          onEdit: () => _edit(b),
                          onTakeDown: () => _reject(b),
                        ),
                        const EmptyState(
                          icon: Icons.flag_outlined,
                          title: 'No open reports',
                          message: 'Problems people report will appear here.',
                        ),
                      ),
                      _comments.isEmpty
                          ? const EmptyState(
                              icon: Icons.rate_review_outlined,
                              title: 'No comments to check',
                              message: 'New review comments will appear here.',
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView(
                                padding: EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg,
                    context.bottomInset + Insets.lg),
                                children: [
                                  for (final r in _comments)
                                    ContentColumn(
                                      maxWidth: 720,
                                      child: _CommentCard(
                                        r,
                                        key: ValueKey(r.id),
                                        busy: _busy.contains(r.id),
                                        onJudge: (ok) => _judge(r, approve: ok),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                      _list(
                        _live,
                        (b) => BidetTile(
                          bidet: b,
                          onTap: () => context.push(Routes.bidet(b.id)),
                          trailing: PopupMenuButton<VoidCallback>(
                            tooltip: 'Actions for ${b.placeName}',
                            onSelected: (run) => run(),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: () => _edit(b),
                                child: const Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: () => _reject(b),
                                child: const Text('Take down'),
                              ),
                            ],
                          ),
                        ),
                        const EmptyState(
                          icon: Icons.map_outlined,
                          title: 'Nothing published yet',
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _list(
    List<Bidet> bidets,
    Widget Function(Bidet) card,
    Widget empty,
  ) =>
      bidets.isEmpty
          ? empty
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg,
                    context.bottomInset + Insets.lg),
                itemCount: bidets.length,
                itemBuilder: (_, i) => ContentColumn(
                  maxWidth: 720,
                  child: KeyedSubtree(
                    key: ValueKey(bidets[i].id),
                    child: card(bidets[i]),
                  ),
                ),
              ),
            );
}

/// Everything needed to judge a submission, on the card itself.
class _QueueCard extends StatelessWidget {
  const _QueueCard(
    this.bidet, {
    required this.busy,
    required this.onApprove,
    required this.onReject,
    required this.onEdit,
  });

  final Bidet bidet;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onEdit;

  /// Published bidets close enough to be the same one.
  List<Bidet> _possibleDuplicates(BuildContext context) => [
        for (final b in context.store.bidets)
          if (b.id != bidet.id &&
              Geo.metersBetween(b.point, bidet.point) < 120)
            b,
      ];

  @override
  Widget build(BuildContext context) {
    final b = bidet;
    final duplicates = _possibleDuplicates(context);
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: Insets.lg),
      child: Padding(
        padding: const EdgeInsets.all(Insets.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b.placeName, style: context.texts.titleMedium),
            Text(b.floor, style: context.texts.bodyMedium),
            const SizedBox(height: Insets.xs),
            Text(
              'Sent ${timeAgo(b.createdAt, DateTime.now())}'
              '${b.submittedByUsername == null ? '' : ' by ${b.submittedByUsername}'}',
              style: context.texts.bodySmall,
            ),
            const SizedBox(height: Insets.md),
            Row(
              children: [
                Expanded(
                  child: SpotMap(
                    point: b.point,
                    icon: iconForType(b.type),
                    color: context.palette.forType(b.type),
                  ),
                ),
                if (b.imageUrl != null) ...[
                  const SizedBox(width: Insets.sm),
                  Expanded(child: BidetPhoto(b, height: 160)),
                ],
              ],
            ),
            const SizedBox(height: Insets.md),
            Wrap(
              spacing: Insets.lg,
              runSpacing: Insets.sm,
              children: [
                Fact(iconForType(b.type), b.type.label),
                Fact(Icons.lock_open, b.accessType.label),
                Fact(Icons.payments_outlined, b.feeLabel),
                Fact(Icons.schedule, b.hours.schedule ?? 'No hours given'),
                for (final a in b.amenities) Fact(Icons.check, a.label),
              ],
            ),
            if (duplicates.isNotEmpty) ...[
              const SizedBox(height: Insets.md),
              Notice(
                tone: Tone.caution,
                icon: Icons.content_copy_outlined,
                title: 'Possible duplicate',
                message: [
                  for (final d in duplicates.take(4))
                    '${d.placeName}, ${d.floor} '
                        '(${Geo.formatDistance(Geo.metersBetween(d.point, b.point))})',
                ].join('\n'),
              ),
            ],
            const SizedBox(height: Insets.lg),
            Wrap(
              spacing: Insets.sm,
              runSpacing: Insets.sm,
              children: [
                BusyButton(
                  label: 'Approve',
                  icon: Icons.check,
                  busy: busy,
                  onPressed: onApprove,
                ),
                OutlinedButton(
                  onPressed: busy ? null : onEdit,
                  child: const Text('Edit first'),
                ),
                TextButton(
                  onPressed: busy ? null : onReject,
                  child: const Text('Send back'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard(
    this.bidet, {
    required this.reports,
    required this.busy,
    required this.onDismiss,
    required this.onEdit,
    required this.onTakeDown,
  });

  final Bidet bidet;
  final List<BidetReport> reports;
  final bool busy;
  final VoidCallback onDismiss;
  final VoidCallback onEdit;
  final VoidCallback onTakeDown;

  @override
  Widget build(BuildContext context) => Card.outlined(
        margin: const EdgeInsets.only(bottom: Insets.lg),
        child: Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(bidet.placeName, style: context.texts.titleMedium),
              Text(bidet.floor, style: context.texts.bodySmall),
              const SizedBox(height: Insets.md),
              for (final r in reports)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Fact(Icons.flag_outlined, r.kind.label,
                          color: context.colors.error, strong: true),
                      if (r.note != null)
                        Text(r.note!, style: context.texts.bodyMedium),
                      Text(
                        '${timeAgo(r.createdAt, DateTime.now())}'
                        '${r.reporter == null ? '' : ' by ${r.reporter}'}',
                        style: context.texts.bodySmall,
                      ),
                    ],
                  ),
                ),
              Wrap(
                spacing: Insets.sm,
                runSpacing: Insets.sm,
                children: [
                  BusyButton(
                    label: 'Close reports',
                    busy: busy,
                    onPressed: onDismiss,
                  ),
                  OutlinedButton(
                    onPressed: busy ? null : onEdit,
                    child: const Text('Edit listing'),
                  ),
                  TextButton(
                    onPressed: busy ? null : onTakeDown,
                    child: const Text('Take down'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

/// A reason is required: it is what the contributor sees and acts on.
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.bidet});

  final Bidet bidet;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();

  static const _common = [
    'Already listed',
    'Needs clearer directions',
    'Could not verify it exists',
    'Not open to the public',
    'It has closed',
  ];

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.bidet.status == BidetStatus.approved
            ? 'Take this down?'
            : 'Send this back?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('The person who added "${widget.bidet.placeName}" will see '
                  'your reason and can fix and resend it.'),
              const SizedBox(height: Insets.md),
              Wrap(
                spacing: Insets.sm,
                children: [
                  for (final r in _common)
                    ActionChip(
                      label: Text(r),
                      onPressed: () => setState(() => _reason.text = r),
                    ),
                ],
              ),
              const SizedBox(height: Insets.md),
              TextField(
                controller: _reason,
                onChanged: (_) => setState(() {}),
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _reason.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, _reason.text.trim()),
            child: Text(widget.bidet.status == BidetStatus.approved
                ? 'Take down'
                : 'Send back'),
          ),
        ],
      );
}

class _CommentCard extends StatelessWidget {
  const _CommentCard(
    this.review, {
    super.key,
    required this.busy,
    required this.onJudge,
  });

  final Review review;
  final bool busy;
  final ValueChanged<bool> onJudge;

  @override
  Widget build(BuildContext context) => Card.outlined(
        margin: const EdgeInsets.only(bottom: Insets.lg),
        child: Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(review.placeName,
                        style: context.texts.titleMedium),
                  ),
                  ScorePill(review.rating.overall),
                ],
              ),
              Text(
                '${review.author}, ${timeAgo(review.createdAt, DateTime.now())}',
                style: context.texts.bodySmall,
              ),
              const SizedBox(height: Insets.md),
              Text(review.comment, style: context.texts.bodyLarge),
              const SizedBox(height: Insets.md),
              Wrap(
                spacing: Insets.sm,
                runSpacing: Insets.sm,
                children: [
                  FilledButton(
                    onPressed: busy ? null : () => onJudge(true),
                    child: const Text('Publish'),
                  ),
                  OutlinedButton(
                    onPressed: busy ? null : () => onJudge(false),
                    child: const Text('Do not publish'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}
