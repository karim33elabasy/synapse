import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/pin_state.dart';

// Review D item 9: the PIN hash never syncs; a PC reads "reset" and "changed elsewhere" from pin_set_at.
void main() {
  PinState resolve({String? hash = 'h', String? local, String? server, bool synced = true}) =>
      PinState.resolve(localHash: hash, localSetAt: local, serverSetAt: server, synced: synced);

  test('before the first sync the copy on this PC is used', () {
    final PinState p = resolve(local: '2026-11-01T10:00:00Z', synced: false);
    expect(p.hash, 'h');
    expect(p.stale, isFalse);
  });

  test('the same instant in PowerSync and PostgREST spelling is current', () {
    final PinState p = resolve(
      local: '2026-11-01T12:00:00+02:00',
      server: '2026-11-01 10:00:00.000Z',
    );
    expect(p.hash, 'h');
    expect(p.stale, isFalse);
  });

  test('a newer time on the server marks the copy stale but keeps it usable', () {
    final PinState p = resolve(local: '2026-11-01T10:00:00Z', server: '2026-11-02 10:00:00Z');
    expect(p.hash, 'h');
    expect(p.stale, isTrue);
  });

  test('a copy saved before pin_set_at existed is refreshed once', () {
    expect(resolve(server: '2026-11-02 10:00:00Z').stale, isTrue);
  });

  test('a reset on the server (no time) drops a copy whose time this PC knew', () {
    expect(resolve(local: '2026-11-01T10:00:00Z').hash, isNull);
  });

  test('an old copy without a time is kept while the server has none (rollout)', () {
    expect(resolve().hash, 'h');
  });

  test('an empty hash is no PIN', () {
    expect(resolve(hash: '', synced: false).hash, isNull);
  });
}
