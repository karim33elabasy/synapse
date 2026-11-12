import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';

ServiceEntity _svc(String id, Money? price) => ServiceEntity(
  id: id,
  departmentId: 'd',
  serviceType: ServiceType.procedure,
  name: id,
  nameI18n: <String, String>{'en': id},
  durationMin: 30,
  isActive: true,
  clinicPrice: price,
);

List<BulkRow> _rows(List<ServiceEntity> services, double percent, RoundingStep step) {
  final Either<ValidationFailure, List<BulkRow>> r = BulkChangePlan.build(
    services: services,
    percent: percent,
    step: step,
  );
  return r.getOrElse(() => fail('expected a plan'));
}

void main() {
  final CurrencyCode egp = CurrencyCode.of('EGP');
  final CurrencyCode kwd = CurrencyCode.of('KWD');

  test('+10% rounded to five: 233.00 becomes 255.00', () {
    final List<BulkRow> rows = _rows(
      <ServiceEntity>[_svc('a', Money(23300, egp))],
      10,
      RoundingStep.five,
    );
    expect(rows.single.newPrice!.minor, 25500);
    expect(rows.single.applies, isTrue);
  });

  test('a cut of more than 90 percent is refused', () {
    final Either<ValidationFailure, List<BulkRow>> r = BulkChangePlan.build(
      services: <ServiceEntity>[_svc('a', Money(23300, egp))],
      percent: -95,
      step: RoundingStep.none,
    );
    expect(r.isLeft(), isTrue);
    expect(
      r.fold((ValidationFailure f) => f.messageKey, (_) => ''),
      'catalog.validation.bulk_percent',
    );
  });

  test('zero percent is refused too', () {
    expect(
      BulkChangePlan.build(
        services: const <ServiceEntity>[],
        percent: 0,
        step: RoundingStep.none,
      ).isLeft(),
      isTrue,
    );
  });

  test('a cut that would make the price zero is skipped, not written', () {
    final List<BulkRow> rows = _rows(
      <ServiceEntity>[_svc('cheap', Money(100, egp))],
      -50,
      RoundingStep.five,
    );
    expect(rows.single.skip, BulkSkip.zero);
    expect(rows.single.applies, isFalse);
  });

  test('an unpriced service is skipped', () {
    final List<BulkRow> rows = _rows(<ServiceEntity>[_svc('none', null)], 10, RoundingStep.five);
    expect(rows.single.skip, BulkSkip.unpriced);
    expect(rows.single.newPrice, isNull);
  });

  test('dinars keep their three decimals', () {
    final List<BulkRow> rows = _rows(
      <ServiceEntity>[_svc('k', Money(12250, kwd))],
      10,
      RoundingStep.none,
    );
    expect(rows.single.newPrice!.minor, 13475);
    expect(rows.single.newPrice!.currency, kwd);
  });
}
