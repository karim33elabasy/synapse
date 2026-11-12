import 'package:powersync/powersync.dart' show CrudEntry;
import 'package:synapse/core/sync/data/upload_classifier.dart';

/// Sends a parked change again (implemented by the connector).
abstract class IssueReplayer {
  /// Null when the clinic accepted the change; otherwise the decision that says why not.
  Future<UploadDecision?> replay(List<CrudEntry> entries, {required int attempts});
}

/// The connector exists only once sync has started; the repository reaches it through this.
class IssueReplayerRef {
  IssueReplayer? current;
}
