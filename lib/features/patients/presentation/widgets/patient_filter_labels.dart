import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_labels.dart';

/// String key of an order.
String patientSortKey(PatientSort s) => switch (s) {
  PatientSort.recent => PatientsStrings.sortRecent,
  PatientSort.name => PatientsStrings.sortName,
  PatientSort.newest => PatientsStrings.sortNewest,
  PatientSort.lastVisit => PatientsStrings.sortLastVisit,
  PatientSort.balance => PatientsStrings.sortBalance,
  PatientSort.hottest => InboxStrings.temperatureSortHottest,
};

/// The words for a "heard from" key; a key the app does not know is shown as stored.
String heardFromLabel(String key) => switch (key) {
  'walk_in' => PatientsStrings.heardWalkIn.tr(),
  'referral' => PatientsStrings.heardReferral.tr(),
  'ad' => PatientsStrings.heardAd.tr(),
  'website' || 'form' => PatientsStrings.heardWebsite.tr(),
  'other' => PatientsStrings.heardOther.tr(),
  'import' => PatientsStrings.heardImport.tr(),
  _ => key,
};

String _genderLabel(String g) =>
    g == 'male' ? PatientsStrings.genderMale.tr() : PatientsStrings.genderFemale.tr();

/// One removable chip above the list: its words and the filter without it.
class ActiveFilterChip {
  const ActiveFilterChip({required this.id, required this.label, required this.without});

  /// Stable key for tests and focus (`gender`, `tag_all_<id>`...).
  final String id;
  final String label;
  final PatientFilter without;
}

String _lv(String labelKey, String value) =>
    PatientsStrings.chipLabelValue.tr(args: <String>[labelKey.tr(), value]);

String _range(DateTime? from, DateTime? to, String lang) {
  if (from != null && to != null) {
    return PatientsStrings.chipDateRange.tr(
      args: <String>[AppFormat.date(from, lang), AppFormat.date(to, lang)],
    );
  }
  if (from != null) {
    return PatientsStrings.chipDateFrom.tr(args: <String>[AppFormat.date(from, lang)]);
  }
  return PatientsStrings.chipDateTo.tr(args: <String>[AppFormat.date(to!, lang)]);
}

String _nameOf(List<FilterOption>? list, String id, String lang) {
  for (final FilterOption o in list ?? const <FilterOption>[]) {
    if (o.id == id) {
      return o.nameFor(lang);
    }
  }
  return AppFormat.emptyValue;
}

/// Every filter that is on, as chips (each tag and alert kind is its own chip).
List<ActiveFilterChip> activeFilterChips(PatientFilter f, PatientFilterOptions? o, String lang) {
  final List<ActiveFilterChip> out = <ActiveFilterChip>[];
  void add(String id, String label, PatientFilter without) =>
      out.add(ActiveFilterChip(id: id, label: label, without: without));

  if (f.gender != null) {
    add('gender', _genderLabel(f.gender!), f.copyWith(gender: () => null));
  }
  if (f.ageFrom != null || f.ageTo != null) {
    final String label = f.ageFrom != null && f.ageTo != null
        ? PatientsStrings.chipAgeRange.tr(args: <String>['${f.ageFrom}', '${f.ageTo}'])
        : f.ageFrom != null
        ? PatientsStrings.chipAgeFrom.tr(args: <String>['${f.ageFrom}'])
        : PatientsStrings.chipAgeTo.tr(args: <String>['${f.ageTo}']);
    add(
      'age',
      label,
      f.copyWith(ageFrom: () => null, ageTo: () => null, includeEstimatedAge: true),
    );
    if (!f.includeEstimatedAge) {
      add('age_known', PatientsStrings.chipAgeKnown.tr(), f.copyWith(includeEstimatedAge: true));
    }
  }
  if (f.area != null) {
    add('area', _lv(PatientsStrings.fieldArea, f.area!), f.copyWith(area: () => null));
  }
  if (f.source != null) {
    add(
      'source',
      _lv(PatientsStrings.heardFrom, heardFromLabel(f.source!)),
      f.copyWith(source: () => null),
    );
  }
  if (f.firstBranchId != null) {
    add(
      'branch',
      _lv(PatientsStrings.filterFirstBranch, _nameOf(o?.branches, f.firstBranchId!, lang)),
      f.copyWith(firstBranchId: () => null),
    );
  }
  String tagName(String id) {
    for (final TagEntity t in o?.tags ?? const <TagEntity>[]) {
      if (t.id == id) {
        return TagLabels.name(t, lang);
      }
    }
    final String? key = ComputedTags.keyOf(id);
    final String? word = key == null ? null : ComputedTags.nameKey(key);
    return word?.tr() ?? AppFormat.emptyValue;
  }

  for (final (String part, String word, Set<String> ids) in <(String, String, Set<String>)>[
    ('all', TagStrings.filterHasAll, f.tags.all),
    ('any', TagStrings.filterHasAny, f.tags.any),
    ('none', TagStrings.filterHasNone, f.tags.none),
  ]) {
    for (final String id in ids) {
      add('tag_${part}_$id', _lv(word, tagName(id)), f.copyWith(tags: f.tags.without(id)));
    }
  }
  for (final AlertKind k in f.alertKinds) {
    add(
      'alert_${k.value}',
      alertKindLabel(k).tr(),
      f.copyWith(alertKinds: <AlertKind>{...f.alertKinds}..remove(k)),
    );
  }
  if (f.payerId != null) {
    final String p = f.payerId!;
    final String label = p == PatientFilter.anyPayer
        ? PatientsStrings.filterPayerAny.tr()
        : p == PatientFilter.noPayer
        ? PatientsStrings.payerNone.tr()
        : _lv(PatientsStrings.payerTitle, _nameOf(o?.payers, p, lang));
    add('payer', label, f.copyWith(payerId: () => null));
  }
  if (f.leadsOnly) {
    add('leads', PatientsStrings.viewLeads.tr(), f.copyWith(leadsOnly: false));
  }
  if (f.plan != null) {
    add(
      'plan',
      _lv(
        PatientsStrings.filterPlan,
        (f.plan == PlanFilter.proposed
                ? PatientsStrings.filterPlanProposed
                : PatientsStrings.filterPlanUnfinished)
            .tr(),
      ),
      f.copyWith(plan: () => null),
    );
  }
  for (final PersonStage s in f.stages) {
    add(
      'stage_${s.value}',
      _lv(PatientsStrings.filterStage, personStageLabel(s).tr()),
      f.copyWith(stages: <PersonStage>{...f.stages}..remove(s)),
    );
  }
  if (f.incompleteOnly) {
    add('incomplete', PatientsStrings.filterIncomplete.tr(), f.copyWith(incompleteOnly: false));
  }
  if (f.lastVisitFrom != null || f.lastVisitTo != null) {
    add(
      'last_visit',
      _lv(PatientsStrings.chipLastVisit, _range(f.lastVisitFrom, f.lastVisitTo, lang)),
      f.copyWith(lastVisitFrom: () => null, lastVisitTo: () => null),
    );
  }
  if (f.notSeenMonths != null) {
    add(
      'not_seen',
      PatientsStrings.chipNotSeen.tr(args: <String>['${f.notSeenMonths}']),
      f.copyWith(notSeenMonths: () => null),
    );
  }
  if (f.doctorId != null) {
    add(
      'doctor',
      _lv(PatientsStrings.filterDoctor, _nameOf(o?.doctors, f.doctorId!, lang)),
      f.copyWith(doctorId: () => null),
    );
  }
  if (f.departmentId != null) {
    add(
      'specialty',
      _lv(PatientsStrings.filterSpecialty, _nameOf(o?.departments, f.departmentId!, lang)),
      f.copyWith(departmentId: () => null),
    );
  }
  if (f.diagnosisId != null) {
    add(
      'diagnosis',
      _lv(PatientsStrings.filterDiagnosis, _nameOf(o?.diagnoses, f.diagnosisId!, lang)),
      f.copyWith(diagnosisId: () => null),
    );
  }
  if (f.minVisits != null) {
    add(
      'min_visits',
      PatientsStrings.chipMinVisits.tr(args: <String>['${f.minVisits}']),
      f.copyWith(minVisits: () => null),
    );
  }
  if (f.registeredFrom != null || f.registeredTo != null) {
    add(
      'registered',
      _lv(PatientsStrings.chipRegistered, _range(f.registeredFrom, f.registeredTo, lang)),
      f.copyWith(registeredFrom: () => null, registeredTo: () => null),
    );
  }
  if (f.booking != null) {
    add(
      'booking',
      f.booking == BookingFilter.hasUpcoming
          ? PatientsStrings.filterBookingHas.tr()
          : PatientsStrings.filterBookingNone.tr(),
      f.copyWith(booking: () => null),
    );
  }
  if (f.minNoShows != null) {
    add(
      'no_shows',
      PatientsStrings.chipMinNoShows.tr(args: <String>['${f.minNoShows}']),
      f.copyWith(minNoShows: () => null),
    );
  }
  if (f.money != null) {
    final int? more = f.owesMoreThanMinor;
    final String label = f.money == MoneyFilter.credit
        ? PatientsStrings.filterCredit.tr()
        : more != null && more > 0
        ? PatientsStrings.chipOwesMore.tr(
            args: <String>[MoneyFormat.amount(Money(more, CurrencyCode.of(o?.currency ?? 'EGP')))],
          )
        : PatientsStrings.filterOwes.tr();
    add('money', label, f.copyWith(money: () => null, owesMoreThanMinor: () => null));
  }
  return out;
}
