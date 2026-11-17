import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

void main() {
  test('a new clinic has everything to do; prices and hours need all items done', () {
    const SetupStatus fresh = SetupStatus(
      regionSaved: false,
      services: 0,
      unpriced: 0,
      doctors: 0,
      doctorsWithoutHours: 0,
      staff: 1,
      bookings: 0,
      dismissed: false,
    );
    expect(fresh.doneCount, 0);
    const SetupStatus half = SetupStatus(
      regionSaved: true,
      services: 10,
      unpriced: 2,
      doctors: 3,
      doctorsWithoutHours: 1,
      staff: 2,
      bookings: 0,
      dismissed: false,
    );
    expect(half.isDone(SetupStep.services), isTrue);
    expect(half.isDone(SetupStep.prices), isFalse);
    expect(half.isDone(SetupStep.hours), isFalse);
    expect(half.isDone(SetupStep.staff), isTrue);
    expect(half.complete, isFalse);
  });

  const SetupStatus fresh = SetupStatus(
    regionSaved: false,
    services: 0,
    unpriced: 0,
    doctors: 0,
    doctorsWithoutHours: 0,
    staff: 1,
    bookings: 0,
    dismissed: false,
  );
  final List<SetupPage> all = const SetupAccess().pages;

  test('pressing Next on a step with a recommended setting is what finishes it', () {
    expect(fresh.isDone(SetupStep.region), isFalse);
    expect(fresh.isDone(SetupStep.workStyle), isFalse);
    expect(fresh.isDone(SetupStep.money), isFalse);
    const SetupStatus kept = SetupStatus(
      regionSaved: false,
      services: 0,
      unpriced: 0,
      doctors: 0,
      doctorsWithoutHours: 0,
      staff: 1,
      bookings: 0,
      dismissed: false,
      confirmed: <SetupStep>{SetupStep.region, SetupStep.workStyle, SetupStep.money},
    );
    expect(kept.isPageDone(SetupPage.basics), isTrue);
    expect(kept.isPageDone(SetupPage.work), isTrue);
    expect(kept.isPageDone(SetupPage.money), isTrue);
    // Confirming never fakes a step that needs real data.
    expect(kept.isPageDone(SetupPage.specialties), isFalse);
    expect(kept.isPageDone(SetupPage.doctors), isFalse);
  });

  test('missing lists what still needs the owner; staff and the first booking never count', () {
    expect(fresh.missing(all), <SetupPage>[
      SetupPage.basics,
      SetupPage.specialties,
      SetupPage.doctors,
      SetupPage.prices,
      SetupPage.work,
      SetupPage.money,
    ]);
    const SetupStatus ready = SetupStatus(
      regionSaved: true,
      services: 4,
      unpriced: 0,
      doctors: 1,
      doctorsWithoutHours: 0,
      staff: 1,
      bookings: 0,
      dismissed: false,
      moneySaved: true,
      confirmed: <SetupStep>{SetupStep.workStyle},
    );
    expect(ready.missing(all), isEmpty);
    expect(ready.complete, isFalse, reason: 'staff and the first booking are still open');
  });

  test('the doctors page needs both a doctor and working hours for every doctor', () {
    const SetupStatus noHours = SetupStatus(
      regionSaved: false,
      services: 0,
      unpriced: 0,
      doctors: 2,
      doctorsWithoutHours: 1,
      staff: 1,
      bookings: 0,
      dismissed: false,
    );
    expect(noHours.isDone(SetupStep.doctors), isTrue);
    expect(noHours.isPageDone(SetupPage.doctors), isFalse);
  });

  test('the guide resumes on the page the owner left', () {
    expect(fresh.resume(all), SetupPage.basics, reason: 'a first visit starts at the first page');
    SetupStatus at(SetupPage p, {int services = 0, int doctors = 0, int noHours = 0}) =>
        SetupStatus(
          regionSaved: false,
          services: services,
          unpriced: 0,
          doctors: doctors,
          doctorsWithoutHours: noHours,
          staff: 1,
          bookings: 0,
          dismissed: false,
          page: p,
        );
    expect(at(SetupPage.doctors).resume(all), SetupPage.doctors);
    // Back from the Doctors screen with everything filled in: straight to the next question.
    expect(at(SetupPage.doctors, doctors: 2).resume(all), SetupPage.prices);
    expect(at(SetupPage.doctors, doctors: 2, noHours: 1).resume(all), SetupPage.doctors);
    // A page that is finished by pressing Next waits for that Next.
    expect(at(SetupPage.work).resume(all), SetupPage.work);
    expect(at(SetupPage.finish).resume(all), SetupPage.finish);
  });

  test('a member sees only the pages their role may change', () {
    const SetupAccess reception = SetupAccess(
      clinic: false,
      catalog: false,
      doctors: false,
      booking: false,
      staff: false,
    );
    expect(reception.pages, <SetupPage>[SetupPage.finish]);
    const SetupAccess manager = SetupAccess(clinic: false, staff: false);
    expect(manager.pages, <SetupPage>[
      SetupPage.specialties,
      SetupPage.doctors,
      SetupPage.prices,
      SetupPage.work,
      SetupPage.finish,
    ]);
    // A page the member cannot see is not reported as missing, and a saved page they lost falls
    // back to the first one they may see.
    expect(fresh.missing(manager.pages).contains(SetupPage.basics), isFalse);
    const SetupStatus leftOnMoney = SetupStatus(
      regionSaved: false,
      services: 0,
      unpriced: 0,
      doctors: 0,
      doctorsWithoutHours: 0,
      staff: 1,
      bookings: 0,
      dismissed: false,
      page: SetupPage.money,
    );
    expect(leftOnMoney.resume(manager.pages), SetupPage.specialties);
  });
}
