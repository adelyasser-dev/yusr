# ختمة برو — قواعد R8/ProGuard

# Flutter engine + plugins
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_local_notifications (بيتبني بالـ reflection من الـ manifest)
-keep class com.dexterous.** { *; }

# ويدجت الشاشة الرئيسية
-keep class com.khatma.pro.** { *; }

# timezone package (بيقرأ بيانات المناطق من الأصول)
-keep class org.threeten.bp.** { *; }
