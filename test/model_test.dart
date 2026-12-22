import 'package:flutter_test/flutter_test.dart';
import 'package:san_bidet_cebu/data/bidet_repository.dart';
import 'package:san_bidet_cebu/data/models/bidet.dart';

import 'fakes.dart';

void main() {
  group('Bidet', () {
    test('falls back safely on unknown or missing values', () {
      final b = Bidet.fromMap({
        'id': 'x',
        'type': 'nope',
        'access_type': 'nope',
        'amenities': ['soap', 'jacuzzi'],
        'latitude': 10,
      });
      expect(b.type, BidetType.sprayHose);
      expect(b.status, BidetStatus.pending);
      expect(b.accessType, AccessType.public);
      expect(b.amenities, {Amenity.soap});
      expect(b.latitude, 10.0);
      expect(b.hours.isKnown, isFalse);
    });

    test('reads the embedded contributor, or its absence', () {
      expect(
        Bidet.fromMap({'profiles': {'username': 'ana'}}).submittedByUsername,
        'ana',
      );
      expect(Bidet.fromMap({'profiles': null}).submittedByUsername, isNull);
    });

    test('survives a round trip through the offline copy', () {
      final b = makeBidet(
        rating: 4.5,
        ratingCount: 3,
        hours: const OpeningHours.daily(600, 1290),
        amenities: {Amenity.stepFree, Amenity.soap},
        feeNote: '₱10',
        lastConfirmedAt: DateTime.utc(2026, 5, 1),
      );
      expect(Bidet.fromMap(b.toRow()), b);
      expect(Bidet.fromMap(b.toRow()).hashCode, b.hashCode);
    });

    test('compares by value, amenities included', () {
      expect(makeBidet(), makeBidet());
      expect(makeBidet(rating: 3), isNot(makeBidet(rating: 4)));
      expect(makeBidet(amenities: {Amenity.soap}), isNot(makeBidet()));
    });

    test('insert payload never claims server-owned columns', () {
      final row = makeBidet(rating: 5, ratingCount: 999).toInsert(userId: 'u1');
      expect(row['submitted_by'], 'u1');
      expect(row['status'], 'pending');
      for (final key in ['id', 'created_at', 'rating', 'rating_count']) {
        expect(row.containsKey(key), isFalse, reason: key);
      }
    });

    test('edit payload clears emptied fields instead of skipping them', () {
      final row = makeBidet(feeNote: ' ').toDetails();
      expect(row.containsKey('fee_note'), isTrue);
      expect(row['fee_note'], isNull);
      expect(row.containsKey('image_url'), isTrue);
    });

    test('knows what counts as free', () {
      for (final free in [null, '', 'Free', ' none ', '0']) {
        expect(makeBidet(feeNote: free).isFree, isTrue, reason: '$free');
      }
      expect(makeBidet(feeNote: '₱10').isFree, isFalse);
    });
  });

  group('OpeningHours', () {
    // Cebu is UTC+8.
    DateTime cebu(int h, [int m = 0]) => DateTime.utc(2026, 6, 1, h - 8, m);
    const mall = OpeningHours.daily(10 * 60, 21 * 60);

    test('uses Cebu time whatever the device is set to', () {
      expect(mall.stateAt(cebu(9, 59)), OpenState.closed);
      expect(mall.stateAt(cebu(10)), OpenState.open);
      expect(mall.stateAt(cebu(10).toLocal()), OpenState.open);
      expect(mall.stateAt(cebu(20, 29)), OpenState.open);
      expect(mall.stateAt(cebu(20, 30)), OpenState.closingSoon);
      expect(mall.stateAt(cebu(21)), OpenState.closed);
    });

    test('handles closing after midnight', () {
      const bar = OpeningHours.daily(18 * 60, 2 * 60);
      expect(bar.stateAt(cebu(23)), OpenState.open);
      expect(bar.stateAt(cebu(25)), OpenState.open);
      expect(bar.stateAt(cebu(25, 45)), OpenState.closingSoon);
      expect(bar.stateAt(cebu(26)), OpenState.closed);
      expect(bar.stateAt(cebu(12)), OpenState.closed);
    });

    test('says so when it does not know', () {
      expect(const OpeningHours.unknown().stateAt(cebu(12)), OpenState.unknown);
      expect(const OpeningHours.allDay().stateAt(cebu(3)), OpenState.open);
      expect(
        OpeningHours.fromMap({'opens_at': '09:00:00'}).isKnown,
        isFalse,
        reason: 'half a schedule is no schedule',
      );
    });

    test('formats times', () {
      expect(OpeningHours.formatTime(0), '12 AM');
      expect(OpeningHours.formatTime(12 * 60 + 5), '12:05 PM');
      expect(mall.schedule, '10 AM – 9 PM daily');
      expect(mall.describe(cebu(8)), 'Closed · opens 10 AM');
    });
  });

  test('database errors become advice', () {
    expect(
      describeDatabaseError('23514', 'violates check "bidets_in_cebu"'),
      contains('outside Cebu'),
    );
    expect(describeDatabaseError('42501', 'x'), contains('not allowed'));
    expect(describeDatabaseError('XX', 'boom'), contains('boom'));
  });
}
