/// Keys for sync status and "Needs attention" (`sync.*`). One key per reason code is added in
/// the story that shows them.
abstract class SyncStrings {
  static const String upToDate = 'sync.status.up_to_date';
  static const String offline = 'sync.status.offline';
  static const String waiting = 'sync.status.waiting';
  static const String needsAttention = 'sync.status.needs_attention';
}
