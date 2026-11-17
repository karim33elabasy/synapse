import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/features/desk/data/local_desk_datasource.dart';
import 'package:synapse/features/room/data/room_repository_impl.dart';
import 'package:synapse/features/room/domain/room_view.dart';

import '../../../helpers/test_database.dart';

void main() {
  late TestDatabase t;
  late RoomRepositoryImpl repo;

  setUp(() async {
    t = await TestDatabase.open();
    repo = RoomRepositoryImpl(
      db: t.db,
      desk: LocalDeskDatasource(db: t.db, clock: t.clock),
      identity: const TemporaryIdentity(),
      clock: t.clock,
    );
  });
  tearDown(() => t.dispose());

  Future<int> rows() async =>
      (await t.db.getAll('SELECT id FROM room_signals WHERE doctor_id = ?', <Object?>['d'])).length;

  test('setReady writes one signal and a second tap changes nothing', () async {
    await repo.setReady('d', 'b');
    await repo.setReady('d', 'b');
    expect(await rows(), 1);
  });

  test('after the desk clears the signal, Ready raises it again on the same row', () async {
    await repo.setReady('d', 'b');
    final String id = (await t.db.getAll('SELECT id FROM room_signals')).first['id']! as String;
    await t.db.writeTransaction(
      (tx) => tx.update('room_signals', id, <String, Object?>{
        'cleared_at': t.clock.now().toUtc().toIso8601String(),
      }),
    );
    t.clock.current = t.clock.current.add(const Duration(minutes: 5));
    await repo.setReady('d', 'b');
    expect(await rows(), 1);
    final row = (await t.db.getAll('SELECT ready_at, cleared_at FROM room_signals')).first;
    expect((row['ready_at']! as String).compareTo(row['cleared_at']! as String), greaterThan(0));
  });

  test('watch emits an idle room for an empty day', () async {
    final RoomView v = await repo.watch('d', 'b', t.clock.now()).first;
    expect(v.ready, RoomReadyState.idle);
  });
}
