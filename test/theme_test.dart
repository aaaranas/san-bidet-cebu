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
        'score': (c.onPrimary, c.primary),
        'open': (p.open, p.card),
        'open on selected row': (p.open, c.primaryContainer),
        'closing soon': (p.soon, p.card),
        'closing soon on selected row': (p.soon, c.primaryContainer),
        'card text': (c.onSurfaceVariant, p.card),
        'closed on card': (c.error, p.card),
        'dock': (AppPalette.onDock, p.dock),
        'selected row secondary': (c.onSurfaceVariant, c.primaryContainer),
        'amenity': (c.onSurface, c.secondaryContainer),
        'error': (c.error, c.surfaceContainerLow),
        'error button': (c.onError, c.error),
        'snackbar': (c.onInverseSurface, c.inverseSurface),
        'snackbar action': (c.inversePrimary, c.inverseSurface),
        'closed': (c.error, c.primaryContainer),
      };
      pairs.forEach((what, pair) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5),
            reason: what);
      });
      // Outlines of controls and stars need 3:1.
      expect(contrast(p.star, p.card), greaterThanOrEqualTo(3));
      expect(contrast(p.water, c.surface), greaterThanOrEqualTo(3));
      expect(contrast(c.onPrimary, p.water), greaterThanOrEqualTo(4.5));
      expect(contrast(c.outline, c.surface), greaterThanOrEqualTo(3));
    });
  }
}
