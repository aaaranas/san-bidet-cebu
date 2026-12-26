import '../../core/ui.dart';
import '../../data/models/bidet.dart';
import '../../domain/bidet_query.dart';
import '../../state/bidet_store.dart';
import '../../widgets/bidet_bits.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.floating = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// Over the map: needs a solid fill and a shadow to stand out.
  final bool floating;

  @override
  Widget build(BuildContext context) => Material(
        elevation: floating ? 8 : 0,
        shadowColor: const Color(0x800B1838),
        color: floating ? context.palette.floating : context.palette.card,
        borderRadius: BorderRadius.circular(30),
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search a mall, floor or type',
            fillColor: floating ? context.palette.floating : null,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: BorderSide(color: context.colors.primary, width: 2),
            ),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 10, right: 4),
              child: Icon(Icons.search, color: context.colors.primary),
            ),
            suffixIcon: ValueListenableBuilder(
              valueListenable: controller,
              builder: (_, value, __) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
            ),
          ),
        ),
      );
}

/// Filters as chips: one scrolling row on phones, wrapped in the side panel.
class FilterChips extends StatelessWidget {
  const FilterChips({
    super.key,
    required this.query,
    required this.onChanged,
    this.wrap = false,
  });

  final BidetQuery query;
  final ValueChanged<BidetQuery> onChanged;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final q = query;
    Widget chip(String label, IconData icon, bool on, BidetQuery next) =>
        FilterChip(
          label: Text(label),
          avatar:
              on ? null : Icon(icon, color: context.colors.onSurfaceVariant),
          // The tick replaces the icon, so "on" is not shown by colour alone.
          selected: on,
          backgroundColor: wrap ? null : context.palette.floating,
          elevation: wrap ? 0 : 4,
          shadowColor: const Color(0x660B1838),
          onSelected: (_) => onChanged(next),
        );

    final chips = [
      chip('Open now', Icons.schedule, q.openNow, q.copyWith(openNow: !q.openNow)),
      chip('Free', Icons.money_off, q.freeOnly, q.copyWith(freeOnly: !q.freeOnly)),
      chip('Step-free', Icons.accessible_forward, q.stepFree,
          q.copyWith(stepFree: !q.stepFree)),
      chip('No purchase needed', Icons.lock_open, q.publicOnly,
          q.copyWith(publicOnly: !q.publicOnly)),
      chip('Rated 4+', Icons.star_outline_rounded, q.wellRated,
          q.copyWith(wellRated: !q.wellRated)),
      for (final t in BidetType.values)
        chip(t.label, iconForType(t), q.types.contains(t), q.toggleType(t)),
    ];

    if (wrap) return Wrap(spacing: Insets.sm, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Insets.md),
      child: Row(
        children: [
          for (final c in chips)
            Padding(padding: const EdgeInsets.only(right: Insets.sm), child: c),
        ],
      ),
    );
  }
}

class RoundMapButton extends StatelessWidget {
  const RoundMapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.busy = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => Material(
        elevation: 8,
        shadowColor: const Color(0x800B1838),
        color: context.palette.floating,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          onPressed: busy ? null : onPressed,
          icon: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Icon(icon, color: context.colors.onSurface),
        ),
      );
}

/// Count, sort order and the "take me to the nearest" button.
class ResultsHeader extends StatelessWidget {
  const ResultsHeader({
    super.key,
    required this.count,
    required this.query,
    required this.onChanged,
    required this.onSort,
    required this.onNearest,
    required this.locating,
    required this.sort,
  });

  final int count;
  final BidetQuery query;
  final ValueChanged<BidetQuery> onChanged;
  final ValueChanged<BidetSort> onSort;
  final VoidCallback onNearest;

  /// The order on screen, which can differ from the one asked for.
  final BidetSort sort;
  final bool locating;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MainAction(
            child: BusyButton(
              label: 'Find the nearest bidet',
              icon: Icons.near_me,
              busy: locating,
              onPressed: onNearest,
            ),
          ),
          const SizedBox(height: Insets.md),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  '$count bidet${count == 1 ? '' : 's'}',
                  style: context.texts.headlineSmall,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (query.isFiltering)
                    Flexible(
                      child: TextButton(
                        onPressed: () => onChanged(query.cleared()),
                        child: const Text('Clear filters'),
                      ),
                    ),
                  PopupMenuButton<BidetSort>(
                    tooltip: 'Sort by',
                    initialValue: sort,
                    onSelected: onSort,
                    itemBuilder: (_) => [
                      for (final s in BidetSort.values)
                        PopupMenuItem(value: s, child: Text(s.label)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(sort.label, style: context.texts.labelMedium),
                          const Icon(Icons.expand_more, size: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: Insets.xs),
        ],
      );
}

/// The list below the map, including its loading, offline and empty states.
List<Widget> resultSlivers(
  BuildContext context, {
  required BidetStore store,
  required List<Result> results,
  required String? selectedId,
  required ValueChanged<Bidet> onSelect,
  required VoidCallback onClear,
  required VoidCallback onAdd,
}) {
  Widget fill(Widget child) => SliverToBoxAdapter(child: child);
  // Can be scrolled clear of the dock.
  Widget state(Widget child) => fill(Padding(
        padding: EdgeInsets.only(bottom: context.bottomInset),
        child: child,
      ));

  if (store.bidets.isEmpty && store.status == StoreStatus.loading) {
    return [
      fill(const Padding(
        padding: EdgeInsets.all(Insets.xxl),
        child: Center(child: CircularProgressIndicator()),
      )),
    ];
  }
  if (store.status == StoreStatus.failed) {
    return [
      state(EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load the map',
        message: 'Check your connection and try again.',
        action: FilledButton(
          onPressed: store.retry,
          child: const Text('Try again'),
        ),
      )),
    ];
  }

  return [
    if (store.status == StoreStatus.offline)
      fill(Padding(
        padding: const EdgeInsets.fromLTRB(
            Insets.lg, 0, Insets.lg, Insets.md),
        child: Notice(
          icon: Icons.cloud_off_outlined,
          tone: Tone.caution,
          message: 'You are seeing the last copy saved on this device.',
          action: OutlinedButton(
            onPressed: store.retry,
            child: const Text('Reconnect'),
          ),
        ),
      )),
    if (results.isEmpty)
      state(store.bidets.isEmpty
          ? EmptyState(
              icon: Icons.add_location_alt_outlined,
              title: 'No bidets mapped yet',
              message: 'Know one? Put the first pin on the map.',
              action: FilledButton(
                onPressed: onAdd,
                child: const Text('Add a bidet'),
              ),
            )
          : EmptyState(
              icon: Icons.search_off,
              title: 'Nothing matches',
              message: 'Try fewer filters. Many places have not had their '
                  'opening hours added yet.',
              action: FilledButton(
                onPressed: onClear,
                child: const Text('Clear filters'),
              ),
            ))
    else
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
            Insets.lg, 0, Insets.lg, Insets.xl + context.bottomInset),
        sliver: SliverList.builder(
          itemCount: results.length,
          itemBuilder: (_, i) => SpringIn(
            key: ValueKey(results[i].bidet.id),
            once: 'result-${results[i].bidet.id}',
            order: i,
            child: Pressable(
              child: BidetTile(
                bidet: results[i].bidet,
                meters: results[i].meters,
                selected: results[i].bidet.id == selectedId,
                onTap: () => onSelect(results[i].bidet),
              ),
            ),
          ),
        ),
      ),
  ];
}
