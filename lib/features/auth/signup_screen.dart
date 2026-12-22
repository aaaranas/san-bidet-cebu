import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/auth_repository.dart';
import '../../widgets/common.dart';
import 'auth_form.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, this.from});

  final String? from;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> with AuthSubmit {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _checkInbox = false;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _signUp() => submit(() async {
        final session = context.session;
        final outcome = await context.auth.signUp(
          _email.text.trim(),
          _password.text,
          username: _username.text.trim(),
        );
        if (outcome == SignUpOutcome.confirmEmail) {
          if (mounted) setState(() => _checkInbox = true);
          return;
        }
        await session.untilSignedIn();
        if (mounted) context.go(afterSignIn(widget.from));
      });

  String get _loginRoute =>
      widget.from == null ? Routes.login : Routes.loginFrom(widget.from!);

  @override
  Widget build(BuildContext context) {
    if (_checkInbox) {
      return AuthPage(
        title: 'Check your inbox',
        subtitle: 'We sent a link to ${_email.text.trim()}. Open it to finish, '
            'then sign in.',
        children: [
          FilledButton(
            onPressed: () => context.pushReplacement(_loginRoute),
            child: const Text('Go to sign in'),
          ),
        ],
      );
    }
    return AuthPage(
      title: 'Join the map',
      subtitle: 'Add the bidets you find and rate the ones you use.',
      children: [
        GoogleSignIn(from: widget.from),
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _username,
                autofillHints: const [AutofillHints.newUsername],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  helperText: 'Shown publicly on bidets you add',
                ),
                validator: (v) =>
                    RegExp(r'^[A-Za-z0-9_.]{3,24}$').hasMatch((v ?? '').trim())
                        ? null
                        : 'Use 3 to 24 letters, numbers, dots or underscores',
              ),
              const SizedBox(height: Insets.lg),
              EmailField(_email),
              const SizedBox(height: Insets.lg),
              PasswordField(_password, isNew: true, onSubmitted: _signUp),
              const SizedBox(height: Insets.xl),
              ...errorNotice,
              BusyButton(
                label: 'Create account',
                busy: busy,
                onPressed: _signUp,
              ),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        TextButton(
          onPressed: () => context.pushReplacement(_loginRoute),
          child: const Text('Already have an account? Sign in'),
        ),
      ],
    );
  }
}
