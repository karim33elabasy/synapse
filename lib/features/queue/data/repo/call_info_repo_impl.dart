import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/queue/data/datasources/local_call_info_datasource.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/repo/call_info_repo.dart';

class CallInfoRepoImpl with RepoExecutor implements CallInfoRepo {
  const CallInfoRepoImpl({required this.datasource});

  final LocalCallInfoDatasource datasource;

  @override
  Future<Either<Failure, CallInfo>> load(TicketEntity ticket) =>
      execute(() => datasource.load(ticket));
}
