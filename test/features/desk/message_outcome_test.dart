import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/duties_repository.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/desk/presentation/manager/desk_message_actions.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/repo/inbox_repo.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

import '../../helpers/fake_clock.dart';

class _Duties extends Mock implements DutiesRepository {}

class _Inbox extends Mock implements InboxRepo {}

class _DeskRepo extends Mock implements DeskRepository {}

class _Policy extends Mock implements PolicyRepository {}

class _Arrive extends Mock implements ArriveUsecase {}

class _FakeOutcome extends Fake implements MessageOutcomeParams {}

class _FakeDnm extends Fake implements DoNotMessageParams {}

class _FakeWa extends Fake implements WaStateParams {}

/// T045 (specs/016 US5): an outcome is always kept as an event; "Not interested" then stops
/// messages and "Wrong number" marks the number without WhatsApp (online), and offline the event
/// is still kept and the page says the rest needs the internet.
void main() {
  late _Duties duties;
  late _Inbox inbox;
  late DeskCubit cubit;
  const CurrentMember member = CurrentMember(
    memberId: 'm-1',
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.inboxView, Permission.inboxReply, Permission.patientsEdit},
  );
  final DoNowItem hot = DoNowItem(
    kind: DoNowKind.hotLead,
    subjectId: 'c-1',
    action: DoNowAction.callDone,
    since: DateTime.utc(2026, 11, 24, 8),
    label: 'Sara',
  );

  setUpAll(() {
    registerFallbackValue(_FakeOutcome());
    registerFallbackValue(_FakeDnm());
    registerFallbackValue(_FakeWa());
  });

  setUp(() {
    duties = _Duties();
    inbox = _Inbox();
    when(
      () => duties.recordMessageOutcome(params: any(named: 'params')),
    ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
    cubit = DeskCubit(
      branchId: 'br-1',
      member: member,
      clock: FakeClockService(DateTime.utc(2026, 11, 24, 10)),
      repo: _DeskRepo(),
      policy: _Policy(),
      arriveUsecase: _Arrive(),
      messageActions: DeskMessageActions(
        recordOutcome: RecordMessageOutcomeUsecase(repo: duties),
        setDoNotMessage: SetDoNotMessageUsecase(repo: inbox, member: () => member),
        setWaState: SetWaStateUsecase(repo: inbox, member: () => member),
        answerPendingPhone: AnswerPendingPhoneUsecase(repo: inbox),
        openWhatsapp: OpenWhatsappUsecase(repo: inbox),
        finishManual: FinishManualMessageUsecase(repo: inbox),
      ),
    );
  });

  tearDown(() => cubit.close());

  MessageOutcomeParams kept() =>
      verify(() => duties.recordMessageOutcome(params: captureAny(named: 'params'))).captured.single
          as MessageOutcomeParams;

  test('"Reached" keeps the event and nothing else', () async {
    final ({bool recorded, Failure? effect}) r = await cubit.recordOutcome(
      hot,
      MessageOutcome.reached,
      note: 'Will come Sunday',
    );
    expect(r.recorded, isTrue);
    expect(r.effect, isNull);
    final MessageOutcomeParams p = kept();
    expect(p.contactId, 'c-1');
    expect(p.task, 'hot_lead');
    expect(p.outcome, MessageOutcome.reached);
    expect(p.note, 'Will come Sunday');
    verifyNever(() => inbox.setDoNotMessage(params: any(named: 'params')));
    verifyNever(() => inbox.setWaState(params: any(named: 'params')));
  });

  test('"Not interested" stops messages for the person', () async {
    when(
      () => inbox.setDoNotMessage(params: any(named: 'params')),
    ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
    final ({bool recorded, Failure? effect}) r = await cubit.recordOutcome(
      hot,
      MessageOutcome.notInterested,
    );
    expect(r, (recorded: true, effect: null));
    final DoNotMessageParams p =
        verify(() => inbox.setDoNotMessage(params: captureAny(named: 'params'))).captured.single
            as DoNotMessageParams;
    expect(p.contactId, 'c-1');
    expect(p.value, isTrue);
    expect(kept().outcome, MessageOutcome.notInterested);
  });

  test('"Wrong number" offline: the event is kept, the number change needs the internet', () async {
    when(
      () => inbox.setWaState(params: any(named: 'params')),
    ).thenAnswer((_) async => const Left<Failure, Unit>(NeedsInternetFailure()));
    final ({bool recorded, Failure? effect}) r = await cubit.recordOutcome(
      hot,
      MessageOutcome.wrongNumber,
    );
    expect(r.recorded, isTrue);
    expect(r.effect, isA<NeedsInternetFailure>());
    final WaStateParams p =
        verify(() => inbox.setWaState(params: captureAny(named: 'params'))).captured.single
            as WaStateParams;
    expect(p.state, WaState.none);
    expect(kept().outcome, MessageOutcome.wrongNumber);
  });
}
