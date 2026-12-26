import 'package:flutter/material.dart';
import 'app_palette.dart';

/// ألوان التطبيق.
///
/// كل القيم بتيجي من [AppColors.palette] — البالِت الحالي (فاتح أو داكن) —
/// فالواجهة كلها بتتبدّل مع الوضع، والشاشات بتفضل بتكتب `AppColors.gold`
/// زي ما هي. البالِت بيتحدّد في `main.dart` قبل أي بناء.
class AppColors {
  AppColors._();

  static AppPalette _palette = AppPalette.dark;

  static AppPalette get palette => _palette;
  static set palette(AppPalette value) => _palette = value;

  static bool get isDark => _palette.isDark;

  // ── Gold ────────────────────────────────────────────────────────────────────
  static Color get gold        => _palette.gold;
  static Color get goldLight   => _palette.goldLight;
  static Color get goldDark    => _palette.goldDark;
  static Color get goldGlow    => _palette.goldGlow;

  // ── Emerald ─────────────────────────────────────────────────────────────────
  static Color get emerald      => _palette.emerald;
  static Color get emeraldLight => _palette.emeraldLight;
  static Color get emeraldDark  => _palette.emeraldDark;
  static Color get emeraldGlow  => _palette.emeraldGlow;

  // ── Ground ──────────────────────────────────────────────────────────────────
  static Color get bg       => _palette.bg;
  static Color get bg2      => _palette.bg2;
  static Color get surface  => _palette.surface;
  static Color get surface2 => _palette.surface2;
  static Color get card     => _palette.card;

  // ── Text ────────────────────────────────────────────────────────────────────
  static Color get textPrimary => _palette.textPrimary;
  static Color get textMuted   => _palette.textMuted;
  static Color get textDim     => _palette.textDim;

  // ── Status ──────────────────────────────────────────────────────────────────
  static Color get success => _palette.success;
  static Color get warning => _palette.warning;
  static Color get danger  => _palette.danger;
  static Color get info    => _palette.info;

  // ── Lines ───────────────────────────────────────────────────────────────────
  static Color get border      => _palette.border;
  static Color get borderLight => _palette.borderLight;
  static Color get divider     => _palette.divider;

  // ── Chrome ──────────────────────────────────────────────────────────────────
  static Color get navBar       => _palette.navBar;
  static Color get headerTop    => _palette.headerTop;
  static Color get headerBottom => _palette.headerBottom;

  // ── Prayers ─────────────────────────────────────────────────────────────────
  static Color get fajrColor    => _palette.fajrColor;
  static Color get duhrColor    => _palette.duhrColor;
  static Color get asrColor     => _palette.asrColor;
  static Color get maghribColor => _palette.maghribColor;
  static Color get ishaColor    => _palette.ishaColor;

  // ── Night filter ────────────────────────────────────────────────────────────
  static Color get nightOverlay => _palette.nightOverlay;
  static Color get nightSepia   => _palette.nightSepia;

  // ── Tiles / chrome ──────────────────────────────────────────────────────────
  static LinearGradient get tileEmerald   => _palette.tileEmerald;
  static LinearGradient get tileGold      => _palette.tileGold;
  static LinearGradient get shareBar      => _palette.shareBar;
  static LinearGradient get badgeGradient => _palette.badgeGradient;
  static Color          get badgeText     => _palette.badgeText;
  static Color          get mushafChrome  => _palette.mushafChrome;

  // ── Gradients ───────────────────────────────────────────────────────────────
  static LinearGradient get goldGradient    => _palette.goldGradient;
  static LinearGradient get bgGradient      => _palette.bgGradient;
  static LinearGradient get cardGradient    => _palette.cardGradient;
  static LinearGradient get headerGradient  => _palette.headerGradient;
}
