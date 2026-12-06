import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/visit_strings.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';

/// The first thing missing before the visit can be saved, as a string key ("Pick a service to
/// save"), or null when it can be saved or is only busy or loading (specs/013 FR-022).
/// Follows the same checks as [RecordVisitCubit.canSave], in the order the form is filled.
String? recordSaveReason(RecordVisitCubit cubit) {
  final RecordVisitState s = cubit.state;
  if (cubit.canSave || s.saving || !s.servicesLoaded || !cubit.ready) {
    return null;
  }
  if (s.picked.isEmpty && s.billed.isEmpty && !s.freeFollowUp && !cubit.isFollowUpVisit) {
    return BillingStrings.saveNeedService;
  }
  if (s.rules.visit.diagnosis == DiagnosisRule.required && s.diagnosisMissing) {
    return VisitStrings.dxRequired;
  }
  if (cubit.issues && s.hasMissingPrice) {
    return BillingStrings.saveNeedPrice;
  }
  if (s.picked.any((LineDraft l) => l.site.trim().length > 40)) {
    return BillingStrings.saveSiteTooLong;
  }
  if (cubit.issues && s.discountMissingReason) {
    return BillingStrings.saveNeedDiscountReason;
  }
  if (cubit.issues && s.needsApproval) {
    return BillingStrings.saveNeedApproval;
  }
  return null;
}
