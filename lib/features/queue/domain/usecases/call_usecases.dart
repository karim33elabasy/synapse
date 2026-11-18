import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/repo/call_info_repo.dart';

/// The patient, doctor and room of a ticket just sent in, for the call bar.
class LoadCallInfoUsecase extends MainUsecase<CallInfo, TicketEntity> {
  const LoadCallInfoUsecase({required this.repo});

  final CallInfoRepo repo;

  @override
  Future<Either<Failure, CallInfo>> call({required TicketEntity params}) => repo.load(params);
}
