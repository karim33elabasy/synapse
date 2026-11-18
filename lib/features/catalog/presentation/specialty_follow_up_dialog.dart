import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/presentation/widgets/follow_up_fields.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';

/// The follow-up rule of one specialty: like the clinic, or its own (specs/visit-flow Phase 4). The fee
/// shows what each choice charges: the specialty's follow-up service price (reduced) or its consultation
/// price (full). When the reduced fee has no price yet, the owner sets it here (or adds the follow-up
/// service with its price).
Future<void> showSpecialtyFollowUpDialog(
  BuildContext context, {
  required DepartmentEntity department,
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  required String languageCode,
  List<ServiceEntity> services = const <ServiceEntity>[],
  CurrencyCode? currency,
  Future<void> Function(ServiceEntity s, Money price)? onPrice,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _FollowUpDialog(
      department: department,
      member: member,
      createCubit: createCubit,
      languageCode: languageCode,
      services: services,
      currency: currency,
      onPrice: onPrice,
    ),
  );
}

class _FollowUpDialog extends StatefulWidget {
  const _FollowUpDialog({
    required this.department,
    required this.member,
    required this.createCubit,
    required this.languageCode,
    required this.services,
    required this.currency,
    required this.onPrice,
  });

  final DepartmentEntity department;
  final CurrentMember? member;
  final ManageCatalogCubit Function() createCubit;
  final String languageCode;
  final List<ServiceEntity> services;
  final CurrencyCode? currency;
  final Future<void> Function(ServiceEntity s, Money price)? onPrice;

  @override
  State<_FollowUpDialog> createState() => _FollowUpDialogState();
}

class _FollowUpDialogState extends State<_FollowUpDialog> {
  late FollowUpPolicy? _policy = FollowUpPolicy.fromMap(widget.department.followUp);
  bool _valid = true;
  bool _busy = false;

  /// The price set in this dialog (the list behind it updates on its own a moment later).
  Money? _setPrice;
  bool _created = false;

  ServiceEntity? _of(ServiceType t) {
    for (final ServiceEntity s in widget.services) {
      if (s.isActive && s.departmentId == widget.department.id && s.serviceType == t) {
        return s;
      }
    }
    return null;
  }

  String _fmt(Money m) => MoneyFormat.amount(m);

  Future<void> _save() async {
    if (!_valid) {
      AppToast.show(context, message: BookingStrings.settingsInvalid.tr(), tone: AppTone.danger);
      return;
    }
    setState(() => _busy = true);
    final ManageCatalogCubit cubit = widget.createCubit();
    await cubit.setDepartmentFollowUp(widget.department.id, _policy?.toMap(), widget.member);
    final String? failed = cubit.state.failure?.messageKey;
    await cubit.close();
    if (!mounted) {
      return;
    }
    if (failed != null) {
      setState(() => _busy = false);
      AppToast.show(context, message: failed.tr(), tone: AppTone.danger);
      return;
    }
    AppToast.show(context, message: BookingStrings.settingsSaved.tr(), tone: AppTone.success);
    Navigator.of(context).pop();
  }

  /// Asks the follow-up price, then sets it on the follow-up service or adds that service with it.
  Future<void> _setReducedPrice() async {
    final CurrencyCode? cur = widget.currency;
    if (cur == null) {
      return;
    }
    final ServiceEntity? followUp = _of(ServiceType.followUp);
    final Money? price = await _askPrice(context, cur, followUp?.clinicPrice);
    if (price == null || !mounted) {
      return;
    }
    if (followUp != null) {
      final Future<void> Function(ServiceEntity s, Money price)? save = widget.onPrice;
      if (save == null) {
        return;
      }
      await save(followUp, price);
      if (mounted) {
        setState(() => _setPrice = price);
      }
      return;
    }
    setState(() => _busy = true);
    final ServiceEntity? consult = _of(ServiceType.consultation);
    final String name = BookingStrings.fuServiceName.tr();
    final ManageCatalogCubit cubit = widget.createCubit();
    await cubit.saveService(
      SaveServiceParams(
        departmentId: widget.department.id,
        serviceType: ServiceType.followUp,
        name: name,
        nameI18n: <String, String>{widget.languageCode: name},
        durationMin: consult?.durationMin ?? 15,
        price: price,
        confirmedDuplicate: true,
        member: widget.member,
      ),
    );
    final String? failed = cubit.state.failure?.messageKey;
    await cubit.close();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (failed == null) {
        _setPrice = price;
        _created = true;
      }
    });
    AppToast.show(
      context,
      message: (failed ?? BookingStrings.fuServiceAdded).tr(),
      tone: failed == null ? AppTone.success : AppTone.danger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CurrencyCode? cur = widget.currency;
    final ServiceEntity? followUp = _of(ServiceType.followUp);
    final ServiceEntity? consult = _of(ServiceType.consultation);
    final Money? reduced = _setPrice ?? followUp?.clinicPrice;
    final bool hasService = followUp != null || _created;
    final String reducedInfo = reduced != null
        ? BookingStrings.fuFeeReducedPrice.tr(args: <String>[_fmt(reduced)])
        : (hasService ? BookingStrings.fuFeeReducedNoPrice : BookingStrings.fuFeeReducedNone).tr();
    final bool canFix = cur != null && (followUp == null ? !_created : widget.onPrice != null);
    final Money? full = consult?.clinicPrice;
    return AppDialog(
      title: BookingStrings.fuSpecialtyTitle.tr(
        args: <String>[widget.department.displayName(widget.languageCode)],
      ),
      body: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: FollowUpFields(
            initial: _policy,
            inheritLabel: BookingStrings.fuInheritClinic.tr(),
            inheritHint: BookingStrings.fuInheritClinicHint.tr(),
            enabled: !_busy,
            reducedInfo: reducedInfo,
            reducedWarning: reduced == null,
            reducedActionLabel: !canFix
                ? null
                : (hasService ? BookingStrings.fuFeeSetPrice : BookingStrings.fuFeeAddService).tr(),
            onReducedAction: canFix ? () => unawaited(_setReducedPrice()) : null,
            fullInfo: full == null
                ? null
                : BookingStrings.fuFeeFullPrice.tr(args: <String>[_fmt(full)]),
            onChanged: (FollowUpPolicy? p, {required bool valid}) {
              _policy = p;
              _valid = valid;
            },
          ),
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('specialty_follow_up_save'),
          label: BookingStrings.settingsSave.tr(),
          isLoading: _busy,
          onPressed: _busy ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

/// A small dialog for the follow-up price. Null when closed.
Future<Money?> _askPrice(BuildContext context, CurrencyCode cur, Money? initial) {
  Money? typed = initial;
  return showDialog<Money?>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext ctx) => AppDialog(
      title: BookingStrings.fuFeeSetPrice.tr(),
      body: SizedBox(
        width: 320,
        child: AppMoneyField(
          key: const ValueKey<String>('fu_price'),
          currency: cur,
          autofocus: true,
          label: CatalogStrings.columnPrice.tr(),
          initial: initial,
          onChanged: (Money? m) => typed = m,
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('fu_price_save'),
          label: BookingStrings.settingsSave.tr(),
          onPressed: () {
            final Money? m = typed;
            if (m != null && m.minor > 0) {
              Navigator.of(ctx).pop(m);
            }
          },
        ),
      ],
    ),
  );
}
