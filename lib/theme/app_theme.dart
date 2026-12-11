import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  static const Radius _fieldRadius = Radius.circular(10);
  static const BorderRadius _cardRadius = BorderRadius.all(Radius.circular(16));

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppColors.lime,
      onPrimary: AppColors.charcoal,
      secondary: AppColors.neutral800,
      onSecondary: AppColors.neutral50,
      surface: AppColors.surfaceElevated,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.borderStrong,
      outlineVariant: AppColors.borderDefault,
      error: AppColors.errorBase,
      onError: AppColors.textOnDark,
      inverseSurface: AppColors.surfaceInverse,
      onInverseSurface: AppColors.textOnInverse,
    );

    final textTheme = TextTheme(
      displayLarge: AppTextStyles.display(),
      displayMedium: AppTextStyles.h1(),
      displaySmall: AppTextStyles.h2(),
      headlineLarge: AppTextStyles.h2(),
      headlineMedium: AppTextStyles.h3(),
      headlineSmall: AppTextStyles.h4(),
      titleLarge: AppTextStyles.h4(),
      titleMedium: AppTextStyles.h5(),
      titleSmall: AppTextStyles.label().copyWith(fontWeight: FontWeight.w600),
      bodyLarge: AppTextStyles.bodyLarge(),
      bodyMedium: AppTextStyles.body(),
      bodySmall: AppTextStyles.caption(),
      labelLarge: AppTextStyles.label().copyWith(fontWeight: FontWeight.w600),
      labelMedium: AppTextStyles.label(),
      labelSmall: AppTextStyles.smallLabel(),
    );

    OutlineInputBorder fieldBorder(Color color) => OutlineInputBorder(
          borderRadius: const BorderRadius.all(_fieldRadius),
          borderSide: BorderSide(color: color),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.surfacePage,
      // Semua widget bawaan (tombol, dialog, list, dll.) memakai Manrope,
      // heading tetap Bricolage lewat `textTheme` di atas.
      fontFamily: AppTextStyles.bodyFamily,
      fontFamilyFallback: const <String>['Roboto'],
      textTheme: textTheme,
      dividerColor: AppColors.borderDefault,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTextStyles.h5(),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: _cardRadius),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.surfaceElevated,
        modalBarrierColor: Color(0x66000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: AppTextStyles.body().copyWith(
          fontSize: 13.5,
          height: 1.45,
          color: AppColors.textPrimary,
        ),
        actionTextColor: AppColors.lime700,
        behavior: SnackBarBehavior.floating,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderDefault),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.lime400,
          foregroundColor: AppColors.charcoal,
          disabledBackgroundColor: AppColors.neutral200,
          disabledForegroundColor: AppColors.neutral500,
          elevation: 0,
          textStyle: AppTextStyles.label().copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.neutral300),
          textStyle: AppTextStyles.label().copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          textStyle: AppTextStyles.label().copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceElevated,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        hintStyle: AppTextStyles.body().copyWith(
          fontSize: 14,
          color: AppColors.textMuted,
        ),
        labelStyle: AppTextStyles.label().copyWith(
          color: AppColors.textSecondary,
        ),
        floatingLabelStyle: AppTextStyles.label().copyWith(
          color: AppColors.charcoal,
          fontWeight: FontWeight.w600,
        ),
        enabledBorder: fieldBorder(AppColors.neutral300),
        focusedBorder: fieldBorder(AppColors.charcoal),
        errorBorder: fieldBorder(AppColors.errorBase),
        focusedErrorBorder: fieldBorder(AppColors.errorShade),
      ),
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textPrimary,
        titleTextStyle: AppTextStyles.label().copyWith(
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: AppTextStyles.caption().copyWith(
          color: AppColors.textSecondary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
