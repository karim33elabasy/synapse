import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/features/patient_files/data/patient_files_datasource.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';

import '../../helpers/in_memory_secure_store.dart';
import '../../helpers/patients_harness.dart';

void main() {
  test(
    'a file is saved offline: its row, its place in the upload line, then it can be removed',
    () async {
      final PatientsHarness h = await PatientsHarness.open();
      addTearDown(h.dispose);
      final p = await h.add('Nour Adel', '01000000011');
      final UploadQueue uploads = UploadQueue(
        db: h.t.db,
        pool: MemberSessionPool(
          secureStore: InMemorySecureStore(),
          supabaseUrl: 'http://localhost',
          supabaseAnonKey: 'key',
        ),
        clock: h.t.clock,
        memberId: () => null,
        inMemory: true,
      );
      final PatientFilesDatasource ds = PatientFilesDatasource(
        db: h.t.db,
        identity: const TemporaryIdentity(),
        clock: h.t.clock,
        uploads: uploads,
      );

      final String id = await ds.add(
        contactId: p.id,
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        extension: 'jpg',
        mime: 'image/jpeg',
        kind: PatientFileKind.xray,
        title: '  Panoramic ',
        teeth: '16,26',
      );

      final List<PatientFile> files = await ds.watch(p.id).first;
      expect(files, hasLength(1));
      expect(files.single.id, id);
      expect(files.single.title, 'Panoramic');
      expect(files.single.teeth, '16,26');
      expect(files.single.waiting, isTrue, reason: 'still on this PC');
      expect(
        files.single.storageKey,
        '${const TemporaryIdentity().orgId}/patients/${p.id}/$id.jpg',
      );
      expect(await ds.watchCount(p.id).first, 1);
      expect(await ds.localBytes(id), <int>[1, 2, 3], reason: 'readable without a connection');
      final rows = await h.t.db.getAll('SELECT entity, entity_id FROM ${Tables.uploadQueue}');
      expect(rows.single['entity_id'], id);

      await ds.remove(id);
      expect(await ds.watch(p.id).first, isEmpty);
      expect(await ds.watchCount(p.id).first, 0);
    },
  );
}
