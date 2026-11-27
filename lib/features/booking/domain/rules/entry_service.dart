import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// The one rule that decides the service a visit opens with (review B item 2a.5): used by the booking
/// sheet, the walk-in, arrival and Record visit, so a booking and a walk-in of the same patient are billed
/// the same way.
///
/// [offered] are the doctor's services (`OfferedServices.resolve`: the specialty's minus the doctor's
/// exclusions, plus the doctor's additions). A follow-up opens with the follow-up service unless its fee is
/// the full one (then the consultation); a free follow-up opens with nothing. A service of the doctor's own
/// specialty is preferred; among equals the one listed first (the oldest) wins.
abstract final class EntryService {
  static ServiceEntity? pick({
    required List<ServiceEntity> offered,
    required String? departmentId,
    bool followUp = false,
    FollowUpFee? fee,
  }) {
    if (followUp && fee == FollowUpFee.free) {
      return null;
    }
    ServiceEntity? of(ServiceType t) {
      ServiceEntity? any;
      for (final ServiceEntity s in offered) {
        if (s.serviceType != t || !s.isActive) {
          continue;
        }
        if (s.departmentId == departmentId) {
          return s;
        }
        any ??= s;
      }
      return any;
    }

    final bool reduced = followUp && !(fee?.usesConsultation ?? false);
    return (reduced ? of(ServiceType.followUp) : null) ?? of(ServiceType.consultation);
  }
}
