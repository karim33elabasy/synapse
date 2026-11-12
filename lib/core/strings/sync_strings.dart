/// Keys for sync status and "Needs attention" (`sync.*`). One key per reason code is added in
/// the story that shows them.
abstract class SyncStrings {
  static const String upToDate = 'sync.status.up_to_date';
  static const String offline = 'sync.status.offline';
  static const String waiting = 'sync.status.waiting';
  static const String needsAttention = 'sync.status.needs_attention';
  static const String updating = 'sync.status.updating';
  static const String panelTitle = 'sync.panel.title';
  static const String panelUpToDate = 'sync.panel.up_to_date';
  static const String panelOffline = 'sync.panel.offline';
  static const String panelWaiting = 'sync.panel.waiting';
  static const String panelAttention = 'sync.panel.attention';
  static const String lastContact = 'sync.panel.last_contact';
  static const String neverContacted = 'sync.panel.never_contacted';
  static const String openAttention = 'sync.panel.open_attention';
  static const String close = 'sync.panel.close';
}
