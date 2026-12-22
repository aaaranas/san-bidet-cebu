import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_scope.dart';
import 'core/router.dart';
import 'core/ui.dart';
import 'data/auth_repository.dart';
import 'data/bidet_repository.dart';
import 'services/location_service.dart';
import 'state/bidet_store.dart';
import 'state/location_controller.dart';
import 'state/map_prefs.dart';
import 'state/saved_store.dart';
import 'state/session_controller.dart';

/// Root widget. Owns the long-lived state and hands it down through
/// [AppScope], so no screen constructs its own services.
class SanBidetApp extends StatefulWidget {
  const SanBidetApp({
    super.key,
    required this.repo,
    required this.auth,
    required this.prefs,
    this.locationService = const LocationService(),
    this.initialLocation,
  });

  final BidetRepository repo;
  final AuthRepository auth;
  final SharedPreferences prefs;
  final LocationService locationService;

  /// For tests; the platform supplies it otherwise.
  final String? initialLocation;

  @override
  State<SanBidetApp> createState() => _SanBidetAppState();
}

class _SanBidetAppState extends State<SanBidetApp> {
  late final SessionController _session = SessionController(widget.auth);
  late final BidetStore _store = BidetStore(widget.repo, widget.prefs);
  late final SavedStore _saved = SavedStore(widget.prefs);
  late final MapPrefs _mapPrefs = MapPrefs(widget.prefs);
  late final LocationController _location =
      LocationController(widget.locationService);
  late final GoRouter _router =
      buildRouter(_session, initialLocation: widget.initialLocation);

  @override
  void dispose() {
    _router.dispose();
    _location.dispose();
    _mapPrefs.dispose();
    _saved.dispose();
    _store.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
        repo: widget.repo,
        auth: widget.auth,
        session: _session,
        store: _store,
        saved: _saved,
        location: _location,
        mapPrefs: _mapPrefs,
        child: MaterialApp.router(
          title: 'SanBidet Cebu',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          routerConfig: _router,
        ),
      );
}
