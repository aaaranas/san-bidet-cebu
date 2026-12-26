import '../core/ui.dart';
import 'motion.dart';

/// Shows a short message, replacing whatever message is already up.
void toast(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}

/// Yes/no question. [danger] styles the confirm button as destructive.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  String cancel = 'Cancel',
  bool danger = false,
}) async {
  final colors = context.colors;
  final answer = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancel),
        ),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(
                  backgroundColor: colors.error,
                  foregroundColor: colors.onError,
                )
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// Keeps phone-first layouts readable in a desktop browser.
class ContentColumn extends StatelessWidget {
  const ContentColumn({
    super.key,
    required this.child,
    this.maxWidth = Insets.column,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}

/// A heading that screen readers can jump between.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: context.texts.titleLarge),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      );
}

enum Tone { neutral, positive, caution, danger }

/// A rounded panel with an icon and a message.
class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.message,
    this.title,
    this.icon,
    this.tone = Tone.neutral,
    this.action,
  });

  final String message;
  final String? title;
  final IconData? icon;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = switch (tone) {
      Tone.neutral => c.onSurfaceVariant,
      Tone.positive => context.palette.positive,
      Tone.caution => context.palette.caution,
      Tone.danger => c.error,
    };
    return Semantics(
      // Announced when it appears, so errors are not missed.
      liveRegion: tone == Tone.danger,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(Insets.lg),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon ??
                  switch (tone) {
                    Tone.danger => Icons.error_outline,
                    Tone.caution => Icons.schedule,
                    Tone.positive => Icons.check_circle_outline,
                    Tone.neutral => Icons.info_outline,
                  },
              color: accent,
              size: 22,
            ),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(title!, style: context.texts.titleSmall),
                  Text(message, style: context.texts.bodyMedium),
                  if (action != null) ...[
                    const SizedBox(height: Insets.md),
                    action!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Placeholder for an empty or failed screen, always with a way forward.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.art,
  });

  /// Shown in place of the icon.
  final Widget? art;
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Insets.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                art ??
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: context.palette.card,
                      foregroundColor: context.colors.primary,
                      child: Icon(icon, size: 40),
                    ),
                const SizedBox(height: Insets.lg),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: context.texts.headlineMedium,
                ),
                if (message != null) ...[
                  const SizedBox(height: Insets.sm),
                  Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: context.texts.bodyMedium
                        ?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ],
                if (action != null) ...[
                  const SizedBox(height: Insets.xl),
                  action!,
                ],
              ],
            ),
          ),
        ),
      );
}

/// A filled button that shows progress in place of its label.
class BusyButton extends StatelessWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onPressed,
        child: busy
            ? Semantics(
                label: 'Working',
                child: const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: Insets.sm),
                  ],
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                ],
              ),
      );
}

/// Turns the filled button inside it into the one this screen is about.
class MainAction extends StatelessWidget {
  const MainAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FilledButtonTheme(
        data: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppPalette.mango,
            foregroundColor: AppPalette.ink,
            disabledBackgroundColor: AppPalette.mango.withValues(alpha: 0.6),
            disabledForegroundColor: AppPalette.ink,
            minimumSize: const Size(48, 56),
            shape: const StadiumBorder(),
            textStyle: context.texts.titleMedium,
          ),
        ),
        child: Pressable(child: child),
      );
}

/// A white panel that groups related facts.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding ?? const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.palette.card,
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: child,
      );
}

/// 1–5 stars to tap, read out as one adjustable control.
class StarInput extends StatelessWidget {
  const StarInput({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        slider: true,
        label: label,
        value: value == 0 ? 'not rated' : '$value of 5',
        increasedValue: '${(value + 1).clamp(1, 5)} of 5',
        decreasedValue: '${(value - 1).clamp(1, 5)} of 5',
        onIncrease: value < 5 ? () => onChanged(value + 1) : null,
        onDecrease: value > 1 ? () => onChanged(value - 1) : null,
        excludeSemantics: true,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 140,
              child: Text(label, style: context.texts.titleSmall),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    key: ValueKey('$label-$i'),
                    onPressed: () => onChanged(i),
                    icon: AnimatedScale(
                      scale: i <= value ? 1.1 : 0.9,
                      // One after another, like filling up.
                      duration: context.motion(260 + i * 60),
                      curve: Curves.elasticOut,
                      child: Icon(
                        i <= value
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 30,
                        color: i <= value
                            ? context.palette.star
                            : context.colors.outline,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
}
