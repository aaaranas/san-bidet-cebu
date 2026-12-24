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
  Widget build(BuildContext context) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leading: BackButton(
            style: IconButton.styleFrom(
              backgroundColor: const Color(0x99042B30),
              foregroundColor: Colors.white,
            ),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go(Routes.explore),
          ),
        ),
        body: SingleChildScrollView(
          child: Column(
            children: [
              const _BrandPool(),
              Padding(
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
                      child: Text(title, style: context.texts.headlineMedium),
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
            ],
          ),
        ),
      );
}

/// The name on the water, above the form.
class _BrandPool extends StatelessWidget {
  const _BrandPool();

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(Radii.xl)),
        child: Pool(
          scrim: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, 0.3, 0.55, 1],
            colors: [
              Color(0x00042B30),
              Color(0x1A042B30),
              Color(0x99042B30),
              Color(0xB3042B30),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 200),
              child: const Padding(
                padding: EdgeInsets.fromLTRB(
                    Insets.xl, kToolbarHeight + Insets.lg, Insets.xl, Insets.xl),
                child: ContentColumn(
                  maxWidth: 420,
                  child: Row(
                    children: [
                      BrandMark(size: 56),
                      SizedBox(width: Insets.md),
                      Flexible(child: Wordmark(size: 30, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ),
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
