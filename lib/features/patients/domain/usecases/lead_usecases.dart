import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/inbox/domain/rules/name_match.dart';
import 'package:synapse/features/patients/domain/entities/came_from.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';
import 'package:synapse/features/patients/domain/entities/ready_list.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/repo/leads_repo.dart';

/// The lead on the phone being typed at the desk; null when none (or the number is not complete).
class FindLeadOnPhoneUsecase extends MainUsecase<LeadMatch?, String> {
  const FindLeadOnPhoneUsecase({required this.repo});

  final LeadsRepo repo;

  @override
  Future<Either<Failure, LeadMatch?>> call({required String params}) async {
    if (PhoneUtil.parse(params) == null) {
      return const Right<Failure, LeadMatch?>(null);
    }
    return repo.leadOnPhone(phoneInput: params);
  }
}

/// "Is this the same person?": up to three leads who wrote in the last 30 days with a name like
/// [params] (the typed name), best first. Only ever a suggestion (research R18).
class SimilarLeadsUsecase extends MainUsecase<List<LeadMatch>, String> {
  const SimilarLeadsUsecase({required this.repo});

  final LeadsRepo repo;

  /// How far back a lead counts as "wrote recently".
  static const int days = 30;

  @override
  Future<Either<Failure, List<LeadMatch>>> call({required String params}) async {
    if (NameMatcher.normalise(params).isEmpty) {
      return const Right<Failure, List<LeadMatch>>(<LeadMatch>[]);
    }
    final Either<Failure, List<LeadMatch>> leads = await repo.recentLeads(days: days);
    return leads.map((List<LeadMatch> all) {
      final Map<String, LeadMatch> byId = <String, LeadMatch>{
        for (final LeadMatch l in all) l.id: l,
      };
      return <LeadMatch>[
        for (final NameMatch m in NameMatcher.rank(params, <NameCandidate>[
          for (final LeadMatch l in all) NameCandidate(id: l.id, name: l.name),
        ]))
          byId[m.candidate.id]!,
      ];
    });
  }
}

/// The lead joins the patient. Queued like any other change; true when the PC is online now.
class LinkLeadUsecase extends MainUsecase<bool, LinkLeadParams> {
  const LinkLeadUsecase({required this.repo});

  final LeadsRepo repo;

  @override
  Future<Either<Failure, bool>> call({required LinkLeadParams params}) async {
    if (params.leadId == params.patientId) {
      return const Left<Failure, bool>(NotFoundFailure());
    }
    return repo.linkLead(params: params);
  }
}

/// Whether a link made now reaches the clinic at once (the PC is online).
class LinkGoesNowUsecase extends MainUsecase<bool, NoParams> {
  const LinkGoesNowUsecase({required this.repo});

  final LeadsRepo repo;

  @override
  Future<Either<Failure, bool>> call({required NoParams params}) => repo.isOnline();
}

/// "Will link when online" while a link of this person waits.
class WatchLeadLinkWaitingUsecase extends StreamUsecase<bool, String> {
  const WatchLeadLinkWaitingUsecase({required this.repo});

  final LeadsRepo repo;

  @override
  Stream<Either<Failure, bool>> call({required String params}) =>
      repo.watchLinkWaiting(contactId: params);
}

/// How many leads there are (the patients list's "Leads" view).
class WatchLeadCountUsecase extends StreamUsecase<int, NoParams> {
  const WatchLeadCountUsecase({required this.repo});

  final LeadsRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchLeadCount();
}

/// The profile's "Came from".
class WatchCameFromUsecase extends StreamUsecase<CameFrom?, String> {
  const WatchCameFromUsecase({required this.repo});

  final LeadsRepo repo;

  @override
  Stream<Either<Failure, CameFrom?>> call({required String params}) =>
      repo.watchCameFrom(contactId: params);
}

/// How many people each ready list holds (specs/016 T041).
class WatchReadyCountsUsecase extends StreamUsecase<Map<ReadyList, int>, NoParams> {
  const WatchReadyCountsUsecase({required this.repo});

  final LeadsRepo repo;

  @override
  Stream<Either<Failure, Map<ReadyList, int>>> call({required NoParams params}) =>
      repo.watchReadyCounts();
}
