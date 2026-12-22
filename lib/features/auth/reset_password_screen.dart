import 'package:go_router/go_router.dart';

import '../../core/app_scope.dart';
import '../../core/router.dart';
import '../../core/ui.dart';
import '../../widgets/common.dart';
import 'auth_form.dart';

/// Both halves of a reset. Signed out it asks for an email address; opened
/// from the emailed link there is a recovery session, so it asks for the new
/// password.
class ResetPasswordScreen extends StatelessWidget {
  const ResetPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: context.session,
        builder: (context, _) => !context.session.isReady
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : context.session.isSignedIn
                ? const _NewPassword()
                : const _RequestLink(),
      );
}

class _RequestLink extends StatefulWidget {
  const _RequestLink();

  @override
  State<_RequestLink> createState() => _RequestLinkState();
}

class _RequestLinkState extends State<_RequestLink> with AuthSubmit {
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _send() => submit(() async {
        await context.auth.sendPasswordReset(_email.text.trim());
        if (mounted) setState(() => _sent = true);
      });

  @override
  Widget build(BuildContext context) => _sent
      ? AuthPage(
          title: 'Check your inbox',
          // Does not reveal whether the address has an account.
          subtitle: 'If ${_email.text.trim()} has an account, a reset link is '
              'on its way. Open it on this device.',
          children: [
            FilledButton(
              onPressed: () => context.go(Routes.login),
              child: const Text('Back to sign in'),
            ),
          ],
        )
      : AuthPage(
          title: 'Reset your password',
          subtitle: 'We will email you a link to choose a new one.',
          children: [
            Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EmailField(_email, onSubmitted: _send),
                  const SizedBox(height: Insets.xl),
                  ...errorNotice,
                  BusyButton(label: 'Send link', busy: busy, onPressed: _send),
                ],
              ),
            ),
          ],
        );
}

class _NewPassword extends StatefulWidget {
  const _NewPassword();

  @override
  State<_NewPassword> createState() => _NewPasswordState();
}

class _NewPasswordState extends State<_NewPassword> with AuthSubmit {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _save() => submit(() async {
        await context.auth.updatePassword(_password.text);
        if (!mounted) return;
        toast(context, 'Password changed.');
        context.go(Routes.you);
      });

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Choose a new password',
        subtitle: 'You will stay signed in on this device.',
        children: [
          Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PasswordField(_password, isNew: true, onSubmitted: _save),
                const SizedBox(height: Insets.xl),
                ...errorNotice,
                BusyButton(
                  label: 'Save password',
                  busy: busy,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ],
      );
}
