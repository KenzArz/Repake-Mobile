import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Tipografi aplikasi.
///
/// Mengikuti `resources/css/theme/typography.css` pada website:
/// - **Bricolage Grotesque** hanya untuk heading (display/h1–h5).
/// - **Manrope** untuk body, label, caption, dan teks UI lain.
///
/// Font dibundel lewat `pubspec.yaml` (bukan `GoogleFonts` runtime) supaya
/// bobot dan metrik huruf konsisten di semua perangkat, termasuk saat offline.
class AppTextStyles {
  AppTextStyles._();

  static const String bodyFamily = 'Manrope';
  static const String headingFamily = 'BricolageGrotesque';

  static const List<String> _fallback = <String>['Roboto'];

  static TextStyle _style({
    required String family,
    required double size,
    required double height,
    required FontWeight weight,
    Color color = AppColors.textPrimary,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: _fallback,
      fontSize: size,
      height: height,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle display() => _style(
        family: headingFamily,
        size: 40,
        height: 1.05,
        weight: FontWeight.w800,
      );

  static TextStyle h1() => _style(
        family: headingFamily,
        size: 32,
        height: 1.1,
        weight: FontWeight.w700,
      );

  static TextStyle h2() => _style(
        family: headingFamily,
        size: 28,
        height: 1.15,
        weight: FontWeight.w700,
      );

  static TextStyle h3() => _style(
        family: headingFamily,
        size: 24,
        height: 1.2,
        weight: FontWeight.w700,
      );

  static TextStyle h4() => _style(
        family: headingFamily,
        size: 20,
        height: 1.3,
        weight: FontWeight.w700,
      );

  static TextStyle h5() => _style(
        family: headingFamily,
        size: 18,
        height: 1.4,
        weight: FontWeight.w600,
      );

  static TextStyle bodyLarge() => _style(
        family: bodyFamily,
        size: 17,
        height: 1.6,
        weight: FontWeight.w400,
      );

  static TextStyle body() => _style(
        family: bodyFamily,
        size: 16,
        height: 1.6,
        weight: FontWeight.w400,
      );

  static TextStyle label() => _style(
        family: bodyFamily,
        size: 14,
        height: 1.5,
        weight: FontWeight.w500,
      );

  static TextStyle smallLabel() => _style(
        family: bodyFamily,
        size: 12,
        height: 1.5,
        weight: FontWeight.w500,
      );

  static TextStyle caption() => _style(
        family: bodyFamily,
        size: 12,
        height: 1.4,
        weight: FontWeight.w400,
      );
}
