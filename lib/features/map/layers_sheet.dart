import 'package:flutter/foundation.dart' show kIsWeb;

import '../../core/app_config.dart';
import '../../core/app_scope.dart';
import '../../core/ui.dart';
import '../../domain/geo.dart';
import '../../widgets/common.dart';
import 'base_map.dart';
import 'map_style.dart';

/// Picks the map background, with a live preview of each, and the overlay.
class LayersSheet extends StatelessWidget {
  const LayersSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        // Above the dock.
        useRootNavigator: true,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const LayersSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final prefs = context.mapPrefs;
    // Fewer columns when the text is large, so labels are not squeezed.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('Map background'),
            const SizedBox(height: Insets.md),
            LayoutBuilder(
              builder: (context, box) {
                final columns = (box.maxWidth / (150 * scale)).floor().clamp(1, 4);
                final width =
                    (box.maxWidth - Insets.md * (columns - 1)) / columns;
                return Wrap(
                  spacing: Insets.md,
                  runSpacing: Insets.md,
                  children: [
                    for (final style in MapStyle.values)
                      SizedBox(
                        width: width,
                        child: _StyleCard(
                          style: style,
                          selected: style == prefs.style,
                          onTap: () => prefs.style = style,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: Insets.lg),
            const SectionTitle('Show on top'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('5-minute walking range'),
              subtitle: const Text(
                'Shades the area near each bidet. The gaps are where the map '
                'needs new ones.',
              ),
              value: prefs.walkRange,
              onChanged: (v) => prefs.walkRange = v,
            ),
          ],
        ),
      ),
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final MapStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: Material(
          color: selected ? c.primaryContainer : c.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            side: BorderSide(
              color: selected ? c.primary : c.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 84,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _Preview(style),
                      if (selected)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: CircleAvatar(
                            radius: 12,
                            backgroundColor: c.primary,
                            child:
                                Icon(Icons.check, size: 16, color: c.onPrimary),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(style.label, style: context.texts.titleSmall),
                      Text(style.hint, style: context.texts.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The real tiles of one spot in the city, so what you see is what you get.
class _Preview extends StatelessWidget {
  const _Preview(this.style);

  final MapStyle style;

  static const _zoom = 14;
  static final _tile = Geo.project(Geo.cebuCity, _zoom.toDouble());

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ColoredBox(
          color: context.colors.surfaceContainerHighest,
          child: BaseMap.toned(
            context,
            style,
            Stack(
              fit: StackFit.expand,
              children: [
                for (final source in style.sources)
                  Image.network(
                    source.url
                        .replaceFirst('{z}', '$_zoom')
                        .replaceFirst('{x}', '${_tile.x ~/ 256}')
                        .replaceFirst('{y}', '${_tile.y ~/ 256}'),
                    headers: kIsWeb
                        ? null
                        : const {'User-Agent': AppConfig.tileUserAgent},
                    fit: BoxFit.cover,
                    opacity: AlwaysStoppedAnimation(source.opacity),
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
      );
}
