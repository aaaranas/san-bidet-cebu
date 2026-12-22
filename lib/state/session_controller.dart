import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';

/// The signed-in user for the whole app. The router listens to this, so
/// signing out leaves guarded pages without any screen having to handle it.
class SessionController extends ChangeNotifier {
  SessionController(this._auth) {
    _sub = _auth.watchUser().listen(_set, onError: (_) => _set(null));
  }

  final AuthRepository _auth;
  late final StreamSubscription<AppUser?> _sub;
  AppUser? _user;
  bool _ready = false;

  void _set(AppUser? user) {
    _user = user;
    _ready = true;
    notifyListeners();
  }

  AppUser? get user => _user;

  /// False until the persisted session has been restored.
  bool get isReady => _ready;
  bool get isSignedIn => _user != null;
  bool get isAdmin => _user?.isAdmin ?? false;

  /// Completes once a user is present. Signing in returns slightly before the
  /// session stream reports it, and navigating in that gap would bounce off
  /// the router's guard.
  Future<void> untilSignedIn() {
    if (isSignedIn) return Future.value();
    final done = Completer<void>();
    void check() {
      if (!isSignedIn) return;
      removeListener(check);
      done.complete();
    }

    addListener(check);
    return done.future;
  }

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
