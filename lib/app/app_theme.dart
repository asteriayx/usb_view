import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const background = Color(0xFFF5F6F7);
  static const surface = Color(0xFFFFFFFF);
  static const softSurface = Color(0xFFEAEDF0);
  static const navy = Color(0xFF2457A6);
  static const normal = Color(0xFF23845A);
  static const fault = Color(0xFFD83A3A);

  static ThemeData industrial() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: navy,
          brightness: Brightness.light,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).copyWith(
          primary: navy,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFE5EDFA),
          onPrimaryContainer: const Color(0xFF163B74),
          surface: surface,
          surfaceContainerLowest: surface,
          surfaceContainerLow: const Color(0xFFF8F9FA),
          surfaceContainer: surface,
          surfaceContainerHigh: softSurface,
          surfaceContainerHighest: const Color(0xFFDDE1E5),
          onSurface: const Color(0xFF15191E),
          onSurfaceVariant: const Color(0xFF66717C),
          outline: const Color(0xFF9AA4AD),
          outlineVariant: const Color(0xFFD7DCE1),
          error: fault,
          errorContainer: const Color(0xFFFFE6E5),
          onErrorContainer: const Color(0xFF8D2020),
          tertiary: normal,
          tertiaryContainer: const Color(0xFFDFF3E9),
          onTertiaryContainer: const Color(0xFF155B3D),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamilyFallback: const [
        'DIN Alternate',
        'Noto Sans SC',
        'HarmonyOS Sans SC',
      ],
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: background,
        foregroundColor: Color(0xFF15191E),
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFDCE1E5)),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFDCE1E5),
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD1D7DC)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD1D7DC)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: navy, width: 1.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFFE5EDFA)
                : surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? const Color(0xFF163B74)
                : const Color(0xFF66717C),
          ),
          textStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
            ),
          ),
          side: WidgetStateProperty.all(
            const BorderSide(color: Color(0xFFD1D7DC)),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0xFFE5EDFA),
        shadowColor: const Color(0x1A1A2530),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? const Color(0xFF163B74)
                : const Color(0xFF69747D),
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color(0xFF26313B),
        contentTextStyle: TextStyle(color: Colors.white),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
