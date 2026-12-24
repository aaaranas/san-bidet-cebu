import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/models/bidet.dart';
import '../../state/session_controller.dart';
import '../../widgets/bidet_bits.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/water.dart';
import 'review_card.dart';

/// What people are saying, who is mapping, and what still needs a rating.
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late final SessionController _session = context.session;
  List<Review>? _reviews;
  List<Contributor> _people = const [];
  bool _failed = false;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _userId = _session.user?.id;
    _session.addListener(_onSession);
    _load();
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    super.dispose();
  }

  /// Which votes and reviews are "mine" depends on who is signed in.
  void _onSession() {
    if (_session.user?.id == _userId) return;
    _userId = _session.user?.id;
    _load();
  }

  Future<void> _load() async {
    final repo = context.repo;
    try {
      final (reviews, people) =
          await (repo.fetchReviews(), repo.fetchTopContributors()).wait;
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _people = people;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(String bidetId) async {
    await context.push(Routes.bidet(bidetId));
    if (mounted) _load();
  }

  void _needAccount() => toast(
        context,
        'Sign in to say a review helped.',
        action: SnackBarAction(
          label: 'Sign in',
          onPressed: () => context.push(Routes.loginFrom(Routes.community)),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListenableBuilder(
          listenable: context.store,
          builder: (context, _) {
            final bidets = context.store.bidets;
            final unrated = [for (final b in bidets) if (!b.isRated) b];
            final side = [
              if (_people.isNotEmpty) ...[
                _TopContributors(_people),
                const SizedBox(height: Insets.xl),
              ],
              if (unrated.isNotEmpty) ...[
                _Unrated(unrated.take(5).toList(), onOpen: _open),
                const SizedBox(height: Insets.xl),
              ],
            ];
            return RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _Hero(bidets),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        Insets.lg, Insets.xl, Insets.lg, Insets.xxl),
                    child: context.isWide
                        ? ContentColumn(
                            maxWidth: 1040,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: _feed(context)),
                                const SizedBox(width: Insets.xxl),
                                Expanded(flex: 2, child: Column(children: side)),
                              ],
                            ),
                          )
                        : ContentColumn(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [...side, _feed(context)],
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      );

  Widget _feed(BuildContext context) {
    final reviews = _reviews;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Latest reviews'),
        const SizedBox(height: Insets.md),
        if (_failed)
          Notice(
            tone: Tone.danger,
            message: 'Could not load reviews.',
            action: OutlinedButton(
              onPressed: _load,
              child: const Text('Try again'),
            ),
          )
        else if (reviews == null)
          const Padding(
            padding: EdgeInsets.all(Insets.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (reviews.isEmpty)
          Notice(
            icon: Icons.rate_review_outlined,
            title: 'No reviews yet',
            message: 'Open a bidet you have used and tell others how it was.',
            action: FilledButton(
              onPressed: () => context.go(Routes.explore),
              child: const Text('Find one on the map'),
            ),
          )
        else
          for (final (i, r) in reviews.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Insets.md),
              child: SpringIn(
                once: 'feed-${r.id}',
                order: i,
                child: ReviewCard(
                  r,
                  key: ValueKey(r.id),
                  onOpen: () => _open(r.bidetId),
                  onNeedAccount: _needAccount,
                ),
              ),
            ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.bidets);

  final List<Bidet> bidets;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final ratings = bidets.fold(0, (n, b) => n + b.ratingCount);
    Widget stat(int n, String label) => MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RollingNumber(n.toDouble(),
                  style: context.texts.displaySmall?.copyWith(color: white)),
              Text(label,
                  style: context.texts.labelMedium?.copyWith(color: white)),
            ],
          ),
        );
    return Pool(
      ambient: true,
      scrim: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // Strong enough that white text passes AA even over a white glint.
        stops: [0, 0.22, 0.45, 0.7, 1],
        colors: [
          Color(0x00042B30),
          Color(0x1A042B30),
          Color(0x99042B30),
          Color(0xB3042B30),
          Color(0xBF042B30),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: ContentColumn(
            maxWidth: context.isWide ? 1040 : Insets.column,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Align(
                  alignment: Alignment.centerRight,
                  child: PoolPauseButton(),
                ),
                SizedBox(height: context.isWide ? 90 : 64),
                Semantics(
                  header: true,
                  child: Text(
                    'Rated by the people\nwho use them',
                    style: context.texts.displaySmall?.copyWith(color: white),
                  ),
                ),
                const SizedBox(height: Insets.lg),
                Wrap(
                  spacing: Insets.xxl,
                  runSpacing: Insets.sm,
                  children: [
                    stat(bidets.length, 'bidets mapped'),
                    stat(ratings, 'ratings given'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopContributors extends StatelessWidget {
  const _TopContributors(this.people);

  final List<Contributor> people;

  @override
  Widget build(BuildContext context) {
    String count(int n, String one) => '$n $one${n == 1 ? '' : 's'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Top contributors'),
        const SizedBox(height: Insets.sm),
        for (final (i, p) in people.indexed)
          SpringIn(
            once: 'top-${p.name}',
            order: i,
            child: MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text('${i + 1}', style: context.texts.titleLarge),
                    ),
                    Initial(p.name),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: context.texts.titleSmall),
                          Text(
                            [
                              if (p.bidets > 0) '${count(p.bidets, 'bidet')} added',
                              if (p.reviews > 0) count(p.reviews, 'review'),
                            ].join(', '),
                            style: context.texts.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Unrated extends StatelessWidget {
  const _Unrated(this.bidets, {required this.onOpen});

  final List<Bidet> bidets;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Be the first to rate'),
          const SizedBox(height: Insets.xs),
          for (final b in bidets)
            Pressable(child: BidetTile(bidet: b, onTap: () => onOpen(b.id))),
        ],
      );
}
