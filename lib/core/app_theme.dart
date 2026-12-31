import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color(0xFFE91E63);
  static const accentPurple = Color(0xFF7C4DFF);
  static const surface = Color(0xFFF9F6F8);
  static const darkBg = Color(0xFF14131B);
  static const darkCard = Color(0xFF23212F);
}

ThemeData buildEthioMatchTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
    scaffoldBackgroundColor: AppColors.surface,
    useMaterial3: true,
  );
}
