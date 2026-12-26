import 'package:flutter/material.dart';

/// لوحة ألوان كاملة لوضع واحد (فاتح أو داكن).
///
/// الشاشات بتقرا الألوان من [AppColors] زي ما كانت، و[AppColors] بيرجّع
/// قيم البالِت الحالي — فتبديل الوضع بيغيّر التطبيق كله من غير ما كل شاشة
/// تبقى عارفة حاجة عن الثيم.
class AppPalette {
  final bool  isDark;

  // ── Gold ────────────────────────────────────────────────────────────────────
  final Color gold;
  final Color goldLight;
  final Color goldDark;
  final Color goldGlow;

  // ── Emerald ─────────────────────────────────────────────────────────────────
  final Color emerald;
  final Color emeraldLight;
  final Color emeraldDark;
  final Color emeraldGlow;

  // ── Ground ──────────────────────────────────────────────────────────────────
  final Color bg;
  final Color bg2;
  final Color surface;
  final Color surface2;
  final Color card;

  // ── Text ────────────────────────────────────────────────────────────────────
  final Color textPrimary;
  final Color textMuted;
  final Color textDim;

  // ── Status ──────────────────────────────────────────────────────────────────
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;

  // ── Lines ───────────────────────────────────────────────────────────────────
  final Color border;
  final Color borderLight;
  final Color divider;

  // ── Chrome ──────────────────────────────────────────────────────────────────
  final Color navBar;
  final Color headerTop;
  final Color headerBottom;

  // ── Prayers ─────────────────────────────────────────────────────────────────
  final Color fajrColor;
  final Color duhrColor;
  final Color asrColor;
  final Color maghribColor;
  final Color ishaColor;

  // ── Night reading filter (على صفحة المصحف) ─────────────────────────────────
  final Color nightOverlay;
  final Color nightSepia;

  // ── عناصر بترسم بتدرّجات خاصة ──────────────────────────────────────────────
  /// كروت "تسجيل يدوي" و"مصحف رقمي" في الرئيسية.
  final LinearGradient tileEmerald;
  final LinearGradient tileGold;

  /// شريط "شارك إحصائياتك" فوق الإحصائيات.
  final LinearGradient shareBar;

  /// شريط شارة التسلسل (🔥) في الرئيسية.
  final LinearGradient badgeGradient;
  final Color          badgeText;

  /// لون ستارة أعلى/أسفل شاشة المصحف (التدرّج بيتبني منه).
  final Color mushafChrome;

  const AppPalette({
    required this.isDark,
    required this.gold,
    required this.goldLight,
    required this.goldDark,
    required this.goldGlow,
    required this.emerald,
    required this.emeraldLight,
    required this.emeraldDark,
    required this.emeraldGlow,
    required this.bg,
    required this.bg2,
    required this.surface,
    required this.surface2,
    required this.card,
    required this.textPrimary,
    required this.textMuted,
    required this.textDim,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.border,
    required this.borderLight,
    required this.divider,
    required this.navBar,
    required this.headerTop,
    required this.headerBottom,
    required this.fajrColor,
    required this.duhrColor,
    required this.asrColor,
    required this.maghribColor,
    required this.ishaColor,
    required this.nightOverlay,
    required this.nightSepia,
    required this.tileEmerald,
    required this.tileGold,
    required this.shareBar,
    required this.badgeGradient,
    required this.badgeText,
    required this.mushafChrome,
  });

  LinearGradient get goldGradient => LinearGradient(
        colors: [goldDark, gold, goldLight],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  LinearGradient get bgGradient => LinearGradient(
        colors: [bg, bg2],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  LinearGradient get cardGradient => LinearGradient(
        colors: [surface, card],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// تدرّج ترويسة الإحصائيات وبطاقة المشاركة.
  LinearGradient get headerGradient => LinearGradient(
        colors: [headerTop, headerBottom],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  // ════════════════════════════════════════════════════════════════════════════
  // الوضع الداكن — زي ما كان بالحرف، مفيش أي تغيير في قيمه.
  // ════════════════════════════════════════════════════════════════════════════
  static const AppPalette dark = AppPalette(
    isDark: true,
    gold:        Color(0xFFC9A84C),
    goldLight:   Color(0xFFE8C96A),
    goldDark:    Color(0xFF8A6A1F),
    goldGlow:    Color(0x44C9A84C),
    emerald:     Color(0xFF1A6B47),
    emeraldLight:Color(0xFF2D9B6A),
    emeraldDark: Color(0xFF0D3D28),
    emeraldGlow: Color(0x331A6B47),
    bg:          Color(0xFF0A1A12),
    bg2:         Color(0xFF0F2318),
    surface:     Color(0xFF1A3828),
    surface2:    Color(0xFF1F4030),
    card:        Color(0xFF162E22),
    textPrimary: Color(0xFFF0EAD6),
    textMuted:   Color(0xFF8BA898),
    textDim:     Color(0xFF4A6558),
    success:     Color(0xFF2D9B6A),
    warning:     Color(0xFFE8A84C),
    danger:      Color(0xFFCC4444),
    info:        Color(0xFF4C8AE8),
    border:      Color(0x33C9A84C),
    borderLight: Color(0x1AC9A84C),
    divider:     Color(0x15C9A84C),
    navBar:      Color(0xF50A1A12),
    headerTop:   Color(0xFF0A1A12),
    headerBottom:Color(0xFF142D1E),
    fajrColor:   Color(0xFF1E3A5F),
    duhrColor:   Color(0xFF5F4A1E),
    asrColor:    Color(0xFF1E5F35),
    maghribColor:Color(0xFF5F1E3A),
    ishaColor:   Color(0xFF1E2A5F),
    nightOverlay:Color(0xCC000000),
    nightSepia:  Color(0x33704214),
    tileEmerald: LinearGradient(
      colors: [Color(0xFF0D3D28), Color(0xFF1A3828)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    tileGold: LinearGradient(
      colors: [Color(0xFF8A6A1F), Color(0xFF1A3828)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    shareBar: LinearGradient(
      colors: [Color(0xFF8A6A1F), Color(0xFF0D3D28)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    badgeGradient: LinearGradient(
      colors: [Color(0xFF8A4500), Color(0xFF8A6A1F)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    badgeText:   Color(0xFFE8C96A),
    mushafChrome: Color(0xFF000000),
  );

  // ════════════════════════════════════════════════════════════════════════════
  // الوضع الفاتح — ورق دافئ مش أبيض، نفس الذهبي ونفس الأخضر بدرجات أغمق
  // عشان تقرا على الورق. كل الأسطح فوق بعضها بفرق بسيط مش صدمة.
  // ════════════════════════════════════════════════════════════════════════════
  static const AppPalette light = AppPalette(
    isDark: false,
    gold:        Color(0xFF9C7622),
    goldLight:   Color(0xFF8A6415),
    goldDark:    Color(0xFF6E4E10),
    goldGlow:    Color(0x2E9C7622),
    emerald:     Color(0xFF1A6B47),
    emeraldLight:Color(0xFF21734E),
    emeraldDark: Color(0xFF0D3D28),
    emeraldGlow: Color(0x221A6B47),
    bg:          Color(0xFFF6EFDF),
    bg2:         Color(0xFFEFE5D0),
    surface:     Color(0xFFFFFCF4),
    surface2:    Color(0xFFF3E9D6),
    card:        Color(0xFFFFFDF8),
    textPrimary: Color(0xFF1F2A1E),
    textMuted:   Color(0xFF5F6E5C),
    textDim:     Color(0xFF78846F),
    success:     Color(0xFF1E7A4B),
    warning:     Color(0xFF8F5C0E),
    danger:      Color(0xFFA8322A),
    info:        Color(0xFF2A5DA0),
    border:      Color(0x339C7622),
    borderLight: Color(0x1F9C7622),
    divider:     Color(0x1A9C7622),
    navBar:      Color(0xF7F6EFDF),
    headerTop:   Color(0xFFF6EFDF),
    headerBottom:Color(0xFFEDE1C9),
    fajrColor:   Color(0xFF3A5F86),
    duhrColor:   Color(0xFF8A6A1E),
    asrColor:    Color(0xFF2A7A46),
    maghribColor:Color(0xFF7A3A55),
    ishaColor:   Color(0xFF3A3F7A),
    nightOverlay:Color(0xCC1A1206),
    nightSepia:  Color(0x26704214),
    tileEmerald: LinearGradient(
      colors: [Color(0xFFE1EDE4), Color(0xFFFFFCF4)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    tileGold: LinearGradient(
      colors: [Color(0xFFF4E7C8), Color(0xFFFFFCF4)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    shareBar: LinearGradient(
      colors: [Color(0xFFF0E3C2), Color(0xFFE3EFE7)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    badgeGradient: LinearGradient(
      colors: [Color(0xFFB98A2E), Color(0xFF8A6415)],
      begin: Alignment.topLeft, end: Alignment.bottomRight),
    badgeText:   Color(0xFFFFFCF4),
    mushafChrome: Color(0xFFF6EFDF),
  );
}
