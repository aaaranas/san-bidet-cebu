import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/ui.dart';
import '../../data/models/bidet.dart';
import '../../domain/bidet_query.dart';
import '../../domain/geo.dart';
import '../../widgets/motion.dart';
import '../map/base_map.dart';
import '../map/map_style.dart';

/// The main map: clustered pins, the user's position and, optionally, the area
/// within a short walk of each bidet.
class BidetMap extends StatelessWidget {
  const BidetMap({
    super.key,
    required this.controller,
    required this.results,
    required this.style,
    required this.onSelect,
    required this.onOpenGroup,
    required this.onTapEmpty,
    required this.onReady,
    this.selectedId,
    this.user,
    this.showWalkRange = false,
    this.attributionPadding = EdgeInsets.zero,
  });

  final MapController controller;
  final List<Result> results;
  final MapStyle style;
  final ValueChanged<Bidet> onSelect;

  /// Several bidets at the same spot, such as floors of one mall, which no
  /// amount of zooming can pull apart.
  final ValueChanged<List<Bidet>> onOpenGroup;
  final VoidCallback onTapEmpty;
  final VoidCallback onReady;
  final String? selectedId;
  final LatLng? user;
  final bool showWalkRange;
  final EdgeInsets attributionPadding;

  /// About five minutes on foot along real streets.
  static const walkRangeMeters = 300.0;

  @override
  Widget build(BuildContext context) {
    final primary = context.colors.primary;
    return BaseMap(
      controller: controller,
      style: style,
      attributionPadding: attributionPadding,
      options: MapOptions(
        initialCenter: Geo.cebuCity,
        initialZoom: 13,
        minZoom: 8,
        maxZoom: 19,
        onMapReady: onReady,
        onTap: (_, __) => onTapEmpty(),
        interactionOptions: const InteractionOptions(
          // Accidental rotation is disorienting and easy to do one-handed.
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      layers: [
        if (showWalkRange)
          CircleLayer(
            circles: [
              for (final r in results)
                CircleMarker(
                  point: r.bidet.point,
                  radius: walkRangeMeters,
                  useRadiusInMeter: true,
                  color: primary.withValues(alpha: 0.14),
                  borderColor: primary.withValues(alpha: 0.5),
                  borderStrokeWidth: 1,
                ),
            ],
          ),
        if (user != null) MarkerLayer(markers: [userMarker(user!)]),
        _Pins(
          bidets: [for (final r in results) r.bidet],
          selectedId: selectedId,
          onSelect: onSelect,
          onOpenGroup: onOpenGroup,
          controller: controller,
        ),
      ],
    );
  }
}

class _Pins extends StatelessWidget {
  const _Pins({
    required this.bidets,
    required this.selectedId,
    required this.onSelect,
    required this.onOpenGroup,
    required this.controller,
  });

  final List<Bidet> bidets;
  final String? selectedId;
  final ValueChanged<Bidet> onSelect;
  final ValueChanged<List<Bidet>> onOpenGroup;
  final MapController controller;

  void _openCluster(Cluster<Bidet> cluster, double zoom) {
    final spread = cluster.items
        .map((b) => Geo.metersBetween(cluster.center, b.point))
        .reduce((a, b) => a > b ? a : b);
    if (spread < 25 || zoom >= 18) {
      onOpenGroup(cluster.items);
      return;
    }
    controller.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final b in cluster.items) b.point],
        padding: const EdgeInsets.fromLTRB(70, 160, 70, 300),
        maxZoom: 18.5,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Half-zoom steps, so pins do not regroup on every frame of a pinch.
    final zoom = (MapCamera.of(context).zoom * 2).round() / 2;
    final selected = bidets.where((b) => b.id == selectedId).firstOrNull;
    final clusters = clusterPoints(
      [for (final b in bidets) if (b.id != selectedId) b],
      at: (b) => b.point,
      zoom: zoom,
    );

    return MarkerLayer(
      markers: [
        for (final c in clusters)
          if (c.isSingle)
            _pin(context, c.items.single)
          else
            Marker(
              key: ValueKey('cluster-${c.items.first.id}'),
              point: c.center,
              width: 50,
              height: 50,
              child: _ClusterDot(
                count: c.items.length,
                onTap: () => _openCluster(c, zoom),
              ),
            ),
        if (selected != null) _pin(context, selected, selected: true),
      ],
    );
  }

  Marker _pin(BuildContext context, Bidet b, {bool selected = false}) {
    final c = context.colors;
    final size = selected ? 54.0 : 42.0;
    final closed = b.hours.stateAt(DateTime.now()) == OpenState.closed;
    return Marker(
      key: ValueKey('pin-${b.id}'),
      point: b.point,
      width: size,
      height: PinShape.heightFor(size),
      alignment: Alignment.topCenter,
      child: Semantics(
        button: true,
        selected: selected,
        label: '${b.placeName}, ${b.type.label}${closed ? ', closed now' : ''}',
        onTap: () => onSelect(b),
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => onSelect(b),
            child: Opacity(
              opacity: closed && !selected ? 0.65 : 1,
              child: SpringIn(
                // Its own identity, so choosing a pin makes it bounce.
                key: ValueKey(selected),
                once: selected ? null : 'pin-${b.id}',
                from: const Offset(0, -24),
                scale: 0.5,
                child: _Ripples(
                  show: selected,
                  child: PinShape(
                    size: size,
                    icon: iconForType(b.type),
                    color: selected
                        ? c.inverseSurface
                        : context.palette.forType(b.type),
                    foreground: selected ? c.onInverseSurface : c.surface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClusterDot extends StatelessWidget {
  const _ClusterDot({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '$count bidets here',
      onTap: onTap,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.primary,
              shape: BoxShape.circle,
              border: Border.all(color: c.surface, width: 3),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
            ),
            child: Text(
              '$count',
              textScaler: TextScaler.noScaling,
              style: context.texts.titleSmall?.copyWith(color: c.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rings spreading on the ground from the tip of a pin just chosen.
class _Ripples extends StatelessWidget {
  const _Ripples({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) => !show || context.motion() == Duration.zero
      ? child
      : TweenAnimationBuilder(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 2400),
          child: child,
          builder: (context, t, child) => CustomPaint(
            painter: _RipplePainter(t, context.palette.spray),
            child: child,
          ),
        );
}

class _RipplePainter extends CustomPainter {
  const _RipplePainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (var ring = 0; ring < 3; ring++) {
      final age = (t * 1.6 - ring * 0.3).clamp(0.0, 1.0);
      if (age == 0 || age == 1) continue;
      final width = 12 + 110 * Curves.easeOutCubic.transform(age);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width / 2, size.height),
          width: width,
          height: width * 0.42,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * (1 - age) + 0.5
          ..color = color.withValues(alpha: 0.85 * (1 - age)),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t || old.color != color;
}
