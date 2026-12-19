import 'package:flutter/material.dart';

/// Unified Soft & Executive Parsalpanda Design Tokens (Matched to Parcel Panda Logo)
///
/// Visual Direction:
/// - Primary Brand Red (Logo Parcel & Accent): #C81D32
/// - Hover / Deep Crimson: #A31426 | Luxury Dark Burgundy: #7A1020
/// - Soft Warm Canvas Background (Logo Cream): #FAF6F0 / #FBF8F3
/// - Warm Cream Badge Surface: #F7EFE4
/// - Pure Elevated Card Surface: #FFFFFF with ultra-soft warm borders (#EFE6DA)
/// - Soft Blush / Rose Tints: #FDF2F4 / #FBE4E8
/// - Panda Ink Typography: #18181B primary, #57534E secondary, #8C857B muted
/// - Semantic Status: Soft Emerald #15803D / #ECFDF5, Soft Amber #B45309 / #FEF3C7
class AppColors {
  // Primary Brand Colors (Parsalpanda Signature Red — Matched to Logo)
  static const Color primary = Color(0xFFC81D32);
  static const Color primaryLight = Color(0xFFFDF2F4);
  static const Color primaryDark = Color(0xFFA31426);
  static const Color brandRedDeep = Color(0xFF7A1020);
  static const Color roseBadge = Color(0xFFFBE4E8);
  static const Color softRose = Color(0xFFFDA4AF);
  static const Color creamSurface = Color(0xFFF7EFE4);

  // Supporting Accent (Secondary / Category Highlights)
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
  static const Color softCyan = Color(0xFFFBE4E8);
  static const Color softCyanLight = Color(0xFFFDF2F4);
  static const Color accentCyan = softRose;

  // Background & Surface (Soft Warm Cream Canvas + Crisp Pure White Cards)
  static const Color backgroundLight = Color(0xFFFAF6F0);
  static const Color surfaceLight = Colors.white;
  static const Color surfaceContainerLight = Color(0xFFFBF8F3);
  static const Color backgroundDark = Color(0xFF141418);
  static const Color surfaceDark = Color(0xFF18181C);
  static const Color surfaceContainerDark = Color(0xFF232329);

  // Panda Ink Typography & Warm Stone Neutrals
  static const Color textPrimary = Color(0xFF18181B);
  static const Color textSecondary = Color(0xFF57534E);
  static const Color textTertiary = Color(0xFF8C857B);
  static const Color textInverse = Colors.white;

  // Ultra-Soft Warm Borders & Dividers
  static const Color borderLight = Color(0xFFEFE6DA);
  static const Color borderDark = Color(0xFF2C2C34);

  // Semantic Status Colors (Strictly reserved for LIVE / Online / Delivered / Pending)
  static const Color success = Color(0xFF15803D);
  static const Color successLight = Color(0xFFECFDF5);
  static const Color warning = Color(0xFFB45309);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFFEE2E2);
  static const Color info = Color(0xFFC81D32);
  static const Color infoLight = Color(0xFFFDF2F4);

  // Role Badge Accents (Parsalpanda Red System)
  static const Color customerBadge = Color(0xFFC81D32);
  static const Color vendorBadge = Color(0xFFA31426);
  static const Color riderBadge = Color(0xFFFE7766);
  static const Color adminBadge = Color(0xFF7A1020);
}
