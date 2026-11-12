import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/rules/price_resolver.dart';
import 'package:synapse/features/catalog/presentation/manager/what_price_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// "What will the patient pay?" (specs/003 T114): a service, optionally a branch and a doctor, and the
/// price with the reason it applies. The owner sets the clinic price when none is set.
class WhatPriceView extends StatelessWidget {
  const WhatPriceView({required this.canManage, super.key});

  /// catalog.manage: the price can be set here when none is set.
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final WhatPriceState state = context.watch<WhatPriceCubit>().state;
    final WhatPriceCubit cubit = context.read<WhatPriceCubit>();
    final String lang = context.locale.languageCode;
    final ServiceEntity? service = state.service;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppSelect<ServiceEntity>(
          items: state.services,
          labelOf: (ServiceEntity s) => s.displayName(lang),
          value: service,
          placeholder: '',
          label: CatalogStrings.whatPriceService.tr(),
          onChanged: (ServiceEntity s) => cubit.chooseService(s.id),
        ),
        if (state.branches.length > 1)
          AppSelect<DoctorBranchEntity>(
            items: state.branches,
            labelOf: (DoctorBranchEntity b) => b.name,
            value: _branch(state),
            placeholder: '',
            label: CatalogStrings.whatPriceBranch.tr(),
            onChanged: (DoctorBranchEntity b) => cubit.chooseBranch(b.id),
          ),
        if (service != null)
          AppSelect<DoctorEntity>(
            items: state.doctors,
            labelOf: (DoctorEntity d) => d.displayName,
            value: _doctor(state),
            placeholder: CatalogStrings.whatPriceNoDoctor.tr(),
            label: CatalogStrings.whatPriceDoctor.tr(),
            onChanged: (DoctorEntity d) => cubit.chooseDoctor(d.id),
          ),
        if (state.failure != null)
          Text(state.failure!.messageKey.tr(), style: t.body.copyWith(color: c.danger)),
        if (service != null && state.applied != null) ...<Widget>[
          const SizedBox(height: AppSizes.s8),
          if (state.applied!.price != null)
            AppMoney(state.applied!.price!, style: t.display)
          else
            Text(CatalogStrings.whatPriceNone.tr(), style: t.subtitle.copyWith(color: c.textMuted)),
          Text(_reason(state.applied!.reason), style: t.body.copyWith(color: c.textSecondary)),
          if (state.applied!.price == null && canManage && state.currency != null) ...<Widget>[
            const SizedBox(height: AppSizes.s8),
            _SetPrice(currency: state.currency!, busy: state.busy),
          ],
        ],
      ],
    );
  }

  DoctorBranchEntity? _branch(WhatPriceState state) {
    for (final DoctorBranchEntity b in state.branches) {
      if (b.id == state.branchId) {
        return b;
      }
    }
    return null;
  }

  DoctorEntity? _doctor(WhatPriceState state) {
    for (final DoctorEntity d in state.doctors) {
      if (d.id == state.doctorId) {
        return d;
      }
    }
    return null;
  }

  static String _reason(PriceReason r) => switch (r) {
    PriceReason.doctor => CatalogStrings.reasonDoctor.tr(),
    PriceReason.branch => CatalogStrings.reasonBranch.tr(),
    PriceReason.clinic => CatalogStrings.reasonClinic.tr(),
    PriceReason.none => CatalogStrings.reasonNone.tr(),
  };
}

class _SetPrice extends StatefulWidget {
  const _SetPrice({required this.currency, required this.busy});

  final CurrencyCode currency;
  final bool busy;

  @override
  State<_SetPrice> createState() => _SetPriceState();
}

class _SetPriceState extends State<_SetPrice> {
  Money? _typed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppMoneyField(
          currency: widget.currency,
          label: CatalogStrings.whatPriceSetPrice.tr(),
          onSubmitted: (Money? m) => _typed = m,
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AppButton(
            label: CatalogStrings.whatPriceSave.tr(),
            isLoading: widget.busy,
            onPressed: widget.busy || _typed == null
                ? null
                : () => context.read<WhatPriceCubit>().setClinicPrice(_typed!),
          ),
        ),
      ],
    );
  }
}
