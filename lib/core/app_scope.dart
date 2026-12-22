import 'package:flutter/widgets.dart';

import '../data/auth_repository.dart';
import '../data/bidet_repository.dart';
import '../state/bidet_store.dart';
import '../state/location_controller.dart';
import '../state/map_prefs.dart';
import '../state/saved_store.dart';
import '../state/session_controller.dart';

/// Dependency injection without a container package: one inherited widget
/// carrying the repositories and the app-wide state built on them.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repo,
    required this.auth,
    required this.session,
    required this.store,
    required this.saved,
    required this.location,
    required this.mapPrefs,
    required super.child,
  });

  final BidetRepository repo;
  final AuthRepository auth;
  final SessionController session;
  final BidetStore store;
  final SavedStore saved;
  final LocationController location;
  final MapPrefs mapPrefs;

  @override
  bool updateShouldNotify(AppScope old) =>
      repo != old.repo || auth != old.auth || session != old.session;
}

/// Looked up without subscribing: these objects live as long as the app, and
/// widgets that care about their contents use a [ListenableBuilder].
extension AppScopeContext on BuildContext {
  AppScope get _scope {
    final scope = getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope found above this widget.');
    return scope!;
  }

  BidetRepository get repo => _scope.repo;
  AuthRepository get auth => _scope.auth;
  SessionController get session => _scope.session;
  BidetStore get store => _scope.store;
  SavedStore get saved => _scope.saved;
  LocationController get location => _scope.location;
  MapPrefs get mapPrefs => _scope.mapPrefs;
}
