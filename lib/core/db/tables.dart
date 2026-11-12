/// Table names. Never write a table name as a literal elsewhere.
abstract class Tables {
  // Synced, shared with the clinic.
  static const String contacts = 'contacts';
  static const String events = 'events';
  static const String auditLog = 'audit_log';
  // Synced, read-only on the PC (written on the server by functions).
  static const String organizations = 'organizations';
  static const String branches = 'branches';
  static const String roles = 'roles';
  static const String members = 'members';
  static const String devices = 'devices';
  // Never leave the PC.
  static const String localCounters = 'local_counters';
  static const String deviceSettings = 'device_settings';
  static const String memberSessions = 'member_sessions';
  static const String deviceRegistration = 'device_registration';
  static const String syncIssues = 'sync_issues';

  /// Tables the PC writes and uploads. Each write carries `_metadata` naming its author.
  static const Set<String> withMetadata = <String>{contacts, events, auditLog};
}
