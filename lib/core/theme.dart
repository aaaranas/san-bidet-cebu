// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:google_fonts/google_fonts.dart';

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
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 28.0;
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
  });

  final Color spray;
  final Color seat;
  final Color tabo;
  final Color positive;
  final Color caution;

  /// Decorative only: stars always sit next to the figure.
  final Color star;

  static const light = AppPalette(
    spray: Color(0xFF0B6F66),
    seat: Color(0xFF6A48C7),
    tabo: Color(0xFF1F62A8),
    positive: Color(0xFF0B6B45),
    caution: Color(0xFF855300),
    star: Color(0xFFC98A00),
  );

  static const dark = AppPalette(
    spray: Color(0xFF5AD3C7),
    seat: Color(0xFFB7A3FF),
    tabo: Color(0xFF86BDFF),
    positive: Color(0xFF63DBA7),
    caution: Color(0xFFF2B84B),
    star: Color(0xFFF2B84B),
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
  bool get isWide => MediaQuery.sizeOf(this).width >= 900;

  /// Honours the system's "reduce motion" setting.
  Duration motion([int ms = 250]) => MediaQuery.disableAnimationsOf(this)
      ? Duration.zero
      : Duration(milliseconds: ms);
}

abstract final class AppTheme {
  static final light = _build(_lightScheme, AppPalette.light);
  static final dark = _build(_darkScheme, AppPalette.dark);

  /// Waits for the bundled fonts. Laying text out before they arrive measures
  /// it in a fallback font, which leaves chip labels cut short.
  static Future<void> loadFonts() => GoogleFonts.pendingFonts([light, dark]);

  /// Neutral surfaces with one brand green, so on the map the colours that
  /// stand out are the pins.
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0B6B45),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFD5F2E3),
    onPrimaryContainer: Color(0xFF053D27),
    secondary: Color(0xFF3F4A45),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFE3EEE8),
    onSecondaryContainer: Color(0xFF16231D),
    error: Color(0xFFB3261E),
    onError: Colors.white,
    errorContainer: Color(0xFFFBE4E2),
    onErrorContainer: Color(0xFF6B120C),
    surface: Colors.white,
    onSurface: Color(0xFF17191A),
    onSurfaceVariant: Color(0xFF555B5E),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFF7F8F8),
    surfaceContainer: Color(0xFFF2F4F4),
    surfaceContainerHigh: Color(0xFFECEEEE),
    surfaceContainerHighest: Color(0xFFE5E8E8),
    outline: Color(0xFF7A8184),
    outlineVariant: Color(0xFFDDE1E1),
    inverseSurface: Color(0xFF232627),
    onInverseSurface: Color(0xFFF3F5F5),
    inversePrimary: Color(0xFF63DBA7),
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF63DBA7),
    onPrimary: Color(0xFF00301D),
    primaryContainer: Color(0xFF0E4A32),
    onPrimaryContainer: Color(0xFFC6F5DD),
    secondary: Color(0xFFBECAC4),
    onSecondary: Color(0xFF1F2A25),
    secondaryContainer: Color(0xFF2B3933),
    onSecondaryContainer: Color(0xFFDCEBE3),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF5A0F0A),
    errorContainer: Color(0xFF4A1B17),
    onErrorContainer: Color(0xFFFFDAD5),
    surface: Color(0xFF131516),
    onSurface: Color(0xFFECEEEE),
    onSurfaceVariant: Color(0xFFADB4B6),
    surfaceContainerLowest: Color(0xFF0D0F0F),
    surfaceContainerLow: Color(0xFF181B1C),
    surfaceContainer: Color(0xFF1D2021),
    surfaceContainerHigh: Color(0xFF26292B),
    surfaceContainerHighest: Color(0xFF303436),
    outline: Color(0xFF878F92),
    outlineVariant: Color(0xFF34393B),
    inverseSurface: Color(0xFFECEEEE),
    onInverseSurface: Color(0xFF1B1D1E),
    inversePrimary: Color(0xFF0B6B45),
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
    const button = Size(48, 48);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md));
    const pad = EdgeInsets.symmetric(horizontal: 18, vertical: 12);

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
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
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
          side: BorderSide(color: c.outline),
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
        backgroundColor: c.surface,
        selectedColor: c.primaryContainer,
        side: BorderSide(color: c.outlineVariant),
        shape: const StadiumBorder(),
        labelStyle: text.labelMedium?.copyWith(color: c.onSurface),
        secondaryLabelStyle:
            text.labelMedium?.copyWith(color: c.onPrimaryContainer),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceContainerLow,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: border(c.outline),
        enabledBorder: border(c.outline),
        focusedBorder: border(c.primary, 2),
        errorBorder: border(c.error),
        focusedErrorBorder: border(c.error, 2),
        errorMaxLines: 3,
        helperMaxLines: 3,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primaryContainer,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primaryContainer,
        selectedLabelTextStyle: text.labelSmall,
        unselectedLabelTextStyle: text.labelSmall,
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
        shape: shape,
      ),
      tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 400)),
    );
  }

  /// Bricolage Grotesque for headings, Plus Jakarta Sans for reading. Nothing
  /// below 12px.
  static TextTheme _text(TextTheme base, ColorScheme c) {
    TextStyle head(double size, [FontWeight w = FontWeight.w700]) =>
        GoogleFonts.bricolageGrotesque(
          fontSize: size,
          fontWeight: w,
          height: 1.2,
          letterSpacing: -0.4,
          color: c.onSurface,
        );
    TextStyle read(double size, [FontWeight w = FontWeight.w400, Color? color]) =>
        GoogleFonts.plusJakartaSans(
          fontSize: size,
          fontWeight: w,
          height: 1.45,
          letterSpacing: 0,
          color: color ?? c.onSurface,
        );
    return base.copyWith(
      displaySmall: head(34, FontWeight.w800),
      headlineMedium: head(28),
      headlineSmall: head(24),
      titleLarge: head(20),
      titleMedium: read(16, FontWeight.w700),
      titleSmall: read(14.5, FontWeight.w700),
      bodyLarge: read(16),
      bodyMedium: read(14.5),
      bodySmall: read(13, FontWeight.w400, c.onSurfaceVariant),
      labelLarge: read(15, FontWeight.w700),
      labelMedium: read(13.5, FontWeight.w600),
      labelSmall: read(12, FontWeight.w600),
    );
  }
}
