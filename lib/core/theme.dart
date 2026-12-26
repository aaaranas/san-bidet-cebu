// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/services.dart';

import '../data/models/bidet.dart';
import '../widgets/motion.dart';
import 'ui.dart';

/// Spacing scale.
abstract final class Insets {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Readable column width for forms and details.
  static const column = 600.0;
}

abstract final class Radii {
  static const sm = 14.0;
  static const md = 18.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

/// Colours that carry meaning beyond Material's roles. Every one is readable
/// as text on its theme's surfaces (4.5:1, checked in `test/theme_test.dart`)
/// and is always paired with an icon or a word, never used alone.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.spray,
    required this.seat,
    required this.tabo,
    required this.positive,
    required this.caution,
    required this.star,
    required this.card,
    required this.dock,
    required this.floating,
  });

  /// For the one thing on a screen that most people came to do.
  static const mango = Color(0xFFFFC21A);
  static const ink = Color(0xFF0B1838);

  final Color spray;
  final Color seat;
  final Color tabo;
  final Color positive;
  final Color caution;

  /// Decorative only: stars always sit next to the figure.
  final Color star;

  /// Cards and text fields.
  final Color card;

  /// The navigation bar, dark in both themes.
  final Color dock;

  /// Buttons and fields over the map. Lighter than a card at night, since a
  /// shadow does not show there.
  final Color floating;

  static const light = AppPalette(
    spray: Color(0xFF1B3FE4),
    seat: Color(0xFFB0126B),
    tabo: Color(0xFF00706B),
    positive: Color(0xFF006B4A),
    caution: Color(0xFF8A4B00),
    star: Color(0xFFE09A00),
    card: Colors.white,
    dock: ink,
    floating: Colors.white,
  );

  static const dark = AppPalette(
    spray: Color(0xFFA5B8FF),
    seat: Color(0xFFFF9CCB),
    tabo: Color(0xFF63DDD3),
    positive: Color(0xFF6FE3B0),
    caution: Color(0xFFFFC46B),
    star: mango,
    card: Color(0xFF15203F),
    dock: Color(0xFF223056),
    floating: Color(0xFF223056),
  );

  Color forType(BidetType type) => switch (type) {
        BidetType.sprayHose => spray,
        BidetType.bidetSeat => seat,
        BidetType.tabo => tabo,
      };

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

IconData iconForType(BidetType type) => switch (type) {
      BidetType.sprayHose => Icons.shower_outlined,
      BidetType.bidetSeat => Icons.event_seat_outlined,
      BidetType.tabo => Icons.water_drop_outlined,
    };

extension ThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get texts => Theme.of(this).textTheme;
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;

  /// Wide enough for a side rail and a list beside the map.
  /// What the floating dock, or the phone's own bar, covers at the bottom.
  double get bottomInset => MediaQuery.paddingOf(this).bottom;

  bool get isWide => MediaQuery.sizeOf(this).width >= 900;

  /// Honours the system's "reduce motion" setting.
  Duration motion([int ms = 250]) => MediaQuery.disableAnimationsOf(this)
      ? Duration.zero
      : Duration(milliseconds: ms);
}

abstract final class AppTheme {
  static final light = _build(_lightScheme, AppPalette.light);
  static final dark = _build(_darkScheme, AppPalette.dark);

  /// Porcelain, pool blue and Cebu mango. Mango is not in the scheme: it is
  /// kept for [AppPalette.mango]'s single use, so that it stays noticeable.
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1B3FE4),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFDAE3FF),
    onPrimaryContainer: Color(0xFF0C1F85),
    secondary: AppPalette.ink,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFDDE5F2),
    onSecondaryContainer: AppPalette.ink,
    error: Color(0xFFC01B2E),
    onError: Colors.white,
    errorContainer: Color(0xFFFFE1E3),
    onErrorContainer: Color(0xFF6B0A17),
    surface: Color(0xFFEDF1F7),
    onSurface: AppPalette.ink,
    onSurfaceVariant: Color(0xFF475372),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Color(0xFFE3E9F3),
    surfaceContainerHigh: Color(0xFFDAE2EF),
    surfaceContainerHighest: Color(0xFFD3DCEB),
    outline: Color(0xFF75819F),
    outlineVariant: Color(0xFFCDD6E5),
    inverseSurface: AppPalette.ink,
    onInverseSurface: Colors.white,
    inversePrimary: AppPalette.mango,
    shadow: AppPalette.ink,
    scrim: AppPalette.ink,
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFA5B8FF),
    onPrimary: Color(0xFF08145C),
    primaryContainer: Color(0xFF273C8F),
    onPrimaryContainer: Color(0xFFE3E9FF),
    secondary: Color(0xFFD5DEF2),
    onSecondary: AppPalette.ink,
    secondaryContainer: Color(0xFF26345C),
    onSecondaryContainer: Color(0xFFE6ECFA),
    error: Color(0xFFFFB0B6),
    onError: Color(0xFF5C0714),
    errorContainer: Color(0xFF5A1722),
    onErrorContainer: Color(0xFFFFDADD),
    surface: Color(0xFF0A1128),
    onSurface: Color(0xFFEFF3FC),
    onSurfaceVariant: Color(0xFFB4C0DC),
    surfaceContainerLowest: Color(0xFF070C1D),
    surfaceContainerLow: Color(0xFF15203F),
    surfaceContainer: Color(0xFF1A264A),
    surfaceContainerHigh: Color(0xFF223056),
    surfaceContainerHighest: Color(0xFF2C3B66),
    outline: Color(0xFF8593B8),
    outlineVariant: Color(0xFF2C3B66),
    inverseSurface: Color(0xFFEFF3FC),
    onInverseSurface: AppPalette.ink,
    inversePrimary: Color(0xFF1B3FE4),
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static ThemeData _build(ColorScheme c, AppPalette palette) {
    final base = ThemeData(
      colorScheme: c,
      scaffoldBackgroundColor: c.surface,
      // Full-size tap targets on every platform, desktop web included.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    );
    final text = _text(base.textTheme, c);
    const button = Size(48, 52);
    const shape = StadiumBorder();
    const pad = EdgeInsets.symmetric(horizontal: 22, vertical: 14);

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: text,
      extensions: [palette],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: LiftPageTransitions(),
          TargetPlatform.windows: LiftPageTransitions(),
          TargetPlatform.linux: LiftPageTransitions(),
          TargetPlatform.macOS: LiftPageTransitions(),
          // Keeps the swipe back that people expect there.
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      dividerTheme: DividerThemeData(color: c.outlineVariant, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 72,
        titleTextStyle: text.headlineMedium,
        systemOverlayStyle: c.brightness == Brightness.light
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: button,
          padding: pad,
          shape: shape,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: button,
          padding: pad,
          shape: shape,
          foregroundColor: c.onSurface,
          side: BorderSide(color: c.outline, width: 1.5),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: button,
          shape: shape,
          textStyle: text.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        selectedColor: c.primary,
        checkmarkColor: c.onPrimary,
        side: BorderSide.none,
        shape: shape,
        labelStyle: text.labelMedium?.copyWith(
          color: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected) ? c.onPrimary : c.onSurface),
        ),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: c.onPrimary),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        border: border(c.outline),
        enabledBorder: border(c.outline),
        focusedBorder: border(c.primary, 2),
        errorBorder: border(c.error),
        focusedErrorBorder: border(c.error, 2),
        errorMaxLines: 3,
        helperMaxLines: 3,
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge,
        labelColor: c.onSurface,
        unselectedLabelColor: c.onSurfaceVariant,
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(Radii.sm),
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderRadius: BorderRadius.circular(2),
          borderSide: BorderSide(color: c.primary, width: 4),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
        ),
        constraints: const BoxConstraints(maxWidth: 640),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: c.onInverseSurface),
        actionTextColor: c.inversePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
      ),
      tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 400)),
    );
  }

  /// Funnel Display for names, headings and figures, Funnel Sans for reading.
  /// Nothing below 12px.
  static TextTheme _text(TextTheme base, ColorScheme c) {
    TextStyle head(double size, [FontWeight w = FontWeight.w700]) => TextStyle(
          fontFamily: 'Funnel Display',
          fontSize: size,
          fontWeight: w,
          height: 1.1,
          letterSpacing: size * -0.022,
          color: c.onSurface,
        );
    TextStyle read(double size, [FontWeight w = FontWeight.w400, Color? color]) =>
        TextStyle(
          fontFamily: 'Funnel Sans',
          fontSize: size,
          fontWeight: w,
          height: 1.4,
          letterSpacing: 0,
          color: color ?? c.onSurface,
        );
    return base.copyWith(
      displaySmall: head(38, FontWeight.w800),
      headlineMedium: head(30, FontWeight.w800),
      headlineSmall: head(25, FontWeight.w800),
      titleLarge: head(21),
      titleMedium: head(18),
      titleSmall: read(15.5, FontWeight.w700),
      bodyLarge: read(17),
      bodyMedium: read(15.5),
      bodySmall: read(14, FontWeight.w400, c.onSurfaceVariant),
      labelLarge: read(16, FontWeight.w700),
      labelMedium: read(14.5, FontWeight.w600),
      labelSmall: read(12, FontWeight.w600),
    );
  }
}
