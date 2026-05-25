import 'package:flutter/material.dart';

/// Design system color tokens and typography constants
class ThemeConstants {
  ThemeConstants._();

  // Brand Colors
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color primaryBlueDark = Color(0xFF1D4ED8);
  static const Color primaryBlueLight = Color(0xFF3B82F6);
  static const Color accentCyan = Color(0xFF06B6D4);
  static const Color accentPurple = Color(0xFF8B5CF6);
  static const Color accentGreen = Color(0xFF10B981);
  static const Color accentAmber = Color(0xFFF59E0B);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color warningOrange = Color(0xFFF97316);

  // Dark Theme Surface Colors
  static const Color darkBackground = Color(0xFF0A0F1E);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkSurfaceElevated = Color(0xFF1A2235);
  static const Color darkCard = Color(0xFF1E2A3A);
  static const Color darkBorder = Color(0xFF2A3A50);
  static const Color darkDivider = Color(0xFF1E2D42);

  // Light Theme Surface Colors
  static const Color lightBackground = Color(0xFFF0F4F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);

  // Status Colors
  static const Color statusDownloading = Color(0xFF2563EB);
  static const Color statusCompleted = Color(0xFF10B981);
  static const Color statusPaused = Color(0xFFF59E0B);
  static const Color statusFailed = Color(0xFFEF4444);
  static const Color statusPending = Color(0xFF6B7280);
  static const Color statusCanceled = Color(0xFF9CA3AF);

  // Gradient Definitions
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
  );

  static const LinearGradient speedGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF2563EB), Color(0x002563EB)],
  );

  static const LinearGradient darkCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1E2A3A), Color(0xFF1A2235)],
  );

  // Typography
  static const String fontFamily = 'Inter';
  static const double fontSizeXs = 11.0;
  static const double fontSizeSm = 12.0;
  static const double fontSizeBase = 14.0;
  static const double fontSizeMd = 15.0;
  static const double fontSizeLg = 16.0;
  static const double fontSizeXl = 18.0;
  static const double fontSize2xl = 22.0;
  static const double fontSize3xl = 28.0;

  // Spacing
  static const double spacingXs = 4.0;
  static const double spacingSm = 8.0;
  static const double spacingMd = 12.0;
  static const double spacingBase = 16.0;
  static const double spacingLg = 24.0;
  static const double spacingXl = 32.0;

  // Elevation
  static const double cardElevation = 0.0;
  static const double modalElevation = 8.0;
}
