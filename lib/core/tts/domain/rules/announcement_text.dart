/// The patient's gender as the announcement needs it (المريض / المريضة, اتفضل / اتفضلي).
enum SpokenGender { male, female, unknown }

/// What one call says: the patient, the doctor, the room and the ticket.
class CallFacts {
  const CallFacts({
    required this.name,
    this.doctor = '',
    this.room = '',
    this.ticket = '',
    this.gender = SpokenGender.unknown,
  });

  final String name;
  final String doctor;
  final String room;
  final String ticket;
  final SpokenGender gender;
}

/// The spoken call sentence from a template (pure).
///
/// Placeholders: `{patient}` (المريض / المريضة, "Patient"), `{name}`, `{please}` (اتفضل /
/// اتفضلي, "please go to"), `{doctor}` (the name without "د." or "Dr"), `{room}` ("غرفة رقم ٣",
/// "room number 3"; a room that is not a number is said as written) and `{ticket}`. A clause
/// (between commas) whose placeholders are all empty is dropped with its words.
abstract class AnnouncementText {
  static const String defaultArabic = '{patient} {name}، {please} لدكتور {doctor}، {room}';
  static const String defaultEnglish = '{patient} {name}, {please} doctor {doctor}, {room}';

  static const List<String> placeholders = <String>[
    'patient',
    'name',
    'please',
    'doctor',
    'room',
    'ticket',
  ];

  /// Longest template staff may write.
  static const int maxTemplateLength = 200;

  static String arabic(CallFacts f, {String template = ''}) =>
      fill(template.trim().isEmpty ? defaultArabic : template, <String, String>{
        'patient': f.gender == SpokenGender.female ? 'المريضة' : 'المريض',
        'name': f.name.trim(),
        'please': switch (f.gender) {
          SpokenGender.female => 'اتفضلي',
          _ => 'اتفضل',
        },
        'doctor': doctorName(f.doctor),
        'room': _room(f.room, 'غرفة رقم'),
        'ticket': f.ticket.trim(),
      });

  static String english(CallFacts f, {String template = ''}) =>
      fill(template.trim().isEmpty ? defaultEnglish : template, <String, String>{
        'patient': 'Patient',
        'name': f.name.trim(),
        'please': 'please go to',
        'doctor': doctorName(f.doctor),
        'room': _room(f.room, 'room number'),
        'ticket': f.ticket.trim(),
      });

  /// The doctor's name without a title the template already says ("د. هالة" → "هالة").
  static String doctorName(String raw) {
    return raw
        .trim()
        .replaceFirst(
          RegExp(r'^(?:د\s*[./]|دكتورة?\s|الدكتورة?\s|Dr\.?\s|Doctor\s)\s*', caseSensitive: false),
          '',
        )
        .trim();
  }

  static String _room(String raw, String numbered) {
    final String r = raw.trim();
    if (r.isEmpty) {
      return '';
    }
    return RegExp(r'^[0-9٠-٩]+$').hasMatch(r) ? '$numbered $r' : r;
  }

  /// Fields always filled from the gender; they do not keep a clause on their own.
  static const Set<String> _fixed = <String>{'patient', 'please'};

  /// Fills [template]; a clause whose own fields (name, doctor, room, ticket) are all empty is
  /// left out ("اتفضل لدكتور" with no doctor is not said).
  static String fill(String template, Map<String, String> values) {
    final RegExp hole = RegExp(r'\{(\w+)\}');
    final List<String> clauses = template.split(RegExp('(?<=[،,])'));
    final StringBuffer b = StringBuffer();
    for (final String clause in clauses) {
      final List<String> own = hole
          .allMatches(clause)
          .map((RegExpMatch m) => m[1]!)
          .where((String k) => !_fixed.contains(k))
          .toList();
      if (own.isNotEmpty && own.every((String k) => (values[k] ?? '').trim().isEmpty)) {
        continue;
      }
      b.write(clause.replaceAllMapped(hole, (Match m) => (values[m[1]] ?? '').trim()));
    }
    return b
        .toString()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAllMapped(RegExp(r'\s+([،,])'), (Match m) => m[1]!)
        .replaceAllMapped(RegExp(r'([،,])\s*([،,])'), (Match m) => m[1]!)
        .replaceAll(RegExp(r'^[\s،,]+|[\s،,]+$'), '')
        .trim();
  }
}

/// Sample calls with varied Egyptian names, doctors and rooms (the gallery's quick buttons and
/// docs/tts-samples).
abstract class AnnouncementSamples {
  static final List<(String, String)> all = <(String, String)>[
    ..._calls.indexed.map(
      ((int, CallFacts) e) =>
          ('ar_${(e.$1 + 1).toString().padLeft(2, '0')}', AnnouncementText.arabic(e.$2)),
    ),
    ..._english.indexed.map(
      ((int, CallFacts) e) =>
          ('en_${(e.$1 + 1).toString().padLeft(2, '0')}', AnnouncementText.english(e.$2)),
    ),
  ];

  static const List<CallFacts> _calls = <CallFacts>[
    CallFacts(name: 'شريف فرج', doctor: 'أحمد', room: '3', gender: SpokenGender.male),
    CallFacts(name: 'منة الله محمود', doctor: 'د. هالة', room: '٢', gender: SpokenGender.female),
    CallFacts(name: 'محمد عبد الرحمن', doctor: 'مصطفى', room: '5', gender: SpokenGender.male),
    CallFacts(name: 'فاطمة الزهراء علي', doctor: 'كريم', room: '1', gender: SpokenGender.female),
    CallFacts(name: 'أحمد حسن', doctor: 'نادية', room: '4', gender: SpokenGender.male),
    CallFacts(name: 'مريم جرجس', doctor: 'مينا', room: '7', gender: SpokenGender.female),
    CallFacts(name: 'عمرو خالد', doctor: 'سامح', room: '12', gender: SpokenGender.male),
    CallFacts(name: 'هبة إبراهيم', doctor: 'طارق', room: '6', gender: SpokenGender.female),
    CallFacts(name: 'يوسف رجب', doctor: 'إيمان', room: '2', gender: SpokenGender.male),
    CallFacts(name: 'آية جمال', doctor: 'عبد الله', room: '9', gender: SpokenGender.female),
    CallFacts(name: 'مصطفى عبد العزيز', doctor: 'رانيا', room: '10', gender: SpokenGender.male),
    CallFacts(name: 'نورهان السيد', doctor: 'هشام', room: '8', gender: SpokenGender.female),
    CallFacts(name: 'إسلام حجازي', doctor: 'منى', room: '11', gender: SpokenGender.male),
    CallFacts(name: 'شيماء عبد الفتاح', doctor: 'وليد', room: '3', gender: SpokenGender.female),
    CallFacts(
      name: 'زياد أسامة',
      doctor: 'ياسمين',
      room: 'عيادة الأطفال',
      gender: SpokenGender.male,
    ),
    CallFacts(name: 'كريم سعيد', doctor: 'جمال', room: '15'),
  ];

  static const List<CallFacts> _english = <CallFacts>[
    CallFacts(name: 'شريف فرج', doctor: 'أحمد', room: '3', gender: SpokenGender.male),
    CallFacts(name: 'Mona Ali', doctor: 'Hala', room: '2', gender: SpokenGender.female),
    CallFacts(name: 'John Smith', doctor: 'Karim', room: '5', gender: SpokenGender.male),
  ];
}
