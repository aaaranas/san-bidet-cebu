import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:san_bidet_cebu/app.dart';
import 'package:san_bidet_cebu/core/ui.dart';
import 'package:san_bidet_cebu/data/auth_repository.dart';
import 'package:san_bidet_cebu/data/bidet_repository.dart';
import 'package:san_bidet_cebu/data/models/bidet.dart';
import 'package:san_bidet_cebu/domain/geo.dart';
import 'package:san_bidet_cebu/features/explore/explore_screen.dart';
import 'package:san_bidet_cebu/features/map/base_map.dart';
import 'package:san_bidet_cebu/features/map/map_style.dart';
import 'package:san_bidet_cebu/widgets/bidet_bits.dart';
import 'package:san_bidet_cebu/widgets/water.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Whole-app tests: the real router, state and screens over a fake backend.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    WidgetController.hitTestWarningShouldBeFatal = true;
    await AppTheme.loadFonts();
    await Water.load();
  });

  late FakeBidetRepository repo;
  late FakeAuthRepository auth;
  late FakeLocationService location;

  final near = makeBidet(
    id: 'near',
    placeName: 'Ayala Center',
    latitude: 10.3180,
    submittedBy: 'u1',
    submittedByUsername: 'tester',
    rating: 4.4,
    ratingCount: 5,
  );
  final far = makeBidet(
    id: 'far',
    placeName: 'Carbon Market',
    latitude: 10.2930,
    type: BidetType.tabo,
    feeNote: '₱5',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = FakeBidetRepository([far, near]);
    auth = FakeAuthRepository();
    location = FakeLocationService();
  });

  Future<void> open(
    WidgetTester tester, {
    String at = '/',
    Size size = const Size(400, 860),
    double textScale = 1,
    bool stillness = true,
  }) async {
    // Ambient water never settles, so most tests ask for reduced motion.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: stillness);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(SanBidetApp(
      key: UniqueKey(),
      repo: repo,
      auth: auth,
      prefs: await SharedPreferences.getInstance(),
      locationService: location,
      initialLocation: at,
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    // A focused field scrolls itself back into view, and a toast covers the
    // bottom of the page. Get both out of the way first.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  group('Explore', () {
    testWidgets('opens straight onto the map and list, no prompt', (tester) async {
      await open(tester);
      expect(find.text('2 bidets'), findsOneWidget);
      expect(find.text('Ayala Center'), findsOneWidget);
      expect(location.requests, 0, reason: 'must not ask unprompted');
    });

    testWidgets('frames every pin above the list', (tester) async {
      await open(tester);
      final list = tester.getTopLeft(find.text('Find the nearest bidet')).dy;
      for (final id in ['near', 'far']) {
        final pin = tester.getRect(find.byKey(ValueKey('pin-$id')));
        expect(pin.top, greaterThan(110), reason: 'under the filters');
        expect(pin.bottom, lessThan(list), reason: 'under the list');
      }
    });

    testWidgets('only claims "Nearest" once it knows where', (tester) async {
      await open(tester);
      expect(find.text('Nearest'), findsNothing);
      location.point = Geo.cebuCity;
      await tester.tap(find.text('Newest'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nearest'));
      await tester.pumpAndSettle();
      expect(location.requests, 1);
      expect(find.text('Nearest'), findsOneWidget);
    });

    testWidgets('offers every map background and remembers the choice',
        (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Map layers'));
      await tester.pumpAndSettle();
      for (final style in MapStyle.values) {
        expect(find.text(style.label), findsOneWidget);
      }
      await tapText(tester, 'Hybrid');

      await open(tester);
      final map = tester.widget<BaseMap>(find.byType(BaseMap));
      expect(map.style, MapStyle.hybrid);
      expect(find.textContaining('Maxar'), findsOneWidget);
    });

    testWidgets('the layers sheet fits large text and labels its options',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, size: const Size(320, 640), textScale: 2);
      await tester.tap(find.byTooltip('Map layers'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('filters the list', (tester) async {
      await open(tester);
      await tester.tap(find.widgetWithText(FilterChip, 'Free'));
      await tester.pumpAndSettle();
      expect(find.text('1 bidet'), findsOneWidget);
      expect(find.text('Carbon Market'), findsNothing);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('2 bidets'), findsOneWidget);
    });

    testWidgets('finds the nearest and shows how to get there', (tester) async {
      location.point = Geo.cebuCity;
      await open(tester);
      await tester.tap(find.text('Find the nearest bidet'));
      await tester.pumpAndSettle();
      final card = find.byType(BidetPreview);
      expect(find.descendant(of: card, matching: find.text('Ayala Center')),
          findsOneWidget);
      expect(find.textContaining('min walk'), findsOneWidget);
      expect(find.text('Directions'), findsOneWidget);
    });

    testWidgets('explains a refused location', (tester) async {
      await open(tester);
      await tester.tap(find.text('Find the nearest bidet'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Allow location access'), findsOneWidget);
    });

    testWidgets('lists bidets stacked in one building', (tester) async {
      repo.rows
        ..clear()
        ..addAll([
          for (var i = 1; i <= 3; i++) makeBidet(id: 'f$i', floor: 'Floor $i'),
        ]);
      await open(tester);
      await tester.tap(find.bySemanticsLabel('3 bidets here'));
      await tester.pumpAndSettle();
      expect(find.text('3 bidets in this spot'), findsOneWidget);
    });

    testWidgets('falls back to the saved copy when offline', (tester) async {
      await open(tester);
      await tester.pumpWidget(const SizedBox());
      repo.failWith = Exception('offline');
      await open(tester);
      expect(find.textContaining('last copy saved'), findsOneWidget);
      expect(find.text('2 bidets'), findsOneWidget);
    });

    testWidgets('offers a retry when there is nothing to show', (tester) async {
      repo.failWith = Exception('offline');
      await open(tester);
      expect(find.text('Could not load the map'), findsOneWidget);
      repo.failWith = null;
      await tapText(tester, 'Try again');
      expect(find.text('2 bidets'), findsOneWidget);
    });
  });

  testWidgets('saves without an account', (tester) async {
    await open(tester, at: '/bidet/near');
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    await open(tester, at: '/saved');
    expect(find.byType(BidetTile), findsOneWidget);
    expect(find.text('Ayala Center'), findsOneWidget);
  });

  group('Detail', () {
    testWidgets('asks a guest to sign in, then comes back', (tester) async {
      await open(tester, at: '/bidet/near');
      await tapText(tester, 'It is here and works');
      expect(repo.confirmed, isEmpty);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
      await tester.enterText(find.byType(TextFormField).last, 'password');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('It is here and works'), findsOneWidget);
    });

    testWidgets('confirms, rates and reports', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      await open(tester, at: '/bidet/near');
      await tapText(tester, 'It is here and works');
      expect(repo.confirmed, ['near']);
      expect(find.text('Confirmed today'), findsOneWidget);

      await tapText(tester, 'Rate it');
      for (final label in ['Cleanliness', 'Water pressure', 'Ease of access', 'Privacy']) {
        await tester.tap(find.byKey(ValueKey('$label-4')));
        await tester.pump();
      }
      await tapText(tester, 'Save rating');
      expect(repo.myRatings['near']?.overall, 4);
      expect(find.text('Change my rating'), findsOneWidget);

      await tapText(tester, 'Report a problem');
      await tapText(tester, 'It is broken');
      await tapText(tester, 'Send report');
      expect(repo.reports.single.kind, ReportKind.broken);
    });

    testWidgets('handles a dead link', (tester) async {
      await open(tester, at: '/bidet/nope');
      expect(find.text('Bidet not found'), findsOneWidget);
    });
  });

  group('Contributing', () {
    testWidgets('guards the form and returns to it after sign-in', (tester) async {
      await open(tester, at: '/add');
      expect(find.text('Welcome back'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
      await tester.enterText(find.byType(TextFormField).last, 'password');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Where is it?'), findsOneWidget);
    });

    testWidgets('submits a complete bidet for review', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      location.point = const LatLng(10.31, 123.89);
      repo.nearby = const [
        NearbyBidet(id: 'x', placeName: 'SM Annex', floor: '1F', distanceMeters: 40),
      ];
      await open(tester, at: '/add');

      await tapText(tester, 'Send for review');
      expect(find.text('Show where it is on the map first.'), findsOneWidget);

      await tapText(tester, 'I am here now');
      expect(find.textContaining('SM Annex, 1F (40 m)'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'IT Park');
      await tester.enterText(find.byType(TextFormField).at(1), 'Lobby');
      await tapText(tester, 'Bidet seat');
      await tapText(tester, 'Set hours');
      await tapText(tester, 'Step-free access');
      await tapText(tester, 'Send for review');

      final added = repo.rows.last;
      expect(added.placeName, 'IT Park');
      expect(added.type, BidetType.bidetSeat);
      expect(added.hours, const OpeningHours.daily(600, 1260));
      expect(added.amenities, {Amenity.stepFree});
      expect(added.status, BidetStatus.pending);
      expect(find.text('Waiting for review'), findsOneWidget);
    });

    testWidgets('refuses a spot outside Cebu', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      location.point = const LatLng(14.6, 121);
      await open(tester, at: '/add');
      await tapText(tester, 'I am here now');
      await tester.enterText(find.byType(TextFormField).at(0), 'Manila');
      await tester.enterText(find.byType(TextFormField).at(1), 'Lobby');
      await tapText(tester, 'Send for review');
      expect(find.text('That spot is outside Cebu.'), findsOneWidget);
      expect(repo.calls, isNot(contains('add')));
    });

    testWidgets('keeps the form when sending fails', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      location.point = Geo.cebuCity;
      await open(tester, at: '/add');
      await tapText(tester, 'I am here now');
      await tester.enterText(find.byType(TextFormField).at(0), 'IT Park');
      await tester.enterText(find.byType(TextFormField).at(1), 'Lobby');
      repo.failWith = const BidetFailure('Server says no.');
      await tapText(tester, 'Send for review');
      expect(find.text('Server says no.'), findsOneWidget);
      expect(find.text('IT Park'), findsOneWidget);
    });

    testWidgets('fixes and resends a returned submission', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      repo.rows.add(makeBidet(
        id: 'back',
        placeName: 'Old Mall',
        status: BidetStatus.rejected,
        rejectionReason: 'Wrong floor',
        submittedBy: 'u1',
      ));
      await open(tester, at: '/you');
      expect(find.text('Moderator: Wrong floor'), findsOneWidget);
      await tapText(tester, 'Fix and resend');
      expect(find.text('Wrong floor'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(1), '5th floor');
      await tapText(tester, 'Send for review');
      final row = repo.rows.firstWhere((b) => b.id == 'back');
      expect(row.floor, '5th floor');
      expect(row.status, BidetStatus.pending);
      expect(find.text('Fix and resend'), findsNothing);
    });
  });

  group('Community', () {
    Review review(String id, {String bidetId = 'near', bool mine = false}) =>
        Review(
          id: id,
          bidetId: bidetId,
          placeName: 'Ayala Center',
          author: 'maria',
          rating: const BidetRating(
            cleanliness: 5,
            pressure: 4,
            accessibility: 4,
            privacy: 5,
            comment: 'Strong hose, bring tissue',
          ),
          createdAt: DateTime.now(),
          helpfulCount: 2,
          isMine: mine,
        );

    testWidgets('anyone can read, voting needs an account', (tester) async {
      repo.reviews.add(review('r1'));
      repo.contributors = const [(name: 'maria', bidets: 3, reviews: 1)];
      await open(tester, at: '/community');
      expect(find.text('3 bidets added, 1 review'), findsOneWidget);
      expect(find.text('Carbon Market'), findsOneWidget, reason: 'unrated');
      await tapText(tester, 'Helpful (2)');
      expect(repo.calls, isNot(contains('setHelpful')));
      expect(find.text('Sign in to say a review helped.'), findsOneWidget);
      await tapText(tester, 'Strong hose, bring tissue');
      expect(find.text('Good to know'), findsOneWidget);
    });

    testWidgets('a vote counts once and is undone if refused', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      repo.reviews.add(review('r1'));
      await open(tester, at: '/community');
      await tapText(tester, 'Helpful (2)');
      expect(find.text('Helpful (3)'), findsOneWidget);
      repo.failWith = const BidetFailure('No.');
      await tapText(tester, 'Helpful (3)');
      expect(find.text('Helpful (3)'), findsOneWidget);
      expect(find.text('No.'), findsOneWidget);
    });

    testWidgets('a comment goes to a moderator, then public', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      await open(tester, at: '/bidet/near');
      await tapText(tester, 'Rate it');
      for (final l in ['Cleanliness', 'Water pressure', 'Ease of access', 'Privacy']) {
        await tester.tap(find.byKey(ValueKey('$l-5')));
        await tester.pump();
      }
      await tester.enterText(find.byType(TextField), 'Spotless');
      await tapText(tester, 'Save rating');
      expect(find.text('Your comment is waiting for a moderator'), findsOneWidget);
      expect(repo.reviews, isEmpty);

      auth = FakeAuthRepository(user: FakeAuthRepository.moderator);
      await open(tester, at: '/review');
      await tapText(tester, 'Comments (1)');
      await tapText(tester, 'Publish');
      expect(repo.reviews.single.comment, 'Spotless');
      expect(find.text('No comments to check'), findsOneWidget);
    });

    testWidgets('water comes to rest away from the community page',
        (tester) async {
      await open(tester, stillness: false);
      // Would time out if the button or the pins never came to rest.
      await open(tester, at: '/bidet/near', stillness: false);
      expect(find.byType(WaterOrb), findsOneWidget);
    });

    testWidgets('fits large text on a small phone', (tester) async {
      final semantics = tester.ensureSemantics();
      repo.reviews.add(review('r1'));
      repo.contributors = const [(name: 'maria', bidets: 3, reviews: 1)];
      await open(tester,
          at: '/community', size: const Size(320, 640), textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    });
  });

  group('Review', () {
    setUp(() {
      auth = FakeAuthRepository(user: FakeAuthRepository.moderator);
      repo.rows.add(makeBidet(
        id: 'new',
        placeName: 'New Place',
        latitude: 10.3181,
        status: BidetStatus.pending,
      ));
    });

    testWidgets('is closed to everyone else', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      await open(tester, at: '/review');
      expect(find.text('Bidets you added'), findsOneWidget);
      expect(find.text('Review'), findsNothing);
      expect(repo.calls, isNot(contains('fetchPending')));
    });

    testWidgets('flags duplicates and publishes', (tester) async {
      await open(tester, at: '/review');
      expect(find.text('Queue (1)'), findsOneWidget);
      expect(find.text('Possible duplicate'), findsOneWidget);
      await tapText(tester, 'Approve');
      expect(find.text('Queue (0)'), findsOneWidget);
      expect(find.text('Live (3)'), findsOneWidget);
    });

    testWidgets('needs a reason to send back', (tester) async {
      await open(tester, at: '/review');
      await tapText(tester, 'Send back');
      final confirm = find.widgetWithText(FilledButton, 'Send back');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tapText(tester, 'Already listed');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repo.lastRejectReason, 'Already listed');
    });

    testWidgets('shows what was reported and closes it', (tester) async {
      await repo.report('near', ReportKind.broken, 'No water since Monday');
      await open(tester, at: '/review');
      await tapText(tester, 'Reports (1)');
      expect(find.text('No water since Monday'), findsOneWidget);
      await tapText(tester, 'Close reports');
      expect(find.text('Reports (0)'), findsOneWidget);
    });

    testWidgets('keeps the card when an action fails', (tester) async {
      await open(tester, at: '/review');
      repo.failWith = const BidetFailure('Not today.');
      await tapText(tester, 'Approve');
      expect(find.text('Not today.'), findsOneWidget);
      expect(find.text('Queue (1)'), findsOneWidget);
    });
  });

  group('Accounts', () {
    testWidgets('says when an email needs confirming', (tester) async {
      auth.signUpOutcome = SignUpOutcome.confirmEmail;
      await open(tester, at: '/signup');
      await tester.enterText(find.byType(TextFormField).at(0), 'ana');
      await tester.enterText(find.byType(TextFormField).at(1), 'ana@b.com');
      await tester.enterText(find.byType(TextFormField).at(2), 'password');
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Check your inbox'), findsOneWidget);
    });

    testWidgets('resets a password in both steps', (tester) async {
      await open(tester, at: '/reset-password');
      await tester.enterText(find.byType(TextFormField), 'ana@b.com');
      await tester.tap(find.text('Send link'));
      await tester.pumpAndSettle();
      expect(auth.resetSentTo, 'ana@b.com');

      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      await open(tester, at: '/reset-password');
      await tester.enterText(find.byType(TextFormField), 'new-password');
      await tester.tap(find.text('Save password'));
      await tester.pumpAndSettle();
      expect(auth.newPassword, 'new-password');
      expect(find.text('Bidets you added'), findsOneWidget);
    });

    for (final path in ['/login', '/signup']) {
      testWidgets('$path: Google signs in and returns to the task', (tester) async {
        await open(tester, at: '$path?from=%2Fadd');
        await tapText(tester, 'Continue with Google');
        expect(auth.googleFrom, '/add');
        expect(find.text('Add a bidet'), findsOneWidget);
      });
    }

    testWidgets('says why Google cannot be used', (tester) async {
      auth.failure = const AuthFailure('Google sign-in is not switched on yet.');
      await open(tester, at: '/login');
      await tapText(tester, 'Continue with Google');
      expect(find.textContaining('not switched on'), findsOneWidget);
    });

    testWidgets('handles the return from Google on a phone', (tester) async {
      await open(tester, at: 'ph.sanbidet.cebu://app/login?error=access_denied');
      expect(find.textContaining('did not finish'), findsOneWidget);

      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      await open(tester, at: 'ph.sanbidet.cebu://app/login?from=%2Fadd&code=x');
      expect(find.text('Add a bidet'), findsOneWidget);
    });

    testWidgets('never redirects off-site', (tester) async {
      auth = FakeAuthRepository(user: FakeAuthRepository.member);
      await open(tester, at: '/login?from=%2F%2Fevil.test');
      expect(find.text('Bidets you added'), findsOneWidget);
    });
  });

  testWidgets('old addresses still work', (tester) async {
    await open(tester, at: '/map');
    expect(find.text('2 bidets'), findsOneWidget);
    await open(tester, at: '/dashboard');
    expect(find.text('Help map Cebu'), findsOneWidget);
  });

  group('Accessibility', () {
    // A RenderFlex overflow fails the test by itself.
    for (final (name, size, scale) in [
      ('small phone, 200% text', const Size(320, 640), 2.0),
      ('phone', const Size(400, 860), 1.0),
      ('desktop', const Size(1280, 800), 1.0),
      ('desktop, 200% text', const Size(1280, 800), 2.0),
    ]) {
      testWidgets('$name: every screen fits, tap targets and labels',
          (tester) async {
        final semantics = tester.ensureSemantics();
        auth = FakeAuthRepository(user: FakeAuthRepository.moderator);
        repo.rows.add(makeBidet(
          id: 'new',
          placeName: 'A place with quite a long name for a small screen',
          status: BidetStatus.pending,
          submittedBy: 'm1',
        ));
        await repo.report('near', ReportKind.gone, null);
        for (final path in [
          '/', '/saved', '/you', '/review', '/add', //
          '/bidet/near', '/bidet/new', '/bidet/new/edit',
        ]) {
          await open(tester, at: path, size: size, textScale: scale);
          expect(tester.takeException(), isNull, reason: path);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline),
              reason: path);
          if (path != '/') {
            // Map pins are 42 px wide by design; everything else is 48.
            await expectLater(tester, meetsGuideline(androidTapTargetGuideline),
                reason: path);
          }
        }
        semantics.dispose();
      });
    }

    testWidgets('signed-out screens fit a small phone at 200%', (tester) async {
      for (final path in ['/login', '/signup', '/reset-password', '/you', '/zzz']) {
        await open(tester, at: path, size: const Size(320, 640), textScale: 2);
        expect(tester.takeException(), isNull, reason: path);
      }
    });
  });
}
