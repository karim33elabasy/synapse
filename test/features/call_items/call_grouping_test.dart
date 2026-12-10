import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';

/// One call per patient (specs/011 US3, contracts/domain-contract.md "CallGrouping"): items are
/// grouped by `group_key`; the change words and the script read the same in Arabic and English,
/// with the new price; three "no answer" read "Could not reach"; told beats no answer.
void main() {
  /// The app's real translations, so the test reads the words a receptionist sees.
  CallWords words(String file, String lang) {
    final Map<String, dynamic> json =
        jsonDecode(File('assets/translations/$file.json').readAsStringSync())
            as Map<String, dynamic>;
    String tr(String key, List<String> args) {
      Object? node = json;
      for (final String part in key.split('.')) {
        node = (node! as Map<String, dynamic>)[part];
      }
      String out = node! as String;
      for (final String a in args) {
        out = out.replaceFirst('{}', a);
      }
      return out;
    }

    String clock(int m) => '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
    return CallWords(lang: lang, tr: tr, clock: clock, money: (int minor) => '${minor ~/ 100} EGP');
  }

  setUpAll(() => initializeDateFormatting());

  AppointmentEntity appt(String id, {String contact = 'c-1', int starts = 600}) =>
      AppointmentEntity(
        id: id,
        branchId: 'br-1',
        doctorId: 'doc-hany',
        contactId: contact,
        kind: AppointmentKind.newVisit,
        source: AppointmentSource.desk,
        date: '2026-11-24',
        status: AppointmentStatus.booked,
        startsMin: starts,
        patientName: 'Sara',
        patientPhone: '+201001234567',
      );

  CallItem item(
    String id, {
    String contact = 'c-1',
    String? group = 'abs-1|c-1',
    CallChange change = CallChange.substitute,
    List<CallTry> tries = const <CallTry>[],
    CallItemOutcome? outcome,
    bool closed = false,
    int? oldPrice,
    int? newPrice,
    int starts = 600,
  }) => CallItem(
    id: id,
    branchId: 'br-1',
    appointment: appt('ap-$id', contact: contact, starts: starts),
    date: '2026-11-24',
    change: change,
    createdAt: DateTime.utc(2026, 11, 20, 8),
    doctorId: 'doc-hany',
    doctorName: 'Dr Hany',
    newDoctorId: 'doc-mona',
    newDoctorName: 'Dr Mona',
    wasDate: '2026-11-24',
    wasStartsMin: starts,
    absenceId: group == null ? null : 'abs-1',
    groupKey: group,
    tries: tries,
    outcome: outcome,
    closed: closed,
    oldPriceMinor: oldPrice,
    newPriceMinor: newPrice,
  );

  CallTry noAnswer(int h) => CallTry(outcome: 'no_answer', at: DateTime.utc(2026, 11, 20, h));

  test('items are grouped by group_key: one call per patient, earliest booking first', () {
    final List<CallGroup> groups = CallGrouping.group(<CallItem>[
      item('2', starts: 720),
      item('3', contact: 'c-2', group: 'abs-1|c-2'),
      item('1'),
      item('4', group: null),
    ]);
    expect(groups, hasLength(3));
    final CallGroup sara = groups.firstWhere((CallGroup g) => g.key == 'abs-1|c-1');
    expect(sara.items.map((CallItem c) => c.id), <String>['1', '2']);
    expect(groups.where((CallGroup g) => g.key == 'item:4'), hasLength(1));
  });

  test('change and script in English, with the new price', () {
    final CallWords en = words('en', 'en');
    final CallGroup g = CallGrouping.group(<CallItem>[
      item('1', oldPrice: 30000, newPrice: 35000),
    ]).single;
    expect(
      CallGrouping.changeText(g, en),
      'Dr Mona sees you instead of Dr Hany, same time and number',
    );
    expect(CallGrouping.priceText(g, en), 'New price: 350 EGP (was 300 EGP).');
    final String script = CallGrouping.script(g, en);
    expect(
      script,
      startsWith('Hello Sara, this is the clinic: Dr Hany is away on Tuesday 24 Nov.'),
    );
    expect(script, contains('Dr Mona sees you instead of Dr Hany'));
    expect(script, endsWith('New price: 350 EGP (was 300 EGP).'));
    expect(CallGrouping.whatsappText(g, en), script);
    final Uri link = CallGrouping.whatsappLink(g, en)!;
    expect(link.host, 'web.whatsapp.com');
    expect(link.path, '/send');
    expect(link.queryParameters['phone'], '201001234567');
    expect(link.queryParameters['text'], script);
  });

  test('change and script in Arabic, with the new price', () {
    final CallWords ar = words('ar-EG', 'ar');
    final CallGroup g = CallGrouping.group(<CallItem>[
      item('1', oldPrice: 30000, newPrice: 35000),
    ]).single;
    expect(CallGrouping.changeText(g, ar), 'Dr Mona هيكشف بدل Dr Hany في نفس المعاد ونفس الرقم');
    expect(CallGrouping.priceText(g, ar), 'السعر الجديد: 350 EGP (كان 300 EGP).');
    final String script = CallGrouping.script(g, ar);
    expect(script, startsWith('أهلاً Sara، إحنا من العيادة: Dr Hany مش موجود يوم الثلاثاء 24'));
    expect(script, endsWith('السعر الجديد: 350 EGP (كان 300 EGP).'));
  });

  test('a patient with two bookings hears both changes; no price line when it does not change', () {
    final CallWords en = words('en', 'en');
    final CallGroup g = CallGrouping.group(<CallItem>[
      item('1'),
      item('2', change: CallChange.cancelled, starts: 720),
    ]).single;
    final String text = CallGrouping.changeText(g, en);
    expect(text.split('\n'), hasLength(2));
    expect(text, contains('10:00: Dr Mona sees you instead of Dr Hany'));
    expect(text, contains('12:00: Cancelled: Dr Hany is away'));
    expect(CallGrouping.priceText(g, en), isNull);
  });

  test('three no-answers read Could not reach; told beats no answer', () {
    final CallGroup twice = CallGrouping.group(<CallItem>[
      item('1', tries: <CallTry>[noAnswer(8), noAnswer(9)], outcome: CallItemOutcome.noAnswer),
    ]).single;
    expect(twice.state, CallGroupState.noAnswer);
    expect(twice.noAnswers, 2);
    expect(twice.needsCall, isTrue);

    final CallGroup thrice = CallGrouping.group(<CallItem>[
      item(
        '1',
        tries: <CallTry>[noAnswer(8), noAnswer(9), noAnswer(10)],
        outcome: CallItemOutcome.noAnswer,
      ),
    ]).single;
    expect(thrice.state, CallGroupState.couldNotReach);
    expect(thrice.needsCall, isFalse);
    expect(thrice.canMark, isTrue, reason: 'the row stays until someone marks it');

    final CallGroup told = CallGrouping.group(<CallItem>[
      item(
        '1',
        tries: <CallTry>[
          noAnswer(8),
          CallTry(outcome: 'reached', at: DateTime.utc(2026, 11, 20, 9)),
        ],
        outcome: CallItemOutcome.told,
        closed: true,
      ),
    ]).single;
    expect(told.state, CallGroupState.told);
    expect(told.canMark, isFalse);
  });

  test('a booking decided after the call opens the group again; all closed reads Not needed', () {
    final CallGroup again = CallGrouping.group(<CallItem>[
      item('1', outcome: CallItemOutcome.told, closed: true),
      item('2', starts: 720),
    ]).single;
    expect(again.state, CallGroupState.toCall);
    expect(again.openItems.map((CallItem c) => c.id), <String>['2']);

    final CallGroup gone = CallGrouping.group(<CallItem>[
      item('1', outcome: CallItemOutcome.notNeeded, closed: true),
    ]).single;
    expect(gone.state, CallGroupState.notNeeded);
  });
}
