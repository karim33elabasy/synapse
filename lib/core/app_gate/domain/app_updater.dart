import 'package:equatable/equatable.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';

enum UpdateStep {
  idle,
  downloading,
  verifying,

  /// The installer was started; the app closes next.
  starting,

  /// The download page or file was opened in the browser (platforms without an in-app install).
  opened,

  /// The download's SHA-256 did not match the release's SHA256SUMS.txt: it was deleted, nothing was run.
  mismatch,
  failed,
}

class UpdateProgress extends Equatable {
  const UpdateProgress(this.step, [this.percent = 0]);

  static const UpdateProgress idle = UpdateProgress(UpdateStep.idle);

  final UpdateStep step;

  /// 0–100 while downloading.
  final int percent;

  bool get busy =>
      step == UpdateStep.downloading || step == UpdateStep.verifying || step == UpdateStep.starting;

  @override
  List<Object?> get props => <Object?>[step, percent];
}

/// Gets the latest build onto this PC. Never touches the local database or the upload queue: the new build opens the
/// same files and sends what is waiting.
abstract interface class AppUpdater {
  /// Whether this install can download and start the installer itself (Windows, installed with the SYNAPSE
  /// installer). Elsewhere [update] opens the download in the browser.
  bool get canInstall;

  Stream<UpdateProgress> update(AppLease lease);

  /// Opens the release page (the "Download from the website" button).
  Future<void> openWebsite(AppLease? lease);
}
