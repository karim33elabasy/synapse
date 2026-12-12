import 'package:equatable/equatable.dart';

/// The clinic's AI agent settings (one `ai_agent_settings` row, specs/028 US3). Read as a map so a
/// column added on the server never breaks the screen; saved as a patch of the keys that changed.
class AgentSettings extends Equatable {
  const AgentSettings(this.raw);

  /// The defaults of the table, shown before the clinic saved anything.
  static const AgentSettings empty = AgentSettings(<String, dynamic>{});

  final Map<String, dynamic> raw;

  T _v<T>(String k, T fallback) {
    final Object? v = raw[k];
    return v is T ? v : fallback;
  }

  bool get enabled => _v<bool>('enabled', false);
  String get agentName => _v<String>('agent_name', '');
  String? get timezone => raw['timezone'] as String?;

  /// `always` (24/7), `schedule` (inside [schedule]) or `outside_hours` (outside it).
  String get replyMode => _v<String>('reply_mode', 'always');

  /// Weekday (0 = Sunday) -> list of [from, to] in "HH:MM".
  Map<String, List<List<String>>> get schedule {
    final Object? s = raw['reply_schedule'];
    if (s is! Map) {
      return <String, List<List<String>>>{};
    }
    return s.map(
      (Object? k, Object? v) => MapEntry<String, List<List<String>>>(
        '$k',
        v is List
            ? v
                  .whereType<List<dynamic>>()
                  .map((List<dynamic> r) => r.map((Object? x) => '$x').toList())
                  .toList()
            : <List<String>>[],
      ),
    );
  }

  bool get followupEnabled => _v<bool>('followup_enabled', false);
  int get followupDelayMin => _v<int>('followup_delay_min', 180);
  int get followupMax => _v<int>('followup_max', 1);

  /// An approved WhatsApp template sent once when the 24 h window has closed on a silent customer.
  String? get followupTemplateId => raw['followup_template_id'] as String?;
  int get pauseMinutes => _v<int>('pause_minutes', 60);
  bool get autoPause => _v<bool>('auto_pause', true);
  bool get chWhatsapp => _v<bool>('ch_whatsapp', true);
  bool get chMessenger => _v<bool>('ch_messenger', true);
  bool get chInstagram => _v<bool>('ch_instagram', true);
  bool get commentsReply => _v<bool>('comments_reply', false);
  bool get commentsDm => _v<bool>('comments_dm', false);
  bool get commentsHide => _v<bool>('comments_hide', true);
  List<String> get hideCategories =>
      (raw['hide_categories'] as List<dynamic>?)?.map((Object? x) => '$x').toList() ??
      const <String>['spam', 'abuse'];

  /// `off`, `needs_confirmation` (a request reception confirms) or `auto_confirm`.
  String get bookingMode => _v<String>('booking_mode', 'needs_confirmation');
  bool get sharePrices => _v<bool>('share_prices', false);
  bool get shareDoctors => _v<bool>('share_doctors', true);
  bool get shareSchedules => _v<bool>('share_schedules', true);
  String get tone => _v<String>('tone', 'friendly');
  String get dialect => _v<String>('dialect', 'auto');
  List<String> get handoverKeywords =>
      (raw['handover_keywords'] as List<dynamic>?)?.map((Object? x) => '$x').toList() ??
      const <String>[];
  String? get emergencyPhone => raw['emergency_phone'] as String?;
  String? get instructions => raw['instructions'] as String?;
  String? get greeting => raw['greeting'] as String?;

  AgentSettings merge(Map<String, Object?> patch) =>
      AgentSettings(<String, dynamic>{...raw, ...patch});

  @override
  List<Object?> get props => <Object?>[raw];
}

/// Plain values for the settings rows (pure, tested).
abstract class AgentLabels {
  /// 60 -> "1h", 90 -> "1h 30m", 45 -> "45m" (the unit letters come from translations).
  static ({int hours, int minutes}) duration(int totalMinutes) =>
      (hours: totalMinutes ~/ 60, minutes: totalMinutes % 60);

  /// "Africa/Cairo" -> "GMT+2" style offset for a fixed list of the zones we sell in; others show the name.
  static String zone(String? tz) {
    const Map<String, String> offsets = <String, String>{
      'Africa/Cairo': 'GMT+2',
      'Asia/Riyadh': 'GMT+3',
      'Asia/Dubai': 'GMT+4',
      'Asia/Kuwait': 'GMT+3',
      'Asia/Qatar': 'GMT+3',
      'Asia/Bahrain': 'GMT+3',
      'Asia/Muscat': 'GMT+4',
    };
    if (tz == null || tz.isEmpty) {
      return 'GMT+2';
    }
    return offsets[tz] ?? tz;
  }

  /// The zones offered in the picker.
  static const List<String> zones = <String>[
    'Africa/Cairo',
    'Asia/Riyadh',
    'Asia/Dubai',
    'Asia/Kuwait',
    'Asia/Qatar',
    'Asia/Bahrain',
    'Asia/Muscat',
  ];

  /// Turns "09:00-17:00" (one range for every day) into the stored schedule, or null when invalid.
  static Map<String, List<List<String>>>? parseDailyRange(String text) {
    final RegExpMatch? m = RegExp(
      r'^\s*(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})\s*$',
    ).firstMatch(text);
    if (m == null) {
      return null;
    }
    final int h1 = int.parse(m.group(1)!), m1 = int.parse(m.group(2)!);
    final int h2 = int.parse(m.group(3)!), m2 = int.parse(m.group(4)!);
    if (h1 > 23 || h2 > 23 || m1 > 59 || m2 > 59 || (h1 == h2 && m1 == m2)) {
      return null;
    }
    String two(int v) => v.toString().padLeft(2, '0');
    final List<String> range = <String>['${two(h1)}:${two(m1)}', '${two(h2)}:${two(m2)}'];
    return <String, List<List<String>>>{
      for (int d = 0; d < 7; d++) '$d': <List<String>>[range],
    };
  }

  /// The one range shown for a schedule ("09:00-17:00"), or null when days differ or it is empty.
  static String? dailyRange(Map<String, List<List<String>>> s) {
    final Set<String> all = <String>{
      for (final List<List<String>> v in s.values)
        for (final List<String> r in v)
          if (r.length == 2) '${r[0]}-${r[1]}',
    };
    return all.length == 1 ? all.first : null;
  }

  /// Fills the variables of a saved reply: {{name}}, {{clinic}}, {{branch_phone}},
  /// {{next_appointment}}. An unknown or empty variable stays as written so the member sees it.
  static String fillVariables(String body, Map<String, String?> values) =>
      body.replaceAllMapped(RegExp(r'\{\{\s*([a-z_]+)\s*\}\}'), (Match m) {
        final String? v = values[m.group(1)];
        return v == null || v.trim().isEmpty ? m.group(0)! : v;
      });

  /// Share of a quota used, 0..1 (null limit = no quota).
  static double? used(int used, int? limit) =>
      limit == null || limit <= 0 ? null : (used / limit).clamp(0, 1).toDouble();
}
