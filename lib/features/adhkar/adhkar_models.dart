/// نماذج بيانات الأذكار — نفس العقد اللي في `drafts/adhkar_schema.md`.
///
/// مفيش نص جوه الكود: كل حاجة بتيجي من ملف JSON في الأصول. الشاشات بتقرا
/// النماذج دي وبس، فتبديل البيانات مش بيلمس الواجهة.
library;

enum AdhkarNoteKind { basis, fadl, citation }

class AdhkarNote {
  final AdhkarNoteKind kind;
  final String text;
  const AdhkarNote(this.kind, this.text);
}

class AdhkarItem {
  final String id;
  final String text;

  /// حاشية الكتاب كما هي — للمجموعة المنقولة بس.
  final String? footnote;

  /// جملة المصدر: سورة وآية، أو راوي ورقم حديث.
  final String? source;

  /// جملة واحدة في فضل الذكر، وبس لما يكون فيه مصدر يثبتها.
  final String? fadl;

  /// معنى الذكر بكلام بسيط — مكتوب عندنا، مش منقول من حد.
  final String? meaning;

  /// درجة الحديث: صحيح / حسن / ضعيف / مختلف فيه. فاضية لو الحاشية ماقالتش.
  final String? grade;

  /// أساس الدرجة بكلام مختصر (مين صحّح أو حسّن).
  final String? gradeNote;

  /// العدد اللي النص نفسه بيقوله. null معناها مفيش عدّاد خالص.
  final int? count;

  /// نص الدليل على العدد — بيتخزن ومش بيظهر.
  final String? countEvidence;

  /// `quran` معناها النص آية، فبيترسم بخط المصحف (KFGQPC) بعلاماته؛
  /// `arabic` (الافتراضي) معناها ذكر أو دعاء، فبيترسم بخط أميري.
  final String script;

  /// عدّ مفتوح: الكتاب مبيقولش عدد للذكر ده، فبيتعدّ مع كل مرة من غير هدف
  /// ومن غير سقف، وما بيخلصش. `count` بتفضل null — مابنخترعش عدد من عندنا.
  final bool tally;

  /// وقت الذكر جوه الفصل المشترك (الصباح والمساء): `am` أو `pm` أو `both`.
  /// null معناها لسه ماتصنّفش، فبيظهر في النسختين.
  final String? variant;

  /// ما قاله الكتاب لوقت المساء، منقولًا بالحرف من الحاشية (أو من مكانه في
  /// المتن في الباب ٢٧)، منفصلًا عن الفضل والتخريج. ماهو مدموج في المتن ولا
  /// بيحل محله إلا لو الكتاب كاتب الذكر كامل ([eveningFull]).
  final String? eveningNote;

  /// جملة الفضل من الحاشية، بالحرف، منفصلة عن التخريج.
  final String? fadlNote;

  /// التخريج وحده (رقم الحديث والمصدر)، منفصل عن أي نص ذكر.
  final String? citation;

  /// صيغة المساء كاملة للعرض في المتن: `full` الكتاب كاتبها كاملة، و`expanded`
  /// تركيب تحريري: مطلع المساء من حاشية الكتاب حرفيًا مكان مطلع الصباح،
  /// وباقي الذكر من متن الكتاب. التركيب بيتعلّم في الشاشة.
  final String? eveningBody;
  final String? eveningKind;

  /// الحاشية مقسّمة للعرض في النسخة الحالية. null يعني نرسم [footnote] كما هي.
  final List<AdhkarNote>? displayNotes;

  const AdhkarItem({
    required this.id,
    required this.text,
    this.footnote,
    this.source,
    this.fadl,
    this.meaning,
    this.grade,
    this.gradeNote,
    this.count,
    this.countEvidence,
    this.script = 'arabic',
    this.tally = false,
    this.variant,
    this.eveningNote,
    this.fadlNote,
    this.citation,
    this.eveningBody,
    this.eveningKind,
    this.displayNotes,
  });

  /// نفس الذكر ومعاه المعنى والدرجة — بيتقرا من ملف منفصل بعد التحميل.
  AdhkarItem withMeaning({
    String? meaning,
    String? fadl,
    String? source,
    String? grade,
    String? gradeNote,
  }) =>
      AdhkarItem(
        id: id,
        text: text,
        footnote: footnote,
        source: source ?? this.source,
        fadl: fadl ?? this.fadl,
        meaning: meaning ?? this.meaning,
        grade: grade ?? this.grade,
        gradeNote: gradeNote ?? this.gradeNote,
        count: count,
        countEvidence: countEvidence,
        script: script,
        tally: tally,
        variant: variant,
        eveningNote: eveningNote,
        fadlNote: fadlNote,
        citation: citation,
        eveningBody: eveningBody,
        eveningKind: eveningKind,
        displayNotes: displayNotes,
      );

  /// نفس الذكر بالنسخة المطلوبة: في المساء النص المسائي بياخد مكان المتن،
  /// والحاشية بتتشال عشان ما تتكررش — هي أصلًا النص.
  AdhkarItem forVariant(String? v) {
    if (eveningNote == null) return this;
    final pm = v == 'pm' && eveningBody != null;
    final cite = citation ?? footnote;
    final notes = <AdhkarNote>[
      if (pm && eveningKind == 'expanded')
        AdhkarNote(AdhkarNoteKind.basis, eveningNote!),
      if (fadlNote != null) AdhkarNote(AdhkarNoteKind.fadl, fadlNote!),
      if (cite != null) AdhkarNote(AdhkarNoteKind.citation, cite),
    ];
    return AdhkarItem(
      id: id,
      text: pm ? eveningBody! : text,
      footnote: footnote,
      source: source,
      fadl: fadl,
      count: count,
      countEvidence: countEvidence,
      script: script,
      tally: tally,
      variant: variant,
      eveningNote: eveningNote,
      fadlNote: fadlNote,
      citation: citation,
      eveningBody: eveningBody,
      eveningKind: eveningKind,
      displayNotes: notes,
    );
  }

  /// «وإذا أمسى قال:» تسمية من الكتاب مش جزء من الذكر. بتتشال في العرض بس،
  /// والمخزّن في الملف زي ما هو.
  static String stripEveningLead(String s) => s
      .replaceAll('وإذا أمسى قال:', '\n')
      .trim()
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .join('\n');

  /// هل الذكر ده بيظهر في النسخة [v] من الفصل المشترك؟
  bool showsIn(String? v) =>
      v == null || variant == null || variant == 'both' || variant == v;

  factory AdhkarItem.fromJson(Map<String, dynamic> j) => AdhkarItem(
        id: j['id'] as String,
        text: j['text'] as String,
        footnote: (j['footnote'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['footnote'] as String,
        source: (j['source'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['source'] as String,
        fadl: (j['fadl'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['fadl'] as String,
        meaning: (j['meaning'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['meaning'] as String,
        grade: (j['grade'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['grade'] as String,
        gradeNote: (j['gradeNote'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['gradeNote'] as String,
        count: (j['count'] as num?)?.toInt(),
        countEvidence: j['countEvidence'] as String?,
        script: (j['script'] as String?) ?? 'arabic',
        tally: j['tally'] == true,
        eveningNote: j['eveningNote'] as String?,
        fadlNote: j['fadlNote'] as String?,
        citation: j['citation'] as String?,
        eveningBody: j['eveningBody'] as String?,
        eveningKind: j['eveningKind'] as String?,
        variant: (j['variant'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['variant'] as String,
      );
}

/// فصل في مجموعة منقولة، أو قسم في المجموعة المختارة — نفس الشكل.
class AdhkarGroup {
  final String id;
  final String title;
  final List<AdhkarItem> items;

  /// رقم الفصل في الكتاب نفسه — التجميع بالفئات بيعتمد عليه.
  final int? number;

  const AdhkarGroup({
    required this.id,
    required this.title,
    required this.items,
    this.number,
  });

  factory AdhkarGroup.fromJson(Map<String, dynamic> j) => AdhkarGroup(
        id: j['id'] as String,
        title: j['title'] as String,
        number: (j['number'] as num?)?.toInt(),
        items: ((j['items'] as List?) ?? const [])
            .map((e) => AdhkarItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class AdhkarCollection {
  final String id;
  final String title;

  /// true: النص منقول بالحرف — مفيش أي كلام من عندنا جوه العنصر.
  final bool verbatim;

  /// سطر الوقف، بيظهر في المجموعة المنقولة بس.
  final String? waqf;

  final String? edition;
  final List<AdhkarGroup> groups;

  const AdhkarCollection({
    required this.id,
    required this.title,
    required this.verbatim,
    this.waqf,
    this.edition,
    required this.groups,
  });

  int get itemCount => groups.fold(0, (s, g) => s + g.items.length);

  factory AdhkarCollection.fromJson(Map<String, dynamic> j) {
    final groups = ((j['chapters'] ?? j['sections']) as List?) ?? const [];
    return AdhkarCollection(
      id: j['id'] as String,
      title: j['title'] as String,
      verbatim: j['verbatim'] == true,
      waqf: j['waqf'] as String?,
      edition: j['edition'] as String?,
      groups: groups
          .map((e) => AdhkarGroup.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// صف في شاشة المصادر.
class AdhkarSource {
  final String id;
  final String name;
  final String? edition;
  final String? licence;
  final String? terms;
  final String? checkedOn;
  final String? usedFor;
  final String? url;

  const AdhkarSource({
    required this.id,
    required this.name,
    this.edition,
    this.licence,
    this.terms,
    this.checkedOn,
    this.usedFor,
    this.url,
  });

  factory AdhkarSource.fromJson(Map<String, dynamic> j) => AdhkarSource(
        id: (j['id'] ?? '') as String,
        name: (j['name'] ?? '') as String,
        edition: j['edition'] as String?,
        licence: j['licence'] as String?,
        terms: j['terms'] as String?,
        checkedOn: j['checkedOn'] as String?,
        usedFor: j['usedFor'] as String?,
        url: j['url'] as String?,
      );
}

/// نتيجة بحث: العنصر + مكانه، عشان النتيجة تقول جاية من فين.
class AdhkarHit {
  final AdhkarCollection collection;
  final AdhkarGroup group;
  final AdhkarItem item;

  const AdhkarHit({
    required this.collection,
    required this.group,
    required this.item,
  });

  String get origin => collection.verbatim
      ? '${collection.title} · ${group.title}'
      : '${collection.title} · ${group.title}';
}

/// العدد المطلوب للذكر: النص اللي بيقول عدد، أو مرة واحدة لو مالوش عدد —
/// عشان اللي بيتقال مرة واحدة برضه يتعلّم عليه ويخلص ويفتح اللي بعده.
int adhkarTarget(AdhkarItem it) => (it.count ?? 0) > 0 ? it.count! : 1;

/// شكل الذكر اللي خلص. آدل سأل: يتشال خالص ولا ينطوي بعلامة صح؟ السؤال لسه
/// مفتوح، فالقرار هنا في مكان واحد، وتغييره سطر واحد.
enum AdhkarDoneStyle {
  /// ينطوي لسطر صغير فيه علامة صح، وبيتفتح تاني باللمس.
  collapse,

  /// يختفي من الفصل خالص.
  hide,
}

const AdhkarDoneStyle kAdhkarDoneStyle = AdhkarDoneStyle.collapse;

/// فئة على جذر الأذكار: «الصباح»، «السفر»، «المطر والريح»…
///
/// التجميع كله في `assets/adhkar/categories.json` ومش في الكود، فدمج فئتين
/// أو تسميتها من جديد تغيير في الملف وبس.
class AdhkarCategory {
  final String id;
  final String title;

  /// أرقام الفصول في الكتاب اللي بتنتمي للفئة دي.
  final List<int> chapters;

  /// لو الفئة بتفتح نسخة معيّنة من فصل مشترك: `am` أو `pm`.
  final String? variant;

  /// الفصل مشترك بين النسختين، فالتبديل بيظهر جوه الفصل.
  final List<String> variants;

  const AdhkarCategory({
    required this.id,
    required this.title,
    required this.chapters,
    this.variant,
    this.variants = const [],
  });

  factory AdhkarCategory.fromJson(Map<String, dynamic> j) => AdhkarCategory(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        chapters: ((j['chapters'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        variant: (j['variant'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['variant'] as String,
        variants: ((j['variants'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

/// ملف الفئات كامل: الترتيب، وأسماء النسختين.
class AdhkarCategorySet {
  final List<AdhkarCategory> categories;
  final Map<String, String> variantLabels;

  /// ورد اليوم — نفس الملف، عشان التجميع والورد يتعدّلوا من مكان واحد.
  final List<AdhkarWirdItem> wird;

  const AdhkarCategorySet({
    required this.categories,
    required this.variantLabels,
    this.wird = const [],
  });

  static const AdhkarCategorySet empty =
      AdhkarCategorySet(categories: [], variantLabels: {}, wird: []);

  factory AdhkarCategorySet.fromJson(Map<String, dynamic> j) => AdhkarCategorySet(
        categories: ((j['categories'] as List?) ?? const [])
            .map((e) => AdhkarCategory.fromJson(e as Map<String, dynamic>))
            .toList(),
        variantLabels: ((j['variantLabels'] as Map?) ?? const {}).map(
            (k, v) => MapEntry(k.toString(), v.toString())),
        wird: (((j['wird'] as Map?)?['items'] as List?) ?? const [])
            .map((e) => AdhkarWirdItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// اسم النسخة اللي بيتكتب على الزرار: «صباح» / «مساء».
  String labelOf(String variant) => variantLabels[variant] ?? variant;
}

/// بند في ورد اليوم. الخمسة الأولى عليهم تنبيه، والستة اللي بعدهم بيتعدّوا
/// من غير تنبيه.
///
/// مفيش بند هنا «واجب»: دي سنن مؤكدة، والواجب في الصلاة نفسها — والكلام ده
/// في الملف نفسه عشان أي حد يعدّل البيانات يلاقيه.
class AdhkarWirdItem {
  final String id;
  final String title;
  final List<int> chapters;

  /// الفصل المشترك بيتفتح على النسخة دي (صباح/مساء).
  final String? variant;

  /// عليه تنبيه في وقته؟ الخمسة الأولى بس.
  final bool notify;

  /// `daily`: مرة في اليوم. `per-prayer`: مرة بعد كل فرض (٥).
  /// `per-occurrence`: بيتكرر مع كل مرة بيعملها، فمابيقفلش اليوم.
  final String kind;

  /// الوقت اللي التنبيه معلّق عليه: fajr / asr / isha / prayer.
  final String? anchor;

  /// التنبيه بعد الوقت ده بكام دقيقة (أو قبله بالسالب).
  final int offsetMinutes;

  /// عدّ مفتوح: مفيش هدف محدد، بيتعدّ مع كل مرة. بيستخدم لما الكتاب نفسه
  /// مايحددش عدد — ومابنخترعش عدد من عندنا.
  final bool tally;

  /// العناصر بالاسم اللي الملف بيحددها للبند. الفصل المشترك (صباح/مساء)
  /// ليه قايمتين مختلفتين، والقايمة دي هي الحقيقة — مش فلترة بالفصل.
  final List<String> itemIds;

  const AdhkarWirdItem({
    required this.id,
    required this.title,
    required this.chapters,
    this.variant,
    this.notify = false,
    this.kind = 'daily',
    this.anchor,
    this.offsetMinutes = 0,
    this.tally = false,
    this.itemIds = const [],
  });

  bool get perOccurrence => kind == 'per-occurrence';
  bool get perPrayer => kind == 'per-prayer';

  factory AdhkarWirdItem.fromJson(Map<String, dynamic> j) => AdhkarWirdItem(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        chapters: ((j['chapters'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        variant: (j['variant'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['variant'] as String,
        notify: j['notify'] == true,
        kind: (j['kind'] as String?) ?? 'daily',
        anchor: (j['anchor'] as String?)?.trim().isEmpty ?? true
            ? null
            : j['anchor'] as String,
        offsetMinutes: (j['offsetMinutes'] as num?)?.toInt() ?? 0,
        tally: j['tally'] == true,
        itemIds: ((j['itemIds'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}
