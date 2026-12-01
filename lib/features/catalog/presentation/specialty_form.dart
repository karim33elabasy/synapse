import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/region/online_preset_remote.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/strings/online_booking_strings.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/presentation/widgets/follow_up_fields.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/settings/presentation/booking_policies/online_booking_dialog.dart';

/// Saves a specialty; the id on success.
typedef SaveSpecialty = Future<Either<Failure, String>> Function(SaveDepartmentParams params);

/// After the specialty is saved: its consultation price (null: unchanged) and its follow-up rule (review B
/// item 2). [followUpChanged] is false when the rule was left as it was.
typedef SaveSpecialtyExtras =
    Future<Failure?> Function(
      String departmentId,
      String name, {
      Money? consultPrice,
      required bool followUpChanged,
      FollowUpPolicy? followUp,
    });

/// The ONE specialty form (review B item 2): the doctor form, the service form, the catalog and
/// Settings / setup "Other" all use it. The Arabic name is required, the English one optional, and
/// the colour is the swatch row (pre-chosen). Returns the saved specialty with the names typed, so
/// the picker that opened it shows the real name at once (the live list follows).
Future<DepartmentEntity?> showSpecialtyForm(
  BuildContext context, {
  required SaveSpecialty save,
  required CurrentMember? member,
  DepartmentEntity? existing,
  int colorIndex = 0,
  SaveSpecialtyExtras? saveExtras,
  CurrencyCode? currency,
  Money? consultPrice,
}) {
  return showAppDialog<DepartmentEntity>(
    context,
    builder: (BuildContext _) => _SpecialtyForm(
      save: save,
      member: member,
      existing: existing,
      colorIndex: existing?.colorIndex ?? colorIndex,
      saveExtras: saveExtras,
      currency: currency,
      consultPrice: consultPrice,
    ),
  );
}

class _SpecialtyForm extends StatefulWidget {
  const _SpecialtyForm({
    required this.save,
    required this.member,
    required this.colorIndex,
    this.existing,
    this.saveExtras,
    this.currency,
    this.consultPrice,
  });

  final SaveSpecialty save;

  /// Saves the consultation price and the follow-up rule; null hides both (no catalog rights here).
  final SaveSpecialtyExtras? saveExtras;
  final CurrencyCode? currency;

  /// The consultation's clinic price today (null: none yet).
  final Money? consultPrice;
  final CurrentMember? member;
  final DepartmentEntity? existing;
  final int colorIndex;

  @override
  State<_SpecialtyForm> createState() => _SpecialtyFormState();
}

class _SpecialtyFormState extends State<_SpecialtyForm> {
  late final TextEditingController _ar = TextEditingController(
    text: widget.existing?.nameI18n['ar'] ?? widget.existing?.name ?? '',
  );
  late final TextEditingController _en = TextEditingController(
    text: widget.existing?.nameI18n['en'] ?? '',
  );
  late int _color = widget.colorIndex;
  late Money? _price = widget.consultPrice;
  late FollowUpPolicy? _followUp = FollowUpPolicy.fromMap(widget.existing?.followUp);
  bool _followUpTouched = false;
  bool _followUpValid = true;
  bool _busy = false;
  bool _arMissing = false;
  Failure? _failure;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String ar = _ar.text.trim();
    final String en = _en.text.trim();
    if (ar.isEmpty) {
      setState(() => _arMissing = true);
      return;
    }
    final Map<String, String> names = <String, String>{
      ...?widget.existing?.nameI18n,
      'ar': ar,
      if (en.isNotEmpty) 'en': en,
    };
    if (en.isEmpty) {
      names.remove('en');
    }
    setState(() {
      _busy = true;
      _failure = null;
      _arMissing = false;
    });
    final Either<Failure, String> r = await widget.save(
      SaveDepartmentParams(
        id: widget.existing?.id,
        name: ar,
        nameI18n: names,
        colorIndex: _color,
        member: widget.member,
      ),
    );
    if (!mounted) {
      return;
    }
    final String? savedId = r.fold((_) => null, (String id) => id);
    final SaveSpecialtyExtras? extras = widget.saveExtras;
    if (savedId != null && extras != null) {
      final bool priceChanged = _price != null && _price != widget.consultPrice;
      if (priceChanged || (_followUpTouched && _followUpValid)) {
        final Failure? f = await extras(
          savedId,
          ar,
          consultPrice: priceChanged ? _price : null,
          followUpChanged: _followUpTouched && _followUpValid,
          followUp: _followUp,
        );
        if (!mounted) {
          return;
        }
        if (f != null) {
          setState(() {
            _busy = false;
            _failure = f;
          });
          return;
        }
      }
    }
    r.fold(
      (Failure f) => setState(() {
        _busy = false;
        _failure = f;
      }),
      (String id) => Navigator.of(context).pop(
        DepartmentEntity(
          id: id,
          name: ar,
          nameI18n: names,
          colorIndex: _color,
          isActive: widget.existing?.isActive ?? true,
          presetKey: widget.existing?.presetKey,
          followUp: _followUpTouched ? _followUp?.toMap() : widget.existing?.followUp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title:
          (widget.existing == null
                  ? CatalogStrings.newSpecialty
                  : CatalogStrings.editSpecialtyTitle)
              .tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          if (_failure != null)
            AppStatusChip(label: _failure!.messageKey.tr(), tone: AppTone.danger),
          AppTextField(
            key: const ValueKey<String>('specialty_name'),
            controller: _ar,
            label: CatalogStrings.specialtyNameAr.tr(),
            help: CatalogStrings.infoSpecialtyName.tr(),
            description: CatalogStrings.descSpecialtyName.tr(),
            errorText: _arMissing ? CatalogStrings.specialtyNameArNeeded.tr() : null,
            autofocus: true,
            onSubmitted: (_) => unawaited(_save()),
          ),
          AppTextField(
            key: const ValueKey<String>('specialty_other_name'),
            controller: _en,
            label: CatalogStrings.specialtyNameEn.tr(),
            help: CatalogStrings.infoOtherName.tr(),
            ltr: true,
            onSubmitted: (_) => unawaited(_save()),
          ),
          SpecialtyColorPicker(
            key: const ValueKey<String>('specialty_color'),
            value: _color,
            onChanged: (int c) => setState(() => _color = c),
          ),
          if (widget.saveExtras != null && widget.currency != null) ...<Widget>[
            AppMoneyField(
              key: const ValueKey<String>('specialty_consult_price'),
              currency: widget.currency!,
              initial: widget.consultPrice,
              label: CatalogStrings.specialtyConsultPrice.tr(),
              help: CatalogStrings.infoSpecialtyConsultPrice.tr(),
              description: CatalogStrings.descSpecialtyConsultPrice.tr(),
              onChanged: (Money? m) => _price = m,
            ),
            FollowUpFields(
              key: const ValueKey<String>('specialty_follow_up'),
              initial: _followUp,
              inheritLabel: BookingStrings.fuInheritClinic.tr(),
              enabled: !_busy,
              onChanged: (FollowUpPolicy? p, {required bool valid}) {
                _followUp = p;
                _followUpValid = valid;
                _followUpTouched = true;
              },
            ),
          ],
          // Specs/024 US8: the specialty's online booking (saved at once, online), for a saved specialty.
          if (widget.existing != null && getIt.isRegistered<PolicyRepository>())
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('specialty_online_booking'),
                label: OnlineBookingStrings.obTitle.tr(),
                variant: AppButtonVariant.secondary,
                icon: AppIcons.calendar,
                onPressed: () => unawaited(
                  showSpecialtyOnlineBooking(
                    context,
                    departmentId: widget.existing!.id,
                    repo: getIt<PolicyRepository>(),
                    db: getIt<AppDatabase>(),
                    canEdit: widget.member?.can(Permission.bookingOnlineSettings) ?? false,
                    presets: getIt.isRegistered<OnlinePresetRemote>()
                        ? getIt<OnlinePresetRemote>()
                        : null,
                  ),
                ),
              ),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('specialty_save'),
          label: CatalogStrings.saveSpecialty.tr(),
          isLoading: _busy,
          onPressed: _busy ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

/// The specialty colours as round swatches; the chosen one has a ring and a check.
class SpecialtyColorPicker extends StatelessWidget {
  const SpecialtyColorPicker({required this.value, required this.onChanged, super.key});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: CatalogStrings.specialtyColor.tr(),
          help: CatalogStrings.infoColor.tr(),
          description: CatalogStrings.descColor.tr(),
          style: context.type.label,
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (int i = 0; i < AppColors.departmentHues.length; i++)
              AppPressable(
                key: ValueKey<String>('specialty_color_$i'),
                semanticLabel: '${CatalogStrings.specialtyColor.tr()} ${i + 1}',
                radius: AppSizes.s16,
                onPressed: () => onChanged(i),
                builder: (BuildContext _, PressState _) => Container(
                  width: AppSizes.s32,
                  height: AppSizes.s32,
                  decoration: BoxDecoration(
                    color: AppColors.departmentHues[i],
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i == value ? c.textPrimary : c.surface,
                      width: i == value ? 3 : 1,
                    ),
                  ),
                  child: i == value ? Icon(AppIcons.check, size: 16, color: c.surface) : null,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
