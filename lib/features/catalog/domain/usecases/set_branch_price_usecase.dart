import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';

/// A branch's own price of a service (specs/003 T112). Needs catalog.manage; a price is never negative.
class SetBranchPriceUsecase extends MainUsecase<Unit, SetBranchPriceParams> {
  const SetBranchPriceUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetBranchPriceParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if ((params.newMinor ?? 0) < 0) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'price', messageKey: CatalogStrings.priceNegative),
      );
    }
    return repo.setBranchPrice(params: params);
  }
}
