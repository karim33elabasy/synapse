import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/rules/clinic_recipes.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// The clinic recipes match the shared contract file, and the "is this page done" rules hold for
/// the situations of research.md §1.3.
void main() {
  final Map<String, dynamic> contract =
      jsonDecode(File('specs/012-setup-wizard/contracts/recipe-cases.json').readAsStringSync())
          as Map<String, dynamic>;
  final Map<String, dynamic> recipes = contract['recipes'] as Map<String, dynamic>;

  int minutes(String hhmm) {
    final List<String> p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  group('recipes match the contract', () {
    for (final ClinicKind kind in ClinicKind.values) {
      test(kind.wire, () {
        final Map<String, dynamic> want = recipes[kind.wire] as Map<String, dynamic>;
        final ClinicRecipe r = ClinicRecipe.of(kind);
        expect(r.feeDue.wire, want['fee_due']);
        expect(r.collector.name, want['collector']);
        expect(r.policy, want['policy']);
        expect(r.slotMinutes, want['slot_minutes']);
        expect(r.periodMax, want['period_max']);
        expect(r.workMode, want['work_mode']);
        expect(r.printSlipOnArrival, want['print_slip_on_arrival']);
        final Map<String, dynamic> fu = want['follow_up'] as Map<String, dynamic>;
        expect(r.followUp.mode.wire, fu['mode']);
        expect(r.followUp.days, fu['days']);
        expect(r.followUp.paid, fu['fee'] == 'paid');
        final List<dynamic> periods = (want['periods'] as List<dynamic>?) ?? <dynamic>[];
        expect(r.periods, <RecipePeriod>[
          for (final dynamic p in periods)
            RecipePeriod(
              key: p['key'] as String,
              fromMin: minutes(p['from'] as String),
              toMin: minutes(p['to'] as String),
            ),
        ]);
      });
    }
  });

  group('contract cases', () {
    for (final dynamic raw in contract['cases'] as List<dynamic>) {
      final Map<String, dynamic> c = raw as Map<String, dynamic>;
      test(c['name'], () {
        final ClinicKind? kind = c['kind'] == null
            ? null
            : ClinicKind.fromWire(c['kind'] as String);
        final ClinicRecipe r = ClinicRecipe.of(kind);
        final Map<String, dynamic> saved =
            (c['saved'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        final Map<String, dynamic> expectMap =
            (c['expect'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        if (expectMap['fee_due'] case final Map<String, dynamic> e) {
          final Recommended<String> got = Recommended<String>.pick(
            saved: saved['fee_due'] as String?,
            recipe: r.feeDue.wire,
          );
          expect(got.value, e['value']);
          expect(got.isRecommended, e['recommended']);
        }
        if (expectMap['policy'] case final Map<String, dynamic> e) {
          final Recommended<String> got = Recommended<String>.pick(
            saved: saved['policy'] as String?,
            recipe: r.policy,
          );
          expect(got.value, e['value']);
          expect(got.isRecommended, e['recommended']);
        }
        if (c['expect_staff'] case final List<dynamic> staff) {
          expect(
            r.staffFor(branches: c['branches'] as int, doctors: c['doctors'] as int),
            <StaffSuggestion>[
              for (final dynamic s in staff)
                StaffSuggestion(role: s['role'] as String, count: s['count'] as int),
            ],
          );
        }
        if (c['expect_collector_role'] case final String role) {
          expect(r.collector.name, role);
        }
      });
    }
  });

  group('page done rules', () {
    const List<SetupPage> all = SetupPage.values;

    test('a brand-new clinic misses every required page and starts on identity', () {
      const SetupStatus s = SetupStatus();
      expect(s.missing(all), all.where((SetupPage p) => p.required).toList());
      expect(s.resume(all), SetupPage.identity);
      expect(s.reviewMode, isFalse);
    });

    test('a page with a recommended setting is done once accepted with Next', () {
      const SetupStatus s = SetupStatus(
        clinicName: 'Nour',
        clinicPhone: '0222222222',
        accepted: <SetupPage>{SetupPage.identity, SetupPage.money, SetupPage.bookingStyle},
      );
      expect(s.isPageDone(SetupPage.identity), isTrue);
      expect(s.isPageDone(SetupPage.money), isTrue);
      expect(s.isPageDone(SetupPage.bookingStyle), isTrue);
    });

    test(
      'an unpriced service, a doctor without hours or a branch without a code keeps the page open',
      () {
        const SetupStatus s = SetupStatus(
          activeBranches: 2,
          branchesWithoutCode: 1,
          services: 5,
          unpriced: 1,
          doctors: 3,
          doctorsWithoutHours: 1,
        );
        expect(s.isPageDone(SetupPage.branches), isFalse);
        expect(s.isPageDone(SetupPage.prices), isFalse);
        expect(s.isPageDone(SetupPage.doctors), isFalse);
      },
    );

    test('a payment method with no destination keeps money open even after saving', () {
      const SetupStatus s = SetupStatus(moneySaved: true, methodsWithoutDestination: 1);
      expect(s.isPageDone(SetupPage.money), isFalse);
    });

    test('staff is done only when someone can work the desk', () {
      expect(const SetupStatus(staff: 3).isPageDone(SetupPage.staff), isFalse);
      expect(const SetupStatus(staff: 3, deskMembers: 1).isPageDone(SetupPage.staff), isTrue);
    });

    test('coming back to a page that is now done lands on the next one', () {
      const SetupStatus s = SetupStatus(departments: 2, page: SetupPage.specialties);
      expect(s.resume(all), SetupPage.prices);
    });

    test('a member who may not set prices never lands on the prices page', () {
      const SetupStatus s = SetupStatus(departments: 2, page: SetupPage.prices);
      final List<SetupPage> pages = all.where((SetupPage p) => p != SetupPage.prices).toList();
      expect(s.resume(pages), s.firstMissing(pages));
    });

    test('a clinic already working before the guide is offered to mark it finished', () {
      expect(const SetupStatus(services: 4, doctors: 2, bookings: 10).looksMigrated, isTrue);
      expect(
        SetupStatus(
          services: 4,
          doctors: 2,
          bookings: 10,
          finishedAt: DateTime(2026),
        ).looksMigrated,
        isFalse,
      );
    });

    test('old page names still open the right page', () {
      expect(SetupPage.byName('basics'), SetupPage.identity);
      expect(SetupPage.byName('work'), SetupPage.bookingStyle);
      expect(SetupPage.byName('booking_style'), SetupPage.bookingStyle);
      expect(SetupPage.byName('nope'), isNull);
    });
  });
}
