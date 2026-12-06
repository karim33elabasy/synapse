import 'dart:math';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sandbox_guard.dart';

abstract class MainSampleDataDatasource {
  Future<int> load({required int count});
  Future<int> clear();
}

/// Generates patients with mixed Arabic and Latin names. Sample rows carry the code prefix
/// `SMP-` and source `import`, so clearing them cannot touch a real patient.
class LocalSampleDataDatasource implements MainSampleDataDatasource {
  const LocalSampleDataDatasource({required this.db});

  final AppDatabase db;

  static const String codePrefix = 'SMP-';
  static const int _batch = 500;

  static const List<String> _arabicFirst = <String>[
    'أحمد',
    'محمد',
    'محمود',
    'مصطفى',
    'عمر',
    'علي',
    'يوسف',
    'كريم',
    'هاني',
    'طارق',
    'فاطمة',
    'منى',
    'سارة',
    'نور',
    'هدى',
    'ياسمين',
    'آية',
    'مريم',
    'سلمى',
    'إيمان',
  ];
  static const List<String> _arabicLast = <String>[
    'حسن',
    'إبراهيم',
    'السيد',
    'عبد الله',
    'الشريف',
    'فؤاد',
    'سعيد',
    'منصور',
    'زكي',
    'عثمان',
  ];
  static const List<String> _latinFirst = <String>[
    'Ahmed',
    'Mohamed',
    'Omar',
    'Ali',
    'Youssef',
    'Karim',
    'Sara',
    'Mona',
    'Nour',
    'Hana',
  ];
  static const List<String> _latinLast = <String>[
    'Hassan',
    'Ibrahim',
    'Samir',
    'Fouad',
    'Said',
    'Mansour',
    'Zaki',
    'Othman',
    'Nasser',
    'Adel',
  ];

  @override
  Future<int> load({required int count}) async {
    await SandboxGuard.check(db);
    final Random random = Random(42);
    String pick(List<String> l) => l[random.nextInt(l.length)];
    int made = 0;
    while (made < count) {
      final int n = min(_batch, count - made);
      await db.writeTransaction((DbTransaction tx) async {
        for (int i = 0; i < n; i++) {
          final int serial = made + i + 1;
          final bool arabic = random.nextBool();
          final String name = arabic
              ? '${pick(_arabicFirst)} ${pick(_arabicLast)}'
              : '${pick(_latinFirst)} ${pick(_latinLast)}';
          final String phone = '+2010${(10000000 + random.nextInt(89999999)).toString()}';
          final String code = '$codePrefix${serial.toString().padLeft(6, '0')}';
          await tx.insert(Tables.contacts, <String, Object?>{
            ContactsCols.code: code,
            ContactsCols.fullName: name,
            ContactsCols.phoneE164: phone,
            ContactsCols.birthDateIsEstimate: 0,
            ContactsCols.source: 'import',
            ContactsCols.lifecycle: 'active',
            ContactsCols.searchText: SearchNormalizer.buildSearchText(
              fullName: name,
              code: code,
              phones: <String?>[phone],
            ),
          });
        }
      });
      made += n;
    }
    return made;
  }

  @override
  Future<int> clear() async {
    await SandboxGuard.check(db);
    return db.writeTransaction((DbTransaction tx) {
      return tx.deleteDevOnly(
        Tables.contacts,
        '${ContactsCols.code} LIKE ? AND ${ContactsCols.source} = ?',
        <Object?>['$codePrefix%', 'import'],
      );
    });
  }
}
