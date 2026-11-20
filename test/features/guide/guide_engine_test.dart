import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_engine.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// The engine against the polyclinic situations of specs/013 research §2 (P1–P12) and the clinic
/// kinds of slice 012 (SC-008). Pure: facts in, cards out.
void main() {
  final FlowDefs defs = FlowDefs.parse(File('assets/guide/flows.json').readAsStringSync());
  final DateTime now = DateTime.utc(2026, 11, 20, 18);

  const GuideAccess reception = GuideAccess(
    memberId: 'nour',
    permissions: <String>{
      'billing.collect',
      'visits.record',
      'appointments.manage',
      'cash.manage',
      'patients.view',
    },
  );

  TodayTicket ticket(
    String id, {
    String status = 'waiting',
    int owed = 20000,
    bool hasVisit = false,
    bool nextBooked = false,
    String doctor = 'hany',
    int minutesAgo = 10,
  }) => TodayTicket(
    id: id,
    appointmentId: 'ap-$id',
    contactId: 'c-$id',
    patientName: 'Patient $id',
    doctorId: doctor,
    doctorName: 'Dr $doctor',
    ticketNo: 'A-$id',
    status: status,
    arrivedAt: now.subtract(Duration(minutes: minutesAgo)),
    doneAt: status == 'done' ? now.subtract(const Duration(minutes: 2)) : null,
    hasVisit: hasVisit,
    owedMinor: owed,
    nextBooked: nextBooked,
  );

  GuideFacts facts({
    List<TodayTicket> tickets = const <TodayTicket>[],
    List<DoNowItem> attention = const <DoNowItem>[],
    bool feeOnArrival = true,
    Map<String, String> workModes = const <String, String>{},
    Map<String, bool> followUps = const <String, bool>{},
    GuideCashFacts cash = const GuideCashFacts(
      known: true,
      open: true,
      dayId: 'day1',
      openedBy: 'nour',
      openedByName: 'Nour',
    ),
    GuideAccess access = reception,
    GuideSettings settings = const GuideSettings(),
    Map<String, GuideMark> marks = const <String, GuideMark>{},
    Set<String> urgent = const <String>{},
    int nowMinutes = 18 * 60,
    int? lastEnd = 22 * 60,
    int waiting = 0,
    DateTime? lastContact,
    GuidePracticeFacts? practice,
  }) => GuideFacts(
    now: now,
    money: (int m) => '${m ~/ 100}',
    branchId: 'br1',
    today: TodayData(
      tickets: tickets,
      nowMinutes: nowMinutes,
      lastWorkingEndMinutes: lastEnd,
      queues: <TodayDoctorQueue>[
        TodayDoctorQueue(
          doctorId: 'hany',
          doctorName: 'Dr hany',
          waiting: waiting,
          inRoomPatient: null,
          done: 0,
        ),
      ],
    ),
    attention: attention,
    feeOnArrival: feeOnArrival,
    workModes: workModes,
    followUps: followUps,
    cash: cash,
    access: access,
    settings: settings,
    marks: marks,
    urgentTickets: urgent,
    lastContactAt: lastContact,
    practice: practice,
  );

  List<GuideCard> run(GuideFacts f) => GuideEngine.build(defs, f);
  GuideCard? card(List<GuideCard> l, String flow, [String? subject]) {
    for (final GuideCard c in l) {
      if (c.flow == flow && (subject == null || c.subject.id == subject)) {
        return c;
      }
    }
    return null;
  }

  List<String> keys(GuideCard c) => <String>[for (final GuideStep s in c.steps) s.key];
  GuideStep step(GuideCard c, String key) => c.steps.firstWhere((GuideStep s) => s.key == key);

  test('P3 fee on arrival: phone, fee with the amount, queue position', () {
    final GuideCard c = card(run(facts(tickets: <TodayTicket>[ticket('1')])), 'patient_arrived')!;
    expect(keys(c), <String>['confirm_phone', 'collect_fee', 'queue_position']);
    expect(step(c, 'collect_fee').args, <String>['200']);
    expect(step(c, 'collect_fee').state, GuideStepState.todo);
    expect(c.titleArgs, <String>['Patient 1', 'Dr hany', 'A-1']);
  });

  test('P3 fee at the visit (dental): no fee step at arrival', () {
    final GuideCard c = card(
      run(facts(tickets: <TodayTicket>[ticket('1')], feeOnArrival: false)),
      'patient_arrived',
    )!;
    expect(keys(c), isNot(contains('collect_fee')));
  });

  test('P2 cashier window: reception sends, the cashier collects', () {
    const GuideAccess front = GuideAccess(
      memberId: 'nour',
      permissions: <String>{'visits.record', 'patients.view'},
      othersOnDuty: <String>{'billing.collect'},
    );
    final GuideCard r = card(
      run(facts(tickets: <TodayTicket>[ticket('1')], access: front)),
      'patient_arrived',
    )!;
    expect(keys(r), contains('send_to_cashier'));
    expect(keys(r), isNot(contains('collect_fee')));
    const GuideAccess cashier = GuideAccess(
      memberId: 'ali',
      permissions: <String>{'billing.collect'},
    );
    final GuideCard k = card(
      run(facts(tickets: <TodayTicket>[ticket('1')], access: cashier)),
      'patient_arrived',
    )!;
    expect(step(k, 'collect_fee').state, GuideStepState.todo);
  });

  test('a paid fee ticks on every PC; the card closes once every step is done', () {
    final List<GuideCard> paid = run(facts(tickets: <TodayTicket>[ticket('1', owed: 0)]));
    expect(step(card(paid, 'patient_arrived')!, 'collect_fee').state, GuideStepState.done);
    final List<GuideCard> done = run(
      facts(
        tickets: <TodayTicket>[ticket('1', owed: 0, status: 'in_room')],
        marks: <String, GuideMark>{
          GuideMark.keyOf('patient_arrived', 'confirm_phone', '1'): const GuideMark(
            id: 'm',
            flow: 'patient_arrived',
            step: 'confirm_phone',
            subjectId: '1',
            skipped: false,
          ),
        },
      ),
    );
    expect(card(done, 'patient_arrived'), isNull);
  });

  test('P4 P6 patient left: doctor records, follow-up only where offered', () {
    final List<TodayTicket> t = <TodayTicket>[ticket('1', status: 'done', owed: 15000)];
    final GuideCard own = card(
      run(facts(tickets: t, workModes: <String, String>{'hany': 'doctor_records'})),
      'patient_left',
    )!;
    expect(keys(own), <String>['collect_rest']);
    final GuideCard follow = card(
      run(facts(tickets: t, followUps: <String, bool>{'hany': true})),
      'patient_left',
    )!;
    expect(keys(follow), <String>['record_visit', 'collect_rest', 'book_next']);
  });

  test('a required money step cannot be skipped by a mark', () {
    final GuideCard c = card(
      run(
        facts(
          tickets: <TodayTicket>[ticket('1', status: 'done', owed: 15000, hasVisit: true)],
          marks: <String, GuideMark>{
            GuideMark.keyOf('patient_left', 'collect_rest', '1'): const GuideMark(
              id: 'm',
              flow: 'patient_left',
              step: 'collect_rest',
              subjectId: '1',
              skipped: true,
            ),
          },
        ),
      ),
      'patient_left',
    )!;
    expect(step(c, 'collect_rest').state, GuideStepState.todo);
  });

  test('start of day replaces the "cash not opened" line', () {
    final DoNowItem cashLine = DoNowItem(
      kind: DoNowKind.cashNotOpened,
      subjectId: 'drawer',
      action: DoNowAction.openCash,
      since: now,
    );
    final List<GuideCard> l = run(
      facts(cash: const GuideCashFacts(known: true), attention: <DoNowItem>[cashLine]),
    );
    expect(card(l, 'day_start'), isNotNull);
    expect(card(l, 'att_cash_not_opened'), isNull);
    expect(keys(card(l, 'day_start')!), <String>['open_day', 'count_open']);
  });

  test('a member who cannot open the day: hidden when someone else can, "ask" when nobody can', () {
    const GuideAccess noCash = GuideAccess(
      memberId: 'mai',
      permissions: <String>{'appointments.manage'},
    );
    final GuideCard ask = card(
      run(facts(cash: const GuideCashFacts(known: true), access: noCash)),
      'day_start',
    )!;
    expect(step(ask, 'open_day').state, GuideStepState.askRole);
    const GuideAccess covered = GuideAccess(memberId: 'mai', othersOnDuty: <String>{'cash.manage'});
    expect(
      card(run(facts(cash: const GuideCashFacts(known: true), access: covered)), 'day_start'),
      isNull,
    );
  });

  test('P1 the evening shift counts the drawer with the morning one', () {
    final GuideCashFacts morning = const GuideCashFacts(
      known: true,
      open: true,
      dayId: 'day1',
      openedBy: 'nour',
      openedByName: 'Nour',
    );
    const GuideAccess mai = GuideAccess(memberId: 'mai', permissions: <String>{'cash.manage'});
    final GuideCard c = card(run(facts(cash: morning, access: mai)), 'shift_takeover')!;
    expect(step(c, 'count_with').args, <String>['Nour']);
    expect(card(run(facts(cash: morning)), 'shift_takeover'), isNull);
  });

  test('end of day appears before closing, with who is waiting', () {
    expect(card(run(facts(nowMinutes: 21 * 60)), 'day_end'), isNull);
    final GuideCard c = card(run(facts(nowMinutes: 21 * 60 + 35, waiting: 2)), 'day_end')!;
    expect(keys(c), <String>['patients_waiting', 'count_close', 'close_day']);
    expect(step(c, 'patients_waiting').args, <String>['2']);
  });

  test('P8 an absence: decide and call lines become one card', () {
    final List<DoNowItem> lines = <DoNowItem>[
      DoNowItem(
        kind: DoNowKind.absenceDecide,
        subjectId: 'abs',
        action: DoNowAction.openAbsence,
        since: now,
        label: 'Dr Mona',
        count: 8,
      ),
      DoNowItem(
        kind: DoNowKind.absenceCalls,
        subjectId: 'abs',
        action: DoNowAction.openCalls,
        since: now,
        label: 'Dr Mona',
        count: 3,
      ),
    ];
    final List<GuideCard> l = run(facts(attention: lines));
    final GuideCard c = card(l, 'doctor_absent')!;
    expect(step(c, 'decide_each').args, <String>['8']);
    expect(step(c, 'call_each').args, <String>['3']);
    expect(card(l, 'att_absence_decide'), isNull);
  });

  test('P5 long waits of one doctor are one line; P12 an urgent patient is first', () {
    final List<DoNowItem> waits = <DoNowItem>[
      for (int i = 0; i < 5; i++)
        DoNowItem(
          kind: DoNowKind.longWait,
          subjectId: 't$i',
          action: DoNowAction.seeQueue,
          since: now.subtract(Duration(minutes: 60 - i)),
          doctorId: 'hany',
          label: 'P$i',
        ),
    ];
    final List<GuideCard> l = run(
      facts(attention: waits, tickets: <TodayTicket>[ticket('9')], urgent: <String>{'9'}),
    );
    final List<GuideCard> lines = l.where((GuideCard c) => c.flow == 'att_long_wait').toList();
    expect(lines, hasLength(1));
    expect(lines.single.groupCount, 5);
    expect(lines.single.item!.subjectId, 't0');
    expect(l.first.flow, 'patient_arrived');
  });

  test('the owner turns steps and flows off; required steps stay', () {
    const GuideSettings s = GuideSettings(
      offSteps: <String>{'patient_arrived.confirm_phone', 'patient_arrived.collect_fee'},
      offFlows: <String>{'shift_takeover', 'day_end'},
    );
    final GuideCard c = card(
      run(facts(tickets: <TodayTicket>[ticket('1')], settings: s)),
      'patient_arrived',
    )!;
    expect(keys(c), <String>['collect_fee', 'queue_position']);
    expect(
      card(run(facts(settings: s, nowMinutes: 21 * 60 + 40)), 'day_end'),
      isNotNull,
      reason: 'day_end cannot be turned off',
    );
  });

  test('P9 this PC offline for hours', () {
    expect(
      card(run(facts(lastContact: now.subtract(const Duration(minutes: 90)))), 'pc_offline'),
      isNull,
    );
    final GuideCard c = card(
      run(facts(lastContact: now.subtract(const Duration(hours: 3)))),
      'pc_offline',
    )!;
    expect(c.steps.single.args, <String>['3']);
  });

  test('practice: only the practice card guides, ticking as the pretend patient moves on', () {
    const PracticeCounts start = PracticeCounts();
    final List<GuideCard> l = run(
      facts(
        tickets: <TodayTicket>[ticket('1')],
        practice: const GuidePracticeFacts(
          start: start,
          now: PracticeCounts(patients: 1, bookings: 1),
        ),
      ),
    );
    expect(card(l, 'patient_arrived'), isNull);
    final GuideCard p = card(l, 'practice')!;
    expect(p.done, 2);
    expect(p.next!.key, 'practice_check_in');
  });

  test('every Do now kind still shows, with its own button (SC-004)', () {
    for (final DoNowKind k in DoNowKind.values) {
      final DoNowItem i = DoNowItem(
        kind: k,
        subjectId: 's',
        action: DoNowAction.collect,
        since: now,
        label: 'x',
        count: 1,
      );
      final List<GuideCard> l = run(
        facts(
          attention: <DoNowItem>[i],
          cash: const GuideCashFacts(known: true, open: true, dayId: 'd', openedBy: 'nour'),
        ),
      );
      final bool shown =
          l.any((GuideCard c) => c.item?.id == i.id) ||
          (k == DoNowKind.absenceDecide || k == DoNowKind.absenceCalls) &&
              card(l, 'doctor_absent') != null ||
          k == DoNowKind.cashNotOpened;
      expect(shown, isTrue, reason: k.value);
    }
  });
}
