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

/// Colours beyond Material's roles. The app is black, white and grey. Warm
/// pastels mark the details: scores, types, stars, people and states. They are
/// fills under [ink], the same day and night, and never the only sign of
/// anything. Contrast is checked in `test/theme_test.dart`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.card,
    required this.dock,
    required this.floating,
    required this.star,
  });

  static const apricot = Color(0xFFFFC49B);
  static const rose = Color(0xFFF9BFC6);
  static const butter = Color(0xFFFBDF8B);
  static const sage = Color(0xFFCBDDB4);
  static const lilac = Color(0xFFDCC9EC);

  static Color forType(BidetType type) => switch (type) {
        BidetType.sprayHose => apricot,
        BidetType.bidetSeat => rose,
        BidetType.tabo => butter,
      };

  static const ink = Color(0xFF0B0B0B);

  /// Quiet text and icons on [dock].
  static const onDock = Color(0xFFBDBDBD);

  /// Under whatever floats.
  static const shadow = Color(0x73000000);

  /// Cards and text fields.
  final Color card;

  /// The navigation bar, dark in both themes.
  final Color dock;

  /// Buttons and fields over the map. Lighter than a card at night, since a
  /// shadow does not show there.
  final Color floating;

  /// Deep enough to show on a white card by day.
  final Color star;

  static const light = AppPalette(
    card: Colors.white,
    dock: ink,
    floating: Colors.white,
    star: Color(0xFFD6702F),
  );

  static const dark = AppPalette(
    card: Color(0xFF1B1B1B),
    dock: Color(0xFF2B2B2B),
    floating: Color(0xFF2B2B2B),
    star: apricot,
  );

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

  /// What the floating dock, or the phone's own bar, covers at the bottom.
  double get bottomInset => MediaQuery.paddingOf(this).bottom;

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

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppPalette.ink,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFE0E0E0),
    onPrimaryContainer: AppPalette.ink,
    secondary: AppPalette.ink,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFE6E6E6),
    onSecondaryContainer: AppPalette.ink,
    error: Color(0xFFB3182A),
    onError: Colors.white,
    errorContainer: Color(0xFFFBE4E6),
    onErrorContainer: Color(0xFF6B0A17),
    surface: Color(0xFFF2F2F2),
    onSurface: AppPalette.ink,
    onSurfaceVariant: Color(0xFF565656),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Color(0xFFEBEBEB),
    surfaceContainerHigh: Color(0xFFE3E3E3),
    surfaceContainerHighest: Color(0xFFDBDBDB),
    outline: Color(0xFF7C7C7C),
    outlineVariant: Color(0xFFD6D6D6),
    inverseSurface: AppPalette.ink,
    onInverseSurface: Colors.white,
    inversePrimary: Colors.white,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Colors.white,
    onPrimary: AppPalette.ink,
    primaryContainer: Color(0xFF3A3A3A),
    onPrimaryContainer: Colors.white,
    secondary: Color(0xFFE0E0E0),
    onSecondary: AppPalette.ink,
    secondaryContainer: Color(0xFF333333),
    onSecondaryContainer: Colors.white,
    error: Color(0xFFFFB0B6),
    onError: Color(0xFF5C0714),
    errorContainer: Color(0xFF5A1722),
    onErrorContainer: Color(0xFFFFDADD),
    surface: Color(0xFF0E0E0E),
    onSurface: Color(0xFFF5F5F5),
    onSurfaceVariant: Color(0xFFBDBDBD),
    surfaceContainerLowest: Color(0xFF080808),
    surfaceContainerLow: Color(0xFF1B1B1B),
    surfaceContainer: Color(0xFF222222),
    surfaceContainerHigh: Color(0xFF2B2B2B),
    surfaceContainerHighest: Color(0xFF383838),
    outline: Color(0xFF8E8E8E),
    outlineVariant: Color(0xFF383838),
    inverseSurface: Color(0xFFF5F5F5),
    onInverseSurface: AppPalette.ink,
    inversePrimary: AppPalette.ink,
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
