import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'backup_service.dart';

/// ملخص بيظهر قبل أي استعادة: تاريخ النسخة، وعدد الأيام والصفحات والختمات
/// والعلامات اللي جواها.
class BackupSummary {
  final DateTime? exportedAt;
  final int       days;
  final int       pages;
  final int       khatmas;
  final int       bookmarks;

  /// سجل الصلوات: عدد الأيام اللي فيها تسجيل، وإجمالي الفوائت، وهل النسخة
  /// أصلاً فيها سجل صلاة (النسخ القديمة مفيهاش).
  final int       prayerDays;
  final int       fawaet;
  final bool      hasPrayer;

  const BackupSummary({
    this.exportedAt,
    this.days      = 0,
    this.pages     = 0,
    this.khatmas   = 0,
    this.bookmarks = 0,
    this.prayerDays = 0,
    this.fawaet     = 0,
    this.hasPrayer  = false,
  });
}

/// نسخة تلقائية واحدة على الجهاز.
class AutoBackup {
  final String         path;
  final DateTime       date;
  final BackupSummary? summary;

  /// نسخة اتاخدت أوتوماتيك قبل استعادة، مش نسخة يومية.
  final bool           isRestorePoint;

  const AutoBackup({
    required this.path,
    required this.date,
    this.summary,
    this.isRestorePoint = false,
  });
}

/// نسخة تلقائية بتتكتب لوحدها بعد كل حفظ، في مجلد التطبيق، ملف لكل يوم،
/// وآخر ٧ ملفات بس. مفيش أي شبكة ولا حساب: كلها على الجهاز.
class AutoBackups {
  static const int      keep = 7;
  static const Duration _gap = Duration(minutes: 5);
  static DateTime?      _lastAt;

  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d    = Directory('${base.path}/backups');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static String _stamp(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// بتتندّه من AppState بعد كل حفظ. بحد أدنى ٥ دقايق بين النسختين، وملف
  /// واحد لكل يوم. أي فشل بيتسكت عنه: النسخة التلقائية مش المفروض تعطّل الحفظ.
  static Future<File?> write({bool force = false}) async {
    final now = DateTime.now();
    if (!force && _lastAt != null && now.difference(_lastAt!) < _gap) {
      return null;
    }
    _lastAt = now;
    try {
      final dir  = await _dir();
      final file = File('${dir.path}/yusr_${_stamp(now)}.json');
      await file.writeAsString(await BackupService.buildBackupJson());
      await _prune(dir);
      return file;
    } catch (_) {
      return null;
    }
  }

  /// نسخة بتتاخد قبل أي استعادة، عشان لو الاستعادة طلعت غلط نقدر نرجع.
  /// آخر ٣ نسخ منها بس، ومنفصلة عن نسخ الأيام السبعة.
  static Future<File?> writeRestorePoint() async {
    try {
      final dir = await _dir();
      final now = DateTime.now();
      final ts  = '${_stamp(now)}_'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}'
          '${now.second.toString().padLeft(2, '0')}';
      final file = File('${dir.path}/pre_restore_$ts.json');
      await file.writeAsString(await BackupService.buildBackupJson());
      await _prune(dir);
      return file;
    } catch (_) {
      return null;
    }
  }

  static const int _keepRestorePoints = 3;

  static Future<void> _prune(Directory dir) async {
    final all = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();

    final daily = all.where((f) => !_isRestorePoint(f)).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    for (final f in daily.skip(keep)) {
      try {
        f.deleteSync();
      } catch (_) {}
    }

    final points = all.where(_isRestorePoint).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    for (final f in points.skip(_keepRestorePoints)) {
      try {
        f.deleteSync();
      } catch (_) {}
    }
  }

  static bool _isRestorePoint(File f) =>
      f.uri.pathSegments.last.startsWith('pre_restore_');

  static Future<List<AutoBackup>> list() async {
    try {
      final dir = await _dir();
      final out = <AutoBackup>[];
      for (final f in dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))) {
        final name = f.uri.pathSegments.last;
        final isPoint = _isRestorePoint(f);
        final stamp = isPoint
            ? name
                .replaceFirst('pre_restore_', '')
                .replaceFirst('.json', '')
                .split('_')
                .first
            : name.replaceFirst('yusr_', '').replaceFirst('.json', '');
        final date = DateTime.tryParse(stamp) ?? f.lastModifiedSync();
        BackupSummary? summary;
        try {
          summary = BackupService.summarise(f.readAsStringSync());
        } catch (_) {}
        out.add(AutoBackup(
          path: f.path,
          date: date,
          summary: summary,
          isRestorePoint: isPoint,
        ));
      }
      out.sort((a, b) => b.date.compareTo(a.date));
      return out;
    } catch (_) {
      return const <AutoBackup>[];
    }
  }

  /// استعادة نسخة من ملف على الجهاز.
  static Future<int> restoreFile(String path) =>
      BackupService.restoreFromFile(path);
}
