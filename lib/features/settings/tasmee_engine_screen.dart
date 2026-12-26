import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../tasmee/tasmee_engine_files.dart';

/// موديل محرك التسميع: بينزل مرة واحدة على الجهاز، وممكن يتشال في أي وقت.
///
/// ده مسار التسميع الوحيد في التطبيق. مش جوه الـAPK، ومفيش أي رفع لأي حاجة —
/// الملفين (الموديل وجدول الكلمات) بيقعدوا في مساحة التطبيق وخلاص.
class TasmeeEngineScreen extends StatefulWidget {
  const TasmeeEngineScreen({super.key});

  @override
  State<TasmeeEngineScreen> createState() => _TasmeeEngineScreenState();
}

class _TasmeeEngineScreenState extends State<TasmeeEngineScreen> {
  bool _busy = false;
  bool _installed = false;
  double _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final ok = await TasmeeEngineFiles.isInstalled();
    if (!mounted) return;
    setState(() => _installed = ok);
  }

  Future<void> _download() async {
    setState(() {
      _busy = true;
      _error = null;
      _progress = 0;
    });
    final r = await TasmeeEngineFiles.ensure(
      onProgress: (rec, total) {
        if (!mounted || total <= 0) return;
        setState(() => _progress = (rec / total).clamp(0.0, 1.0));
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = r.ok ? null : r.error;
    });
    await _refresh();
  }

  Future<void> _delete() async {
    await TasmeeEngineFiles.delete();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final mb = (TasmeeEngineFiles.modelBytes / 1000000).toStringAsFixed(1);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          title: Text('موديل التسميع', style: AppTextStyles.headline3),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _installed ? 'الموديل متحمّل على جهازك' : 'الموديل مش متحمّل',
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.goldLight),
                ),
                const SizedBox(height: 6),
                Text(
                  _installed
                      ? 'التسميع بيشتغل أوفلاين بالكامل. لو مسحته، هينزل تاني أول '
                          'مرة تستخدم التسميع.'
                      : 'ملف $mb ميجا بينزل مرة واحدة بس، وبعدها التسميع أوفلاين '
                          'بالكامل. مفيش أي حاجة بتترفع من جهازك.',
                  style: AppTextStyles.caption,
                ),
                if (_busy) ...<Widget>[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _progress == 0 ? null : _progress,
                    backgroundColor: AppColors.surface,
                    color: AppColors.gold,
                  ),
                ],
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(_error!, style: AppTextStyles.caption.copyWith(
                      color: AppColors.danger)),
                ],
                const SizedBox(height: 14),
                Row(children: <Widget>[
                  if (!_installed)
                    FilledButton(
                      onPressed: _busy ? null : _download,
                      child: const Text('نزّل الموديل'),
                    ),
                  if (_installed)
                    OutlinedButton(
                      onPressed: _busy ? null : _delete,
                      child: const Text('امسح الموديل'),
                    ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
