import 'dart:async';

/// ترتيب فتحة التطبيق.
///
/// لو التطبيق اتفتح من الودجت، المستخدم طلب حاجة بعينها (المصحف على آخر صفحة
/// أو تسجيل الورد)، فشاشة «فيه نسخة أحدث» ماينفعش تغطيها. في الحالة دي الفحص
/// مايتعملش خالص في الفتحة دي: بيستنى فتحة عادية، واليوم مايتحرقش كمان لأن
/// مفيش محاولة اتبعتت.
///
/// أي استثناء من أي خطوة بيتبلع: الفتحة نفسها أهم من الفحص.
Future<void> runLaunchSequence({
  required Future<bool> Function() handleWidgetAction,
  required Future<void> Function() checkForUpdate,
}) async {
  bool handled = false;
  try {
    handled = await handleWidgetAction();
  } catch (_) {
    handled = false;
  }
  if (handled) return;
  try {
    await checkForUpdate();
  } catch (_) {}
}
