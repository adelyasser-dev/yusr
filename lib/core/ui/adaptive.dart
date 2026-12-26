import 'package:flutter/material.dart';

/// الوضع الأفقي على الموبايل: العرض أكبر من الطول بفارق يستاهل ترتيب تاني،
/// مش بس سطر أطول.
bool isWideLayout(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 700 && size.width > size.height * 1.2;
}

/// أقصى عرض لعمود نص. السطر الطويل قوي في العرض الأفقي بيتعب العين
/// والكارت على قد الشاشة كلها بيبقى فاضي من جوه.
const double kReadableWidth = 820;

/// بتحط المحتوى في عمود بعرض مقروء في نص الشاشة.
/// في الوضع الطولي العرض أصلاً أصغر من [maxWidth] فمفيش أي تغيير.
class ReadableColumn extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ReadableColumn({
    super.key,
    required this.child,
    this.maxWidth = kReadableWidth,
  });

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}

/// عمودين جانب بعض في الوضع الأفقي، وعمود واحد فوق التاني في الطولي.
///
/// في RTL أول عمود بيطلع على اليمين — يعني اللي بيتقرأ الأول يفضل الأول،
/// والترتيب مايتقلبش لما الشاشة تدور.
class TwoColumns extends StatelessWidget {
  final List<Widget> first;
  final List<Widget> second;
  final double gap;

  const TwoColumns({
    super.key,
    required this.first,
    required this.second,
    this.gap = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (!isWideLayout(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [...first, ...second],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: first,
          ),
        ),
        SizedBox(width: gap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: second,
          ),
        ),
      ],
    );
  }
}
