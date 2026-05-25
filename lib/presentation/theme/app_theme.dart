import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/theme_constants.dart';

/// AeroGet Application Theme
/// Implements a premium dark/light theme with Fluent Design influences
class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: ThemeConstants.primaryBlue,
          secondary: ThemeConstants.accentCyan,
          tertiary: ThemeConstants.accentPurple,
          surface: ThemeConstants.darkSurface,
          error: ThemeConstants.dangerRed,
        ),
        scaffoldBackgroundColor: ThemeConstants.darkBackground,
        textTheme: _buildTextTheme(Brightness.dark),
        cardTheme: CardThemeData(
          color: ThemeConstants.darkCard,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: ThemeConstants.darkBorder, width: 1),
          ),
          margin: EdgeInsets.zero,
        ),
        dividerTheme: const DividerThemeData(
          color: ThemeConstants.darkDivider,
          thickness: 1,
          space: 1,
        ),
        iconTheme: const IconThemeData(color: Color(0xFF94A3B8), size: 18),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: ThemeConstants.darkSurfaceElevated,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: ThemeConstants.darkBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: ThemeConstants.darkBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: ThemeConstants.primaryBlue, width: 2),
          ),
          hintStyle: const TextStyle(color: Color(0xFF4B5563)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: ThemeConstants.primaryBlue,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: ThemeConstants.primaryBlue,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
        ),
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(
            color: const Color(0xFF1E2A3A),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: ThemeConstants.darkBorder),
          ),
          textStyle: const TextStyle(color: Colors.white, fontSize: 12),
          waitDuration: const Duration(milliseconds: 600),
        ),
        scrollbarTheme: ScrollbarThemeData(
          thumbColor: WidgetStateProperty.all(const Color(0xFF2A3A50)),
          trackColor: WidgetStateProperty.all(Colors.transparent),
          radius: const Radius.circular(4),
          thickness: WidgetStateProperty.all(4),
        ),
        listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        ),
        extensions: [AeroGetThemeExtension.dark],
      );

  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: const ColorScheme.light(
          primary: ThemeConstants.primaryBlue,
          secondary: ThemeConstants.accentCyan,
          tertiary: ThemeConstants.accentPurple,
          surface: ThemeConstants.lightSurface,
          error: ThemeConstants.dangerRed,
        ),
        scaffoldBackgroundColor: ThemeConstants.lightBackground,
        textTheme: _buildTextTheme(Brightness.light),
        cardTheme: CardThemeData(
          color: ThemeConstants.lightCard,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: ThemeConstants.lightBorder, width: 1),
          ),
          margin: EdgeInsets.zero,
        ),
        dividerTheme: const DividerThemeData(
          color: ThemeConstants.lightBorder,
          thickness: 1,
          space: 1,
        ),
        extensions: [AeroGetThemeExtension.light],
      );

  static TextTheme _buildTextTheme(Brightness brightness) {
    final baseColor = brightness == Brightness.dark ? Colors.white : const Color(0xFF0F172A);
    final subtleColor = brightness == Brightness.dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return TextTheme(
      displayLarge: GoogleFonts.inter(
        fontSize: 28, fontWeight: FontWeight.w700, color: baseColor),
      displayMedium: GoogleFonts.inter(
        fontSize: 22, fontWeight: FontWeight.w600, color: baseColor),
      headlineLarge: GoogleFonts.inter(
        fontSize: 20, fontWeight: FontWeight.w600, color: baseColor),
      headlineMedium: GoogleFonts.inter(
        fontSize: 18, fontWeight: FontWeight.w600, color: baseColor),
      titleLarge: GoogleFonts.inter(
        fontSize: 16, fontWeight: FontWeight.w600, color: baseColor),
      titleMedium: GoogleFonts.inter(
        fontSize: 14, fontWeight: FontWeight.w500, color: baseColor),
      titleSmall: GoogleFonts.inter(
        fontSize: 13, fontWeight: FontWeight.w500, color: subtleColor),
      bodyLarge: GoogleFonts.inter(
        fontSize: 14, fontWeight: FontWeight.w400, color: baseColor),
      bodyMedium: GoogleFonts.inter(
        fontSize: 13, fontWeight: FontWeight.w400, color: baseColor),
      bodySmall: GoogleFonts.inter(
        fontSize: 12, fontWeight: FontWeight.w400, color: subtleColor),
      labelLarge: GoogleFonts.inter(
        fontSize: 12, fontWeight: FontWeight.w600, color: baseColor,
        letterSpacing: 0.5),
      labelSmall: GoogleFonts.inter(
        fontSize: 11, fontWeight: FontWeight.w500, color: subtleColor,
        letterSpacing: 0.3),
    );
  }
}

/// Custom theme extension for AeroGet-specific design tokens
class AeroGetThemeExtension extends ThemeExtension<AeroGetThemeExtension> {
  final Color sidebarBackground;
  final Color sidebarHover;
  final Color sidebarSelected;
  final Color sidebarSelectedText;
  final Color sidebarText;
  final Color titlebarBackground;
  final Color progressTrackColor;
  final Color cardHoverColor;
  final Color badgeBackground;

  const AeroGetThemeExtension({
    required this.sidebarBackground,
    required this.sidebarHover,
    required this.sidebarSelected,
    required this.sidebarSelectedText,
    required this.sidebarText,
    required this.titlebarBackground,
    required this.progressTrackColor,
    required this.cardHoverColor,
    required this.badgeBackground,
  });

  static const dark = AeroGetThemeExtension(
    sidebarBackground: Color(0xFF0D1526),
    sidebarHover: Color(0xFF1A2538),
    sidebarSelected: Color(0xFF1E3A5F),
    sidebarSelectedText: Color(0xFF60A5FA),
    sidebarText: Color(0xFF94A3B8),
    titlebarBackground: Color(0xFF0A0F1E),
    progressTrackColor: Color(0xFF1E2A3A),
    cardHoverColor: Color(0xFF1E2A3A),
    badgeBackground: Color(0xFF1E3A5F),
  );

  static const light = AeroGetThemeExtension(
    sidebarBackground: Color(0xFFF8FAFC),
    sidebarHover: Color(0xFFEFF6FF),
    sidebarSelected: Color(0xFFDBEAFE),
    sidebarSelectedText: Color(0xFF1D4ED8),
    sidebarText: Color(0xFF475569),
    titlebarBackground: Color(0xFFFFFFFF),
    progressTrackColor: Color(0xFFE2E8F0),
    cardHoverColor: Color(0xFFF8FAFC),
    badgeBackground: Color(0xFFDBEAFE),
  );

  @override
  ThemeExtension<AeroGetThemeExtension> copyWith({
    Color? sidebarBackground,
    Color? sidebarHover,
    Color? sidebarSelected,
    Color? sidebarSelectedText,
    Color? sidebarText,
    Color? titlebarBackground,
    Color? progressTrackColor,
    Color? cardHoverColor,
    Color? badgeBackground,
  }) =>
      AeroGetThemeExtension(
        sidebarBackground: sidebarBackground ?? this.sidebarBackground,
        sidebarHover: sidebarHover ?? this.sidebarHover,
        sidebarSelected: sidebarSelected ?? this.sidebarSelected,
        sidebarSelectedText: sidebarSelectedText ?? this.sidebarSelectedText,
        sidebarText: sidebarText ?? this.sidebarText,
        titlebarBackground: titlebarBackground ?? this.titlebarBackground,
        progressTrackColor: progressTrackColor ?? this.progressTrackColor,
        cardHoverColor: cardHoverColor ?? this.cardHoverColor,
        badgeBackground: badgeBackground ?? this.badgeBackground,
      );

  @override
  ThemeExtension<AeroGetThemeExtension> lerp(
      ThemeExtension<AeroGetThemeExtension>? other, double t) {
    if (other is! AeroGetThemeExtension) return this;
    return AeroGetThemeExtension(
      sidebarBackground: Color.lerp(sidebarBackground, other.sidebarBackground, t)!,
      sidebarHover: Color.lerp(sidebarHover, other.sidebarHover, t)!,
      sidebarSelected: Color.lerp(sidebarSelected, other.sidebarSelected, t)!,
      sidebarSelectedText: Color.lerp(sidebarSelectedText, other.sidebarSelectedText, t)!,
      sidebarText: Color.lerp(sidebarText, other.sidebarText, t)!,
      titlebarBackground: Color.lerp(titlebarBackground, other.titlebarBackground, t)!,
      progressTrackColor: Color.lerp(progressTrackColor, other.progressTrackColor, t)!,
      cardHoverColor: Color.lerp(cardHoverColor, other.cardHoverColor, t)!,
      badgeBackground: Color.lerp(badgeBackground, other.badgeBackground, t)!,
    );
  }
}
