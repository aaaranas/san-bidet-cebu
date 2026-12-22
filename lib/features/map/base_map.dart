import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../core/app_config.dart';
import '../../core/ui.dart';
import 'map_style.dart';

/// Tiles and attribution shared by every map in the app.
class BaseMap extends StatelessWidget {
  const BaseMap({
    super.key,
    required this.options,
    this.controller,
    this.style = MapStyle.streets,
    this.layers = const [],
    this.attributionPadding = EdgeInsets.zero,
  });

  final MapOptions options;
  final MapController? controller;
  final MapStyle style;
  final List<Widget> layers;
  final EdgeInsets attributionPadding;

  static final _day = _tone(light: 1, color: 0.5, offset: 5);
  static final _night = _tone(light: -0.85, color: 0.25, offset: 240);

  /// Scales brightness by [light] and keeps [color] of the difference between
  /// each channel and that brightness. A negative [light] inverts the map while
  /// the sea stays blue.
  static ColorFilter _tone({
    required double light,
    required double color,
    required double offset,
  }) {
    const luma = [0.2126, 0.7152, 0.0722];
    return ColorFilter.matrix([
      for (var row = 0; row < 3; row++) ...[
        for (var col = 0; col < 3; col++)
          (light - color) * luma[col] + (row == col ? color : 0),
        0,
        offset,
      ],
      0, 0, 0, 1, 0,
    ]);
  }

  /// Tones the street map down so the pins stand out, and darkens every
  /// drawn map at night.
  static Widget toned(BuildContext context, MapStyle style, Widget child) {
    final night = Theme.of(context).brightness == Brightness.dark;
    final filter = night && style.followsTheme
        ? _night
        : style == MapStyle.streets
            ? _day
            : null;
    return filter == null
        ? child
        : ColorFiltered(colorFilter: filter, child: child);
  }

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: options,
      children: [
        for (final source in style.sources)
          toned(
            context,
            style,
            Opacity(
              opacity: source.opacity,
              child: TileLayer(
                key: ValueKey(source.url),
                urlTemplate: source.url,
                userAgentPackageName: AppConfig.tileUserAgent,
                maxNativeZoom: source.maxZoom,
                maxZoom: source.isLabels
                    ? source.maxZoom.toDouble()
                    : double.infinity,
              ),
            ),
          ),
        ...layers,
        Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: attributionPadding + const EdgeInsets.all(6),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  style.attribution,
                  style: context.texts.bodySmall?.copyWith(fontSize: 11),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The user's own position.
Marker userMarker(LatLng at) => Marker(
      point: at,
      width: 26,
      height: 26,
      child: Semantics(
        label: 'You are here',
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1A73E8),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6)],
          ),
        ),
      ),
    );

/// A teardrop pin whose tip marks the exact spot.
class PinShape extends StatelessWidget {
  const PinShape({
    super.key,
    required this.color,
    required this.icon,
    this.foreground = Colors.white,
    this.size = 40,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final double size;

  /// Total height for a head of [size].
  static double heightFor(double size) => size * 1.25;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(size, heightFor(size)),
        painter: _PinPainter(color, foreground),
        child: SizedBox(
          width: size,
          height: heightFor(size),
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, color: foreground, size: size * 0.5),
            ),
          ),
        ),
      );
}

class _PinPainter extends CustomPainter {
  const _PinPainter(this.color, this.border);

  final Color color;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 2;
    final center = Offset(size.width / 2, size.width / 2);
    final path = Path.combine(
      PathOperation.union,
      Path()..addOval(Rect.fromCircle(center: center, radius: r)),
      Path()
        ..moveTo(center.dx - r * 0.62, center.dy + r * 0.72)
        ..lineTo(center.dx, size.height - 1)
        ..lineTo(center.dx + r * 0.62, center.dy + r * 0.72)
        ..close(),
    );
    canvas
      ..drawShadow(path, Colors.black, 4, false)
      ..drawPath(path, Paint()..color = color)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = border,
      );
  }

  @override
  bool shouldRepaint(_PinPainter old) =>
      old.color != color || old.border != border;
}

/// A still picture of one spot, for details, forms and moderation.
class SpotMap extends StatelessWidget {
  const SpotMap({
    super.key,
    required this.point,
    this.height = 160,
    this.zoom = 16.5,
    this.icon = Icons.water_drop,
    this.color,
    this.onTap,
    this.label = 'Map of this location',
  });

  final LatLng point;
  final double height;
  final double zoom;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        button: onTap != null,
        onTap: onTap,
        excludeSemantics: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.md),
          child: SizedBox(
            height: height,
            child: Stack(
              children: [
                BaseMap(
                  // A new key moves the camera when the point changes.
                  key: ValueKey(point),
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: zoom,
                    interactionOptions:
                        const InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  layers: [
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 40,
                          height: PinShape.heightFor(40),
                          alignment: Alignment.topCenter,
                          child: PinShape(
                            color: color ?? context.colors.primary,
                            foreground: context.colors.onPrimary,
                            icon: icon,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (onTap != null)
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(onTap: onTap),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}
