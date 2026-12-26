import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../core/ui.dart';
import '../../data/auth_repository.dart';
import '../../core/app_scope.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/water.dart';

/// Layout shared by sign-in, sign-up and password reset.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final form = SafeArea(
      top: context.isWide,
      child: Padding(
        padding: const EdgeInsets.all(Insets.xl),
        child: SpringIn(
          child: ContentColumn(
            maxWidth: 420,
            // Lets password managers offer and save details for the form.
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: context.texts.displaySmall),
                  ),
                  const SizedBox(height: Insets.sm),
                  Text(
                    subtitle,
                    style: context.texts.bodyLarge
                        ?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: Insets.xl),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leadingWidth: 68,
        leading: Center(
          child: BackButton(
            style: IconButton.styleFrom(
              backgroundColor: context.palette.card,
              foregroundColor: context.colors.onSurface,
            ),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go(Routes.explore),
          ),
        ),
      ),
      body: context.isWide
          ? Row(
              children: [
                const Expanded(
                  child: Pool(child: Center(child: _NameCard(large: true))),
                ),
                Expanded(
                  child: Center(child: SingleChildScrollView(child: form)),
                ),
              ],
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(Radii.xl)),
                    child: const Pool(
                      child: SizedBox(
                        width: double.infinity,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                                Insets.lg, 80, Insets.lg, Insets.xl),
                            child: Center(child: _NameCard()),
                          ),
                        ),
                      ),
                    ),
                  ),
                  form,
                ],
              ),
            ),
    );
  }
}

/// The logo and name on a card that floats on the water.
class _NameCard extends StatelessWidget {
  const _NameCard({this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) => Material(
        elevation: 10,
        shadowColor: const Color(0x800B1838),
        color: context.palette.card,
        surfaceTintColor: Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.xl),
        child: Padding(
          padding: EdgeInsets.fromLTRB(large ? 20 : 12, large ? 20 : 12,
              large ? 32 : 22, large ? 20 : 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(size: large ? 84 : 56),
              const SizedBox(width: Insets.lg),
              Flexible(child: Wordmark(size: large ? 40 : 27)),
            ],
          ),
        ),
      );
}

/// Busy flag and error message for a form that talks to the auth server.
mixin AuthSubmit<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool busy = false;
  String? error;

  Future<void> submit(Future<void> Function() action) async {
    if (busy || !(formKey.currentState?.validate() ?? true)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            error = 'Could not reach the server. Check your connection.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<Widget> get errorNotice => [
        if (error != null) ...[
          Notice(tone: Tone.danger, message: error!),
          const SizedBox(height: Insets.lg),
        ],
      ];
}

/// Google first, since it is one tap and needs no new password. It both signs
/// in and signs up, so the two screens share it.
class GoogleSignIn extends StatefulWidget {
  const GoogleSignIn({super.key, this.from, this.failed = false});

  final String? from;

  /// Whether they have just come back from Google without signing in.
  final bool failed;

  @override
  State<GoogleSignIn> createState() => _GoogleSignInState();
}

class _GoogleSignInState extends State<GoogleSignIn> with AuthSubmit {
  @override
  void initState() {
    super.initState();
    if (widget.failed) error = 'Google sign-in did not finish. Try again.';
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...errorNotice,
          OutlinedButton(
            onPressed: busy
                ? null
                : () => submit(
                    () => context.auth.signInWithGoogle(from: widget.from)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                else
                  ExcludeSemantics(
                    child: Image.asset('assets/brand/google_g.png', width: 20),
                  ),
                const SizedBox(width: Insets.md),
                const Flexible(child: Text('Continue with Google')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Insets.lg),
            child: Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.md),
                  child: Text('or use email', style: context.texts.bodySmall),
                ),
                const Expanded(child: Divider()),
              ],
            ),
          ),
        ],
      );
}

String? validateEmail(String? v) =>
    RegExp(r'^\S+@\S+\.\S+$').hasMatch((v ?? '').trim())
        ? null
        : 'Enter an email address like name@example.com';

String? validateNewPassword(String? v) =>
    (v ?? '').length < 8 ? 'Use at least 8 characters' : null;

class EmailField extends StatelessWidget {
  const EmailField(this.controller, {super.key, this.onSubmitted});

  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        autocorrect: false,
        textInputAction:
            onSubmitted == null ? TextInputAction.next : TextInputAction.done,
        onFieldSubmitted: (_) => onSubmitted?.call(),
        decoration: const InputDecoration(labelText: 'Email'),
        validator: validateEmail,
      );
}

/// Has a show/hide button, so there is no need for a second "confirm" field.
class PasswordField extends StatefulWidget {
  const PasswordField(
    this.controller, {
    super.key,
    this.isNew = false,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool isNew;
  final VoidCallback onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _hidden,
        autofillHints: [
          widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
        ],
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => widget.onSubmitted(),
        decoration: InputDecoration(
          labelText: widget.isNew ? 'New password' : 'Password',
          helperText: widget.isNew ? 'At least 8 characters' : null,
          suffixIcon: IconButton(
            tooltip: _hidden ? 'Show password' : 'Hide password',
            icon: Icon(_hidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
        ),
        validator: widget.isNew
            ? validateNewPassword
            : (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
      );
}
