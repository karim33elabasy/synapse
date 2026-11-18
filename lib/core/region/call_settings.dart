/// How much of the patient's name the call bar shows.
enum CallNameStyle {
  first('first'),
  two('two'),
  full('full');

  const CallNameStyle(this.value);
  final String value;

  static CallNameStyle of(Object? v) =>
      CallNameStyle.values.firstWhere((CallNameStyle s) => s.value == v, orElse: () => two);
}

/// Calling patients: the sentence the receptionist reads aloud when a patient is sent in
/// (`organizations.settings.calling`, written by `set_clinic_rules`).
class CallSettings {
  const CallSettings({
    this.templates = const <String, String>{},
    this.nameStyle = CallNameStyle.two,
    this.hideAfterSec = defaultHideAfterSec,
  });

  factory CallSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) {
      return const CallSettings();
    }
    final Object? t = m['templates'];
    final Object? h = m['hide_after_sec'];
    return CallSettings(
      templates: t is Map
          ? <String, String>{
              for (final MapEntry<dynamic, dynamic> e in t.entries)
                if (e.value is String && (e.value as String).trim().isNotEmpty)
                  '${e.key}': (e.value as String).trim(),
            }
          : const <String, String>{},
      nameStyle: CallNameStyle.of(m['name']),
      hideAfterSec: h is num && (h == 0 || (h >= minHideSec && h <= maxHideSec))
          ? h.toInt()
          : defaultHideAfterSec,
    );
  }

  static const int defaultHideAfterSec = 20;
  static const int minHideSec = 5;
  static const int maxHideSec = 120;

  /// Longest sentence the owner may write (the server checks the same).
  static const int maxTemplateLength = 200;

  /// The owner's own sentence per language (`ar`, `en`); a missing one uses the app's wording.
  final Map<String, String> templates;
  final CallNameStyle nameStyle;

  /// Seconds before a call hides by itself; 0 keeps it until it is closed.
  final int hideAfterSec;

  /// The owner's sentence for [lang], or null for the default wording.
  String? templateFor(String lang) => templates[lang];

  Map<String, dynamic> toMap() => <String, dynamic>{
    'templates': <String, String>{'ar': templates['ar'] ?? '', 'en': templates['en'] ?? ''},
    'name': nameStyle.value,
    'hide_after_sec': hideAfterSec,
  };

  CallSettings copyWith({
    Map<String, String>? templates,
    CallNameStyle? nameStyle,
    int? hideAfterSec,
  }) => CallSettings(
    templates: templates ?? this.templates,
    nameStyle: nameStyle ?? this.nameStyle,
    hideAfterSec: hideAfterSec ?? this.hideAfterSec,
  );

  @override
  bool operator ==(Object other) =>
      other is CallSettings &&
      other.nameStyle == nameStyle &&
      other.hideAfterSec == hideAfterSec &&
      other.templates['ar'] == templates['ar'] &&
      other.templates['en'] == templates['en'];

  @override
  int get hashCode => Object.hash(nameStyle, hideAfterSec, templates['ar'], templates['en']);
}
