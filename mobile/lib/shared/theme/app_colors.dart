import 'package:flutter/material.dart';

/// Color tokens for the HealthBridge BD iOS Glassmorphism
/// & Fluid Medical Design System.
class AppColors {
  AppColors._();

  // Brand & Primary Medical Palette
  static const Color primaryTeal = Color(0xFF0F766E);
  static const Color primaryTealDark = Color(0xFF115E59);
  static const Color primaryTealLight = Color(0xFFE6F4F1);
  static const Color emeraldAccent = Color(0xFF10B981);
  static const Color emeraldSoft = Color(0xFFD1FAE5);
  static const Color slateInk = Color(0xFF0F172A);
  static const Color slateMuted = Color(0xFF475569);
  static const Color slateSubtle = Color(0xFF94A3B8);
  static const Color iceCanvas = Color(0xFFF4F8FA);
  static const Color emergencyCoral = Color(0xFFEF4444);
  static const Color emergencyCoralDark = Color(0xFFB91C1C);
  static const Color emergencyCoralLight = Color(0xFFFEE2E2);
  static const Color amberWarm = Color(0xFFF59E0B);
  static const Color amberWarmDark = Color(0xFFB45309);
  static const Color amberWarmLight = Color(0xFFFEF3C7);

  // Dark Mode Surfaces
  static const Color darkCanvas = Color(0xFF0B1220);
  static const Color darkSurface = Color(0xFF131D2E);
  static const Color darkSurfaceElevated = Color(0xFF1A273D);

  // iOS Glassmorphism Tokens
  static const Color glassLight = Color(0xB8FFFFFF);
  static const Color glassDark = Color(0xB3162032);
  static const Color glassBorderLight = Color(0x59FFFFFF); // 0.35 white
  static const Color glassBorderDark = Color(0x2EFFFFFF); // 0.18 white
  static const Color ambientShadow = Color(0x120F172A);

  // Backward-compatible semantic aliases used across screens
  static const Color primary = primaryTeal;
  static const Color primaryDark = primaryTealDark;
  static const Color primaryLight = primaryTealLight;
  static const Color success = emeraldAccent;
  static const Color successLight = emeraldSoft;
  static const Color warning = amberWarm;
  static const Color warningLight = amberWarmLight;
  static const Color danger = emergencyCoral;
  static const Color dangerDark = emergencyCoralDark;
  static const Color dangerLight = emergencyCoralLight;
  static const Color teal = Color(0xFF0D9488);
  static const Color purple = Color(0xFF6366F1);
  static const Color background = iceCanvas;
  static const Color card = Color(0xFFFFFFFF);
  static const Color textPrimary = slateInk;
  static const Color textSecondary = slateMuted;
  static const Color textHint = slateSubtle;
  static const Color divider = Color(0xFFE2E8F0);
  static const Color border = Color(0xFFDCE6EE);
}
