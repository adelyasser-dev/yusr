import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import 'auto_backup_service.dart';
import 'backup_crypto.dart';
import 'storage_service.dart';
import '../../core/utils/arabic_numbers.dart';

/// نسخة احتياطية كاملة: كل بيانات القراءة في ملف JSON واحد يقدر يحفظه
/// أو يبعته لنفسه، ويستعيده على أي جهاز.
class BackupService {
  static const String appTag = 'khatma_pro';

  /// ٣: زوّدنا `prayer` (سجل الصلوات والفوائت). الزيادة إضافية: النسخ
  /// القديمة (٢ وما قبلها) بتتفك وتترجع عادي، والقديم ما بيعرفش الجديد
  /// فبيتجاهله، والجديد بيقرا القديم من غير مشاكل.
  static const int schema = 3;

  static Future<Map<String, dynamic>> buildBackup() async {
    final logs = StorageService.loadAllLogs();
    return {
      'app': appTag,
      'schema': schema,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': StorageService.loadSettings().toJson(),
      'logs': logs.map((k, v) => MapEntry(k, v.toJson())),
      'bookmarks': StorageService.loadBookmarks().map((b) => b.toJson()).toList(),
      'khatmas': StorageService.loadKhatmas().map((k) => k.toJson()).toList(),
      'lastPage': StorageService.loadLastPage(),
      'streak': StorageService.loadStreak(),
      'prayer': await _readPrayerData(),
    };
  }

  static Future<String> buildBackupJson() async =>
      const JsonEncoder.withIndent('  ').convert(await buildBackup());

  /// [password] فاضي أو null = نفس الملف النصي زي ما هو.
  /// لو فيه كلمة سر، نفس الـ JSON بيتشفّر بكلمة السر دي وبس.
  static Future<File> writeBackupFile({String? password}) async {
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/khatma_backup_$stamp.json');
    final json = await buildBackupJson();
    await file.writeAsString((password == null || password.isEmpty)
        ? json
        : await BackupCrypto.encryptAsync(json, password));
    return file;
  }

  /// بيفتح قائمة المشاركة عشان يحفظ الملف على الجهاز أو يبعته لنفسه.
  static Future<void> shareBackup({String? password}) async {
    final file = await writeBackupFile(password: password);
    await Share.shareXFiles([XFile(file.path)], text: 'نسخة احتياطية من يَسِر');
  }

  /// ملخص محتوى نسخة من نصها، قبل ما نستبدل أي بيانات.
  /// النسخة المشفّرة بتحتاج كلمة السر الأول.
  static BackupSummary summarise(String raw, {String? password}) {
    final text = BackupCrypto.isEncrypted(raw)
        ? BackupCrypto.decrypt(raw, password ?? '')
        : raw;
    return _summarisePlain(text);
  }

  /// نفس الملخص، بس بيفك التشفير برّه الـ isolate الرئيسي عشان الشاشة
  /// ما تتجمّدش.
  static Future<BackupSummary> summariseAsync(String raw,
      {String? password}) async {
    final text = BackupCrypto.isEncrypted(raw)
        ? await BackupCrypto.decryptAsync(raw, password ?? '')
        : raw;
    return _summarisePlain(text);
  }

  static BackupSummary _summarisePlain(String raw) {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('الملف مش نسخة احتياطية صالحة');
    }
    if (decoded['app'] != null && decoded['app'] != appTag) {
      throw const FormatException('الملف مش بتاع يَسِر');
    }
    _checkSchema(decoded);
    // نفس شروط الاستعادة: ملف مفيهوش سجلات مرفوض هنا كمان، عشان
    // المعاينة ما تقولش "٠ يوم" لملف هترفضه الاستعادة بعدها.
    final logs = decoded['logs'];
    if (logs is! Map) {
      throw const FormatException('النسخة مفيهاش بيانات قراءة');
    }
    var days  = 0;
    var pages = 0;
    logs.forEach((_, v) {
      if (v is Map && v['totalPages'] is int) {
        final n = v['totalPages'] as int;
        if (n > 0) { days++; pages += n; }
      }
    });
    final khatmas   = decoded['khatmas'];
    final bookmarks = decoded['bookmarks'];
    final prayer    = decoded['prayer'];
    var prayerDays = 0;
    var fawaet = 0;
    if (prayer is Map) {
      final log = prayer['prayer_log'];
      final qada = prayer['prayer_qada'];
      if (log is Map) {
        log.forEach((_, v) {
          if (v is List && v.isNotEmpty) prayerDays++;
        });
      }
      if (qada is Map) {
        qada.forEach((_, v) {
          if (v is List && v.isNotEmpty) prayerDays++;
        });
      }
      final faw = prayer['prayer_fawaet'];
      if (faw is Map) {
        faw.forEach((_, v) {
          if (v is int) fawaet += v;
        });
      }
    }
    return BackupSummary(
      exportedAt: DateTime.tryParse('${decoded['exportedAt'] ?? ''}'),
      days:       days,
      pages:      pages,
      khatmas:    khatmas is List ? khatmas.length : 0,
      bookmarks:  bookmarks is List ? bookmarks.length : 0,
      prayerDays: prayerDays,
      fawaet:     fawaet,
      hasPrayer:  prayer is Map,
    );
  }

  /// مفاتيح سجل الصلاة كما هي في التخزين المحلي. بنقراها ونكتبها خام
  /// عشان النسخة الاحتياطية تفضل مستقلة عن شكل PrayerLog الداخلي.
  static const List<String> _prayerKeys = <String>[
    'prayer_log',
    'prayer_qada',
    'prayer_rawatib',
    'prayer_fawaet',
    'prayer_accrued',
  ];
  static const String _prayerLastQadaKey = 'prayer_last_qada';

  /// سجل الصلوات والفوائت اللي هيتكتب في النسخة. بيرجّع null لو مفيش
  /// أي سجل على الجهاز، عشان النسخة تفضل زي ما هي للمستخدم الجديد.
  static Future<Map<String, dynamic>?> _readPrayerData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = <String, dynamic>{};
      for (final key in _prayerKeys) {
        final raw = prefs.getString(key);
        if (raw == null || raw.isEmpty) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) data[key] = decoded;
        } catch (_) {
          // مفتاح تالف — بنسيبه برّه النسخة بدل ما نصدّر بيانات غلط.
        }
      }
      final lastQada = prefs.getString(_prayerLastQadaKey);
      if (lastQada != null && lastQada.isNotEmpty) {
        data[_prayerLastQadaKey] = lastQada;
      }
      return data.isEmpty ? null : data;
    } catch (_) {
      return null;
    }
  }

  /// بيكتب سجل الصلاة من نسخة. المفاتيح الغايبة بتفضل زي ما هي على
  /// الجهاز، فالاستعادة من نسخة قديمة (مفيهاش prayer) مابتمسحش حاجة.
  static Future<void> _writePrayerData(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in _prayerKeys) {
      final value = data[key];
      if (value is Map) {
        await prefs.setString(key, jsonEncode(value));
      }
    }
    final lastQada = data[_prayerLastQadaKey];
    if (lastQada is String && lastQada.isNotEmpty) {
      await prefs.setString(_prayerLastQadaKey, lastQada);
    }
  }

  /// استعادة من ملف على الجهاز.
  static Future<int> restoreFromFile(String path, {String? password}) async =>
      restoreFromJson(await File(path).readAsString(), password: password);

  /// بيرجّع عدد الأيام اللي اترجعت، وبيقبل ملفات النسخة القديمة
  /// (اللي فيها firstRamadanDay بدل planStart).
  static Future<int> restoreFromJson(String raw, {String? password}) async {
    // 0) لو الملف مشفّر: بنفك التشفير الأول. كلمة سر غلط أو ملف تالف
    //    بيرمي من هنا، فمفيش أي كتابة بتحصل.
    final text = BackupCrypto.isEncrypted(raw)
        ? await BackupCrypto.decryptAsync(raw, password ?? '')
        : raw;
    // 1) نقرا ونتحقق من كل حاجة في الذاكرة الأول. أي ملف غلط بيرمي
    //    FormatException من هنا، فمفيش أي كتابة بتحصل والبيانات الحالية
    //    بتفضل زي ما هي.
    final parsed = _parseBackup(text);

    // 2) بعد ما اتأكدنا إن الملف سليم، بنكتب.
    await StorageService.saveSettings(parsed.settings);
    await StorageService.saveAllLogs(parsed.logs);
    await StorageService.saveBookmarks(parsed.bookmarks);
    await StorageService.saveKhatmas(parsed.khatmas);
    if (parsed.lastPage != null) {
      await StorageService.saveLastPage(parsed.lastPage!);
    }
    if (parsed.prayer != null) {
      await _writePrayerData(parsed.prayer!);
    }

    return parsed.logs.values.where((l) => l.totalPages > 0).length;
  }

  /// نسخة من إصدار أحدث من التطبيق بنرفضها بدل ما نرجّعها ونضيّع الحقول
  /// اللي التطبيق القديم مايعرفهاش.
  static void _checkSchema(Map<String, dynamic> decoded) {
    final raw = decoded['schema'];
    final fileSchema = raw is int ? raw : 1;
    if (fileSchema > schema) {
      throw const FormatException(
          'النسخة دي من إصدار أحدث من التطبيق — حدّث التطبيق الأول وبعدين استرجعها');
    }
  }

  /// قراءة النسخة والتحقق منها بدون أي كتابة.
  static _ParsedBackup _parseBackup(String raw) {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('الملف مش نسخة احتياطية صالحة');
    }
    if (decoded['app'] != null && decoded['app'] != appTag) {
      throw const FormatException('الملف مش بتاع يَسِر');
    }
    _checkSchema(decoded);
    final rawLogs = decoded['logs'];
    if (rawLogs is! Map<String, dynamic>) {
      throw const FormatException('النسخة مفيهاش بيانات قراءة');
    }

    final logs = <String, DailyLog>{};
    rawLogs.forEach((key, value) {
      if (value is Map<String, dynamic>) {
        try {
          logs[key] = DailyLog.fromJson(value);
        } catch (_) {
          throw FormatException(arStr('يوم مش مقروء في النسخة: $key'));
        }
      }
    });

    final settings = decoded['settings'];
    final rawBookmarks = decoded['bookmarks'];
    final rawKhatmas = decoded['khatmas'];
    final lastPage = decoded['lastPage'];
    final rawPrayer = decoded['prayer'];

    return _ParsedBackup(
      settings: settings is Map<String, dynamic>
          ? AppSettings.fromJson(settings)
          : const AppSettings(),
      logs: logs,
      bookmarks: rawBookmarks is List
          ? rawBookmarks
              .whereType<Map<String, dynamic>>()
              .map(Bookmark.fromJson)
              .toList()
          : const <Bookmark>[],
      khatmas: rawKhatmas is List
          ? rawKhatmas
              .whereType<Map<String, dynamic>>()
              .map(Khatma.fromJson)
              .toList()
          : const <Khatma>[],
      lastPage: lastPage is int ? lastPage : null,
      prayer: rawPrayer is Map<String, dynamic> ? rawPrayer : null,
    );
  }
}

/// نتيجة قراءة نسخة احتياطية بعد التحقق منها، قبل أي كتابة.
class _ParsedBackup {
  final AppSettings settings;
  final Map<String, DailyLog> logs;
  final List<Bookmark> bookmarks;
  final List<Khatma> khatmas;
  final int? lastPage;
  final Map<String, dynamic>? prayer;

  const _ParsedBackup({
    required this.settings,
    required this.logs,
    required this.bookmarks,
    required this.khatmas,
    this.lastPage,
    this.prayer,
  });
}
