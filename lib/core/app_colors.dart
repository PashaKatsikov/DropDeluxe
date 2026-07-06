import 'package:flutter/material.dart';

/// Shared palette pulled from the game's key art so every screen (menu,
/// HUD, dialogs) feels like part of the same product.
class AppColors {
  AppColors._();

  static const skyTop = Color(0xFF57C3F2);
  static const skyBottom = Color(0xFF1E88D6);
  static const deepBlue = Color(0xFF0B4C8C);
  static const accentGold = Color(0xFFFFC94A);
  static const success = Color(0xFF4CD97B);
  static const danger = Color(0xFFFF5A5F);
  static const panelDark = Color(0xFF10305A);
  static const panelDarkTranslucent = Color(0xCC10305A);
  static const textLight = Color(0xFFF4FBFF);

  static const backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [skyTop, skyBottom],
  );

  static const buttonGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFE082), accentGold],
  );
}
