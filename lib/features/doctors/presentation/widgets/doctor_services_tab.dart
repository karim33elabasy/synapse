import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';

/// The profile's "Services and prices" tab (specs/003 T094): what the doctor offers, each doctor's own
/// price, adding a service from another specialty, and the "offers every service" switch.
class DoctorServicesTab extends StatelessWidget {
  const DoctorServicesTab({
    required this.doctor,
    required this.data,
    required this.actions,
    super.key,
  });

  final DoctorEntity doctor;
  final DoctorProfileData data;
  final DoctorActions actions;

  Future<void> _offersAll(BuildContext context, bool value) async {
    final Either<Failure, String> result = await actions.saveUsecase(
      params: SaveDoctorParams(
        id: doctor.id,
        name: doctor.name,
        title: doctor.title,
        departmentId: doctor.departmentId,
        phoneInput: doctor.phone,
        notes: doctor.notes,
        branchIds: doctor.branchIds,
        offersAllOfSpecialty: value,
        member: actions.member,
      ),
    );
    if (context.mounted) {
      _report(context, result.fold((Failure f) => f, (_) => null));
    }
  }

  /// Removes a service the doctor offers (an exclude when it comes from the specialty, else the include goes),
  /// or adds one from another specialty (an include).
  Future<void> _rule(BuildContext context, ServiceEntity service, {required bool add}) async {
    final bool fromSpecialty =
        doctor.offersAllOfSpecialty && service.departmentId == doctor.departmentId;
    final String? rule = add
        ? OfferRule.include.value
        : (fromSpecialty ? OfferRule.exclude.value : null);
    final Either<Failure, Unit> result = await actions.setRuleUsecase(
      params: SetServiceRuleParams(
        doctorId: doctor.id,
        itemId: service.id,
        rule: rule,
        member: actions.member,
      ),
    );
    if (context.mounted) {
      _report(context, result.fold((Failure f) => f, (_) => null));
    }
  }

  Future<void> _ownPrice(BuildContext context, ServiceEntity service, Money? price) async {
    final Either<Failure, Unit> result = await actions.setPriceUsecase(
      params: SetDoctorPriceParams(
        itemId: service.id,
        doctorId: doctor.id,
        newMinor: price?.minor,
        member: actions.member,
      ),
    );
    if (context.mounted) {
      _report(context, result.fold((Failure f) => f, (_) => null));
    }
  }

  void _report(BuildContext context, Failure? failure) {
    if (failure != null) {
      AppToast.show(context, message: failure.messageKey.tr(), tone: AppTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String specialty = doctor.departmentName ?? AppFormat.emptyValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppCheckbox(
          value: doctor.offersAllOfSpecialty,
          label: DoctorsStrings.servicesOffersAll.tr(args: <String>[specialty]),
          help: DoctorsStrings.infoOffersAll.tr(),
          description: DoctorsStrings.descOffersAll.tr(),
          onChanged: actions.canManageDoctors ? (bool v) => _offersAll(context, v) : null,
        ),
        const SizedBox(height: AppSizes.s16),
        if (data.offered.isEmpty)
          Text(DoctorsStrings.servicesEmpty.tr())
        else ...<Widget>[for (final ServiceEntity s in data.offered) _offeredRow(context, s)],
        const SizedBox(height: AppSizes.s16),
        if (actions.canManageDoctors && data.candidates.isNotEmpty)
          AppSelect<ServiceEntity>(
            items: data.candidates,
            labelOf: (ServiceEntity s) => s.name,
            value: null,
            placeholder: DoctorsStrings.servicesAddPlaceholder.tr(),
            label: DoctorsStrings.servicesAdd.tr(),
            onChanged: (ServiceEntity s) => _rule(context, s, add: true),
          ),
      ],
    );
  }

  Widget _offeredRow(BuildContext context, ServiceEntity s) {
    final int? own = data.ownPrices[s.id];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.s12),
      child: Row(
        children: <Widget>[
          Expanded(flex: 3, child: Text(s.name)),
          Expanded(
            flex: 2,
            child: s.clinicPrice == null
                ? AppStatusChip(label: CatalogStrings.priceNeeds.tr(), tone: AppTone.warning)
                : AppMoney(s.clinicPrice!),
          ),
          const SizedBox(width: AppSizes.s16),
          if (actions.canManagePrices)
            SizedBox(
              width: AppSizes.s16 * 10,
              child: AppMoneyField(
                key: ValueKey<String>('own_${s.id}'),
                currency: data.currency,
                initial: own == null ? null : Money(own, data.currency),
                label: DoctorsStrings.servicesOwnPrice.tr(),
                help: DoctorsStrings.infoOwnPrice.tr(),
                description: DoctorsStrings.descOwnPrice.tr(),
                onSubmitted: (Money? m) => _ownPrice(context, s, m),
              ),
            ),
          if (actions.canManageDoctors)
            AppButton(
              label: DoctorsStrings.servicesRemove.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => _rule(context, s, add: false),
            ),
        ],
      ),
    );
  }
}
