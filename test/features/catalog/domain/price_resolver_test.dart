import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/rules/price_resolver.dart';

final CurrencyCode _egp = CurrencyCode.of('EGP');

ServiceEntity _service({int? clinicMinor}) =>
    ServiceEntity.fake(id: 's1', price: clinicMinor == null ? null : Money(clinicMinor, _egp));

void main() {
  final Map<String, Money> branches = <String, Money>{'b1': Money(12000, _egp)};
  final Map<String, Money> doctors = <String, Money>{'d1': Money(15000, _egp)};

  test('a doctor price wins over the branch and the clinic price', () {
    final AppliedPrice p = PriceResolver.resolve(
      _service(clinicMinor: 10000),
      branchPrices: branches,
      doctorPrices: doctors,
      branchId: 'b1',
      doctorId: 'd1',
    );
    expect(p.reason, PriceReason.doctor);
    expect(p.price?.minor, 15000);
  });

  test('a branch price wins over the clinic price when no doctor price applies', () {
    final AppliedPrice p = PriceResolver.resolve(
      _service(clinicMinor: 10000),
      branchPrices: branches,
      doctorPrices: doctors,
      branchId: 'b1',
      doctorId: 'd2',
    );
    expect(p.reason, PriceReason.branch);
    expect(p.price?.minor, 12000);
  });

  test('the clinic price applies when there is no override', () {
    final AppliedPrice p = PriceResolver.resolve(
      _service(clinicMinor: 10000),
      branchPrices: branches,
      doctorPrices: doctors,
      branchId: 'b2',
    );
    expect(p.reason, PriceReason.clinic);
    expect(p.price?.minor, 10000);
  });

  test('no price anywhere gives none, with no amount', () {
    final AppliedPrice p = PriceResolver.resolve(
      _service(),
      branchPrices: const <String, Money>{},
      doctorPrices: const <String, Money>{},
    );
    expect(p.reason, PriceReason.none);
    expect(p.price, isNull);
  });

  test('a doctor price applies in every branch, including one with its own branch price', () {
    for (final String branch in <String>['b1', 'b2', 'b3']) {
      final AppliedPrice p = PriceResolver.resolve(
        _service(clinicMinor: 10000),
        branchPrices: branches,
        doctorPrices: doctors,
        branchId: branch,
        doctorId: 'd1',
      );
      expect(p.reason, PriceReason.doctor, reason: 'branch $branch');
      expect(p.price?.minor, 15000, reason: 'branch $branch');
    }
  });
}
