import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:san_bidet_cebu/data/models/bidet.dart';
import 'package:san_bidet_cebu/domain/bidet_query.dart';
import 'package:san_bidet_cebu/domain/geo.dart';
import 'package:san_bidet_cebu/domain/relative_time.dart';

import 'fakes.dart';

void main() {
  final noon = DateTime.utc(2026, 6, 1, 4); // 12:00 in Cebu
  const here = LatLng(10.3157, 123.8854);

  group('Geo', () {
    test('measures distance', () {
      // One degree of latitude on a 6,371 km sphere is 111.2 km.
      expect(
        Geo.metersBetween(const LatLng(10, 124), const LatLng(11, 124)),
        closeTo(111195, 200),
      );
    });

    test('formats distance and walking time', () {
      expect(Geo.formatDistance(345.6), '346 m');
      expect(Geo.formatDistance(1540), '1.5 km');
      expect(Geo.formatDistance(12400), '12 km');
      // 400 m x 1.3 / 80 = 6.5, rounded up.
      expect(Geo.walkMinutes(400), 7);
      expect(Geo.walkMinutes(0), 1);
      expect(Geo.walkMinutes(5000), isNull);
      expect(Geo.formatAway(5000), '5.0 km');
    });

    test('knows Cebu, outer islands included', () {
      expect(Geo.inCebu(here), isTrue);
      expect(Geo.inCebu(const LatLng(11.33, 124.11)), isTrue); // Malapascua
      expect(Geo.inCebu(const LatLng(10.65, 124.35)), isTrue); // Camotes
      expect(Geo.inCebu(const LatLng(14.6, 121)), isFalse); // Manila
    });
  });

  group('clusterPoints', () {
    List<Cluster<LatLng>> cluster(List<LatLng> p, double zoom) =>
        clusterPoints(p, at: (x) => x, zoom: zoom);
    const a = LatLng(10.3157, 123.8854);
    const b = LatLng(10.3160, 123.8857); // about 47 m away
    const far = LatLng(10.40, 123.99);

    test('groups what overlaps and separates it when zoomed in', () {
      expect(cluster([a, b, far], 13).map((c) => c.items.length), [2, 1]);
      expect(cluster([a, b, far], 19), hasLength(3));
    });

    test('never loses a point', () {
      final many = [
        for (var i = 0; i < 500; i++)
          LatLng(10.2 + (i * 7919 % 1000) / 4000, 123.8 + (i * 104729 % 1000) / 4000),
      ];
      for (final zoom in [8.0, 12.0, 15.5, 19.0]) {
        final total =
            cluster(many, zoom).fold(0, (n, c) => n + c.items.length);
        expect(total, 500, reason: 'zoom $zoom');
      }
    });

    test('handles nothing and identical points', () {
      expect(cluster([], 10), isEmpty);
      expect(cluster([a, a, a], 19).single.items, hasLength(3));
    });
  });

  group('BidetQuery', () {
    final near = makeBidet(id: 'near', placeName: 'Ayala Center', latitude: 10.3167);
    final far = makeBidet(
      id: 'far',
      latitude: 10.35,
      rating: 4.6,
      ratingCount: 3,
      type: BidetType.tabo,
      hours: const OpeningHours.daily(600, 1260),
      amenities: {Amenity.stepFree},
      createdAt: DateTime.utc(2026, 5, 1),
    );
    final paid = makeBidet(
      id: 'paid',
      latitude: 10.33,
      feeNote: '₱10',
      accessType: AccessType.customer,
      hours: const OpeningHours.daily(1080, 1200),
    );
    final all = [far, near, paid];

    List<String> ids(BidetQuery q, {LatLng? from = here}) =>
        [for (final r in q.apply(all, from: from, now: noon)) r.bidet.id];

    test('sorts by distance, rating or age', () {
      expect(ids(const BidetQuery()), ['near', 'paid', 'far']);
      expect(ids(const BidetQuery(sort: BidetSort.topRated)).first, 'far');
      expect(ids(const BidetQuery(sort: BidetSort.newest)).first, 'far');
    });

    test('still lists everything, newest first, without a location', () {
      expect(ids(const BidetQuery(), from: null), hasLength(3));
      expect(ids(const BidetQuery(), from: null).first, 'far');
    });

    test('each filter does what it says', () {
      expect(ids(const BidetQuery(openNow: true)), ['far']);
      expect(ids(const BidetQuery(freeOnly: true)), ['near', 'far']);
      expect(ids(const BidetQuery(publicOnly: true)), ['near', 'far']);
      expect(ids(const BidetQuery(stepFree: true)), ['far']);
      expect(ids(const BidetQuery(wellRated: true)), ['far']);
      expect(ids(const BidetQuery(types: {BidetType.tabo})), ['far']);
      expect(ids(const BidetQuery(freeOnly: true, openNow: true)), ['far']);
    });

    test('matches words in any order across fields', () {
      expect(ids(const BidetQuery(text: 'tabo sm')), ['far']);
      expect(ids(const BidetQuery(text: '  AYALA ')), ['near']);
      expect(ids(const BidetQuery(text: 'ayala tabo')), isEmpty);
    });

    test('clearing keeps the sort order', () {
      const q = BidetQuery(freeOnly: true, text: 'x', sort: BidetSort.topRated);
      expect(q.isFiltering, isTrue);
      expect(q.cleared().isFiltering, isFalse);
      expect(q.cleared().sort, BidetSort.topRated);
    });

    test('nearest skips what is known to be closed', () {
      final closed = makeBidet(
        id: 'closed',
        hours: const OpeningHours.daily(1080, 1200),
      );
      final results = const BidetQuery(sort: BidetSort.topRated)
          .apply([...all, closed], from: here, now: noon);
      expect(nearestUsable(results, noon)?.bidet.id, 'near');
      expect(nearestUsable(const [], noon), isNull);
    });
  });

  test('timeAgo', () {
    String ago(int days) => timeAgo(noon.subtract(Duration(days: days)), noon);
    expect(ago(0), 'today');
    expect(ago(1), '1 day ago');
    expect(ago(15), '2 weeks ago');
    expect(ago(65), '2 months ago');
    expect(ago(800), '2 years ago');
  });
}
