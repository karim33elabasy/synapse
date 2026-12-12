import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/region/patient_rules.dart';
import 'package:synapse/core/region/region_defaults.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/search/settings_anchor.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_index.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// Settings → Country and patient rules: how this clinic's patient records behave.
class PatientRulesPage extends StatefulWidget {
  const PatientRulesPage({super.key});

  @override
  State<PatientRulesPage> createState() => _PatientRulesPageState();
}

class _PatientRulesPageState extends State<PatientRulesPage> {
  PatientRules? _draft;
  String? _country;
  late final TextEditingController _labelAr = TextEditingController();
  late final TextEditingController _labelEn = TextEditingController();

  /// What the page held before the last country change, for Undo.
  PatientRules? _before;
  String? _beforeCountry;
  String? _changed;
  bool _invalid = false;

  @override
  void dispose() {
    _labelAr.dispose();
    _labelEn.dispose();
    super.dispose();
  }

  void _adopt(PatientRules rules, String country) {
    _draft = rules;
    _country = country;
    // The fields always show the name in use: the clinic's own, else the country's, so none is ever empty.
    final CountryProfile profile = CountryProfile.of(country);
    _labelAr.text = rules.nationalIdLabelAr ?? profile.nationalId.labelAr;
    _labelEn.text = rules.nationalIdLabelEn ?? profile.nationalId.labelEn;
  }

  void _edit(PatientRules Function(PatientRules) change) {
    setState(() {
      _draft = change(_draft!);
      _invalid = false;
    });
  }

  /// Null for an empty field or the country's own word (nothing to override).
  String? _clean(String raw, String countryDefault) {
    final String t = raw.trim();
    return t.isEmpty || t == countryDefault ? null : t;
  }

  void _pickCountry(String code) {
    final PatientRules current = _draft!;
    final PatientRules next = PatientRules.defaultsFor(code);
    final CountryProfile profile = CountryProfile.of(code);
    final String lang = Localizations.localeOf(context).languageCode;
    final String idLabel = next.labelFor(lang, profile);
    setState(() {
      _before = current;
      _beforeCountry = _country;
      _changed = PatientsStrings.rulesChanged.tr(
        args: <String>['$idLabel · ${PatientsStrings.rulesAdultAge.tr()} ${next.adultAge}'],
      );
      _adopt(next, code);
      _invalid = false;
    });
  }

  void _undo() {
    final PatientRules? before = _before;
    final String? country = _beforeCountry;
    if (before == null || country == null) return;
    setState(() {
      _adopt(before, country);
      _before = null;
      _beforeCountry = null;
      _changed = null;
    });
  }

  void _save(BuildContext context) {
    final CountryProfile profile = CountryProfile.of(_country!);
    final PatientRules d = _draft!;
    // Built whole (not copyWith): a label back at the country's word clears the override.
    final PatientRules rules = PatientRules(
      adultAge: d.adultAge,
      nationalIdLabelAr: _clean(_labelAr.text, profile.nationalId.labelAr),
      nationalIdLabelEn: _clean(_labelEn.text, profile.nationalId.labelEn),
      nationalIdCheck: d.nationalIdCheck,
      hijri: d.hijri,
      payerKinds: d.payerKinds,
      pregnancyRecheckMonths: d.pregnancyRecheckMonths,
      heardFrom: d.heardFrom,
    );
    if (PatientRules.validate(rules.toMap()) != null) {
      setState(() => _invalid = true);
      return;
    }
    context.read<ClinicRulesCubit>().save(<String, dynamic>{
      'country': _country,
      'patients': rules.toMap(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.all(AppSizes.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppPageHeader(
            leading: AppIconButton(
              key: const ValueKey<String>('back_to_settings'),
              icon: AppIcons.back(context),
              tooltip: CommonStrings.back.tr(),
              onPressed: () => context.go(AppRoutes.settings),
            ),
            title: PatientsStrings.rulesTitle.tr(),
          ),
          const SizedBox(height: AppSizes.s16),
          Expanded(
            child: BlocConsumer<ClinicRulesCubit, ClinicRulesState>(
              listenWhen: (ClinicRulesState a, ClinicRulesState b) =>
                  a.saved != b.saved || a.failure != b.failure,
              listener: (BuildContext context, ClinicRulesState s) {
                if (s.failure != null) {
                  AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger);
                } else if (s.saved > 0) {
                  AppToast.show(context, message: PatientsStrings.rulesSaved.tr());
                }
              },
              builder: (BuildContext context, ClinicRulesState s) {
                final ClinicRules? rules = s.rules;
                if (rules == null) {
                  if (s.failure != null) {
                    return AppErrorState(
                      message: s.failure!.messageKey.tr(),
                      retryLabel: SyncStrings.retry.tr(),
                      onRetry: () => context.read<ClinicRulesCubit>().start(),
                    );
                  }
                  return const AppSkeleton();
                }
                if (_draft == null) _adopt(rules.patients, rules.country);
                return OnlineScope(
                  builder: (BuildContext context, bool online) {
                    final bool canSave = online && LicenceWriteScope.canWrite(context) && !s.busy;
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSizes.s16,
                        children: <Widget>[
                          SettingsAnchor(
                            id: SettingsAnchors.rulesCountry,
                            child: _countrySection(context),
                          ),
                          SettingsAnchor(
                            id: SettingsAnchors.rulesIdCheck,
                            child: _idSection(context),
                          ),
                          SettingsAnchor(
                            id: SettingsAnchors.rulesDates,
                            child: _datesSection(context),
                          ),
                          SettingsAnchor(
                            id: SettingsAnchors.rulesLists,
                            child: _listsSection(context),
                          ),
                          if (_invalid)
                            Text(
                              PatientsStrings.invalidRules.tr(),
                              style: context.type.body.copyWith(color: c.danger),
                            ),
                          if (!online)
                            Text(
                              SettingsStrings.needsInternetHint.tr(),
                              style: context.type.body.copyWith(color: c.warning),
                            ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: AppButton(
                              key: const ValueKey<String>('rules_save'),
                              label: SettingsStrings.regionSave.tr(),
                              isLoading: s.busy,
                              onPressed: canSave ? () => _save(context) : null,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _countrySection(BuildContext context) {
    final AppColors c = context.colors;
    final String country = _country!;
    final String? example = CountryProfile.of(country).nationalId.example;
    return AppSection(
      title: PatientsStrings.rulesCountry.tr(),
      icon: AppIcons.branch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSelect<String>(
            key: const ValueKey<String>('rules_country'),
            label: PatientsStrings.rulesCountry.tr(),
            help: SettingsStrings.infoRulesCountry.tr(),
            description: SettingsStrings.descRulesCountry.tr(),
            placeholder: PatientsStrings.rulesCountry.tr(),
            items: <String>{...RegionDefaults.markets, country}.toList(),
            labelOf: (String code) => RegionDefaults.markets.contains(code)
                ? 'settings.region.countries.$code'.tr()
                : code,
            value: country,
            onChanged: _pickCountry,
          ),
          if (_changed != null)
            Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                Expanded(
                  child: Text(_changed!, style: context.type.body.copyWith(color: c.textMuted)),
                ),
                AppButton(
                  key: const ValueKey<String>('rules_undo'),
                  label: PatientsStrings.rulesUndo.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: _undo,
                ),
              ],
            ),
          if (example != null)
            Text(
              PatientsStrings.rulesExample.tr(args: <String>[example]),
              style: context.type.body.copyWith(color: c.textMuted),
              textDirection: ui.TextDirection.ltr,
            ),
        ],
      ),
    );
  }

  Widget _idSection(BuildContext context) {
    final AppColors c = context.colors;
    final PatientRules rules = _draft!;
    final CountryProfile profile = CountryProfile.of(_country!);
    final String? example = profile.nationalId.example;
    final bool exampleOk =
        example == null ||
        NationalIdCheck.check(example, profile.nationalId, rules.nationalIdCheck).isOk;
    return AppSection(
      title: PatientsStrings.rulesIdCheck.tr(),
      help: SettingsStrings.infoIdCheck.tr(),
      description: SettingsStrings.descIdCheck.tr(),
      icon: AppIcons.privacy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSegmented<NationalIdMode>(
            key: const ValueKey<String>('rules_id_mode'),
            segments: <AppSegment<NationalIdMode>>[
              AppSegment<NationalIdMode>(
                value: NationalIdMode.off,
                label: PatientsStrings.rulesOff.tr(),
              ),
              AppSegment<NationalIdMode>(
                value: NationalIdMode.loose,
                label: PatientsStrings.rulesWarn.tr(),
              ),
              AppSegment<NationalIdMode>(
                value: NationalIdMode.strict,
                label: PatientsStrings.rulesStrict.tr(),
              ),
              AppSegment<NationalIdMode>(
                value: NationalIdMode.required,
                label: PatientsStrings.rulesRequired.tr(),
              ),
            ],
            value: rules.nationalIdCheck,
            onChanged: (NationalIdMode m) =>
                _edit((PatientRules r) => r.copyWith(nationalIdCheck: m)),
          ),
          if (!exampleOk)
            Text(
              PatientsStrings.invalidRules.tr(),
              style: context.type.body.copyWith(color: c.warning),
            ),
          AppTextField(
            controller: _labelAr,
            label: '${PatientsStrings.rulesIdLabel.tr()} (ع)',
            help: SettingsStrings.infoIdLabel.tr(),
            description: SettingsStrings.descIdLabel.tr(),
            maxLength: 40,
          ),
          AppTextField(
            controller: _labelEn,
            label: '${PatientsStrings.rulesIdLabel.tr()} (EN)',
            help: SettingsStrings.infoIdLabel.tr(),
            description: SettingsStrings.descIdLabel.tr(),
            maxLength: 40,
            ltr: true,
          ),
        ],
      ),
    );
  }

  Widget _datesSection(BuildContext context) {
    final PatientRules rules = _draft!;
    return AppSection(
      title: PatientsStrings.rulesAdultAge.tr(),
      icon: AppIcons.pulse,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSelect<int>(
            key: const ValueKey<String>('rules_adult_age'),
            label: PatientsStrings.rulesAdultAge.tr(),
            help: SettingsStrings.infoAdultAge.tr(),
            description: SettingsStrings.descAdultAge.tr(),
            placeholder: PatientsStrings.rulesAdultAge.tr(),
            items: <int>[for (int a = 15; a <= 21; a++) a],
            labelOf: (int a) => '$a',
            value: rules.adultAge,
            onChanged: (int a) => _edit((PatientRules r) => r.copyWith(adultAge: a)),
          ),
          AppSegmented<bool>(
            key: const ValueKey<String>('rules_hijri'),
            label: PatientsStrings.rulesHijri.tr(),
            help: SettingsStrings.infoHijri.tr(),
            description: SettingsStrings.descHijri.tr(),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: true, label: PatientsStrings.switchOn.tr()),
              AppSegment<bool>(value: false, label: PatientsStrings.switchOff.tr()),
            ],
            value: rules.hijri,
            onChanged: (bool v) => _edit((PatientRules r) => r.copyWith(hijri: v)),
          ),
          AppSelect<int>(
            key: const ValueKey<String>('rules_pregnancy'),
            label: PatientsStrings.rulesPregnancyAfter.tr(),
            help: SettingsStrings.infoPregnancy.tr(),
            description: SettingsStrings.descPregnancy.tr(),
            placeholder: PatientsStrings.rulesPregnancyAfter.tr(),
            items: <int>[for (int m = 6; m <= 12; m++) m],
            labelOf: (int m) => '$m',
            value: rules.pregnancyRecheckMonths,
            onChanged: (int m) => _edit((PatientRules r) => r.copyWith(pregnancyRecheckMonths: m)),
          ),
        ],
      ),
    );
  }

  Widget _listsSection(BuildContext context) {
    final PatientRules rules = _draft!;
    return AppSection(
      title: PatientsStrings.rulesPayerKinds.tr(),
      help: SettingsStrings.infoPayerKinds.tr(),
      description: SettingsStrings.descPayerKinds.tr(),
      icon: AppIcons.wallet,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          for (final String kind in PatientRules.allPayerKinds)
            AppCheckbox(
              key: ValueKey<String>('rules_payer_$kind'),
              value: rules.payerKinds.contains(kind),
              label: _payerLabel(kind).tr(),
              onChanged: (bool on) => _edit((PatientRules r) {
                final List<String> next = <String>[
                  for (final String k in PatientRules.allPayerKinds)
                    if (k == kind ? on : r.payerKinds.contains(k)) k,
                ];
                // At least one kind must stay on.
                return next.isEmpty ? r : r.copyWith(payerKinds: next);
              }),
            ),
          const SizedBox(height: AppSizes.s8),
          AppInfoLabel(
            label: PatientsStrings.rulesHeardList.tr(),
            help: SettingsStrings.infoHeardFrom.tr(),
            description: SettingsStrings.descHeardFrom.tr(),
            style: context.type.bodyStrong,
          ),
          for (final String h in PatientRules.allHeardFrom)
            AppCheckbox(
              key: ValueKey<String>('rules_heard_$h'),
              value: rules.heardFrom.contains(h),
              label: _heardLabel(h).tr(),
              onChanged: (bool on) => _edit((PatientRules r) {
                final List<String> next = <String>[
                  for (final String k in PatientRules.allHeardFrom)
                    if (k == h ? on : r.heardFrom.contains(k)) k,
                ];
                return r.copyWith(heardFrom: next);
              }),
            ),
        ],
      ),
    );
  }

  static String _payerLabel(String kind) => switch (kind) {
    'insurance' => PatientsStrings.payerInsurance,
    'company' => PatientsStrings.payerCompany,
    'syndicate' => PatientsStrings.payerSyndicate,
    _ => PatientsStrings.payerGovernment,
  };

  static String _heardLabel(String key) => switch (key) {
    'walk_in' => PatientsStrings.heardWalkIn,
    'referral' => PatientsStrings.heardReferral,
    'ad' => PatientsStrings.heardAd,
    'website' => PatientsStrings.heardWebsite,
    _ => PatientsStrings.heardOther,
  };
}
