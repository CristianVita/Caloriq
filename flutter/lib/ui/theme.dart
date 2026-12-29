import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../domain/meal.dart';

// Brand palette. Emerald is the single accent; everything else is a
// green-tinted neutral so surfaces feel cohesive without competing with it.
const emerald100 = Color(0xFFD1FAE5);
const emerald300 = Color(0xFF6EE7B7);
const emerald400 = Color(0xFF34D399);
const emerald600 = Color(0xFF059669);
const emerald700 = Color(0xFF047857);
const emerald800 = Color(0xFF065F46);
const emerald950 = Color(0xFF022C22);

/// 4-point spacing scale.
abstract final class Spacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;

  /// Horizontal padding of every screen's content.
  static const screen = 20.0;
}

/// Semantic colours Material 3 has no slot for.
class CaloriqColors extends ThemeExtension<CaloriqColors> {
  const CaloriqColors({
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.heroStart,
    required this.heroEnd,
    required this.card,
  });

  final Color protein;
  final Color carbs;
  final Color fat;
  final Color fiber;
  final Color heroStart;
  final Color heroEnd;

  /// Cards that must stand out from the background.
  final Color card;

  static const onHero = Colors.white;

  /// Hero panel once the calorie target is passed.
  static const overStart = Color(0xFFB91C1C);
  static const overEnd = Color(0xFF9D174D);

  /// Macro colours readable on the hero panel.
  static const heroProtein = Color(0xFFBFDBFE);
  static const heroCarbs = Color(0xFFFDE68A);
  static const heroFat = Color(0xFFFBCFE8);

  /// Saturated enough for white text in both themes.
  static Color meal(MealCategory category) => switch (category) {
    MealCategory.breakfast => const Color(0xFFB45309),
    MealCategory.lunch => const Color(0xFF047857),
    MealCategory.dinner => const Color(0xFF4F46E5),
    MealCategory.snack => const Color(0xFFDB2777),
    MealCategory.other => const Color(0xFF0E7490),
  };

  static const light = CaloriqColors(
    protein: Color(0xFF2563EB),
    carbs: Color(0xFFD97706),
    fat: Color(0xFFDB2777),
    fiber: Color(0xFF7C3AED),
    heroStart: emerald700,
    heroEnd: Color(0xFF0E7490),
    card: Colors.white,
  );

  static const dark = CaloriqColors(
    protein: Color(0xFF60A5FA),
    carbs: Color(0xFFFBBF24),
    fat: Color(0xFFF472B6),
    fiber: Color(0xFFA78BFA),
    heroStart: emerald700,
    heroEnd: Color(0xFF155E75),
    card: Color(0xFF1D2824),
  );

  @override
  CaloriqColors copyWith() => this;

  @override
  CaloriqColors lerp(CaloriqColors? other, double t) => t < 0.5 || other == null ? this : other;
}

extension CaloriqTheme on BuildContext {
  CaloriqColors get caloriqColors => Theme.of(this).extension<CaloriqColors>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: emerald700,
  onPrimary: Colors.white,
  primaryContainer: emerald100,
  onPrimaryContainer: emerald950,
  secondary: Color(0xFF4B635A),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xFFCEE9DC),
  onSecondaryContainer: Color(0xFF082018),
  tertiary: Color(0xFF3E6374),
  onTertiary: Colors.white,
  tertiaryContainer: Color(0xFFC2E8FC),
  onTertiaryContainer: Color(0xFF001F2A),
  error: Color(0xFFBA1A1A),
  onError: Colors.white,
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF410002),
  surface: Color(0xFFE9F3EE),
  onSurface: Color(0xFF151D1A),
  onSurfaceVariant: Color(0xFF404944),
  outline: Color(0xFF707974),
  outlineVariant: Color(0xFFBFC9C3),
  inverseSurface: Color(0xFF2A322F),
  onInverseSurface: Color(0xFFEDF2EF),
  inversePrimary: emerald300,
  surfaceDim: Color(0xFFD6DBD8),
  surfaceBright: Color(0xFFF6FBF8),
  surfaceContainerLowest: Colors.white,
  surfaceContainerLow: Color(0xFFF0F5F2),
  surfaceContainer: Color(0xFFEAEFEC),
  surfaceContainerHigh: Color(0xFFE4EAE6),
  surfaceContainerHighest: Color(0xFFDFE4E1),
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: emerald400,
  onPrimary: emerald950,
  primaryContainer: emerald800,
  onPrimaryContainer: emerald100,
  secondary: Color(0xFFB2CCC0),
  onSecondary: Color(0xFF1E352C),
  secondaryContainer: Color(0xFF344C42),
  onSecondaryContainer: Color(0xFFCEE9DC),
  tertiary: Color(0xFFA6CCDF),
  onTertiary: Color(0xFF083544),
  tertiaryContainer: Color(0xFF254B5B),
  onTertiaryContainer: Color(0xFFC2E8FC),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000A),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF0B1210),
  onSurface: Color(0xFFDEE4E0),
  onSurfaceVariant: Color(0xFFBFC9C3),
  outline: Color(0xFF89938E),
  outlineVariant: Color(0xFF404944),
  inverseSurface: Color(0xFFDEE4E0),
  onInverseSurface: Color(0xFF2A322F),
  inversePrimary: emerald700,
  surfaceDim: Color(0xFF0B1210),
  surfaceBright: Color(0xFF313936),
  surfaceContainerLowest: Color(0xFF060D0B),
  surfaceContainerLow: Color(0xFF131B18),
  surfaceContainer: Color(0xFF17201C),
  surfaceContainerHigh: Color(0xFF212A27),
  surfaceContainerHighest: Color(0xFF2C3531),
);

/// [dynamicScheme] is the wallpaper palette, used instead of emerald when given.
ThemeData caloriqTheme(Brightness brightness, [ColorScheme? dynamicScheme]) {
  final dark = brightness == Brightness.dark;
  final scheme = dynamicScheme ?? (dark ? _darkScheme : _lightScheme);
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  TextStyle style(double size, double line, FontWeight weight, [double spacing = 0]) =>
      TextStyle(fontSize: size, height: line / size, fontWeight: weight, letterSpacing: spacing * size);
  final text = base.textTheme.merge(
    TextTheme(
      displayLarge: style(57, 64, FontWeight.bold, -0.02),
      headlineMedium: style(28, 36, FontWeight.w600, -0.01),
      titleLarge: style(22, 28, FontWeight.w600),
      titleMedium: style(16, 24, FontWeight.w600, 0.01),
      titleSmall: style(14, 20, FontWeight.w500, 0.01),
      bodyLarge: style(16, 24, FontWeight.normal, 0.01),
      bodyMedium: style(14, 20, FontWeight.normal, 0.015),
      bodySmall: style(12, 16, FontWeight.normal, 0.03),
      labelLarge: style(14, 20, FontWeight.w600, 0.01),
      labelMedium: style(12, 16, FontWeight.w600, 0.04),
      labelSmall: style(11, 16, FontWeight.w500, 0.04),
    ),
  );
  RoundedRectangleBorder round(double radius) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text,
    extensions: [dark ? CaloriqColors.dark : CaloriqColors.light],
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 3,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(margin: EdgeInsets.zero, shape: round(20)),
    dialogTheme: DialogThemeData(shape: round(28)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: const CircleBorder(),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelMedium?.copyWith(
          color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(indicatorColor: scheme.primaryContainer),
    // iOS keeps its own transition, so that swiping back works.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: _SlideFade(), TargetPlatform.iOS: CupertinoPageTransitionsBuilder()},
    ),
  );
}

/// A short slide with a fade; going back runs the other way.
class _SlideFade extends PageTransitionsBuilder {
  const _SlideFade();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    Widget slide(Animation<double> progress, Offset from, Offset to, Widget child) => SlideTransition(
      position: Tween(begin: from, end: to).chain(CurveTween(curve: Curves.easeInOut)).animate(progress),
      child: child,
    );
    return slide(
      secondaryAnimation,
      Offset.zero,
      const Offset(-0.2, 0),
      FadeTransition(opacity: animation, child: slide(animation, const Offset(0.2, 0), Offset.zero, child)),
    );
  }
}
