import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class MarkRemindedParams extends Equatable {
  const MarkRemindedParams({required this.memberId, required this.today});

  final String memberId;
  final DateTime today;

  @override
  List<Object?> get props => <Object?>[memberId, today];
}

/// Remembers on this PC that [MarkRemindedParams.memberId] has seen today's reminder.
class MarkReminded extends MainUsecase<Unit, MarkRemindedParams> {
  const MarkReminded({required this.repo});

  final LicenceRepository repo;

  @override
  Future<Either<Failure, Unit>> call({required MarkRemindedParams params}) =>
      repo.writeReminded(params.memberId, params.today);
}
