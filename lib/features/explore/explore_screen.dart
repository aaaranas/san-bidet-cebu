import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/models/bidet.dart';
import '../../domain/bidet_query.dart';
import '../../domain/geo.dart';
import '../../state/bidet_store.dart';
import '../../state/location_controller.dart';
import '../../widgets/bidet_bits.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../map/layers_sheet.dart';
import 'bidet_map.dart';
import 'explore_controls.dart';

/// Home. The map and list are the first thing anyone sees, with no landing
/// page in between.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _map = MapController();
  final _search = TextEditingController();
  final _sheet = DraggableScrollableController();

  BidetQuery _query = const BidetQuery();
  String? _selectedId;
  bool _centeredOnUser = false;
  bool _mapReady = false;
  bool _framed = false;

  static const _sheetLow = 0.3, _sheetMid = 0.48, _sheetHigh = 0.92;

  /// Width of the list that floats over the map on wide screens.
  static const _panel = 412.0;

  /// Read once in initState: dispose can no longer look it up.
  late final LocationController _location;

  @override
  void initState() {
    super.initState();
    _location = context.location..addListener(_centerOnFirstFix);
  }

  @override
  void dispose() {
    _location.removeListener(_centerOnFirstFix);
    _map.dispose();
    _search.dispose();
    _sheet.dispose();
    super.dispose();
  }

  /// Opens on the user's surroundings, once, and only if they are in Cebu.
  void _centerOnFirstFix() {
    final here = _location.point;
    if (!_mapReady || _centeredOnUser || here == null || !Geo.inCebu(here)) return;
    _centeredOnUser = true;
    if (_selectedId == null) _move(here, 15);
  }

  /// Until then, opens on the bidets themselves rather than an arbitrary
  /// centre: those around the city, or all of them if there are none there.
  void _frameBidets() {
    if (!mounted || !_mapReady || _framed || _centeredOnUser) return;
    final all = [for (final b in context.store.bidets) b.point];
    if (all.isEmpty) return;
    _framed = true;
    if (_selectedId != null) return;
    final city = [
      for (final p in all)
        if (Geo.metersBetween(p, Geo.cebuCity) < 15000) p,
    ];
    final covered = MediaQuery.sizeOf(context).height * _sheetMid;
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: city.isEmpty ? all : city,
        // The space left between the search bar and the list.
        padding: context.isWide
            ? const EdgeInsets.fromLTRB(_panel + 80, 90, 100, 60)
            : EdgeInsets.fromLTRB(36, 170, 90, covered + 16),
        maxZoom: 15,
      ),
    );
  }

  Future<void> _setSort(BidetSort sort) async {
    _setQuery(_query.copyWith(sort: sort));
    if (sort == BidetSort.nearest && _location.point == null) await _locate();
  }

  void _setQuery(BidetQuery q) {
    if (_search.text != q.text) _search.text = q.text;
    setState(() => _query = q);
  }

  void _move(LatLng point, double zoom) {
    // To the middle of the map that the list or the preview card leaves free.
    final offset =
        context.isWide ? const Offset(_panel / 2, 0) : const Offset(0, -120);
    _map.move(point, zoom, offset: offset);
  }

  void _select(Bidet bidet) {
    setState(() => _selectedId = bidet.id);
    final zoom = _map.camera.zoom;
    _move(bidet.point, zoom < 16 ? 16 : zoom);
  }

  void _deselect() {
    if (_selectedId != null) setState(() => _selectedId = null);
  }

  Future<LatLng?> _locate() async {
    final here = await _location.locate();
    if (here == null && mounted) {
      toast(context, _location.error?.message ?? 'Could not find you.');
    }
    return mounted ? here : null;
  }

  Future<void> _goToMe() async {
    final here = await _locate();
    if (here != null) _move(here, 16);
  }

  /// The one-tap answer for someone in a hurry. Respects active filters.
  Future<void> _goToNearest() async {
    final here = await _locate();
    if (here == null || !mounted) return;
    final now = DateTime.now();
    final found = nearestUsable(
      _query.apply(context.store.bidets, from: here, now: now),
      now,
    );
    if (found == null) {
      toast(context, 'No open bidet matches your filters.');
    } else {
      _select(found.bidet);
    }
  }

  void _openGroup(List<Bidet> bidets) => showModalBottomSheet<void>(
        context: context,
        // Above the dock.
        useRootNavigator: true,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(Insets.md),
              children: [
                Padding(
                  padding: const EdgeInsets.all(Insets.md),
                  child: SectionTitle('${bidets.length} bidets in this spot'),
                ),
                for (final r in withDistance(context, bidets))
                  BidetTile(
                    bidet: r.bidet,
                    meters: r.meters,
                    onTap: () {
                      Navigator.pop(ctx);
                      _select(r.bidet);
                    },
                  ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([context.store, _location, context.mapPrefs]),
        builder: (context, _) {
          if (!_framed) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _frameBidets());
          }
          final results = _query.apply(
            context.store.bidets,
            from: _location.point,
            now: DateTime.now(),
          );
          // Taken from the results, so a filter that hides the selected bidet
          // also closes its card.
          final selected =
              results.where((r) => r.bidet.id == _selectedId).firstOrNull;
          return Scaffold(
            // The keyboard overlays the map instead of squashing it.
            resizeToAvoidBottomInset: false,
            // Tab goes through the controls and the list before the pins.
            body: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: context.isWide
                  ? _wide(context, results, selected)
                  : _compact(context, results, selected),
            ),
          );
        },
      );

  Widget _buildMap(List<Result> results, Result? selected, {required EdgeInsets covered}) =>
      BidetMap(
        controller: _map,
        results: results,
        style: context.mapPrefs.style,
        selectedId: selected?.bidet.id,
        user: _location.point,
        showWalkRange: context.mapPrefs.walkRange,
        attributionPadding: covered,
        onSelect: _select,
        onOpenGroup: _openGroup,
        onTapEmpty: _deselect,
        // Not straight away: flutter_map still has its first size event to
        // send, with the camera as it was. Moving before that makes it drop
        // the new tiles and leaves the map blank.
        onReady: () => Timer(Duration.zero, () {
          if (!mounted) return;
          _mapReady = true;
          _centerOnFirstFix();
          _frameBidets();
        }),
      );

  Widget _preview(Result selected) => SpringIn(
        key: ValueKey(selected.bidet.id),
        from: const Offset(0, 90),
        scale: 0.92,
        child: BidetPreview(selected, onClose: _deselect),
      );

  /// Nothing could be loaded, so there is nothing to sort or be near.
  bool get _nothing => context.store.status == StoreStatus.failed;

  Widget _header(List<Result> results) => ResultsHeader(
        count: results.length,
        query: _query,
        onChanged: _setQuery,
        sort: _query.sortFor(_location.point),
        onSort: _setSort,
        onNearest: _goToNearest,
        locating: _location.isBusy,
      );

  List<Widget> _slivers(BuildContext context, List<Result> results) =>
      resultSlivers(
        context,
        store: context.store,
        results: results,
        selectedId: _selectedId,
        onSelect: _select,
        onClear: () => _setQuery(_query.cleared()),
        onAdd: () => context.push(Routes.add),
      );

  Widget _mapButtons() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoundMapButton(
            icon: Icons.layers_outlined,
            tooltip: 'Map layers',
            onPressed: () => LayersSheet.show(context),
          ),
          const SizedBox(height: Insets.sm),
          RoundMapButton(
            icon: Icons.my_location,
            tooltip: 'Go to my location',
            busy: _location.isBusy,
            onPressed: _goToMe,
          ),
        ],
      );

  /// One region of the screen in keyboard order, read in the order it is built.
  Widget _focusStop(double order, Widget child) => FocusTraversalOrder(
        order: NumericFocusOrder(order),
        child: FocusTraversalGroup(
          policy: WidgetOrderTraversalPolicy(),
          child: child,
        ),
      );

  Widget _wide(BuildContext context, List<Result> results, Result? selected) =>
      Stack(
        children: [
          Positioned.fill(
            child: _focusStop(
              4,
              _buildMap(
                results,
                selected,
                covered: const EdgeInsets.only(left: _panel + Insets.lg),
              ),
            ),
          ),
          Positioned(
            left: Insets.lg,
            top: Insets.lg,
            bottom: Insets.lg,
            width: _panel,
            child: _focusStop(1, Material(
              elevation: 12,
              shadowColor: const Color(0x800B1838),
              color: context.colors.surface,
              surfaceTintColor: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              borderRadius: BorderRadius.circular(Radii.xl),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                        Insets.lg, 20, Insets.lg, Insets.sm),
                    sliver: SliverList.list(
                      children: [
                        const Wordmark(size: 32),
                        const SizedBox(height: Insets.md),
                        SearchField(
                          controller: _search,
                          onChanged: (t) => _setQuery(_query.copyWith(text: t)),
                        ),
                        const SizedBox(height: Insets.md),
                        FilterChips(
                          query: _query,
                          onChanged: _setQuery,
                          wrap: true,
                        ),
                        const SizedBox(height: Insets.lg),
                        if (!_nothing) _header(results),
                      ],
                    ),
                  ),
                  ..._slivers(context, results),
                ],
              ),
            )),
          ),
          Positioned(
            top: Insets.lg,
            right: Insets.lg,
            child: _focusStop(3, _mapButtons()),
          ),
          if (selected != null)
            Positioned(
              left: _panel + Insets.lg * 2,
              right: Insets.lg,
              bottom: Insets.xxl,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _focusStop(2, _preview(selected)),
                ),
              ),
            ),
        ],
      );

  Widget _compact(BuildContext context, List<Result> results, Result? selected) =>
      LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned.fill(
              child: _focusStop(
                4,
                _buildMap(
                  results,
                  selected,
                  // Keeps the map credit clear of whatever covers the bottom.
                  covered: EdgeInsets.only(
                    bottom: selected == null
                        ? box.maxHeight * _sheetMid
                        : context.bottomInset +
                            MediaQuery.textScalerOf(context).scale(215),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: _focusStop(1, Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        Insets.md, Insets.md, Insets.md, Insets.sm),
                    child: SearchField(
                      controller: _search,
                      floating: true,
                      onChanged: (t) => _setQuery(_query.copyWith(text: t)),
                    ),
                  ),
                  FilterChips(query: _query, onChanged: _setQuery),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.all(Insets.md),
                      child: _mapButtons(),
                    ),
                  ),
                ],
              )),
            ),
            if (selected != null)
              Positioned(
                left: Insets.md,
                right: Insets.md,
                bottom: context.bottomInset + Insets.md,
                child: _focusStop(
                  2,
                  _preview(selected),
                ),
              )
            else
              _focusStop(2, _resultsSheet(context, results)),
          ],
        ),
      );

  Widget _resultsSheet(BuildContext context, List<Result> results) =>
      DraggableScrollableSheet(
        controller: _sheet,
        initialChildSize: _sheetMid,
        minChildSize: _sheetLow,
        maxChildSize: _sheetHigh,
        snap: true,
        snapSizes: const [_sheetMid],
        builder: (context, scroll) => Material(
          elevation: 16,
          shadowColor: const Color(0x800B1838),
          color: context.colors.surface,
          surfaceTintColor: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(Radii.xl)),
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
                  child: Column(
                    children: [
                      _SheetHandle(onTap: _toggleSheet),
                      if (!_nothing) _header(results),
                    ],
                  ),
                ),
              ),
              ..._slivers(context, results),
            ],
          ),
        ),
      );

  /// Lets the sheet be resized without a drag gesture.
  void _toggleSheet() {
    final target = _sheet.size > 0.6 ? _sheetLow : _sheetHigh;
    final duration = context.motion();
    duration == Duration.zero
        ? _sheet.jumpTo(target)
        : _sheet.animateTo(target, duration: duration, curve: Curves.easeOut);
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Expand or collapse the list',
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 28,
            width: double.infinity,
            child: Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: context.colors.outline,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
      );
}

/// What you need to decide on a bidet, without leaving the map.
class BidetPreview extends StatelessWidget {
  const BidetPreview(this.result, {super.key, required this.onClose});

  final Result result;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final b = result.bidet;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        elevation: 12,
        shadowColor: const Color(0x800B1838),
        color: context.palette.card,
        surfaceTintColor: Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.xl),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              Insets.lg, Insets.sm, Insets.sm, Insets.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: Insets.sm),
                    child: Hero(tag: 'badge-${b.id}', child: ScoreTile(b)),
                  ),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: Insets.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.placeName,
                            style: context.texts.titleLarge,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (b.floor.isNotEmpty)
                            Text(
                              b.floor,
                              style: context.texts.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ),
                  SaveButton(b),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: onClose,
                  ),
                ],
              ),
              const SizedBox(height: Insets.sm),
              Wrap(
                spacing: Insets.md,
                runSpacing: Insets.xs,
                children: [
                  if (result.meters != null)
                    Fact(
                      Icons.directions_walk,
                      Geo.formatAway(result.meters!),
                      strong: true,
                      color: context.colors.onSurface,
                    ),
                  OpenFact(b.hours),
                  RatingFact(b),
                  Fact(Icons.payments_outlined, b.feeLabel),
                  if (b.accessType != AccessType.public)
                    Fact(Icons.lock_outline, b.accessType.label),
                ],
              ),
              const SizedBox(height: Insets.md),
              Padding(
                padding: const EdgeInsets.only(right: Insets.sm),
                child: Row(
                  children: [
                    Expanded(child: DirectionsButton(b)),
                    const SizedBox(width: Insets.sm),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.push(Routes.bidet(b.id)),
                        child: const Text('Details'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
