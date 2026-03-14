import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// AgriScan AI — iOS Theme (Apple HIG inspired)
/// Premium agricultural theme for iPhone
class AgriIOSTheme {
  // ── Core Colors ──────────────────────────────────
  static const Color primary = Color(0xFF1A6B3A);
  static const Color accent = Color(0xFF2ECC71);
  static const Color background = Color(0xFFF2F2F7);
  static const Color card = Color(0xFFFFFFFF);
  static const Color secondaryText = Color(0xFF8E8E93);
  static const Color destructive = Color(0xFFFF3B30);
  static const Color warning = Color(0xFFFF9500);
  static const Color success = Color(0xFF34C759);
  static const Color separator = Color(0xFFC6C6C8);
  static const Color groupedBg = Color(0xFFF2F2F7);

  // ── Health Score Colors ──────────────────────────
  static Color healthColor(double score) {
    if (score >= 70) return success;
    if (score >= 40) return warning;
    return destructive;
  }

  // ── NPK Status Colors ───────────────────────────
  static Color npkColor(String status) {
    switch (status.toUpperCase()) {
      case 'OPTIMAL':
      case 'GOOD':
        return success;
      case 'LOW':
      case 'MEDIUM':
        return warning;
      case 'CRITICAL':
      case 'CRITICAL LOW':
        return destructive;
      default:
        return secondaryText;
    }
  }

  // ── Severity Colors ─────────────────────────────
  static Color severityColor(String sev) {
    switch (sev.toUpperCase()) {
      case 'HIGH':
        return destructive;
      case 'MEDIUM':
        return warning;
      case 'LOW':
        return success;
      default:
        return secondaryText;
    }
  }

  // ── Text Styles (iOS SF Pro inspired) ───────────
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    color: Color(0xFF000000),
    letterSpacing: -0.5,
  );

  static const TextStyle title1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: Color(0xFF000000),
  );

  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: Color(0xFF000000),
  );

  static const TextStyle title3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: Color(0xFF000000),
  );

  static const TextStyle headline = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: Color(0xFF000000),
  );

  static const TextStyle body = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w400,
    color: Color(0xFF000000),
    height: 1.5,
  );

  static const TextStyle callout = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: Color(0xFF000000),
  );

  static const TextStyle subhead = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: Color(0xFF8E8E93),
  );

  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: Color(0xFF8E8E93),
  );

  static const TextStyle caption1 = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: Color(0xFF8E8E93),
  );

  static const TextStyle dataLarge = TextStyle(
    fontSize: 40,
    fontWeight: FontWeight.w700,
    fontFamily: 'SF Mono',
    color: Color(0xFF1A6B3A),
  );

  static const TextStyle dataMedium = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    fontFamily: 'SF Mono',
    color: Color(0xFF000000),
  );

  // ── Card Decoration ─────────────────────────────
  static BoxDecoration get cardDecoration => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      );

  // ── iOS Grouped List Section ────────────────────
  static BoxDecoration get groupedSection => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
      );

  // ── Cupertino Theme ─────────────────────────────
  static CupertinoThemeData get cupertinoTheme => const CupertinoThemeData(
        primaryColor: primary,
        primaryContrastingColor: Colors.white,
        barBackgroundColor: Color(0xF0FFFFFF),
        scaffoldBackgroundColor: background,
        textTheme: CupertinoTextThemeData(
          primaryColor: primary,
          textStyle: body,
          navTitleTextStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF000000),
          ),
          navLargeTitleTextStyle: largeTitle,
        ),
      );

  // ── Material Theme (for hybrid widgets) ─────────
  static ThemeData get materialTheme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: primary,
        scaffoldBackgroundColor: background,
        cardColor: card,
        dividerColor: separator,
        fontFamily: '.SF Pro Display',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF000000),
          ),
        ),
      );
}

class IosColors {
  static const Color primary = Color(0xFF1B5E20);
  static const Color systemGreen = Color(0xFF34C759);
  static const Color systemOrange = Color(0xFFFF9500);
  static const Color systemRed = Color(0xFFFF3B30);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color labelPrimary = Color(0xFF000000);
  static const Color labelSecondary = Color(0xFF8E8E93);
  static const Color labelTertiary = Color(0xFFC7C7CC);
  static const Color fill = Color(0xFFE5E5EA);
  static const Color background = Color(0xFFF2F2F7);
  static const Color separator = Color(0xFFC6C6C8);
}
