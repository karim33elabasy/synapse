import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';

/// Refuses local writes while the licence is read-only (slice 008, FR-020).
///
/// It holds the latest [LicenceView]; `LicenceCubit` feeds it. Before the first view arrives the
/// guard is open, because a clinic with no licence information works as Active.
/// Events, the upload path and local bookkeeping are not guarded: they are not user saves.
class LicenceWriteGuard {
  LicenceView _view = const LicenceView.open();

  LicenceView get view => _view;

  // ignore: use_setters_to_change_properties
  void update(LicenceView view) => _view = view;

  /// Throws [LicenceReadOnlyException] when a save is not allowed.
  void check(String table) {
    if (!_view.canWrite) {
      throw const LicenceReadOnlyException();
    }
  }
}
