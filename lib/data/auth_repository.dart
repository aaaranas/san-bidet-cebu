import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_config.dart';

/// Domain-level view of the signed-in user, so screens never import Supabase
/// types directly.
class AppUser {
  final String id;
  final String? email;
  final String? username;
  final bool isAdmin;

  const AppUser({
    required this.id,
    this.email,
    this.username,
    this.isAdmin = false,
  });

  String get displayName => username ?? email?.split('@').first ?? 'there';
}

/// Raised for sign-in/sign-up problems that the UI should show verbatim,
/// so a network failure is no longer reported as "invalid password".
class AuthFailure implements Exception {
  final String message;
  const AuthFailure(this.message);

  @override
  String toString() => message;
}

/// What happened after registering. With email confirmation switched on there
/// is an account but no session yet, and the person has to be told so.
enum SignUpOutcome { signedIn, confirmEmail }

abstract interface class AuthRepository {
  AppUser? get currentUser;

  /// Emits on sign-in, sign-out and token refresh.
  Stream<AppUser?> watchUser();

  Future<AppUser> signIn(String email, String password);

  Future<SignUpOutcome> signUp(
    String email,
    String password, {
    required String username,
  });

  /// Opens Google's sign-in page and returns before the person has finished:
  /// on the web this page is replaced, on a phone a browser opens. They come
  /// back to `/login`, and the new session arrives through [watchUser].
  ///
  /// [from] is where in the app to go afterwards.
  Future<void> signInWithGoogle({String? from});

  /// Emails a link that opens `/reset-password` with a recovery session.
  Future<void> sendPasswordReset(String email);

  /// Sets a new password for the signed-in (or recovering) user.
  Future<void> updatePassword(String password);

  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  /// Cached from `profiles`, refreshed whenever the auth state changes.
  bool _isAdmin = false;
  String? _profileName;

  @override
  AppUser? get currentUser => _toAppUser(_client.auth.currentUser);

  AppUser? _toAppUser(User? user) {
    if (user == null) return null;
    return AppUser(
      id: user.id,
      email: user.email,
      // Google accounts have no username of their own; the database gives them
      // one, and it is what other people see.
      username: _profileName ?? user.userMetadata?['username'] as String?,
      isAdmin: _isAdmin,
    );
  }

  @override
  Stream<AppUser?> watchUser() async* {
    // Emit the restored session immediately so a web refresh does not bounce
    // a signed-in user back to the landing page.
    _isAdmin = await _fetchIsAdmin(_client.auth.currentUser?.id);
    yield _toAppUser(_client.auth.currentUser);

    // A cancelled Google sign-in or a stale link arrives here as an error.
    // Unhandled, it would end the stream and later sign-ins would go unseen.
    final changes = _client.auth.onAuthStateChange.handleError((_) {});
    await for (final state in changes) {
      final user = state.session?.user;
      _isAdmin = await _fetchIsAdmin(user?.id);
      yield _toAppUser(user);
    }
  }

  /// Reads the role from `profiles`.
  ///
  /// Uses maybeSingle(): the previous single() threw when a user had no
  /// profile row, and that throw surfaced in the login screen as
  /// "Invalid email or password" — an error the user could never fix.
  Future<bool> _fetchIsAdmin(String? userId) async {
    _profileName = null;
    if (userId == null) return false;
    try {
      final row = await _client
          .from('profiles')
          .select('role, username')
          .eq('id', userId)
          .maybeSingle();
      _profileName = row?['username'] as String?;
      return (row?['role'] as String?) == 'admin';
    } catch (_) {
      // A missing profile row or a transient failure means "not an admin",
      // never "bad credentials".
      return false;
    }
  }

  @override
  Future<AppUser> signIn(String email, String password) => _guard(() async {
        final res = await _client.auth
            .signInWithPassword(email: email, password: password);
        final user = res.user;
        if (user == null) {
          throw const AuthFailure('Could not sign in. Please try again.');
        }
        _isAdmin = await _fetchIsAdmin(user.id);
        return _toAppUser(user)!;
      });

  @override
  Future<SignUpOutcome> signUp(
    String email,
    String password, {
    required String username,
  }) =>
      _guard(() async {
        final res = await _client.auth.signUp(
          email: email,
          password: password,
          data: {'username': username},
          emailRedirectTo: AppConfig.webOrigin,
        );
        // A user without a session means the address is awaiting confirmation.
        if (res.session == null) return SignUpOutcome.confirmEmail;
        _isAdmin = await _fetchIsAdmin(res.user?.id);
        return SignUpOutcome.signedIn;
      });

  /// Registered in AndroidManifest.xml and Info.plist.
  static const _appScheme = 'ph.sanbidet.cebu://app';

  @override
  Future<void> signInWithGoogle({String? from}) => _guard(() async {
        if (!await _googleEnabled()) {
          throw const AuthFailure(
            'Google sign-in is not switched on yet. Please use your email.',
          );
        }
        final back = Uri(
          path: '/login',
          queryParameters: from == null ? null : {'from': from},
        );
        final opened = await _client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: '${kIsWeb ? AppConfig.webOrigin : _appScheme}$back',
          // Lets people with several Google accounts choose.
          queryParams: {'prompt': 'select_account'},
        );
        if (!opened) {
          throw const AuthFailure('Could not open Google. Please try again.');
        }
      });

  /// Asks the server first: with Google switched off, its sign-in address is a
  /// page of raw JSON. When in doubt, carry on and let Google decide.
  Future<bool> _googleEnabled() async {
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.supabaseUrl}/auth/v1/settings'),
        headers: {'apikey': AppConfig.supabaseAnonKey},
      ).timeout(const Duration(seconds: 5));
      final settings = jsonDecode(response.body) as Map<String, dynamic>;
      return (settings['external'] as Map?)?['google'] != false;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> sendPasswordReset(String email) => _guard(
        () => _client.auth.resetPasswordForEmail(
          email,
          redirectTo: '${AppConfig.webOrigin}/reset-password',
        ),
      );

  @override
  Future<void> updatePassword(String password) => _guard(
        () => _client.auth.updateUser(UserAttributes(password: password)),
      );

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AuthApiException catch (e) {
      throw AuthFailure(_friendly(e));
    } on AuthException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  /// Maps Supabase codes to copy a user can act on. Anything unrecognised
  /// keeps the server's own message rather than being flattened.
  String _friendly(AuthApiException e) {
    final msg = e.message.toLowerCase();
    if (msg.contains('invalid login credentials')) {
      return 'That email and password do not match an account.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Please confirm your email address first — check your inbox.';
    }
    if (msg.contains('already registered') ||
        msg.contains('already been registered')) {
      return 'An account with that email already exists. Try signing in.';
    }
    if (msg.contains('rate limit') || msg.contains('too many')) {
      return 'Too many attempts. Please wait a minute and try again.';
    }
    return e.message;
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
    _isAdmin = false;
    _profileName = null;
  }
}
