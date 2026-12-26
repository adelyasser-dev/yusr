import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui/font_scale_pill.dart';
import '../reading/app_state.dart';

/// حجم الخط اللي بيتطبع فعلًا لدرجة معيّنة — للنص اللي جوه الأذكار.
double adhkarFontSize(double base, double factor) => base * factor;

/// خط الأذكار بس اللي بيكبر — مش عنوان الشاشة ولا الشريط السفلي ولا
/// باقي التطبيق. الشريط بيفضل مكانه عشان الإيد تلاقيه زي ما هي.
class AdhkarTextScope extends StatelessWidget {
  final Widget child;

  const AdhkarTextScope({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // القراءة نفسها ممكن تتعرض بره شجرة التطبيق (اختبارات/معاينة)،
    // فبنقرا الحالة لو موجودة ونرجع لخط النظام لو مش موجودة.
    final factor = context.watch<AppState?>()?.settings.adhkarScale ?? 1.0;
    if (factor == 1.0) return child;
    final base = MediaQuery.textScalerOf(context);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: _MultipliedTextScaler(base, factor),
      ),
      child: child,
    );
  }
}

/// بيتضرب في حجم خط النظام بدل ما يستبدله.
class _MultipliedTextScaler extends TextScaler {
  final TextScaler base;
  final double factor;

  const _MultipliedTextScaler(this.base, this.factor);

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is _MultipliedTextScaler &&
      other.base == base &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

/// شريط حجم الخط في شاشة قراءة الأذكار: نفس مفتاح المصحف بالحرف —
/// أربع درجات، سالب و«أ» بيكبر مع الدرجة وزائد — في شريط تحت الشاشة
/// بيبان من غير ما تدوّر عليه، وبياخد مساحته من الشاشة فمش بيغطي النص.
class AdhkarScaleBar extends StatelessWidget {
  final bool compact;

  const AdhkarScaleBar({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState?>();
    if (state == null) return const SizedBox.shrink();
    final scale = state.settings.adhkarScale;

    Future<void> apply(int dir) async {
      final next = nextFontScale(state.settings.adhkarScale, dir);
      if (next == state.settings.adhkarScale) return;
      await state.updateSettings(state.settings.copyWith(adhkarScale: next));
    }

    return FontScaleBar(
      scale: scale,
      onMinus: () => apply(-1),
      onPlus: () => apply(1),
      label: 'حجم خط الأذكار',
      minusLabel: 'تصغير خط الأذكار',
      plusLabel: 'تكبير خط الأذكار',
      compact: compact,
    );
  }
}
