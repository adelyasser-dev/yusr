import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/notification_service.dart';
import '../../shared/widgets/common_widgets.dart';
import '../prayer/adhan_voices.dart';
import '../reading/app_state.dart';

/// شاشة صوت واحدة: إما «باقي الصلوات» أو «أذان الفجر».
///
/// كل شاشة بتعرض المدمجين بتوعها + مكتبتها هي بس (٢٣٧ صوت للعادي، ١٧ للفجر)،
/// وبحثها وعدّادها، والتنزيل والاختيار والحذف. الاختيار هنا بيخص الخانة دي بس.
class AdhanVoiceScreen extends StatefulWidget {
  /// true = شاشة أذان الفجر.
  final bool fajr;

  const AdhanVoiceScreen({super.key, required this.fajr});

  @override
  State<AdhanVoiceScreen> createState() => _AdhanVoiceScreenState();
}

class _AdhanVoiceScreenState extends State<AdhanVoiceScreen> {
  List<AdhanVoice> _library = const <AdhanVoice>[];
  bool _loading = true;
  String _query = '';
  int _shown = 40;
  final Map<String, double> _progress = <String, double>{};
  final Set<String> _downloaded = <String>{};
  final TextEditingController _search = TextEditingController();

  bool get _fajr => widget.fajr;
  AppState get _state => context.read<AppState>();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    var list = const <AdhanVoice>[];
    try {
      list = await AdhanVoices.loadCatalog();
    } catch (_) {
      // مفيش نت ولا تخزين: الشاشة بتشتغل بالمدمج.
    }
    if (!mounted) return;
    setState(() {
      _library = list.where((v) =>
          v.kind == (_fajr ? AdhanVoiceKind.fajr : AdhanVoiceKind.adhan)).toList();
      _loading = false;
    });
    final done = <String>{};
    for (final v in _library) {
      try {
        if (await AdhanVoices.isDownloaded(v)) done.add(v.id);
      } catch (_) {}
    }
    if (!mounted || done.isEmpty) return;
    setState(() => _downloaded
      ..clear()
      ..addAll(done));
  }

  String _sizeLabel(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} ميجا';
    return '${(bytes / 1024).round()} كيلو';
  }

  String _durLabel(int seconds) {
    if (seconds <= 0) return '';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _pickLibrary(AdhanVoice v) async {
    if (_progress.containsKey(v.id)) return;
    var path = await AdhanVoices.localPath(v);
    if (path == null) {
      setState(() => _progress[v.id] = 0);
      final err = await AdhanVoices.download(v, onProgress: (got, total) {
        if (!mounted || total <= 0) return;
        setState(() => _progress[v.id] = (got / total).clamp(0.0, 1.0));
      });
      if (!mounted) return;
      setState(() => _progress.remove(v.id));
      if (err != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(arStr('التنزيل فشل: $err'))));
        return;
      }
      path = await AdhanVoices.localPath(v);
      if (path == null) return;
      setState(() => _downloaded.add(v.id));
    }
    if (_fajr) {
      await _state.setAdhanFajrLibraryVoice(
          id: v.id, label: v.label, path: path);
    } else {
      await _state.setAdhanLibraryVoice(id: v.id, label: v.label, path: path);
    }
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(arStr(
            '${_fajr ? 'أذان الفجر' : 'صوت الأذان'} بقى ${v.label}'))));
  }

  Future<void> _remove(AdhanVoice v) async {
    await AdhanVoices.delete(v);
    await _state.removeAdhanVoice(v.id);
    if (!mounted) return;
    setState(() => _downloaded.remove(v.id));
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(arStr('اتمسح ${v.label} من الجهاز'))));
  }

  Future<void> _preview(AdhanOption o) async {
    final ok = await NotificationService.previewAdhan(o);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? arStr('هيوصلك إشعار دلوقتي بصوت ${o.label}')
            : 'مش قادر يشغّل الصوت — الإشعارات مقفولة للتطبيق')));
  }

  Future<void> _pickBuiltin(AdhanOption o) async {
    if (_fajr) {
      await _state.setAdhanFajrSound(o.key);
    } else {
      await _state.setAdhanSound(o.key);
    }
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(arStr(
            '${_fajr ? 'أذان الفجر' : 'صوت الأذان'} بقى ${o.label}'))));
  }

  Future<void> _pickSameAsOthers() async {
    await _state.setAdhanFajrSound(NotificationService.fajrSameKey);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أذان الفجر بقى زي باقي الصلوات')));
  }

  @override
  Widget build(BuildContext context) {
    final builtins = NotificationService.adhanOptions;
    final fajrSame =
        NotificationService.adhanFajrKey == NotificationService.fajrSameKey;
    final normalLib = NotificationService.adhanVoice?['id'];
    final fajrLib = NotificationService.adhanFajrVoice?['id'];
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _library
        : _library
            .where((v) =>
                v.label.toLowerCase().contains(q) ||
                v.id.toLowerCase().contains(q))
            .toList();

    Widget head(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(text,
                style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
          ),
        );

    Widget builtinRow(AdhanOption o) {
      final selected = _fajr
          ? (!fajrSame &&
              NotificationService.adhanFajrVoice == null &&
              NotificationService.adhanFajrKey == o.key)
          : (NotificationService.adhanVoice == null &&
              NotificationService.adhanKey == o.key);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pickBuiltin(o),
        child: SettingsRow(
          icon: selected ? AppIcons.check : AppIcons.bell,
          label: o.label,
          desc: selected
              ? (o.key == 'current'
                  ? 'المختار دلوقتي'
                  : arStr(
                      'المختار دلوقتي — من ${NotificationService.adhanSourceName}'))
              : (o.key == 'current'
                  ? 'الصوت اللي كان قبل التسجيلات'
                  : arStr('من ${NotificationService.adhanSourceName}')),
          trailing: TextButton(
            onPressed: () => _preview(o),
            child: Text('اسمع', style: TextStyle(color: AppColors.gold)),
          ),
        ),
      );
    }

    Widget libRow(AdhanVoice v) {
      final selected = (_fajr ? fajrLib : normalLib) == v.id;
      final p = _progress[v.id];
      final has = _downloaded.contains(v.id);
      final sub = <String>[
        if (v.seconds > 0) _durLabel(v.seconds),
        _sizeLabel(v.bytes),
        if (has) 'متحمّل',
      ].join(' · ');
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pickLibrary(v),
        child: SettingsRow(
          icon: selected ? AppIcons.check : AppIcons.bell,
          label: v.label,
          desc: selected ? arStr('المختار دلوقتي · $sub') : arStr(sub),
          trailing: p != null
              ? SizedBox(
                  width: 64,
                  child: Text(arStr('${(p * 100).round()}%'),
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.gold)),
                )
              : (has
                  ? TextButton(
                      onPressed: () => _remove(v),
                      child: Text('حذف',
                          style: TextStyle(color: AppColors.textMuted)),
                    )
                  : TextButton(
                      onPressed: () => _pickLibrary(v),
                      child: Text('نزّل',
                          style: TextStyle(color: AppColors.gold)),
                    )),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(_fajr ? 'صوت أذان الفجر' : 'صوت باقي الصلوات',
            style: AppTextStyles.headline3),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: <Widget>[
          if (_fajr)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _pickSameAsOthers,
              child: SettingsRow(
                icon: fajrSame && NotificationService.adhanFajrVoice == null
                    ? AppIcons.check
                    : AppIcons.bell,
                label: 'نفس صوت باقي الصلوات',
                desc: fajrSame && NotificationService.adhanFajrVoice == null
                    ? 'المختار دلوقتي'
                    : null,
                trailing: TextButton(
                  onPressed: () => _preview(NotificationService.currentAdhan),
                  child: Text('اسمع', style: TextStyle(color: AppColors.gold)),
                ),
              ),
            ),
          for (final o in builtins) builtinRow(o),
          head(_fajr
              ? arStr('من المكتبة — ${filtered.length} صوت فجر')
              : arStr('من المكتبة — ${filtered.length} صوت')),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(
                'الأصوات مش جوّه التطبيق. اللي تختاره بيتنزّل مرة واحدة ويفضل على جهازك، وتقدر تحذفه في أي وقت.',
                style: AppTextStyles.caption.copyWith(height: 1.6)),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            )
          else if (_library.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                  'مكتبة الأصوات مش متاحة دلوقتي — محتاجة نت أول مرة.',
                  style: AppTextStyles.caption),
            )
          else ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: TextField(
                style: AppTextStyles.body,
                controller: _search,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: _fajr
                      ? 'دوّر في أذان الفجر'
                      : 'دوّر في أصوات باقي الصلوات',
                  hintStyle: AppTextStyles.caption,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onChanged: (t) => setState(() {
                  _query = t;
                  _shown = 40;
                }),
              ),
            ),
            for (final v in filtered.take(_shown)) libRow(v),
            if (filtered.length > _shown)
              TextButton(
                onPressed: () => setState(() => _shown += 40),
                child: Text(arStr('عرض المزيد (${filtered.length - _shown})')),
              ),
          ],
        ],
      ),
    );
  }
}
