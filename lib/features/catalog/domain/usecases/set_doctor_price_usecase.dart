import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';

/// A doctor's own price of a service (specs/003 T089, specs/012 T041), mirroring
/// [SetBranchPriceUsecase]: an `item_prices` row with the doctor and no branch, a soft delete for
/// a removal (null), and a `price_changes` row with the old and new price. Needs catalog.manage,
/// not doctors.manage; a price is never negative.
class SetDoctorPriceUsecase extends MainUsecase<Unit, SetDoctorPriceParams> {
  const SetDoctorPriceUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetDoctorPriceParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if ((params.newMinor ?? 0) < 0) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'price', messageKey: CatalogStrings.priceNegative),
      );
    }
    return repo.setDoctorPrice(params: params);
  }
}
