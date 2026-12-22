/// Runs the app against an in-memory backend, so the interface can be tried
/// without Supabase:
///
///     flutter run -d chrome -t tool/demo.dart
///
/// Add `?role=member` or `?role=admin` to the address to start signed in.
///
/// The places are real but the bidets, ratings and hours are made up. Nothing
/// here is part of the released app.
library;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:san_bidet_cebu/app.dart';
import 'package:san_bidet_cebu/core/theme.dart';
import 'package:san_bidet_cebu/data/models/bidet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fakes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  usePathUrlStrategy();
  SemanticsBinding.instance.ensureSemantics();

  await AppTheme.loadFonts();

  final repo = FakeBidetRepository(_places())
    ..reports.add(
      BidetReport(
        id: 'r1',
        bidetId: 'parkmall',
        kind: ReportKind.values.first,
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        note: 'The hose has been missing since last week.',
        reporter: 'demo_reporter',
      ),
    );

  runApp(
    SanBidetApp(
      repo: repo,
      auth: FakeAuthRepository(
        user: switch (Uri.base.queryParameters['role']) {
          'admin' => FakeAuthRepository.moderator,
          'member' => FakeAuthRepository.member,
          _ => null,
        },
      ),
      prefs: await SharedPreferences.getInstance(),
      locationService:
          FakeLocationService(point: const LatLng(10.3170, 123.9050)),
    ),
  );
}

List<Bidet> _places() {
  final now = DateTime.now();
  DateTime ago(int days) => now.subtract(Duration(days: days));

  return [
    makeBidet(
      id: 'ayala',
      placeName: 'Ayala Center Cebu',
      floor: 'Level 3, beside the cinema',
      latitude: 10.3181,
      longitude: 123.9050,
      rating: 4.6,
      ratingCount: 38,
      hours: const OpeningHours.daily(600, 1260),
      amenities: {Amenity.stepFree, Amenity.soap, Amenity.tissue},
      confirmCount: 12,
      lastConfirmedAt: ago(3),
      submittedByUsername: 'tester',
    ),
    makeBidet(
      id: 'smcity',
      placeName: 'SM City Cebu',
      floor: 'Upper ground, north wing',
      type: BidetType.bidetSeat,
      latitude: 10.3115,
      longitude: 123.9180,
      rating: 4.2,
      ratingCount: 21,
      hours: const OpeningHours.daily(600, 1260),
      confirmCount: 4,
      lastConfirmedAt: ago(40),
    ),
    makeBidet(
      id: 'itpark',
      placeName: 'Cebu IT Park, The Walk',
      floor: 'Ground floor',
      latitude: 10.3303,
      longitude: 123.9067,
      rating: 3.8,
      ratingCount: 9,
      hours: const OpeningHours.allDay(),
      confirmCount: 2,
      lastConfirmedAt: ago(1),
    ),
    makeBidet(
      id: 'fuente',
      placeName: 'Fuente Osmeña Circle',
      floor: 'Public restroom',
      type: BidetType.tabo,
      latitude: 10.3103,
      longitude: 123.8936,
      rating: 2.9,
      ratingCount: 14,
      accessType: AccessType.public,
      feeNote: '₱5',
    ),
    makeBidet(
      id: 'seaside',
      placeName: 'SM Seaside City Cebu',
      floor: 'Level 2, Mountain Wing',
      type: BidetType.bidetSeat,
      latitude: 10.2819,
      longitude: 123.8812,
      rating: 4.8,
      ratingCount: 17,
      hours: const OpeningHours.daily(600, 1260),
      confirmCount: 7,
      lastConfirmedAt: ago(9),
    ),
    makeBidet(
      id: 'parkmall',
      placeName: 'Parkmall',
      floor: 'Ground floor, near the terminal',
      latitude: 10.3252,
      longitude: 123.9341,
      rating: 3.4,
      ratingCount: 5,
    ),
    makeBidet(
      id: 'airport',
      placeName: 'Mactan–Cebu International Airport',
      floor: 'Terminal 2 departures',
      type: BidetType.bidetSeat,
      latitude: 10.3133,
      longitude: 123.9796,
      rating: 4.7,
      ratingCount: 52,
      hours: const OpeningHours.allDay(),
      confirmCount: 20,
      lastConfirmedAt: ago(0),
    ),
    makeBidet(
      id: 'colon',
      placeName: 'Colon Street arcade',
      floor: '2nd floor',
      type: BidetType.tabo,
      latitude: 10.2969,
      longitude: 123.9000,
      accessType: AccessType.customer,
    ),
    makeBidet(
      id: 'pending1',
      placeName: 'Robinsons Galleria Cebu',
      floor: 'Level 1, food court',
      latitude: 10.3050,
      longitude: 123.9108,
      status: BidetStatus.pending,
      submittedBy: 'u1',
      submittedByUsername: 'tester',
      createdAt: ago(1),
    ),
    makeBidet(
      id: 'rejected1',
      placeName: 'Carbon Market',
      floor: 'Unit 2',
      type: BidetType.tabo,
      latitude: 10.2920,
      longitude: 123.8990,
      status: BidetStatus.rejected,
      rejectionReason: 'The pin is in the sea. Please move it onto the building.',
      submittedBy: 'u1',
      submittedByUsername: 'tester',
      createdAt: ago(6),
    ),
  ];
}
