import 'package:cached_network_image/cached_network_image.dart';

import '../core/app_scope.dart';
import '../core/ui.dart';
import '../data/models/bidet.dart';
import '../domain/bidet_query.dart';
import '../domain/geo.dart';
import '../services/place_actions.dart';
import 'common.dart';

/// Coloured tile with the icon for a bidet type.
class TypeBadge extends StatelessWidget {
  const TypeBadge(this.type, {super.key, this.size = 44});

  final BidetType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.forType(type);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(iconForType(type),
          color: context.palette.card, size: size * 0.52),
    );
  }
}

/// The score in the colour of its type, matching its pin on the map. Shows
/// the type's icon until somebody has rated it.
class ScoreTile extends StatelessWidget {
  const ScoreTile(this.bidet, {super.key, this.size = 58});

  final Bidet bidet;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!bidet.isRated) {
      return Semantics(
        label: 'Not rated',
        excludeSemantics: true,
        child: TypeBadge(bidet.type, size: size),
      );
    }
    final on = context.palette.card;
    final score = bidet.rating.toStringAsFixed(1);
    return Semantics(
      label: 'Rated $score of 5 by ${bidet.ratingCount}',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.palette.forType(bidet.type),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        // Material, because it is drawn in mid-air while pages change.
        child: Material(
          type: MaterialType.transparency,
          child: Text(
            score,
            textScaler: TextScaler.noScaling,
            style: context.texts.headlineSmall
                ?.copyWith(color: on, fontSize: size * 0.43),
          ),
        ),
      ),
    );
  }
}

/// Icon and words together, so nothing is conveyed by colour alone.
class Fact extends StatelessWidget {
  const Fact(this.icon, this.text, {super.key, this.color, this.strong = false});

  final IconData icon;
  final String text;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color ?? context.colors.onSurfaceVariant),
          const SizedBox(width: Insets.xs),
          Flexible(
            child: Text(
              text,
              style: context.texts.bodySmall?.copyWith(
                color: color,
                fontWeight: strong ? FontWeight.w700 : null,
              ),
            ),
          ),
        ],
      );
}

class OpenFact extends StatelessWidget {
  const OpenFact(this.hours, {super.key});

  final OpeningHours hours;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final (icon, color) = switch (hours.stateAt(now)) {
      OpenState.open => (Icons.schedule, context.palette.positive),
      OpenState.closingSoon => (Icons.timelapse, context.palette.caution),
      OpenState.closed => (Icons.do_not_disturb_on_outlined, context.colors.error),
      OpenState.unknown => (Icons.help_outline, null),
    };
    return Fact(icon, hours.describe(now), color: color, strong: color != null);
  }
}

/// How many ratings stand behind the score in a [ScoreTile] next to it.
class RatingFact extends StatelessWidget {
  const RatingFact(this.bidet, {super.key});

  final Bidet bidet;

  @override
  Widget build(BuildContext context) {
    final n = bidet.ratingCount;
    return bidet.isRated
        ? Fact(Icons.star_rounded, '$n rating${n == 1 ? '' : 's'}')
        : const Fact(Icons.star_outline_rounded, 'Not rated');
  }
}

/// One bidet in a list. Read out as a single sentence.
class BidetTile extends StatelessWidget {
  const BidetTile({
    super.key,
    required this.bidet,
    required this.onTap,
    this.meters,
    this.selected = false,
    this.trailing,
  });

  final Bidet bidet;
  final double? meters;
  final VoidCallback onTap;
  final bool selected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: selected
              ? context.colors.primaryContainer
              : context.palette.card,
          borderRadius: BorderRadius.circular(Radii.lg),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              Expanded(
                // Around the InkWell, so the tap action and the text end up on
                // one labelled node.
                child: MergeSemantics(
                  child: Semantics(
                    button: true,
                    selected: selected,
                    child: InkWell(
                      onTap: onTap,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: _content(context),
                      ),
                    ),
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      );

  Widget _content(BuildContext context) => Row(
        children: [
          ScoreTile(bidet),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bidet.placeName,
                  style: context.texts.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (bidet.floor.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    bidet.floor,
                    style: context.texts.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: Insets.md,
                  runSpacing: 2,
                  children: [
                    Fact(
                      iconForType(bidet.type),
                      bidet.type.label,
                      color: context.palette.forType(bidet.type),
                      strong: true,
                    ),
                    OpenFact(bidet.hours),
                    if (!bidet.isFree)
                      Fact(Icons.payments_outlined, bidet.feeLabel),
                  ],
                ),
              ],
            ),
          ),
          if (meters != null) ...[
            const SizedBox(width: Insets.sm),
            Text(
              Geo.formatDistance(meters!),
              style: context.texts.titleMedium,
            ),
          ],
        ],
      );
}

class SaveButton extends StatelessWidget {
  const SaveButton(this.bidet, {super.key});

  final Bidet bidet;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: context.saved,
        builder: (context, _) {
          final saved = context.saved.contains(bidet.id);
          return IconButton(
            tooltip: saved ? 'Remove from saved' : 'Save',
            isSelected: saved,
            icon: const Icon(Icons.bookmark_outline),
            selectedIcon: const Icon(Icons.bookmark),
            onPressed: () {
              final now = context.saved.toggle(bidet.id);
              toast(context, now ? 'Saved on this device.' : 'Removed from saved.');
            },
          );
        },
      );
}

class ShareButton extends StatelessWidget {
  const ShareButton(this.bidet, {super.key});

  final Bidet bidet;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Share',
        icon: const Icon(Icons.share_outlined),
        onPressed: () async {
          final copied = await const PlaceActions().share(bidet);
          if (copied && context.mounted) toast(context, 'Link copied.');
        },
      );
}

class DirectionsButton extends StatelessWidget {
  const DirectionsButton(this.bidet, {super.key});

  final Bidet bidet;

  @override
  Widget build(BuildContext context) => MainAction(child: FilledButton.icon(
        icon: const Icon(Icons.directions_walk),
        label: const Text('Directions'),
        onPressed: () async {
          final ok = await const PlaceActions().openDirections(bidet);
          if (!ok && context.mounted) {
            toast(context, 'Could not open a maps app on this device.');
          }
        },
      ));
}

class BidetPhoto extends StatelessWidget {
  const BidetPhoto(this.bidet, {super.key, this.height = 220, this.radius = Radii.lg});

  final Bidet bidet;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget frame(Widget child) => Container(
          height: height,
          color: c.surfaceContainer,
          alignment: Alignment.center,
          child: child,
        );
    return Semantics(
      image: true,
      label: 'Photo of the bidet at ${bidet.placeName}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CachedNetworkImage(
          imageUrl: bidet.imageUrl!,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          placeholder: (_, __) => frame(const SizedBox.shrink()),
          errorWidget: (_, __, ___) => frame(
            Text('Photo unavailable', style: context.texts.bodySmall),
          ),
        ),
      ),
    );
  }
}

/// Bidets with their distance from the user, if known.
List<Result> withDistance(BuildContext context, Iterable<Bidet> bidets) {
  final here = context.location.point;
  return [
    for (final b in bidets)
      (bidet: b, meters: here == null ? null : Geo.metersBetween(here, b.point)),
  ];
}
