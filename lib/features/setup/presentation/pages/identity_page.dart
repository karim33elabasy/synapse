import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/clinic_rules_sections.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/setup/domain/clinic_identity.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/presentation/widgets/clinic_kind_picker.dart';
import 'package:synapse/features/setup/presentation/widgets/identity_logo_row.dart';

/// Page 1: what patients call the clinic and how they reach it, the country and time, and "What
/// kind of clinic is this?". Saved to the same settings receipts, messages and the top bar use.
class IdentityPage extends StatelessWidget {
  const IdentityPage({required this.status, this.reviewMode = false, super.key});

  final SetupStatus status;
  final bool reviewMode;

  @override
  Widget build(BuildContext context) {
    final ClinicRulesCubit? rules = context.read<ClinicRulesCubit?>();
    return OnlineScope(
      builder: (BuildContext context, bool online) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s24,
        children: <Widget>[
          if (!online)
            Text(
              SettingsStrings.needsInternetHint.tr(),
              style: context.type.body.copyWith(color: context.colors.warning),
            ),
          if (rules != null)
            BlocBuilder<ClinicRulesCubit, ClinicRulesState>(
              buildWhen: (ClinicRulesState a, ClinicRulesState b) =>
                  a.rules?.patientWhatsapp != b.rules?.patientWhatsapp ||
                  (a.rules == null) != (b.rules == null),
              builder: (BuildContext context, ClinicRulesState s) => _IdentityForm(
                // Rebuilt when a save (here or on another PC) changes what is stored.
                key: ValueKey<String>(
                  'setup_identity_${status.clinicName}_${status.clinicPhone}_${status.clinicNameEn}_'
                  '${status.clinicAddress}_${s.rules?.patientWhatsapp}',
                ),
                status: status,
                whatsapp: s.rules?.patientWhatsapp ?? '',
                online: online,
              ),
            ),
          IdentityLogoRow(hasLogo: status.hasLogo, online: online),
          if (rules != null) const _RegionBlock(),
          ClinicKindPicker(selected: status.kind),
        ],
      ),
    );
  }
}

class _IdentityForm extends StatefulWidget {
  const _IdentityForm({
    required this.status,
    required this.whatsapp,
    required this.online,
    super.key,
  });

  final SetupStatus status;
  final String whatsapp;
  final bool online;

  @override
  State<_IdentityForm> createState() => _IdentityFormState();
}

class _IdentityFormState extends State<_IdentityForm> {
  late final TextEditingController _name = TextEditingController(text: widget.status.clinicName);
  late final TextEditingController _nameEn = TextEditingController(
    text: widget.status.clinicNameEn,
  );
  late final TextEditingController _phone = TextEditingController(text: widget.status.clinicPhone);
  late final TextEditingController _address = TextEditingController(
    text: widget.status.clinicAddress,
  );
  late final TextEditingController _whatsapp = TextEditingController(text: widget.whatsapp);
  late bool _sameAsPhone = widget.whatsapp.isEmpty || widget.whatsapp == widget.status.clinicPhone;
  String? _errorField;
  String? _errorKey;
  bool _busy = false;

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _name,
      _nameEn,
      _phone,
      _address,
      _whatsapp,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _err(String field) => _errorField == field ? _errorKey?.tr() : null;

  Future<void> _save() async {
    final String phone = _phone.text.trim();
    final ClinicIdentity id = ClinicIdentity(
      name: _name.text,
      nameEn: _nameEn.text,
      phone: phone,
      address: _address.text,
      // "Same as the phone" only when it is already a full international number.
      whatsapp: _sameAsPhone ? (phone.startsWith('+') ? phone : '') : _whatsapp.text,
    );
    setState(() {
      _busy = true;
      _errorField = null;
    });
    final Either<Failure, Unit> r = await getIt<SaveClinicIdentityUsecase>()(params: id);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    r.fold(
      (Failure f) {
        if (f is ValidationFailure) {
          setState(() {
            _errorField = f.field;
            _errorKey = f.messageKey;
          });
        } else {
          AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
        }
      },
      (_) =>
          AppToast.show(context, message: SetupStrings.identitySaved.tr(), tone: AppTone.success),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppTextField(
          key: const ValueKey<String>('setup_identity_name'),
          controller: _name,
          label: SetupStrings.identityName.tr(),
          description: SetupStrings.identityNameDesc.tr(),
          maxLength: 60,
          errorText: _err('name'),
        ),
        AppTextField(
          key: const ValueKey<String>('setup_identity_name_en'),
          controller: _nameEn,
          label: SetupStrings.identityNameEn.tr(),
          optionalTag: SetupStrings.optional.tr(),
          maxLength: 60,
          ltr: true,
          errorText: _err('name_en'),
        ),
        AppTextField(
          key: const ValueKey<String>('setup_identity_phone'),
          controller: _phone,
          label: SetupStrings.identityPhone.tr(),
          description: SetupStrings.identityPhoneDesc.tr(),
          kind: AppTextFieldKind.phone,
          errorText: _err('phone'),
        ),
        AppTextField(
          key: const ValueKey<String>('setup_identity_address'),
          controller: _address,
          label: SetupStrings.identityAddress.tr(),
          optionalTag: SetupStrings.optional.tr(),
          maxLength: 200,
          errorText: _err('address'),
        ),
        AppCheckbox(
          key: const ValueKey<String>('setup_identity_wa_same'),
          value: _sameAsPhone,
          label: SetupStrings.identityWhatsappSame.tr(),
          onChanged: (bool v) => setState(() => _sameAsPhone = v),
        ),
        if (!_sameAsPhone)
          AppTextField(
            key: const ValueKey<String>('setup_identity_whatsapp'),
            controller: _whatsapp,
            label: SetupStrings.identityWhatsapp.tr(),
            description: SetupStrings.identityWhatsappDesc.tr(),
            placeholder: '+20 10 0000 0000',
            kind: AppTextFieldKind.phone,
            errorText: _err('whatsapp'),
          ),
        AppButton(
          key: const ValueKey<String>('setup_identity_save'),
          label: SetupStrings.identitySave.tr(),
          variant: AppButtonVariant.soft,
          isLoading: _busy,
          onPressed: !widget.online || _busy ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

/// The same Region and calendar form as Settings › Clinic, already filled for the country.
class _RegionBlock extends StatelessWidget {
  const _RegionBlock();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ClinicRulesCubit, ClinicRulesState>(
      builder: (BuildContext context, ClinicRulesState s) {
        final rules = s.rules;
        if (rules == null) {
          return const AppSkeleton(rows: 3);
        }
        return ClinicRegionSection(
          key: ValueKey<String>(
            'setup_region_${rules.country}_${rules.timezone}_${rules.weekStart}_${rules.use24h}_${rules.currency}',
          ),
          rules: rules,
          busy: s.busy,
        );
      },
    );
  }
}
