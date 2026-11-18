import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// Reads what the call bar says about a patient sent in (local data only).
abstract class CallInfoRepo {
  Future<Either<Failure, CallInfo>> load(TicketEntity ticket);
}
