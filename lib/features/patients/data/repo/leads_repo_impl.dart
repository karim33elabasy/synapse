import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/patients/data/datasources/local_leads_datasource.dart';
import 'package:synapse/features/patients/domain/entities/came_from.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';
import 'package:synapse/features/patients/domain/entities/ready_list.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/repo/leads_repo.dart';

class LeadsRepoImpl with RepoExecutor implements LeadsRepo {
  const LeadsRepoImpl({required this.local});

  final LocalLeadsDatasource local;

  @override
  Future<Either<Failure, LeadMatch?>> leadOnPhone({required String phoneInput}) =>
      execute(() => local.leadOnPhone(phoneInput));

  @override
  Future<Either<Failure, List<LeadMatch>>> recentLeads({int days = 30}) =>
      execute(() => local.recentLeads(days));

  @override
  Future<Either<Failure, bool>> linkLead({required LinkLeadParams params}) =>
      execute(() => local.linkLead(leadId: params.leadId, patientId: params.patientId));

  @override
  Future<Either<Failure, bool>> isOnline() => execute(local.isOnline);

  @override
  Stream<Either<Failure, bool>> watchLinkWaiting({required String contactId}) =>
      executeStream(() => local.watchLinkWaiting(contactId));

  @override
  Stream<Either<Failure, int>> watchLeadCount() => executeStream(local.watchLeadCount);

  @override
  Stream<Either<Failure, Map<ReadyList, int>>> watchReadyCounts() =>
      executeStream(local.watchReadyCounts);

  @override
  Stream<Either<Failure, CameFrom?>> watchCameFrom({required String contactId}) =>
      executeStream(() => local.watchCameFrom(contactId));
}
