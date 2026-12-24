import 'package:go_router/go_router.dart';

import '../features/account/account_screen.dart';
import '../features/admin/review_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/bidet/bidet_detail_screen.dart';
import '../features/bidet/bidet_form_screen.dart';
import '../features/community/community_screen.dart';
import '../features/explore/explore_screen.dart';
import '../features/saved/saved_screen.dart';
import '../features/shell/app_shell.dart';
import '../state/session_controller.dart';
import '../widgets/common.dart';
import 'ui.dart';

abstract final class Routes {
  static const explore = '/';
  static const saved = '/saved';
  static const community = '/community';
  static const you = '/you';
  static const review = '/review';
  static const add = '/add';
  static const login = '/login';
  static const signup = '/signup';
  static const resetPassword = '/reset-password';

  static String bidet(String id) => '/bidet/$id';
  static String editBidet(String id) => '/bidet/$id/edit';

  /// A sign-in link that comes back to [from] afterwards.
  static String loginFrom(String from) =>
      '$login?from=${Uri.encodeComponent(from)}';

  /// Addresses from before the redesign, so old bookmarks still work.
  static const _moved = {
    '/map': explore,
    '/dashboard': you,
    '/admin': review,
    '/login/admin': '$login?from=%2Freview',
  };
}

/// Where to go after signing in. Only paths inside the app are honoured.
String afterSignIn(String? from) =>
    from != null && from.startsWith('/') && !from.startsWith('//')
        ? from
        : Routes.you;

GoRouter buildRouter(SessionController session, {String? initialLocation}) {
  StatefulShellBranch branch(String path, Widget screen) => StatefulShellBranch(
        routes: [GoRoute(path: path, builder: (_, __) => screen)],
      );

  // Pushed pages get their own address, so on the web Back returns to the map
  // and the address bar can be copied.
  GoRouter.optionURLReflectsImperativeAPIs = true;

  return GoRouter(
    initialLocation: initialLocation ?? Routes.explore,
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.uri.path;
      final moved = Routes._moved[path];
      if (moved != null) return moved;

      // Decide nothing until the saved session has been restored, or a web
      // refresh would bounce a signed-in user to the login page.
      if (!session.isReady) return null;

      final needsAccount = path == Routes.add ||
          path == Routes.review ||
          path.endsWith('/edit');
      if (needsAccount && !session.isSignedIn) {
        return Routes.loginFrom(state.uri.toString());
      }
      if (path == Routes.review && !session.isAdmin) return Routes.you;

      if (session.isSignedIn &&
          (path == Routes.login || path == Routes.signup)) {
        return afterSignIn(state.uri.queryParameters['from']);
      }
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(shell: shell),
        branches: [
          branch(Routes.explore, const ExploreScreen()),
          branch(Routes.saved, const SavedScreen()),
          branch(Routes.you, const AccountScreen()),
          branch(Routes.review, const ReviewScreen()),
          branch(Routes.community, const CommunityScreen()),
        ],
      ),
      GoRoute(path: Routes.add, builder: (_, __) => const BidetFormScreen()),
      GoRoute(
        path: '/bidet/:id',
        builder: (_, state) =>
            BidetDetailScreen(bidetId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, state) =>
                BidetFormScreen(editingId: state.pathParameters['id']),
          ),
        ],
      ),
      GoRoute(
        path: Routes.login,
        builder: (_, state) =>
            LoginScreen(
          from: state.uri.queryParameters['from'],
          googleFailed: state.uri.queryParameters.containsKey('error'),
        ),
      ),
      GoRoute(
        path: Routes.signup,
        builder: (_, state) =>
            SignupScreen(from: state.uri.queryParameters['from']),
      ),
      GoRoute(
        path: Routes.resetPassword,
        builder: (_, __) => const ResetPasswordScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: EmptyState(
        icon: Icons.explore_off_outlined,
        title: 'Page not found',
        message: 'That link does not lead anywhere.',
        action: FilledButton(
          onPressed: () => context.go(Routes.explore),
          child: const Text('Go to the map'),
        ),
      ),
    ),
  );
}
