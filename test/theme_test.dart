import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:san_bidet_cebu/core/ui.dart';

/// WCAG 2 contrast ratio.
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
    test('$name theme text meets WCAG AA', () {
      final c = theme.colorScheme;
      final p = theme.extension<AppPalette>()!;
      final pairs = {
        'body': (c.onSurface, c.surface),
        'secondary text': (c.onSurfaceVariant, c.surfaceContainerLow),
        'primary button': (c.onPrimary, c.primary),
        'text button': (c.primary, c.surface),
        'on tint': (c.onPrimaryContainer, c.primaryContainer),
        'card text': (c.onSurfaceVariant, p.card),
        'spray on card': (p.spray, p.card),
        'seat on card': (p.seat, p.card),
        'tabo on card': (p.tabo, p.card),
        'open on card': (p.positive, p.card),
        'closing soon on card': (p.caution, p.card),
        'closed on card': (c.error, p.card),
        'main action': (AppPalette.ink, AppPalette.mango),
        'dock': (const Color(0xFFB4C0DC), p.dock),
        'score on spray': (p.card, p.spray),
        'score on seat': (p.card, p.seat),
        'score on tabo': (p.card, p.tabo),
        'selected row secondary': (c.onSurfaceVariant, c.primaryContainer),
        'amenity': (c.onSurface, c.secondaryContainer),
        'error': (c.error, c.surfaceContainerLow),
        'error button': (c.onError, c.error),
        'snackbar': (c.onInverseSurface, c.inverseSurface),
        'snackbar action': (c.inversePrimary, c.inverseSurface),
        'spray': (p.spray, c.surface),
        'seat': (p.seat, c.surface),
        'tabo': (p.tabo, c.surface),
        'open': (p.positive, c.primaryContainer),
        'closing soon': (p.caution, c.primaryContainer),
        'closed': (c.error, c.primaryContainer),
      };
      pairs.forEach((what, pair) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5),
            reason: what);
      });
      // Outlines of controls need 3:1.
      expect(contrast(c.outline, c.surface), greaterThanOrEqualTo(3));
    });
  }
}
