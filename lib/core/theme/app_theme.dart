import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_palette.dart';

/// الثيم — كل الخطوط مضمّنة في التطبيق (assets/fonts) وبتشتغل أوفلاين.
///
/// في وضعين: [dark] هو نفسه اللي كان من الأول بالحرف، و[light] وضع فاتح
/// على ورق دافئ بنفس الذهبي ونفس الخطوط.
class AppTheme {
  static const String uiFont    = 'IBMPlexSansArabic';
  static const String quranFont = 'KFGQPC';

  /// خط النسخ (Amiri Quran) — للنص اللي بيتقرا مش بيتصفح: الحديث والتفسير.
  /// المصحف نفسه بيفضل على خط مجمع الملك فهد.
  static const String naskhFont = 'Amiri';

  /// خط احتياطي لأي رمز مش موجود في خط الواجهة: ﷺ وعلامتي ﴿ ﴾ مش في
  /// IBMPlex ولا في خط المصحف، وكانوا بيطلعوا مربعات فاضية وسط النص.
  /// Amiri فيه الرموز دي، فبيتحط كـfallback على كل أنماط النصوص.
  static const List<String> fallback = <String>[naskhFont];

  static ThemeData get dark  => _build(AppPalette.dark);
  static ThemeData get light => _build(AppPalette.light);

  static ThemeData _build(AppPalette p) => ThemeData(
    useMaterial3: true,
    brightness: p.isDark ? Brightness.dark : Brightness.light,
    fontFamily: uiFont,
    fontFamilyFallback: fallback,
    scaffoldBackgroundColor: p.bg,
    colorScheme: ColorScheme(
      brightness:   p.isDark ? Brightness.dark : Brightness.light,
      primary:      p.gold,
      onPrimary:    p.isDark ? p.bg : Colors.white,
      secondary:    p.emeraldLight,
      onSecondary:  p.isDark ? p.textPrimary : Colors.white,
      surface:      p.surface,
      onSurface:    p.textPrimary,
      error:        p.danger,
      onError:      Colors.white,
    ),
    textTheme: (p.isDark ? ThemeData.dark() : ThemeData.light()).textTheme
        .apply(
          fontFamily: uiFont,
          fontFamilyFallback: fallback,
          bodyColor:    p.textPrimary,
          displayColor: p.textPrimary,
        ),
    appBarTheme: AppBarTheme(
      backgroundColor:  Colors.transparent,
      elevation:        0,
      centerTitle:      true,
      systemOverlayStyle:
          p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        color:      p.goldLight,
        fontSize:   20,
        fontWeight: FontWeight.bold,
      ),
      iconTheme: IconThemeData(color: p.gold),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor:   p.navBar,
      selectedItemColor: p.gold,
      unselectedItemColor: p.textMuted,
      type: BottomNavigationBarType.fixed,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.gold, width: 1.5),
      ),
      hintStyle: TextStyle(color: p.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.gold,
        foregroundColor: p.isDark ? p.bg : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        elevation: 0,
        textStyle: TextStyle(
          fontFamily: uiFont,
          fontFamilyFallback: fallback,
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surface,
      contentTextStyle: TextStyle(
          fontFamily: uiFont,
          fontFamilyFallback: fallback,
          color: p.textPrimary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
        s.contains(WidgetState.selected) ? p.gold : p.textMuted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
        s.contains(WidgetState.selected) ? p.goldGlow : p.surface2),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.gold,
      linearTrackColor: p.border,
    ),
    dividerTheme: DividerThemeData(color: p.divider, thickness: 1),
    // منتقي التاريخ والوقت بياخدوا ألوان الـ ColorScheme الافتراضية، ودي
    // كانت بتطلع نص فاتح على ورق فاتح في الوضع الفاتح. الثيم هنا بيحدد
    // الهيدر وأيام الأسبوع والأرقام واليوم المختار في الوضعين.
    datePickerTheme: DatePickerThemeData(
      backgroundColor:       p.surface,
      surfaceTintColor:      Colors.transparent,
      headerBackgroundColor: p.bg2,
      headerForegroundColor: p.textPrimary,
      dividerColor:          p.border,
      shadowColor:           Colors.black.withOpacity(0.25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      headerHelpStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 12, color: p.textMuted),
      headerHeadlineStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 20, fontWeight: FontWeight.bold,
        color: p.textPrimary),
      weekdayStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 12, color: p.textMuted),
      dayStyle: TextStyle(fontFamily: uiFont, fontSize: 13),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return p.isDark ? p.bg : Colors.white;
        }
        if (states.contains(WidgetState.disabled)) return p.textDim;
        return p.textPrimary;
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? p.gold : Colors.transparent),
      dayOverlayColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? p.gold.withOpacity(0.18)
              : p.gold.withOpacity(0.10)),
      // «النهاردة» بيتعلّم بإطار ذهبي بس. لو اتحدد لون نص، بيغلب لون
      // اليوم المختار وبيطلع رقم ذهبي على دايرة ذهبية (مش بيتشاف خالص).
      todayBorder: BorderSide(color: p.gold, width: 1.2),
      yearStyle: TextStyle(fontFamily: uiFont, fontSize: 13),
      yearForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return p.isDark ? p.bg : Colors.white;
        }
        if (states.contains(WidgetState.disabled)) return p.textDim;
        return p.textPrimary;
      }),
      yearBackgroundColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? p.gold : Colors.transparent),
      cancelButtonStyle: TextButton.styleFrom(
        foregroundColor: p.textMuted,
        textStyle: TextStyle(fontFamily: uiFont, fontSize: 14)),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: p.gold,
        textStyle: TextStyle(
            fontFamily: uiFont,
            fontFamilyFallback: fallback,
            fontSize: 14, fontWeight: FontWeight.bold)),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor:        p.surface,
      elevation:              0,
      dialBackgroundColor:    p.bg2,
      dialHandColor:          p.gold,
      dialTextColor:          p.textPrimary,
      entryModeIconColor:     p.textMuted,
      hourMinuteColor:        p.bg2,
      hourMinuteTextColor:    p.textPrimary,
      dayPeriodColor:         p.gold.withOpacity(0.18),
      dayPeriodTextColor:     p.textPrimary,
      dayPeriodBorderSide:    BorderSide(color: p.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      helpTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 12, color: p.textMuted),
      hourMinuteTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 40, fontWeight: FontWeight.bold),
      dayPeriodTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 13, fontWeight: FontWeight.bold),
      cancelButtonStyle: TextButton.styleFrom(
        foregroundColor: p.textMuted,
        textStyle: TextStyle(fontFamily: uiFont, fontSize: 14)),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: p.gold,
        textStyle: TextStyle(
            fontFamily: uiFont,
            fontFamilyFallback: fallback,
            fontSize: 14, fontWeight: FontWeight.bold)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 18,
        fontWeight: FontWeight.bold, color: p.textPrimary),
      contentTextStyle: TextStyle(
        fontFamily: uiFont,
        fontFamilyFallback: fallback,
        fontSize: 14, color: p.textMuted),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.gold,
      selectionColor: p.goldGlow,
      selectionHandleColor: p.gold,
    ),
  );
}

class AppTextStyles {
  static TextStyle get headline1 => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.goldLight);

  static TextStyle get headline2 => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.textPrimary);

  static TextStyle get headline3 => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary);

  static TextStyle get body => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 14, color: AppColors.textPrimary);

  static TextStyle get bodyMuted => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 13, color: AppColors.textMuted);

  static TextStyle get caption => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 11, color: AppColors.textMuted);

  // أرقام الواجهة (عدّاد الصفحات، المؤقّت، البطاقات). كانت بخط المصحف
  // (Amiri Quran) مع height: 1 — وده بيحطّ خط الأساس قريب من آخر السطر،
  // فتقع الأرقام في قاع أي صندوق فيه إطار. بقت بخط الواجهة بتباعد أسطر عادي
  // وleading متساوي فوق وتحت، فالأرقام بتتوسّط الصندوق.
  static TextStyle get goldBig => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 48, fontWeight: FontWeight.bold,
    color: AppColors.gold,
    height: 1.25,
    leadingDistribution: TextLeadingDistribution.even);

  static TextStyle get goldMedium => TextStyle(
    fontFamily: AppTheme.uiFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 30, fontWeight: FontWeight.bold,
    color: AppColors.gold,
    height: 1.2,
    leadingDistribution: TextLeadingDistribution.even);

  /// نص الحديث: نسخ واضح، تشكيل كامل، وتباعد أسطر مريح للقراية الطويلة.
  static TextStyle hadith({required double size, Color? color}) => TextStyle(
    fontFamily: AppTheme.naskhFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: size,
    height: 2.0,
    color: color ?? AppColors.textPrimary,
  );

  static TextStyle get arabic => TextStyle(
    fontFamily: AppTheme.quranFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: 16, color: AppColors.textPrimary, height: 1.8);

  /// نص المصحف — الرسم العثماني بخط Amiri Quran
  static TextStyle quran({
    required double size,
    required Color color,
    double height = 2.05,
  }) => TextStyle(
    fontFamily: AppTheme.quranFont,
    fontFamilyFallback: AppTheme.fallback,
    fontSize: size,
    height: height,
    color: color,
    letterSpacing: 0,
    wordSpacing: 0,
  );
}
