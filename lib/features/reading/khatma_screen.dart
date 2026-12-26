import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../home/home_screen.dart';

/// «خطة الختمة»: كارت الخطة، دوسة «أضفت ورق»، إحصائيات الختمة، والختمات
/// السابقة. كانت في الرئيسية وبعدين في تبويب العبادة؛ مكانها الطبيعي هنا
/// لأنها كلها قرآن — والقارئ نفسه فضل تاب المصحف على طول.
class KhatmaScreen extends StatelessWidget {
  const KhatmaScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          title: const Text('خطة الختمة'),
          iconTheme: IconThemeData(color: AppColors.textPrimary),
        ),
        body: const SingleChildScrollView(
          padding: EdgeInsets.only(bottom: 32),
          child: HomePlanSection(),
        ),
      );
}
