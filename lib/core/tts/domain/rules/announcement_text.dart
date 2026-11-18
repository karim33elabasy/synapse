/// A gender as the announcement needs it (الأستاذ / الأستاذة, اتفضل / اتفضلي, دكتور / دكتورة).
enum SpokenGender { male, female, unknown }

/// What one call says: the patient, the doctor, the room and the ticket.
class CallFacts {
  const CallFacts({
    required this.name,
    this.doctor = '',
    this.room = '',
    this.ticket = '',
    this.gender = SpokenGender.unknown,
    this.doctorGender = SpokenGender.unknown,
  });

  final String name;
  final String doctor;
  final String room;
  final String ticket;
  final SpokenGender gender;

  /// The doctor's gender (from the first name), for "دكتورة هالة".
  final SpokenGender doctorGender;

  CallFacts copyWith({SpokenGender? gender, SpokenGender? doctorGender}) => CallFacts(
    name: name,
    doctor: doctor,
    room: room,
    ticket: ticket,
    gender: gender ?? this.gender,
    doctorGender: doctorGender ?? this.doctorGender,
  );
}

/// The spoken call sentence from a template (pure).
///
/// Placeholders: `{title}` (الأستاذ / الأستاذة, "Mr" / "Ms"), `{patient}` (المريض / المريضة,
/// "Patient"), `{name}`, `{please}` (اتفضل / اتفضلي, "please go to"), `{dr}` (دكتور / دكتورة,
/// "doctor"), `{doctor}` (the name without "د." or "Dr"), `{room}` ("أوضة ٣", "room 3"; a room
/// that is not a number is said as written) and `{ticket}`. A clause (between commas) whose
/// placeholders are all empty is dropped with its words.
///
/// The default wording was chosen by measuring (docs/tts-research.md §11): the way an Egyptian
/// receptionist calls ("الأستاذ شريف فرج، اتفضل عند دكتور أحمد، أوضة تلاتة"): the name first,
/// then the doctor, then the room, three short phrases with a clear pause between them.
abstract class AnnouncementText {
  static const String defaultArabic = '{title} {name}. {please} عند {dr} {doctor}، {room}';
  static const String defaultEnglish = '{title} {name}. {please} doctor {doctor}, {room}';

  /// Before this change the default said "المريض ...، اتفضل لدكتور ...، غرفة رقم ٣" (kept for
  /// the before / after measurements).
  static const String previousArabic =
      '{patient} {name}، {please} لدكتور {doctor}، غرفة رقم {roomNo}';
  static const String previousEnglish =
      '{patient} {name}, {please} doctor {doctor}, room number {roomNo}';

  static const List<String> placeholders = <String>[
    'title',
    'patient',
    'name',
    'please',
    'dr',
    'doctor',
    'room',
    'ticket',
  ];

  /// Longest template staff may write.
  static const int maxTemplateLength = 200;

  static String arabic(CallFacts f, {String template = ''}) =>
      fill(template.trim().isEmpty ? defaultArabic : template, <String, String>{
        'patient': f.gender == SpokenGender.female ? 'المريضة' : 'المريض',
        'title': f.gender == SpokenGender.female ? 'الأستاذة' : 'الأستاذ',
        'name': f.name.trim(),
        'please': switch (f.gender) {
          SpokenGender.female => 'اتفضلي',
          _ => 'اتفضل',
        },
        'dr': f.doctorGender == SpokenGender.female ? 'دكتورة' : 'دكتور',
        'doctor': doctorName(f.doctor),
        'room': _room(f.room, 'أوضة رقم'),
        'roomNo': f.room.trim(),
        'ticket': f.ticket.trim(),
      });

  static String english(CallFacts f, {String template = ''}) =>
      fill(template.trim().isEmpty ? defaultEnglish : template, <String, String>{
        'patient': 'Patient',
        'title': switch (f.gender) {
          SpokenGender.female => 'Ms.',
          SpokenGender.male => 'Mr.',
          SpokenGender.unknown => '',
        },
        'name': f.name.trim(),
        'please': 'please go to',
        'dr': 'doctor',
        'doctor': doctorName(f.doctor),
        'room': _room(f.room, 'room number'),
        'roomNo': f.room.trim(),
        'ticket': f.ticket.trim(),
      });

  /// The whole spoken call: the Arabic sentence, then (when [english]) the English one after a
  /// full stop, so the change of language gets a clear pause.
  static String call(
    CallFacts f, {
    String arabicTemplate = '',
    String englishTemplate = '',
    bool english = false,
  }) => <String>[
    arabic(f, template: arabicTemplate),
    if (english) AnnouncementText.english(f, template: englishTemplate),
  ].join('. ');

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
  static const Set<String> _fixed = <String>{'patient', 'title', 'please', 'dr'};

  /// Fills [template]; a clause (up to a comma or a full stop) whose own fields (name, doctor,
  /// room, ticket) are all empty is left out ("اتفضل لدكتور" with no doctor is not said).
  static String fill(String template, Map<String, String> values) {
    final RegExp hole = RegExp(r'\{(\w+)\}');
    final List<String> clauses = template.split(RegExp('(?<=[،,.!?؟…])'));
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
        .replaceAllMapped(RegExp(r'\s+([،,.!?؟…])'), (Match m) => m[1]!)
        // Two separators left side by side by a dropped clause: the stronger one stays.
        .replaceAllMapped(RegExp(r'[،,]\s*([.!?؟…])'), (Match m) => m[1]!)
        .replaceAllMapped(RegExp(r'([.!?؟…])\s*[،,]'), (Match m) => m[1]!)
        .replaceAllMapped(RegExp(r'([،,])\s*[،,]'), (Match m) => m[1]!)
        .replaceAll(RegExp(r'^[\s،,.!?؟…]+|[\s،,]+$'), '')
        .trim();
  }
}

/// Sample calls with varied Egyptian names, doctors and rooms (the gallery's quick buttons and
/// docs/tts-samples).
abstract class AnnouncementSamples {
  static final List<(String, String)> all = withTemplates();

  /// The samples with these templates (the samples tool's before / after check uses the
  /// previous wording).
  static List<(String, String)> withTemplates({String arabic = '', String english = ''}) =>
      <(String, String)>[
        ..._calls.indexed.map(
          ((int, CallFacts) e) => (
            'ar_${(e.$1 + 1).toString().padLeft(2, '0')}',
            AnnouncementText.arabic(e.$2, template: arabic),
          ),
        ),
        ..._english.indexed.map(
          ((int, CallFacts) e) => (
            'en_${(e.$1 + 1).toString().padLeft(2, '0')}',
            AnnouncementText.english(e.$2, template: english),
          ),
        ),
      ];

  static const List<CallFacts> _calls = <CallFacts>[
    CallFacts(name: 'شريف فرج', doctor: 'أحمد', room: '3', ticket: '25', gender: SpokenGender.male),
    CallFacts(
      name: 'منة الله محمود',
      doctor: 'هالة',
      room: '2',
      ticket: '7',
      gender: SpokenGender.female,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'محمد عبد الرحمن',
      doctor: 'مصطفى',
      room: '5',
      ticket: '12',
      gender: SpokenGender.male,
    ),
    CallFacts(
      name: 'فاطمة الزهراء علي',
      doctor: 'كريم',
      room: '1',
      ticket: '31',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'أحمد حسن',
      doctor: 'نادية',
      room: '4',
      ticket: '8',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'مريم جرجس',
      doctor: 'مينا',
      room: '7',
      ticket: '14',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'عمرو خالد',
      doctor: 'سامح',
      room: '12',
      ticket: '3',
      gender: SpokenGender.male,
    ),
    CallFacts(
      name: 'هبة إبراهيم',
      doctor: 'طارق',
      room: '6',
      ticket: '19',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'يوسف رجب',
      doctor: 'إيمان',
      room: '2',
      ticket: '40',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'آية جمال',
      doctor: 'عبد الله',
      room: '9',
      ticket: '22',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'مصطفى عبد العزيز',
      doctor: 'رانيا',
      room: '10',
      ticket: '5',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'نورهان السيد',
      doctor: 'هشام',
      room: '8',
      ticket: '16',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'إسلام حجازي',
      doctor: 'منى',
      room: '11',
      ticket: '27',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'شيماء عبد الفتاح',
      doctor: 'وليد',
      room: '3',
      ticket: '9',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'زياد أسامة',
      doctor: 'ياسمين',
      room: '4',
      ticket: '33',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'كريم سعيد',
      doctor: 'جمال',
      room: '15',
      ticket: '11',
      gender: SpokenGender.male,
    ),
    CallFacts(
      name: 'سلمى طارق',
      doctor: 'محمود',
      room: '2',
      ticket: '18',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'عبد الله الشافعي',
      doctor: 'سارة',
      room: '6',
      ticket: '45',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'دينا مصطفى',
      doctor: 'خالد',
      room: '1',
      ticket: '6',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'محمود عبد الحميد',
      doctor: 'هبة',
      room: '5',
      ticket: '28',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'رحمة عادل',
      doctor: 'أيمن',
      room: '7',
      ticket: '13',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'حسام الدين كمال',
      doctor: 'نهى',
      room: '3',
      ticket: '21',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'نادين وائل',
      doctor: 'شريف',
      room: '9',
      ticket: '36',
      gender: SpokenGender.female,
    ),
    CallFacts(name: 'أبانوب مجدي', doctor: 'ماجد', room: '8', ticket: '17'),
  ];

  static const List<CallFacts> _english = <CallFacts>[
    CallFacts(
      name: 'Mona Ali',
      doctor: 'Hala',
      room: '2',
      ticket: '7',
      gender: SpokenGender.female,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'John Smith',
      doctor: 'Karim',
      room: '5',
      ticket: '12',
      gender: SpokenGender.male,
    ),
    CallFacts(
      name: 'Ahmed Hassan',
      doctor: 'Nadia',
      room: '4',
      ticket: '8',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'Sara Mahmoud',
      doctor: 'Mostafa',
      room: '3',
      ticket: '25',
      gender: SpokenGender.female,
    ),
    CallFacts(
      name: 'Youssef Ragab',
      doctor: 'Eman',
      room: '10',
      ticket: '19',
      gender: SpokenGender.male,
      doctorGender: SpokenGender.female,
    ),
    CallFacts(
      name: 'Mariam Girgis',
      doctor: 'Mina',
      room: '7',
      ticket: '14',
      gender: SpokenGender.female,
    ),
  ];
}
