import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../shared/theme/app_colors.dart';

export '../../shared/theme/app_colors.dart';

/// HealthBridge BD iOS Glassmorphism & Fluid Medical Design System theme.
class AppTheme {
  AppTheme._();

  static const double cardRadius = 20;
  static const double controlRadius = 14;
  static const double pillRadius = 999;
  static const double glassBlurSigma = 14;
  static const double headingLineHeight = 1.36;
  static const double bodyLineHeight = 1.44;

  static TextTheme _buildBilingualTextTheme({
    required Brightness brightness,
    required Color primaryText,
    required Color secondaryText,
  }) {
    final baseTheme = brightness == Brightness.dark
        ? ThemeData.dark(useMaterial3: true).textTheme
        : ThemeData.light(useMaterial3: true).textTheme;
    final notoTheme = GoogleFonts.notoSansBengaliTextTheme(baseTheme);
    final displayFont = GoogleFonts.poppins().fontFamily;
    final primaryFont = GoogleFonts.notoSansBengali().fontFamily;
    final fallback = <String>[
      if (primaryFont != null) primaryFont,
      if (displayFont != null) displayFont,
      'Noto Sans Bengali',
      'Poppins',
      'Roboto',
    ];

    TextStyle style(
      TextStyle? seed, {
      required double size,
      required FontWeight weight,
      required double height,
      required Color color,
      double? letterSpacing,
      bool useDisplayFont = false,
    }) {
      return (seed ?? const TextStyle()).copyWith(
        fontFamily: useDisplayFont ? (displayFont ?? primaryFont) : primaryFont,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        color: color,
      );
    }

    return notoTheme.copyWith(
      displayLarge: style(
        notoTheme.displayLarge,
        size: 32,
        weight: FontWeight.w700,
        height: 1.35,
        letterSpacing: -0.4,
        color: primaryText,
        useDisplayFont: true,
      ),
      displayMedium: style(
        notoTheme.displayMedium,
        size: 28,
        weight: FontWeight.w700,
        height: 1.35,
        letterSpacing: -0.3,
        color: primaryText,
        useDisplayFont: true,
      ),
      headlineLarge: style(
        notoTheme.headlineLarge,
        size: 24,
        weight: FontWeight.w700,
        height: headingLineHeight,
        letterSpacing: -0.2,
        color: primaryText,
      ),
      headlineMedium: style(
        notoTheme.headlineMedium,
        size: 21,
        weight: FontWeight.w700,
        height: headingLineHeight,
        letterSpacing: -0.15,
        color: primaryText,
      ),
      headlineSmall: style(
        notoTheme.headlineSmall,
        size: 18,
        weight: FontWeight.w600,
        height: 1.38,
        color: primaryText,
      ),
      titleLarge: style(
        notoTheme.titleLarge,
        size: 18,
        weight: FontWeight.w600,
        height: 1.38,
        color: primaryText,
      ),
      titleMedium: style(
        notoTheme.titleMedium,
        size: 16,
        weight: FontWeight.w600,
        height: 1.40,
        color: primaryText,
      ),
      titleSmall: style(
        notoTheme.titleSmall,
        size: 14,
        weight: FontWeight.w600,
        height: 1.40,
        color: primaryText,
      ),
      bodyLarge: style(
        notoTheme.bodyLarge,
        size: 15.5,
        weight: FontWeight.w400,
        height: bodyLineHeight,
        color: primaryText,
      ),
      bodyMedium: style(
        notoTheme.bodyMedium,
        size: 14,
        weight: FontWeight.w400,
        height: 1.45,
        color: primaryText,
      ),
      bodySmall: style(
        notoTheme.bodySmall,
        size: 12.5,
        weight: FontWeight.w400,
        height: 1.42,
        color: secondaryText,
      ),
      labelLarge: style(
        notoTheme.labelLarge,
        size: 14,
        weight: FontWeight.w600,
        height: 1.38,
        color: primaryText,
      ),
      labelMedium: style(
        notoTheme.labelMedium,
        size: 12.5,
        weight: FontWeight.w600,
        height: 1.38,
        color: secondaryText,
      ),
      labelSmall: style(
        notoTheme.labelSmall,
        size: 11.5,
        weight: FontWeight.w600,
        height: 1.38,
        letterSpacing: 0.15,
        color: secondaryText,
      ),
    );
  }

  static ThemeData get lightTheme {
    final textTheme = _buildBilingualTextTheme(
      brightness: Brightness.light,
      primaryText: AppColors.slateInk,
      secondaryText: AppColors.slateMuted,
    );

    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryTeal,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.primaryTeal,
      onPrimary: Colors.white,
      primaryContainer: AppColors.primaryTealLight,
      onPrimaryContainer: AppColors.primaryTealDark,
      secondary: AppColors.emeraldAccent,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.emeraldSoft,
      onSecondaryContainer: AppColors.primaryTealDark,
      surface: Colors.white,
      onSurface: AppColors.slateInk,
      onSurfaceVariant: AppColors.slateMuted,
      error: AppColors.emergencyCoral,
      onError: Colors.white,
      errorContainer: AppColors.emergencyCoralLight,
      onErrorContainer: AppColors.emergencyCoralDark,
      outline: AppColors.border,
      outlineVariant: AppColors.divider,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: GoogleFonts.notoSansBengali().fontFamily,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.iceCanvas,
      canvasColor: AppColors.iceCanvas,
      dividerColor: AppColors.divider,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.iceCanvas.withValues(alpha: 0.92),
        foregroundColor: AppColors.slateInk,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: const IconThemeData(color: AppColors.slateInk),
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: 0.94),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: AppColors.primaryTeal.withValues(alpha: 0.24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          minimumSize: const Size(double.infinity, 52),
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryTeal,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: textTheme.labelLarge?.copyWith(color: Colors.white),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryTeal,
          side: BorderSide(
            color: AppColors.primaryTeal.withValues(alpha: 0.35),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryTeal,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.92),
        hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.slateSubtle),
        labelStyle: textTheme.bodyMedium?.copyWith(color: AppColors.slateMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(
            color: AppColors.primaryTeal,
            width: 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AppColors.emergencyCoral),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(
            color: AppColors.emergencyCoral,
            width: 1.8,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.primaryTealLight.withValues(alpha: 0.65),
        // Light enough for the dark label on top of it.
        selectedColor: const Color(0xFFB5E0D9),
        checkmarkColor: AppColors.primaryTealDark,
        labelStyle: textTheme.labelMedium,
        side: BorderSide(
          color: AppColors.primaryTeal.withValues(alpha: 0.16),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(pillRadius),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.slateInk,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.94),
        selectedItemColor: AppColors.primaryTeal,
        unselectedItemColor: AppColors.slateMuted,
        selectedLabelStyle: textTheme.labelSmall?.copyWith(
          color: AppColors.primaryTeal,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: textTheme.labelSmall,
        type: BottomNavigationBarType.fixed,
        elevation: 6,
      ),
    );
  }

  static WidgetStateProperty<Color> _enabledColor(Color color) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? color.withValues(alpha: 0.38)
            : color,
      );

  static ThemeData get darkTheme {
    const darkPrimary = Color(0xFF2DD4BF);
    const darkSecondaryText = Color(0xFF94A3B8);

    final textTheme = _buildBilingualTextTheme(
      brightness: Brightness.dark,
      primaryText: Colors.white,
      secondaryText: darkSecondaryText,
    );

    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryTeal,
      brightness: Brightness.dark,
    ).copyWith(
      primary: darkPrimary,
      onPrimary: AppColors.slateInk,
      primaryContainer: AppColors.primaryTealDark,
      onPrimaryContainer: AppColors.primaryTealLight,
      secondary: AppColors.emeraldAccent,
      onSecondary: AppColors.slateInk,
      surface: AppColors.darkSurface,
      onSurface: Colors.white,
      onSurfaceVariant: darkSecondaryText,
      error: AppColors.emergencyCoral,
      onError: Colors.white,
      errorContainer: const Color(0xFF451419),
      onErrorContainer: AppColors.emergencyCoralLight,
      outline: Colors.white24,
      outlineVariant: Colors.white12,
    );

    return lightTheme.copyWith(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.darkCanvas,
      chipTheme: lightTheme.chipTheme.copyWith(
        backgroundColor: AppColors.darkSurfaceElevated,
        selectedColor: const Color(0xFF115E59),
        checkmarkColor: Colors.white,
        labelStyle: textTheme.labelMedium?.copyWith(color: Colors.white),
        side: BorderSide(color: darkPrimary.withValues(alpha: 0.30)),
      ),
      // The light theme's teal is too dim on a dark page.
      textButtonTheme: TextButtonThemeData(
        style: lightTheme.textButtonTheme.style?.copyWith(
          foregroundColor: _enabledColor(darkPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: lightTheme.outlinedButtonTheme.style?.copyWith(
          foregroundColor: _enabledColor(darkPrimary),
          side: WidgetStatePropertyAll(
            BorderSide(color: darkPrimary.withValues(alpha: 0.45)),
          ),
        ),
      ),
      canvasColor: AppColors.darkCanvas,
      dividerColor: Colors.white12,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkCanvas.withValues(alpha: 0.92),
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: AppColors.glassBorderDark),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryTeal,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          minimumSize: const Size(double.infinity, 52),
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurfaceElevated,
        hintStyle: textTheme.bodyMedium?.copyWith(color: darkSecondaryText),
        labelStyle: textTheme.bodyMedium?.copyWith(color: darkSecondaryText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: Colors.white24),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: Colors.white24),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: darkPrimary, width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.darkSurface,
        selectedItemColor: darkPrimary,
        unselectedItemColor: darkSecondaryText,
        selectedLabelStyle: textTheme.labelSmall?.copyWith(
          color: darkPrimary,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: textTheme.labelSmall?.copyWith(
          color: darkSecondaryText,
        ),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
    );
  }
}
