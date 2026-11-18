import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/tts_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/usecases/call_usecases.dart';
import 'package:synapse/features/queue/presentation/manager/call_bar_cubit.dart';

import '../../../../helpers/fake_clock.dart';

class _MockLoad extends Mock implements LoadCallInfoUsecase {}

class _MockRules extends Mock implements WatchClinicRulesUsecase {}

class _MockAnnounce extends Mock implements AnnounceCallUsecase {}

void main() {
  setUpAll(() {
    registerFallbackValue(const CallFacts(name: ''));
    registerFallbackValue(const NoParams());
  });

  const TicketEntity ticket = TicketEntity(
    id: 't1',
    appointmentId: 'a1',
    branchId: 'b1',
    doctorId: 'd1',
    contactId: 'c1',
    date: '2026-11-18',
    ticketNo: 'A-7',
    dueKey: 600,
    status: TicketStatus.waiting,
    patientName: 'شريف فرج علي',
  );

  test('a call and "Call again" are said aloud with the clinic name style', () async {
    final _MockLoad load = _MockLoad();
    final _MockRules rules = _MockRules();
    final _MockAnnounce announce = _MockAnnounce();
    when(
      () => rules(params: any(named: 'params')),
    ).thenAnswer((_) => const Stream<Either<Failure, ClinicRules>>.empty());
    when(() => load(params: ticket)).thenAnswer(
      (_) async => const Right<Failure, CallInfo>(
        CallInfo(
          ticketId: 't1',
          ticketNo: 'A-7',
          doctorId: 'd1',
          patientName: 'شريف فرج علي',
          doctorName: 'د. أحمد',
          gender: PatientGender.male,
          room: '3',
        ),
      ),
    );
    when(
      () => announce(params: any(named: 'params')),
    ).thenAnswer((_) async => const Right<Failure, void>(null));
    final CallBarCubit cubit = CallBarCubit(
      clock: FakeClockService(DateTime(2026, 11, 18, 10)),
      loadCallInfoUsecase: load,
      watchClinicRulesUsecase: rules,
      announceCallUsecase: announce,
    )..start();

    await cubit.announce(ticket);
    final CallFacts said =
        verify(() => announce(params: captureAny(named: 'params'))).captured.single as CallFacts;
    expect(said.name, 'شريف فرج'); // the default "first two names"
    expect(said.doctor, 'د. أحمد');
    expect(said.room, '3');
    expect(said.gender, SpokenGender.male);

    cubit.again(cubit.state.calls.single.id);
    verify(() => announce(params: any(named: 'params'))).called(1);
    await cubit.close();
  });

  test('no announcer: the call bar works silently', () async {
    final _MockLoad load = _MockLoad();
    final _MockRules rules = _MockRules();
    when(
      () => rules(params: any(named: 'params')),
    ).thenAnswer((_) => const Stream<Either<Failure, ClinicRules>>.empty());
    when(
      () => load(params: ticket),
    ).thenAnswer((_) async => const Left<Failure, CallInfo>(NotFoundFailure()));
    final CallBarCubit cubit = CallBarCubit(
      clock: FakeClockService(DateTime(2026, 11, 18, 10)),
      loadCallInfoUsecase: load,
      watchClinicRulesUsecase: rules,
    );
    await cubit.announce(ticket);
    expect(cubit.state.calls, hasLength(1));
    await cubit.close();
  });
}
