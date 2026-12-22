import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Pure map maths: no plugins, so all of it is unit-testable.
abstract final class Geo {
  static const cebuCity = LatLng(10.3157, 123.8854);

  /// Cebu province with Bantayan, Malapascua and Camotes. Mirrors the
  /// `bidets_in_cebu` constraint (migration 0004).
  static bool inCebu(LatLng p) =>
      p.latitude >= 9.35 &&
      p.latitude <= 11.45 &&
      p.longitude >= 123.25 &&
      p.longitude <= 124.60;

  static double metersBetween(LatLng a, LatLng b) =>
      const Distance(calculator: Haversine()).as(LengthUnit.Meter, a, b);

  static String formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    final km = meters / 1000;
    return '${km < 10 ? km.toStringAsFixed(1) : km.round()} km';
  }

  /// Rough walking time: 80 m a minute, with 30% added because streets are not
  /// straight lines. Null beyond half an hour, when nobody is walking.
  static int? walkMinutes(double meters) {
    final minutes = math.max(1, (meters * 1.3 / 80).ceil());
    return minutes > 30 ? null : minutes;
  }

  static String formatAway(double meters) {
    final walk = walkMinutes(meters);
    final distance = formatDistance(meters);
    return walk == null ? distance : '$distance · about $walk min walk';
  }

  /// Position in Web Mercator pixels at [zoom].
  static math.Point<double> project(LatLng p, double zoom) {
    final scale = 256 * math.pow(2, zoom).toDouble();
    final sin = math.sin(p.latitude * math.pi / 180).clamp(-0.9999, 0.9999);
    return math.Point(
      (p.longitude + 180) / 360 * scale,
      (0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * scale,
    );
  }
}

class Cluster<T> {
  Cluster(this.items, this.center);

  final List<T> items;
  final LatLng center;

  bool get isSingle => items.length == 1;
}

/// Groups points closer than [radius] pixels at [zoom].
///
/// Greedy, using a grid with cells one radius wide so each point is only
/// compared with its neighbours. Input order decides who anchors a cluster, so
/// the result is stable for a stable list.
List<Cluster<T>> clusterPoints<T>(
  List<T> items, {
  required LatLng Function(T) at,
  required double zoom,
  double radius = 52,
}) {
  final grid = <(int, int), List<int>>{};
  final anchors = <math.Point<double>>[];
  final groups = <List<T>>[];

  for (final item in items) {
    final p = Geo.project(at(item), zoom);
    final cx = (p.x / radius).floor(), cy = (p.y / radius).floor();

    int? best;
    var bestDistance = radius;
    for (var x = cx - 1; x <= cx + 1; x++) {
      for (var y = cy - 1; y <= cy + 1; y++) {
        for (final i in grid[(x, y)] ?? const <int>[]) {
          final d = anchors[i].distanceTo(p);
          if (d < bestDistance) {
            best = i;
            bestDistance = d;
          }
        }
      }
    }

    if (best != null) {
      groups[best].add(item);
    } else {
      (grid[(cx, cy)] ??= []).add(groups.length);
      anchors.add(p);
      groups.add([item]);
    }
  }

  return [
    for (final g in groups)
      Cluster(
        g,
        LatLng(
          g.map((i) => at(i).latitude).reduce((a, b) => a + b) / g.length,
          g.map((i) => at(i).longitude).reduce((a, b) => a + b) / g.length,
        ),
      ),
  ];
}
