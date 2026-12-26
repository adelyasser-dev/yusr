import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/recitation/alafasy_recitation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ١:١ = ٤ كلمات بدون إعادة.
  final plain = <int>[80, 560, 1340, 2480];
  // ٢:١٤ = إعادة للكلمات ٧–١١ (أزواج بترتيب النطق).
  final repeated = <List<int>>[
    <int>[1, 60], <int>[2, 760], <int>[3, 1180], <int>[4, 2120],
    <int>[5, 3060], <int>[6, 4940], <int>[7, 6520], <int>[8, 7260],
    <int>[9, 7840], <int>[10, 8360], <int>[11, 9860],
    <int>[7, 11120], <int>[8, 11860], <int>[9, 12440],
    <int>[10, 12980], <int>[11, 14580], <int>[12, 16640],
    <int>[13, 18000], <int>[14, 18800], <int>[15, 20420], <int>[16, 21020],
  ];

  setUp(() {
    AlafasyRecitation.instance.debugSetTimings(<List<List<List<int>>>>[
      <List<List<int>>>[
        // السورة ١: الآية ١ عادية، الآية ٢ فيها ٤ كلمات
        <List<int>>[
          for (var i = 0; i < plain.length; i++) <int>[i + 1, plain[i]],
        ],
        <List<int>>[<int>[1, 140], <int>[2, 960], <int>[3, 1860], <int>[4, 2440]],
      ],
      <List<List<int>>>[
        <List<int>>[], // ٢:١ مش مستخدمة
        repeated,
      ],
    ]);
  });

  test('توقيت آية عادية: كل كلمة في وقتها', () {
    final r = AlafasyRecitation.instance;
    expect(r.wordAt(1, 1, 0), 0);
    expect(r.wordAt(1, 1, 100), 0);
    expect(r.wordAt(1, 1, 600), 1);
    expect(r.wordAt(1, 1, 1400), 2);
    expect(r.wordAt(1, 1, 2500), 3);
    expect(r.wordAt(1, 1, 5900), 3);
  });

  test('الإعادة: الكلمة المكررة بترجع لنفس الفهرس الصح', () {
    final r = AlafasyRecitation.instance;
    expect(r.wordAt(2, 2, 6600), 6); // الكلمة ٧
    expect(r.wordAt(2, 2, 9900), 10); // الكلمة ١١
    expect(r.wordAt(2, 2, 11150), 6); // الإعادة: رجع للكلمة ٧
    expect(r.wordAt(2, 2, 14700), 10); // تاني للكلمة ١١
    expect(r.wordAt(2, 2, 21050), 15); // الكلمة ١٦
  });

  test('قبل أول وقت = أول كلمة، وآية مش موجودة = مفيش', () {
    final r = AlafasyRecitation.instance;
    expect(r.wordAt(1, 1, 0), 0);
    expect(r.wordAt(9, 9, 500), -1);
    expect(r.wordAt(2, 1, 500), -1);
  });

  test('اسم الملف والرابط زي مصدر التوقيتات بالظبط', () {
    expect(AlafasyRecitation.fileName(1, 1), '001001');
    expect(AlafasyRecitation.fileName(114, 6), '114006');
    expect(AlafasyRecitation.audioUrl(2, 255),
        'https://everyayah.com/data/Alafasy_128kbps/002255.mp3');
  });
}
