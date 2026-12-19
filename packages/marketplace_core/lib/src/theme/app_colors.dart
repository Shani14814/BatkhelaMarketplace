import 'package:flutter/material.dart';

/// Unified Parsalpanda Signature Red Design Tokens
///
/// Visual Direction:
/// - Primary: Parsalpanda Crimson Red (#C8102E)
/// - Deep Crimson Dark: (#9E0B22) / Luxury Burgundy (#7F0A1B)
/// - Soft Rose Tint: (#FFF1F2) / Blush Badge (#FEE2E2)
/// - Warm Rose Accent: (#FDA4AF) / Coral (#FE7766)
/// - Semantic Success: Emerald Green (#16A34A) strictly for LIVE / Online / Delivered states
class AppColors {
  // Primary Brand Colors (Parsalpanda Signature Red)
  static const Color primary = Color(0xFFC8102E);
  static const Color primaryLight = Color(0xFFFFF1F2);
  static const Color primaryDark = Color(0xFF9E0B22);
  static const Color brandRedDeep = Color(0xFF7F0A1B);
  static const Color roseBadge = Color(0xFFFEE2E2);
  static const Color softRose = Color(0xFFFDA4AF);

  // Indigo Accent (Secondary / Supporting Accent)
  static const Color indigo = Color(0xFF5354C7);
  static const Color indigoLight = Color(0xFFEEF0FF);
  static const Color secondary = primaryDark;
  static const Color secondaryLight = primaryLight;
  static const Color secondaryDark = brandRedDeep;

  // Warm Coral Accent
  static const Color coral = Color(0xFFFE7766);
  static const Color coralLight = Color(0xFFFFECE9);
  static const Color accentCoral = coral;

  // Soft Rose Blush (backwards-compatible token replacing legacy cyan)
  static const Color softCyan = Color(0xFFFECDD3);
  static const Color softCyanLight = Color(0xFFFFF1F2);
  static const Color accentCyan = softRose;

  // Background & Surface (Clean Crisp Neutral Foundation)
  static const Color backgroundLight = Color(0xFFF8F7F9);
  static const Color surfaceLight = Colors.white;
  static const Color surfaceContainerLight = Color(0xFFFFF9FA);
  static const Color backgroundDark = Color(0xFF0F1117);
  static const Color surfaceDark = Color(0xFF181A22);
  static const Color surfaceContainerDark = Color(0xFF222530);

  // Text & Typography
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textTertiary = Color(0xFF94A3B8);
  static const Color textInverse = Colors.white;

  // Borders & Dividers
  static const Color borderLight = Color(0xFFE2E8F0);
  static const Color borderDark = Color(0xFF2E3240);

  // Semantic Status Colors (Emerald Green reserved strictly for live/success indicators)
  static const Color success = Color(0xFF16A34A);
  static const Color successLight = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFD97706);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFFEE2E2);
  static const Color info = Color(0xFFC8102E);
  static const Color infoLight = Color(0xFFFFF1F2);

  // Role Badge Accents (Parsalpanda Red System)
  static const Color customerBadge = Color(0xFFC8102E);
  static const Color vendorBadge = Color(0xFF9E0B22);
  static const Color riderBadge = Color(0xFFFE7766);
  static const Color adminBadge = Color(0xFF7F0A1B);
}
