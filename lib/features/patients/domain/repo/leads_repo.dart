import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/came_from.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';
import 'package:synapse/features/patients/domain/entities/ready_list.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';

/// Leads and the patients they become (specs/016 US2). Everything reads this PC's data; a link is
/// queued with the other changes and sent when the PC is online.
abstract class LeadsRepo {
  /// The lead registered on [phoneInput] (as typed), or null.
  Future<Either<Failure, LeadMatch?>> leadOnPhone({required String phoneInput});

  /// Leads who wrote in the last [days] days and are not being linked already, newest first.
  Future<Either<Failure, List<LeadMatch>>> recentLeads({int days = 30});

  /// Queues "this lead is that patient". Right when this PC is online (sent at once), false when
  /// the link waits for the internet.
  Future<Either<Failure, bool>> linkLead({required LinkLeadParams params});

  /// Whether this PC is connected to the clinic now (a queued link goes at once).
  Future<Either<Failure, bool>> isOnline();

  /// True while a link naming [contactId] (as the lead or the patient) waits to reach the clinic.
  Stream<Either<Failure, bool>> watchLinkWaiting({required String contactId});

  /// How many leads there are (the patients list shows its "Leads" view only when there are some).
  Stream<Either<Failure, int>> watchLeadCount();

  /// How many people each ready list holds (Hot today, Reads but does not answer, Cannot be
  /// reached).
  Stream<Either<Failure, Map<ReadyList, int>>> watchReadyCounts();

  /// Where [contactId] first came from; null when the person is not found.
  Stream<Either<Failure, CameFrom?>> watchCameFrom({required String contactId});
}
