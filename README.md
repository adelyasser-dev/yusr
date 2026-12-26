# يَسِر — Khatma Pro 🌙📖

تطبيق Flutter احترافي لمتابعة ختم القرآن الكريم في رمضان.

---

## 🏗 هيكل المشروع الكامل

```
khatma_complete/
├── lib/
│   ├── main.dart                          ← نقطة البداية
│   ├── core/
│   │   ├── theme/
│   │   │   ├── app_colors.dart            ← الألوان الكاملة
│   │   │   └── app_theme.dart             ← الثيم + TextStyles
│   │   ├── constants/
│   │   │   └── app_constants.dart         ← ثوابت التطبيق
│   │   └── utils/
│   │       └── date_utils.dart            ← حسابات رمضان
│   ├── shared/
│   │   ├── models/
│   │   │   └── models.dart                ← جميع النماذج
│   │   ├── services/
│   │   │   ├── storage_service.dart       ← SharedPreferences
│   │   │   └── notification_service.dart  ← الإشعارات
│   │   └── widgets/
│   │       └── common_widgets.dart        ← مكونات مشتركة
│   └── features/
│       ├── reading/
│       │   ├── app_state.dart             ← الحالة المركزية
│       │   ├── manual/
│       │   │   └── manual_log_screen.dart ← التسجيل اليدوي
│       │   └── digital/
│       │       └── mushaf_screen.dart     ← المصحف الرقمي
│       ├── home/
│       │   └── home_screen.dart           ← الشاشة الرئيسية
│       ├── analytics/
│       │   └── analytics_screen.dart     ← الإحصائيات + المشاركة
│       ├── settings/
│       │   └── settings_screen.dart      ← الإعدادات
│       └── home_widget/
│           └── home_widget_service.dart  ← Flutter widget bridge
│
├── android/
│   ├── app/
│   │   ├── build.gradle                  ← بناء Android
│   │   └── src/main/
│   │       ├── AndroidManifest.xml       ← صلاحيات + Widget
│   │       ├── kotlin/com/khatma/pro/
│   │       │   ├── MainActivity.kt       ← MethodChannel
│   │       │   └── KhatmaWidgetProvider.kt ← الويدجت
│   │       └── res/
│   │           ├── layout/khatma_widget.xml
│   │           ├── xml/khatma_widget_info.xml
│   │           ├── drawable/{widget_bg,chip_bg,stat_bg}.xml
│   │           └── values/strings.xml
│   ├── build.gradle
│   └── settings.gradle
│
├── assets/
│   ├── images/                           ← الأيقونات
│   └── lottie/                           ← (اختياري) animations
│
└── pubspec.yaml
```

---

## 🚀 خطوات التشغيل

### 1. تثبيت Flutter
```bash
# من flutter.dev/docs/get-started/install
flutter doctor
```

### 2. إنشاء المشروع الأساسي
```bash
flutter create khatma_pro --org com.khatma
cd khatma_pro
```

### 3. نسخ الملفات
```bash
# احذف lib/ الافتراضية
rm -rf lib/ android/

# انسخ من هذا ZIP
cp -r khatma_complete/lib ./
cp -r khatma_complete/android ./
cp -r khatma_complete/assets ./
cp khatma_complete/pubspec.yaml ./
```

### 4. تثبيت الحزم
```bash
flutter pub get
```

### 5. تشغيل
```bash
flutter run
```

### 6. بناء APK
```bash
# Debug
flutter build apk --debug

# Release
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

---

## ✨ المميزات الكاملة

### 📖 نظام القراءة المزدوج
| الوضع | الوصف |
|-------|-------|
| 📗 يدوي | إدخال الصفحات + اختيار الصلاة + مؤقت |
| 📱 رقمي | مصحف بـ PageView + عدّ تلقائي بعد 2 ثانية |

### 🏠 الويدجت
- يظهر: اليوم الحالي + صفحات اليوم + الإجمالي + شريط التقدم
- يتحدث فور حفظ البيانات (MethodChannel)
- تحديث تلقائي كل 30 دقيقة

### 📊 الإحصائيات
- Line Chart يومي
- Bar Chart
- Pie Chart للصلوات
- بطاقة مشاركة قابلة للتصوير (PNG)

### 🔔 الإشعارات
- تذكير يومي بعد الفجر
- تنبيه تأخر الهدف
- احتفال إتمام الختمة

### 🔖 العلامات المرجعية
- إضافة من المصحف الرقمي
- ملاحظة اختيارية
- قفز مباشر للصفحة

### 🔥 التسلسل (Streak)
- يحسب الأيام المتتالية تلقائياً
- شارات حسب المستوى

---

## 📦 الحزم المستخدمة

```yaml
provider: ^6.1.2                    # State management
shared_preferences: ^2.2.3          # التخزين المحلي
flutter_local_notifications: ^17.2  # الإشعارات
fl_chart: ^0.68.0                   # الرسوم البيانية
google_fonts: ^6.2.1                # Cairo font
share_plus: ^9.0.0                  # المشاركة
path_provider: ^2.1.4               # ملفات مؤقتة
screenshot: ^2.3.0                  # تصوير الشاشة
uuid: ^4.4.2                        # IDs فريدة
lottie: ^3.1.2                      # Animations
intl: ^0.19.0                       # التواريخ
```

---

## 🕌 إضافة صور المصحف

```
# أضف صور صفحات المصحف في:
assets/mushaf/page_001.jpg
assets/mushaf/page_002.jpg
...
assets/mushaf/page_604.jpg

# ثم في mushaf_screen.dart بدّل placeholder بـ:
Image.asset('assets/mushaf/page_${pageNumber.toString().padLeft(3,'0')}.jpg')
```

---

## ⚠️ ملاحظات مهمة

1. **package name**: `com.khatma.pro` — غيّره في `build.gradle` إذا أردت
2. **Firebase**: الحزم موجودة في pubspec — أضف `google-services.json` إذا أردت Firebase
3. **Amiri font**: حمّله من Google Fonts وضعه في `assets/fonts/`
4. **الأيقونات**: موجودة في `assets/images/` — شغّل `flutter pub run flutter_launcher_icons`

---

## 🔑 توقيع الإصدار

مفتاح الإصدار في `android/keystore/yusr-release.jks` وبياناته في `android/key.properties`
(الملفين لازم يفضلوا معاك: من غيرهم أي تحديث جديد مش هيتثبت فوق اللي على التليفون).

```bash
flutter build apk --release --target-platform android-arm64
# → build/app/outputs/flutter-apk/app-release.apk
```

بصمة الشهادة (SHA-256): `DB:41:6F:76:29:32:54:4F:E7:F2:7E:6F:8E:04:2C:DA:66:93:0F:50:36:D5:84:EF:04:1D:0F:59:26:12:85:F3`
