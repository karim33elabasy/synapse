import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';

/// Where one patient's call stands (specs/011 US3).
enum CallGroupState {
  /// Nobody phoned yet.
  toCall,

  /// One or two "no answer": phone again.
  noAnswer,

  /// Three "no answer" (or marked so): the row stays until someone marks it.
  couldNotReach,
  told,
  wrongNumber,

  /// The absence ended or the choice was changed.
  notNeeded,
}

/// The words of the calls in one language: the translations, the clock and money as the screen
/// writes them. The rules choose the keys and their arguments; the screen (or a test) translates.
class CallWords {
  const CallWords({required this.lang, required this.tr, required this.clock, required this.money});

  /// `ar` or `en` (dates).
  final String lang;

  /// A translation key with its `{}` arguments, in order.
  final String Function(String key, List<String> args) tr;
  final String Function(int minutes) clock;

  /// An amount in piastres with its currency ("350 EGP").
  final String Function(int minor) money;
}

/// One patient to phone: every call item of theirs in one absence (one per booking), so reception
/// makes one call and marks it once.
class CallGroup extends Equatable {
  const CallGroup({required this.key, required this.items});

  final String key;

  /// The patient's bookings, earliest first. Never empty.
  final List<CallItem> items;

  CallItem get first => items.first;
  String? get absenceId => first.absenceId;
  String get contactId => first.appointment.contactId;
  String get branchId => first.branchId;
  String get patientName => first.appointment.patientName ?? '';
  String? get doctorId => first.doctorId;
  String get doctorName => first.doctorName ?? first.appointment.doctorName ?? '';

  /// The phones to try, the main one first.
  List<String> get phones => <String>{
    for (final String? p in <String?>[first.appointment.patientPhone, first.patientPhone2])
      if (p != null && p.trim().isNotEmpty) p.trim(),
  }.toList();

  /// Items still waiting for the call: not closed, nobody told the patient, no final outcome.
  List<CallItem> get openItems => items.where(_isOpen).toList();

  static bool _isOpen(CallItem c) => !c.closed && !c.told && !(c.outcome?.isFinal ?? false);

  /// "No answer" so far: each marking writes one attempt per item, so the most of any open item.
  int get noAnswers {
    int n = 0;
    for (final CallItem c in openItems.isEmpty ? items : openItems) {
      if (c.noAnswers > n) {
        n = c.noAnswers;
      }
    }
    return n;
  }

  /// Told beats no answer. A booking decided after the call opens the group again.
  CallGroupState get state {
    if (openItems.isNotEmpty) {
      final int n = noAnswers;
      return n >= CallItem.maxNoAnswer
          ? CallGroupState.couldNotReach
          : (n > 0 ? CallGroupState.noAnswer : CallGroupState.toCall);
    }
    if (items.any((CallItem c) => c.told)) {
      return CallGroupState.told;
    }
    if (items.any((CallItem c) => c.outcome == CallItemOutcome.wrongNumber)) {
      return CallGroupState.wrongNumber;
    }
    if (items.any((CallItem c) => c.outcome == CallItemOutcome.couldNotReach)) {
      return CallGroupState.couldNotReach;
    }
    return CallGroupState.notNeeded;
  }

  /// Still to phone (the "Call N patients" summary).
  bool get needsCall => state == CallGroupState.toCall || state == CallGroupState.noAnswer;

  /// Reception can still mark the call.
  bool get canMark => openItems.isNotEmpty;

  /// The first booking whose price changes.
  CallItem? get priced {
    for (final CallItem c in items) {
      if (c.priceChanges) {
        return c;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[key, items];
}

/// One call per patient (specs/011 R9, contracts/domain-contract.md "CallGrouping").
abstract final class CallGrouping {
  /// Groups [items] by `group_key` (an item without one is a group of its own). The groups still to
  /// phone come first, then by the earliest booking.
  static List<CallGroup> group(Iterable<CallItem> items) {
    final Map<String, List<CallItem>> by = <String, List<CallItem>>{};
    for (final CallItem c in items) {
      by.putIfAbsent(c.group, () => <CallItem>[]).add(c);
    }
    final List<CallGroup> out = <CallGroup>[
      for (final MapEntry<String, List<CallItem>> e in by.entries)
        CallGroup(key: e.key, items: e.value..sort(_byWhen)),
    ];
    out.sort((CallGroup a, CallGroup b) {
      final int open = (a.canMark ? 0 : 1).compareTo(b.canMark ? 0 : 1);
      if (open != 0) {
        return open;
      }
      final int when = _byWhen(a.first, b.first);
      return when != 0 ? when : a.patientName.compareTo(b.patientName);
    });
    return out;
  }

  static int _byWhen(CallItem a, CallItem b) {
    final int d = _wasDate(a).compareTo(_wasDate(b));
    return d != 0 ? d : (_wasMin(a) ?? 0).compareTo(_wasMin(b) ?? 0);
  }

  static String _wasDate(CallItem c) => c.wasDate ?? c.appointment.date;

  static int? _wasMin(CallItem c) => c.wasStartsMin ?? c.appointment.startsMin;

  /// The booking as it was: "Tue 25 Nov · 5:00 pm" (or the number).
  static String was(CallItem c, CallWords w) {
    final DateTime? day = DateTime.tryParse(_wasDate(c));
    final int? min = _wasMin(c);
    return <String>[
      if (day != null) AppFormat.weekdayDate(day, w.lang),
      if (min != null)
        w.clock(min)
      else if (c.appointment.bookingNo != null)
        '#${c.appointment.bookingNo}',
    ].join(' · ');
  }

  static String _when(String? date, int? minutes, CallWords w) {
    final DateTime? day = DateTime.tryParse(date ?? '');
    return <String>[
      if (day != null) AppFormat.weekdayDate(day, w.lang),
      if (minutes != null) w.clock(minutes),
    ].join(' · ');
  }

  /// What changed for one booking, in plain words.
  static String itemChange(CallItem c, CallWords w) {
    final String doctor = c.doctorName ?? c.appointment.doctorName ?? '';
    final String to = c.newDoctorName ?? '';
    switch (c.change) {
      case CallChange.cancelled:
        return c.absenceId == null
            ? w.tr(DoctorsStrings.dayResCancelled, const <String>[])
            : w.tr(TaskStrings.callChCancelled, <String>[doctor]);
      case CallChange.sentHome:
        return w.tr(DoctorsStrings.dayResHome, const <String>[]);
      case CallChange.substitute:
        return w.tr(TaskStrings.callChSubstitute, <String>[to, doctor]);
      case CallChange.startsLater:
        return w.tr(TaskStrings.callChStartsLater, <String>[
          doctor,
          if (c.newStartsMin != null) w.clock(c.newStartsMin!) else '',
        ]);
      case CallChange.otherDoctor:
        if (c.newDate != null && c.newDate != _wasDate(c)) {
          return w.tr(TaskStrings.callChMovedDoctor, <String>[
            _when(c.newDate, c.newStartsMin, w),
            to,
          ]);
        }
        return c.newStartsMin != null
            ? w.tr(DoctorsStrings.dayResDoctorAt, <String>[to, w.clock(c.newStartsMin!)])
            : w.tr(DoctorsStrings.dayResDoctor, <String>[to]);
      case CallChange.later:
        return w.tr(DoctorsStrings.dayResLater, <String>[_when(c.newDate, c.newStartsMin, w)]);
      case CallChange.notChanged:
        return w.tr(TaskStrings.changeCallNotChanged, const <String>[]);
    }
  }

  /// The change words of the whole group: one line per booking, each with its old day and time when
  /// the patient has more than one.
  static String changeText(CallGroup g, CallWords w) {
    if (g.items.length == 1) {
      return itemChange(g.first, w);
    }
    return <String>[
      for (final CallItem c in g.items) '${was(c, w)}: ${itemChange(c, w)}',
    ].join('\n');
  }

  /// "New price: 350 EGP (was 300 EGP)", or null when no price changes.
  static String? priceText(CallGroup g, CallWords w) {
    final CallItem? c = g.priced;
    if (c == null) {
      return null;
    }
    return w.tr(TaskStrings.callNewPrice, <String>[
      w.money(c.newPriceMinor!),
      w.money(c.oldPriceMinor!),
    ]);
  }

  /// One line to read to the patient: who calls, why, what changed and the new price.
  static String script(CallGroup g, CallWords w) {
    final Set<String> days = <String>{
      for (final CallItem c in g.items)
        if (DateTime.tryParse(_wasDate(c)) != null)
          AppFormat.weekdayDate(DateTime.parse(_wasDate(c)), w.lang),
    };
    final String changes = g.items.length == 1
        ? itemChange(g.first, w)
        : <String>[for (final CallItem c in g.items) itemChange(c, w)].join(' / ');
    final String? price = priceText(g, w);
    return <String>[
      w.tr(TaskStrings.callScript, <String>[
        g.patientName,
        g.doctorName,
        days.join(' / '),
        changes,
      ]),
      ?price,
    ].join(' ');
  }

  /// The prepared WhatsApp message: the same words as the script.
  static String whatsappText(CallGroup g, CallWords w) => script(g, w);

  /// `https://wa.me/<number>?text=…` for the patient's first phone (digits only), or null when the
  /// patient has no phone.
  static Uri? whatsappLink(CallGroup g, CallWords w) {
    final List<String> phones = g.phones;
    if (phones.isEmpty) {
      return null;
    }
    final String digits = phones.first.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return null;
    }
    return Uri.https('wa.me', '/$digits', <String, String>{'text': whatsappText(g, w)});
  }
}
