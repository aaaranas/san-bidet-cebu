import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/bidet_repository.dart';
import '../../data/models/bidet.dart';
import '../../domain/geo.dart';
import '../../domain/relative_time.dart';
import '../../services/place_actions.dart';
import '../../widgets/bidet_bits.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/water.dart';
import '../community/review_card.dart';
import '../map/base_map.dart';
import 'feedback_sheets.dart';

class BidetDetailScreen extends StatefulWidget {
  const BidetDetailScreen({super.key, required this.bidetId});

  final String bidetId;

  @override
  State<BidetDetailScreen> createState() => _BidetDetailScreenState();
}

class _BidetDetailScreenState extends State<BidetDetailScreen> {
  Bidet? _bidet;
  BidetRating? _myRating;

  /// Null until loaded, or if they could not be.
  List<Review>? _reviews;
  bool _failed = false;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    // Paint at once from what is already loaded, then fetch the full record.
    _bidet = context.store.byId(widget.bidetId);
    _load();
  }

  Future<void> _load() async {
    final repo = context.repo;
    final signedIn = context.session.isSignedIn;
    try {
      final bidet = await repo.fetchById(widget.bidetId);
      if (mounted) {
        setState(() {
          _bidet = bidet;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
    try {
      final reviews = await repo.fetchReviews(bidetId: widget.bidetId);
      if (mounted) setState(() => _reviews = reviews);
    } catch (_) {
      // Worth no error on a page that is useful without them.
    }
    if (!signedIn) return;
    try {
      final mine = await repo.fetchMyRating(widget.bidetId);
      if (mounted) setState(() => _myRating = mine);
    } catch (_) {
      // The page is complete without it; the form just starts blank.
    }
  }

  /// Sends a signed-out person to sign in and back here. True if signed in.
  bool _requireAccount(String why) {
    if (context.session.isSignedIn) return true;
    toast(
      context,
      why,
      action: SnackBarAction(
        label: 'Sign in',
        onPressed: () =>
            context.push(Routes.loginFrom(Routes.bidet(widget.bidetId))),
      ),
    );
    return false;
  }

  Future<void> _rate() async {
    if (!_requireAccount('Sign in to rate, so each person counts once.')) return;
    final rating = await showRatingSheet(context, _myRating);
    if (rating == null || !mounted) return;
    final repo = context.repo;
    await _attempt(() => repo.rate(widget.bidetId, rating),
        done: rating.comment.isEmpty || rating.comment == _myRating?.comment
            ? 'Thanks. Your rating is saved.'
            : 'Thanks. Your scores count now. A moderator will check your '
                'comment first.');
  }

  Future<void> _confirm() async {
    if (!_requireAccount('Sign in to confirm this bidet.')) return;
    final repo = context.repo;
    setState(() => _confirming = true);
    await _attempt(() => repo.confirm(widget.bidetId),
        done: 'Thanks. That keeps the map fresh.');
    if (mounted) setState(() => _confirming = false);
  }

  Future<void> _report() async {
    if (!_requireAccount('Sign in to report a problem.')) return;
    final report = await showReportSheet(context);
    if (report == null || !mounted) return;
    final repo = context.repo;
    await _attempt(
      () => repo.report(widget.bidetId, report.kind, report.note),
      done: 'Thanks. A moderator will take a look.',
    );
  }

  Future<void> _attempt(
    Future<void> Function() action, {
    required String done,
  }) async {
    try {
      await action();
      if (!mounted) return;
      toast(context, done);
      await _load();
    } catch (e) {
      if (!mounted) return;
      toast(
        context,
        e is BidetFailure ? e.message : 'That did not go through. Try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bidet = _bidet;
    final session = context.session;
    final mine = bidet != null &&
        bidet.submittedBy != null &&
        bidet.submittedBy == session.user?.id;
    final canEdit = bidet != null &&
        (session.isAdmin || (mine && bidet.status != BidetStatus.approved));

    final actions = [
      if (canEdit)
        IconButton(
          tooltip: 'Edit',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () async {
            await context.push(Routes.editBidet(bidet.id));
            if (mounted) _load();
          },
        ),
      if (bidet != null) ...[
        SaveButton(bidet),
        if (bidet.status == BidetStatus.approved) ShareButton(bidet),
      ],
    ];
    // Solid buttons, since they sit on a photo or a map.
    final solid = IconButton.styleFrom(
      backgroundColor: context.palette.card,
      foregroundColor: context.colors.onSurface,
    );
    final bar = SliverAppBar(
      pinned: true,
      leadingWidth: 68,
      leading: Center(
        child: BackButton(
          style: solid,
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.explore),
        ),
      ),
      actions: [
        for (final a in actions)
          Padding(
            padding: const EdgeInsets.only(right: Insets.sm),
            child: IconButtonTheme(
              data: IconButtonThemeData(style: solid),
              child: a,
            ),
          ),
        const SizedBox(width: Insets.sm),
      ],
      expandedHeight: bidet == null || context.isWide ? null : 300,
      flexibleSpace: bidet == null || context.isWide
          ? null
          : FlexibleSpaceBar(
              // It also fills the space behind the status bar.
              background: _banner(
                  bidet, 300 + MediaQuery.paddingOf(context).top, 0),
            ),
    );

    return Scaffold(
      // Always in reach on phones, however far down the reviews someone is.
      bottomNavigationBar: bidet == null || context.isWide
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(Insets.md),
              child: Row(children: [Expanded(child: DirectionsButton(bidet))]),
            ),
      body: ListenableBuilder(
        listenable: context.location,
        builder: (context, _) => RefreshIndicator(
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              bar,
              if (bidet != null)
                SliverToBoxAdapter(child: _content(context, bidet))
              else
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _failed
                      ? EmptyState(
                          icon: Icons.search_off,
                          title: 'Bidet not found',
                          message: 'It may have been taken down, or you may be '
                              'offline.',
                          action: FilledButton(
                            onPressed: () => context.go(Routes.explore),
                            child: const Text('Back to the map'),
                          ),
                        )
                      : const Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The photo, or the map if there is none.
  Widget _banner(Bidet bidet, double height, double radius) =>
      bidet.imageUrl != null
          ? BidetPhoto(bidet, height: height, radius: radius)
          : _spotMap(bidet, height, radius);

  Widget _spotMap(Bidet bidet, double height, double radius) => SpotMap(
        point: bidet.point,
        height: height,
        radius: radius,
        icon: iconForType(bidet.type),
        color: context.palette.forType(bidet.type),
        label: 'Map of ${bidet.placeName}. Opens directions.',
        onTap: () => const PlaceActions().openDirections(bidet),
      );

  Widget _content(BuildContext context, Bidet bidet) {
    const gap = SizedBox(height: Insets.lg);
    final wide = context.isWide;
    final left = [
      if (bidet.status != BidetStatus.approved) ...[_StatusNotice(bidet), gap],
      if (wide) ...[
        _banner(bidet, 340, Radii.xl),
        const SizedBox(height: Insets.xl),
      ],
      _Headline(bidet),
      gap,
      if (wide) ...[
        SizedBox(width: double.infinity, child: DirectionsButton(bidet)),
        gap,
      ],
      _facts(context, bidet),
    ];
    final right = [
      if (bidet.status == BidetStatus.approved) ...[
        _Ratings(bidet, mine: _myRating, onRate: _rate),
        gap,
        _Freshness(bidet, busy: _confirming, onConfirm: _confirm),
        _Reviews(
          _reviews ?? const [],
          mine: _myRating,
          onNeedAccount: () =>
              _requireAccount('Sign in to say a review helped.'),
        ),
        gap,
      ],
      if (bidet.imageUrl != null) ...[_spotMap(bidet, 180, Radii.lg), gap],
      Text(
        [
          'Added ${formatDate(bidet.createdAt)}',
          if (bidet.submittedByUsername != null)
            'by ${bidet.submittedByUsername}',
        ].join(' '),
        style: context.texts.bodySmall,
      ),
      if (bidet.status == BidetStatus.approved)
        TextButton.icon(
          onPressed: _report,
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Report a problem'),
        ),
    ];

    Widget column(List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          Insets.lg, Insets.xl, Insets.lg, Insets.xxl),
      child: wide
          ? ContentColumn(
              maxWidth: 1080,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: column(left)),
                  const SizedBox(width: Insets.xl),
                  Expanded(child: column(right)),
                ],
              ),
            )
          : ContentColumn(child: column([...left, gap, ...right])),
    );
  }

  Widget _facts(BuildContext context, Bidet b) {
    final schedule = b.hours.schedule;
    final note = b.hoursNote ?? '';
    return Panel(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Good to know'),
        const SizedBox(height: Insets.sm),
        _FactRow(iconForType(b.type), 'Type', '${b.type.label}. ${b.type.hint}.'),
        _FactRow(Icons.lock_open, 'Who can use it', b.accessType.label),
        _FactRow(Icons.payments_outlined, 'Cost', b.feeLabel),
        _FactRow(
          Icons.schedule,
          'Hours',
          [if (schedule != null) schedule, if (note.isNotEmpty) note]
              .join('\n')
              .ifEmpty('Not listed yet'),
        ),
        if (b.amenities.isNotEmpty) ...[
          const SizedBox(height: Insets.md),
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.sm,
            children: [
              for (final a in b.amenities)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: Insets.md, vertical: Insets.sm),
                  decoration: BoxDecoration(
                    color: context.colors.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    a.label,
                    style: context.texts.labelMedium?.copyWith(
                        color: context.colors.onPrimaryContainer),
                  ),
                ),
            ],
          ),
        ],
      ],
    ));
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _Headline extends StatelessWidget {
  const _Headline(this.bidet);

  final Bidet bidet;

  @override
  Widget build(BuildContext context) {
    final here = context.location.point;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Hero(tag: 'badge-${bidet.id}', child: ScoreTile(bidet, size: 68)),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Semantics(
                header: true,
                child:
                    Text(bidet.placeName, style: context.texts.displaySmall),
              ),
            ),
          ],
        ),
        if (bidet.floor.isNotEmpty) ...[
          const SizedBox(height: Insets.md),
          Text(
            bidet.floor,
            style: context.texts.bodyLarge
                ?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: Insets.md),
        Wrap(
          spacing: Insets.lg,
          runSpacing: Insets.sm,
          children: [
            OpenFact(bidet.hours),
            RatingFact(bidet),
            if (here != null)
              Fact(
                Icons.directions_walk,
                Geo.formatAway(Geo.metersBetween(here, bidet.point)),
              ),
          ],
        ),
      ],
    );
  }
}

class _StatusNotice extends StatelessWidget {
  const _StatusNotice(this.bidet);

  final Bidet bidet;

  @override
  Widget build(BuildContext context) => bidet.status == BidetStatus.pending
      ? const Notice(
          tone: Tone.caution,
          title: 'Waiting for review',
          message: 'Only you and the moderators can see this for now.',
        )
      : Notice(
          tone: Tone.danger,
          title: 'Not published',
          message: bidet.rejectionReason ?? 'A moderator turned this down.',
        );
}

class _FactRow extends StatelessWidget {
  const _FactRow(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Insets.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 24, color: context.colors.primary),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: context.texts.bodySmall),
                    Text(value, style: context.texts.titleSmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// How recently someone found it there and working. Restrooms close and break,
/// so an old listing with no word since is worth less than it looks.
class _Freshness extends StatelessWidget {
  const _Freshness(this.bidet, {required this.busy, required this.onConfirm});

  final Bidet bidet;
  final bool busy;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final last = bidet.lastConfirmedAt;
    final fresh = last != null && now.difference(last).inDays < 90;
    final people =
        bidet.confirmCount == 1 ? '1 person' : '${bidet.confirmCount} people';
    return Notice(
      tone: fresh ? Tone.positive : Tone.neutral,
      icon: fresh ? Icons.verified_outlined : Icons.help_outline,
      title: last == null
          ? 'Nobody has confirmed this yet'
          : 'Confirmed ${timeAgo(last, now)}',
      message: last == null
          ? 'Been here? Let others know it is there and working.'
          : '$people found it there and working.',
      action: OutlinedButton.icon(
        onPressed: busy ? null : onConfirm,
        icon: const Icon(Icons.thumb_up_outlined),
        label: const Text('It is here and works'),
      ),
    );
  }
}

class _Ratings extends StatelessWidget {
  const _Ratings(this.bidet, {required this.mine, required this.onRate});

  final Bidet bidet;
  final BidetRating? mine;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final n = bidet.ratingCount;
    return Panel(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Ratings',
          trailing: TextButton(
            onPressed: onRate,
            child: Text(mine == null ? 'Rate it' : 'Change my rating'),
          ),
        ),
        if (!bidet.isRated)
          Text('No ratings yet. Yours would be the first.',
              style: context.texts.bodyMedium)
        else ...[
          const SizedBox(height: Insets.sm),
          Row(
            children: [
              WaterOrb(level: bidet.rating / 5, size: 124),
              const SizedBox(width: Insets.xl),
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RollingNumber(
                        bidet.rating,
                        decimals: 1,
                        style: context.texts.displaySmall
                            ?.copyWith(fontSize: 64, height: 1),
                      ),
                      const SizedBox(height: Insets.xs),
                      Text('of 5, from $n rating${n == 1 ? '' : 's'}',
                          style: context.texts.bodyMedium),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          for (final (label, value) in [
            ('Cleanliness', bidet.cleanlinessRating),
            ('Water pressure', bidet.pressureRating),
            ('Ease of access', bidet.accessibilityRating),
            ('Privacy', bidet.privacyRating),
          ])
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(bottom: Insets.md),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(label, style: context.texts.bodyMedium),
                        ),
                        Text(value.toStringAsFixed(1),
                            style: context.texts.labelMedium),
                      ],
                    ),
                    const SizedBox(height: Insets.xs),
                    ExcludeSemantics(
                      child: TweenAnimationBuilder(
                        tween: Tween(begin: 0.0, end: value / 5),
                        duration: context.motion(1100),
                        curve: Curves.easeOutQuart,
                        builder: (context, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 10,
                          borderRadius: BorderRadius.circular(5),
                          color: context.colors.primary,
                          backgroundColor: context.colors.primaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    ));
  }
}

class _Reviews extends StatefulWidget {
  const _Reviews(this.reviews, {required this.mine, required this.onNeedAccount});

  final List<Review> reviews;
  final BidetRating? mine;
  final VoidCallback onNeedAccount;

  @override
  State<_Reviews> createState() => _ReviewsState();
}

class _ReviewsState extends State<_Reviews> {
  static const _short = 3;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final reviews = widget.reviews;
    final mine = widget.mine;
    final waiting = mine != null &&
        mine.comment.isNotEmpty &&
        mine.commentStatus != BidetStatus.approved;
    if (reviews.isEmpty && !waiting) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
              reviews.isEmpty ? 'Reviews' : 'Reviews (${reviews.length})'),
          const SizedBox(height: Insets.md),
          if (waiting)
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: Notice(
                tone: mine.commentStatus == BidetStatus.pending
                    ? Tone.caution
                    : Tone.neutral,
                title: mine.commentStatus == BidetStatus.pending
                    ? 'Your comment is waiting for a moderator'
                    : 'A moderator did not publish your comment',
                message: mine.comment,
              ),
            ),
          for (final r in _all ? reviews : reviews.take(_short))
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: ReviewCard(
                r,
                key: ValueKey(r.id),
                onNeedAccount: widget.onNeedAccount,
              ),
            ),
          if (!_all && reviews.length > _short)
            OutlinedButton(
              onPressed: () => setState(() => _all = true),
              child: Text('Show all ${reviews.length} reviews'),
            ),
        ],
      ),
    );
  }
}
