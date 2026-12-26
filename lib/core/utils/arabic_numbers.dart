/// أرقام الواجهة العربية-الهندية وصيغ العدّ الصحّية.
///
/// القاعدة اللي بنمشي عليها (عربي زي ما التطبيق بيتكلم):
///   ٠ → مفرد، ١ → «واحدة»، ٢ → المثنّى، ٣–١٠ → جمع، ١١ وأكتر → مفرد منصوب.
/// والأرقام نفسها عربية-هندية (٠١٢…) زي المصحف والشهادات وويدجتات التطبيق.
///
/// السبب إن الملف ده موجود: الشاشة كانت بتكتب «قرأت 604 صفحة وأتممت 1 ختمة»،
/// وده غلط في حاجتين مع بعض — الأرقام لاتينية، و«1 ختمة» مش عربي سليم.
library;

const List<String> _digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// رقم صحيح بالأرقام العربية-الهندية: 604 → ٦٠٤.
String arNum(int n) => arStr(n.toString());

/// نفس التحويل لأي نص فيه أرقام لاتينية: «25.2» → «٢٥.٢».
/// بتستخدم في النِسب والتواريخ والأرقام العشرية.
String arStr(String s) => s.split('').map((c) {
      final d = c.codeUnitAt(0) - 0x30;
      return (d >= 0 && d <= 9) ? _digits[d] : c;
    }).join();

/// بيقرا رقم مكتوب بالأرقام العربية-الهندية (٦٠) أو اللاتينية (60).
/// بيتستخدم في خانات الإدخال: الواجهة بتعرض عربي، والقارئ لازم يفهم الاتنين.
int? arToInt(String s) {
  final ascii = s.split('').map((c) {
    final i = _digits.indexOf(c);
    return i >= 0 ? '$i' : c;
  }).join();
  return int.tryParse(ascii.trim());
}

/// «صفحة واحدة» / «صفحتين» / «٣ صفحات» / «١١ صفحة».
String pagesCount(int n) {
  if (n == 1) return 'صفحة واحدة';
  if (n == 2) return 'صفحتين';
  if (n >= 3 && n <= 10) return '${smallCount(n)} صفحات';
  return '${arNum(n)} صفحة';
}

/// «ختمة واحدة» / «ختمتين» / «٣ ختمات» / «١١ ختمة».
String khatmasCount(int n) {
  if (n == 1) return 'ختمة واحدة';
  if (n == 2) return 'ختمتين';
  if (n >= 3 && n <= 10) return '${arNum(n)} ختمات';
  return '${arNum(n)} ختمة';
}

/// تاريخ مكتوب عربي: «2026-12-12» → «١٢ ديسمبر ٢٠٢٦».
String arDate(String iso) {
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  final p = iso.split('-');
  if (p.length != 3) return arStr(iso);
  final y = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  final d = int.tryParse(p[2]);
  if (y == null || m == null || d == null || m < 1 || m > 12) return arStr(iso);
  // التاريخ لازم يكون موجود فعلًا: «٢٠٢٦-٠٢-٣٠» مش يوم، وDateTime بيلفّه
  // لأول مارس بدل ما يرفضه.
  final real = DateTime(y, m, d);
  if (real.year != y || real.month != m || real.day != d) return arStr(iso);
  return '${arNum(d)} ${months[m - 1]} ${arNum(y)}';
}

/// «نتيجة واحدة» / «نتيجتين» / «٥ نتائج» / «١٢ نتيجة».
String resultsCount(int n) {
  if (n == 1) return 'نتيجة واحدة';
  if (n == 2) return 'نتيجتين';
  if (n >= 3 && n <= 10) return '${smallCount(n)} نتائج';
  return '${arNum(n)} نتيجة';
}

/// «يوم واحد» / «يومين» / «٣ أيام» / «٣٠ يوم».
String daysCount(int n) {
  if (n == 1) return 'يوم واحد';
  if (n == 2) return 'يومين';
  if (n >= 3 && n <= 10) return '${smallCount(n)} أيام';
  return '${arNum(n)} يوم';
}

/// ٠..١٠ بالكلام. بنستخدمها في الأعداد الصغيرة اللي جنبها كلام: «٥» في
/// الأرقام الهندية دايرة صغيرة، وعلى حجم خط صغير بتتقري «٠» — والكلام مابيلبسش.
String countWord(int n) {
  const words = <String>[
    'صفر',
    'واحد',
    'اتنين',
    'تلاتة',
    'أربعة',
    'خمسة',
    'ستة',
    'سبعة',
    'تمانية',
    'تسعة',
    'عشرة',
  ];
  if (n >= 0 && n < words.length) return words[n];
  return arNum(n);
}

/// «خمس» بدل «٥» في النص الصغير.
///
/// الـ٥ في الأرقام الهندية دايرة، وعلى حجم خط صغير بتتقري «٠» — خصوصاً لما
/// يبقى جنبها رقم بحرفين زي «١٥». بنكتبها كلمة، وباقي الأرقام تفضل أرقام
/// زي ما هي عشان الكلام اللي اتوافق عليه مايتغيّرش من غير لزوم.
String smallCount(int n) => n == 5 ? 'خمس' : arNum(n);

/// عدد لوحده من غير كلمة جنبه: ١–١٠ بالكلام و١١+ بالأرقام.
///
/// للعدّادات الصغيرة اللي جنبها كلام بس، زي «امبارح خمسة» — الرقم ٥ لوحده
/// في الحجم الصغير بيتقري صفر.
String countOnly(int n) => n >= 0 && n <= 10 ? countWord(n) : arNum(n);

/// «حديث واحد» / «حديثان» / «٥ أحاديث» / «٢٩ حديثًا».
String hadithsCount(int n) {
  if (n == 1) return 'حديث واحد';
  if (n == 2) return 'حديثان';
  if (n >= 3 && n <= 10) return '${smallCount(n)} أحاديث';
  return '${arNum(n)} حديثًا';
}

/// «مرة واحدة» / «مرتين» / «خمس مرات» / «١١ مرة».
String timesCount(int n) {
  if (n == 1) return 'مرة واحدة';
  if (n == 2) return 'مرتين';
  if (n >= 3 && n <= 10) return '${smallCount(n)} مرات';
  return '${arNum(n)} مرة';
}

/// مدة بالكلام زي ما بنقولها في الكلام العادي: «نص ساعة»، «ساعة ونص»،
/// «ساعتين»، «خمس دقايق». الأرقام في الدقايق بتتقال في الشغل مش في الكلام.
String durationWords(int minutes) {
  final m = minutes.abs();
  if (m == 0) return '';
  if (m == 30) return 'نص ساعة';
  if (m == 90) return 'ساعة ونص';
  if (m % 60 == 0) {
    final h = m ~/ 60;
    if (h == 1) return 'ساعة';
    if (h == 2) return 'ساعتين';
    return '${arNum(h)} ساعات';
  }
  if (m > 60) {
    final h = m ~/ 60;
    final rest = m % 60;
    final hw = h == 1 ? 'ساعة' : h == 2 ? 'ساعتين' : '${arNum(h)} ساعات';
    return '$hw و${_minutesWords(rest)}';
  }
  return _minutesWords(m);
}

/// «دقيقة واحدة» / «دقيقتين» / «خمس دقايق» / «١٥ دقيقة».
String _minutesWords(int n) {
  const words = <String>[
    '',
    'دقيقة واحدة',
    'دقيقتين',
    'تلات دقايق',
    'أربع دقايق',
    'خمس دقايق',
    'ست دقايق',
    'سبع دقايق',
    'تمانية دقايق',
    'تسع دقايق',
    'عشر دقايق',
  ];
  if (n >= 1 && n < words.length) return words[n];
  return '${arNum(n)} دقيقة';
}
