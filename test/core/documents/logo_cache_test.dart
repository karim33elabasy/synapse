import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';

import '../../helpers/test_database.dart';

void main() {
  test(
    'a new logo version downloads again; a file that is not an image is never printed',
    () async {
      final TestDatabase t = await TestDatabase.open();
      addTearDown(t.dispose);
      final Directory dir = await Directory.systemTemp.createTemp('logo_');
      addTearDown(() => dir.delete(recursive: true));
      Future<void> brand(int version) => t.db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal(
          'INSERT OR REPLACE INTO organizations (id, name, currency, brand) VALUES (?, ?, ?, ?)',
          <Object?>['org', 'Clinic', 'EGP', '{"logo_path":"org/logo.png","logo_version":$version}'],
        ),
      );
      final Uint8List png1 = Uint8List.fromList(<int>[
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        1,
      ]);
      final Uint8List png2 = Uint8List.fromList(<int>[
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        2,
      ]);
      Uint8List served = png1;
      int downloads = 0;
      final LogoCache cache = LogoCache(
        db: t.db,
        settings: LocalDeviceSettingsDatasource(db: t.db),
        download: (String _) async {
          downloads++;
          return served;
        },
        retryAfter: Duration.zero,
        directory: () async => dir,
      );

      await brand(1);
      expect(await cache.bytes(), png1);
      expect(await cache.bytes(), png1);
      expect(downloads, 1, reason: 'the second print reads the cached copy');

      served = png2;
      await brand(2);
      expect(await cache.bytes(), png2, reason: 'the owner uploaded a new logo at the same path');

      served = Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      await brand(3);
      expect(
        await cache.bytes(),
        png2,
        reason: 'a broken file is refused and the last good logo prints',
      );
    },
  );
}
