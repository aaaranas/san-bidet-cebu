import '../../core/app_scope.dart';
import '../../core/ui.dart';
import '../../data/bidet_repository.dart';
import '../../data/models/bidet.dart';
import '../../domain/relative_time.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';

/// First letter of a name on a colour that stays the same for that person.
class Initial extends StatelessWidget {
  const Initial(this.name, {super.key, this.radius = 20});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tones = [p.spray, p.seat, p.tabo, p.positive, p.caution];
    final color = tones[name.codeUnits.fold(0, (a, b) => a + b) % tones.length];
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: color,
        foregroundColor: context.colors.surface,
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: context.texts.titleMedium?.copyWith(
            color: context.colors.surface,
            fontSize: radius * 0.85,
          ),
        ),
      ),
    );
  }
}

/// One person's review. Keeps its own "helpful" state, so a tap shows at once
/// and is taken back if the server refuses.
class ReviewCard extends StatefulWidget {
  const ReviewCard(
    this.review, {
    super.key,
    required this.onNeedAccount,
    this.onOpen,
  });

  final Review review;

  /// Called instead of voting when nobody is signed in.
  final VoidCallback onNeedAccount;

  /// Shows which bidet it is about, and opens it.
  final VoidCallback? onOpen;

  @override
  State<ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<ReviewCard> {
  late Review _review = widget.review;
  bool _busy = false;

  @override
  void didUpdateWidget(ReviewCard old) {
    super.didUpdateWidget(old);
    if (old.review != widget.review) _review = widget.review;
  }

  Future<void> _vote() async {
    if (!context.session.isSignedIn) return widget.onNeedAccount();
    if (_busy) return;
    _busy = true;
    final before = _review;
    final repo = context.repo;
    setState(() => _review = before.withHelpful(!before.helpfulByMe));
    try {
      await repo.setHelpful(before.id, _review.helpfulByMe);
    } catch (e) {
      if (mounted) {
        setState(() => _review = before);
        toast(context, e is BidetFailure ? e.message : 'Could not save that.');
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _review;
    final c = context.colors;
    final open = widget.onOpen;
    return Pressable(
      depth: open == null ? 0 : 0.02,
      child: Material(
        color: c.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Radii.lg),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: InkWell(
                onTap: open,
                child: Padding(
                  padding:
                      const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, Insets.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Initial(r.author),
                          const SizedBox(width: Insets.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.isMine ? '${r.author} (you)' : r.author,
                                    style: context.texts.titleSmall),
                                Text(timeAgo(r.createdAt, DateTime.now()),
                                    style: context.texts.bodySmall),
                              ],
                            ),
                          ),
                          ScorePill(r.rating.overall),
                        ],
                      ),
                      const SizedBox(height: Insets.md),
                      if (open != null) ...[
                        Text(r.placeName, style: context.texts.titleMedium),
                        const SizedBox(height: Insets.xs),
                      ],
                      Text(r.comment, style: context.texts.bodyLarge),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.sm, 0, Insets.sm, Insets.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: r.isMine
                    ? Padding(
                        padding: const EdgeInsets.all(Insets.sm),
                        child: Text(
                          r.helpfulCount == 0
                              ? 'Your review'
                              : 'Your review helped ${r.helpfulCount}',
                          style: context.texts.bodySmall,
                        ),
                      )
                    : Semantics(
                        toggled: r.helpfulByMe,
                        child: TextButton.icon(
                          onPressed: _vote,
                          icon: Icon(r.helpfulByMe
                              ? Icons.thumb_up
                              : Icons.thumb_up_outlined),
                          label: Text(r.helpfulCount == 0
                              ? 'Helpful'
                              : 'Helpful (${r.helpfulCount})'),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ScorePill extends StatelessWidget {
  const ScorePill(this.score, {super.key});

  final double score;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Rated ${score.toStringAsFixed(1)} of 5',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(Radii.sm),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_rounded, size: 17, color: context.palette.star),
              const SizedBox(width: 3),
              Text(score.toStringAsFixed(1), style: context.texts.labelMedium),
            ],
          ),
        ),
      );
}
