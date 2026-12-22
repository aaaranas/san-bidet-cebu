import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../widgets/common.dart';
import 'auth_form.dart';

/// One sign-in for everybody. Moderators get the Review tab because of their
/// role, not because of which door they came in by.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.from, this.googleFailed = false});

  /// Where to return to once signed in.
  final String? from;
  final bool googleFailed;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with AuthSubmit {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _login() => submit(() async {
        final session = context.session;
        await context.auth.signIn(_email.text.trim(), _password.text);
        await session.untilSignedIn();
        if (mounted) context.go(afterSignIn(widget.from));
      });

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Welcome back',
        subtitle: 'Sign in to add, rate and confirm bidets.',
        children: [
          GoogleSignIn(from: widget.from, failed: widget.googleFailed),
          Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EmailField(_email),
                const SizedBox(height: Insets.lg),
                PasswordField(_password, onSubmitted: _login),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.push(Routes.resetPassword),
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: Insets.sm),
                ...errorNotice,
                BusyButton(label: 'Sign in', busy: busy, onPressed: _login),
              ],
            ),
          ),
          const SizedBox(height: Insets.md),
          TextButton(
            onPressed: () => context.pushReplacement(
              widget.from == null
                  ? Routes.signup
                  : '${Routes.signup}?from=${Uri.encodeComponent(widget.from!)}',
            ),
            child: const Text('New here? Create an account'),
          ),
        ],
      );
}
