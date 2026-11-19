import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/rules/price_resolver.dart';
import 'package:synapse/features/catalog/presentation/manager/price_exceptions_cubit.dart';
import 'package:synapse/features/catalog/presentation/price_override_section.dart';

/// Opens one service's price exceptions (specs/012 T043): its branch prices and doctor prices,
/// each changeable or removable, "+ Branch price" and "+ Doctor price", and which price wins.
Future<void> showPriceExceptionsSheet(
  BuildContext context, {
  required ServiceEntity service,
  required PriceExceptionsCubit Function() createCubit,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) => BlocProvider<PriceExceptionsCubit>(
      create: (_) => createCubit()..watch(),
      child: BlocBuilder<PriceExceptionsCubit, PriceExceptionsState>(
        builder: (BuildContext context, PriceExceptionsState state) => AppSideSheet(
          title: CatalogStrings.excTitle.tr(
            args: <String>[service.displayName(context.locale.languageCode)],
          ),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: () => Navigator.of(sheet).pop(),
          child: state.currency == null
              ? const AppSkeleton(rows: 3)
              : _Body(service: service, state: state, currency: state.currency!),
        ),
      ),
    ),
  );
}

class _Body extends StatelessWidget {
  const _Body({required this.service, required this.state, required this.currency});

  final ServiceEntity service;
  final PriceExceptionsState state;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final PriceExceptionsCubit cubit = context.read<PriceExceptionsCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                CatalogStrings.detailPrice.tr(),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
            ),
            if (service.clinicPrice != null)
              AppMoney(service.clinicPrice!)
            else
              AppStatusChip(
                label: CatalogStrings.priceNeeds.tr(),
                tone: AppTone.warning,
                icon: AppIcons.warning,
              ),
          ],
        ),
        Text(
          CatalogStrings.excOrder.tr(),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
        if (state.failure != null)
          AppStatusChip(
            label: state.failure!.messageKey.tr(),
            tone: AppTone.danger,
            icon: AppIcons.error,
          ),
        if (state.branches.length > 1 || state.overrides.branchMinor.isNotEmpty)
          PriceOverrideSection(
            key: const ValueKey<String>('exceptions_branches'),
            title: CatalogStrings.branchPricesTitle.tr(),
            help: CatalogStrings.infoBranchPrices.tr(),
            emptyText: CatalogStrings.branchPriceNone.tr(),
            winsText: CatalogStrings.excBranchWins.tr(),
            addLabel: CatalogStrings.excAddBranch.tr(),
            ownerLabel: CatalogStrings.whatPriceBranch.tr(),
            keyPrefix: 'exc_branch',
            owners: <PriceOwner>[for (final b in state.branches) (id: b.id, name: b.name)],
            prices: state.branchPrices,
            currency: currency,
            onSet: cubit.setBranchPrice,
          ),
        PriceOverrideSection(
          key: const ValueKey<String>('exceptions_doctors'),
          title: CatalogStrings.doctorPricesTitle.tr(),
          help: CatalogStrings.excDoctorHelp.tr(),
          emptyText: CatalogStrings.doctorPricesNone.tr(),
          winsText: CatalogStrings.excDoctorWins.tr(),
          addLabel: CatalogStrings.excAddDoctor.tr(),
          ownerLabel: CatalogStrings.whatPriceDoctor.tr(),
          keyPrefix: 'exc_doctor',
          owners: <PriceOwner>[for (final d in state.doctors) (id: d.id, name: d.name)],
          prices: state.doctorPrices,
          currency: currency,
          onSet: cubit.setDoctorPrice,
        ),
        if (state.count > 0) _WhichPrice(service: service, state: state),
      ],
    );
  }
}

/// "What will the patient pay?": pick a branch and a doctor and see the price that wins, from
/// [PriceResolver] (doctor over branch over clinic).
class _WhichPrice extends StatefulWidget {
  const _WhichPrice({required this.service, required this.state});

  final ServiceEntity service;
  final PriceExceptionsState state;

  @override
  State<_WhichPrice> createState() => _WhichPriceState();
}

class _WhichPriceState extends State<_WhichPrice> {
  PriceOwner? _branch;
  PriceOwner? _doctor;

  static String _reason(PriceReason r) => switch (r) {
    PriceReason.doctor => CatalogStrings.reasonDoctor,
    PriceReason.branch => CatalogStrings.reasonBranch,
    PriceReason.clinic => CatalogStrings.reasonClinic,
    PriceReason.none => CatalogStrings.reasonNone,
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final PriceExceptionsState s = widget.state;
    final AppliedPrice applied = PriceResolver.resolve(
      widget.service,
      branchPrices: s.branchPrices,
      doctorPrices: s.doctorPrices,
      branchId: _branch?.id,
      doctorId: _doctor?.id,
    );
    return AppSection(
      key: const ValueKey<String>('exceptions_which'),
      title: CatalogStrings.whatPriceTitle.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (s.branches.length > 1)
            AppSelect<PriceOwner>(
              key: const ValueKey<String>('exc_which_branch'),
              items: <PriceOwner>[for (final b in s.branches) (id: b.id, name: b.name)],
              labelOf: (PriceOwner o) => o.name,
              value: _branch,
              placeholder: CatalogStrings.whatPriceBranch.tr(),
              onChanged: (PriceOwner o) => setState(() => _branch = o),
            ),
          AppSelect<PriceOwner>(
            key: const ValueKey<String>('exc_which_doctor'),
            items: <PriceOwner>[for (final d in s.doctors) (id: d.id, name: d.name)],
            labelOf: (PriceOwner o) => o.name,
            value: _doctor,
            placeholder: CatalogStrings.whatPriceNoDoctor.tr(),
            onChanged: (PriceOwner o) => setState(() => _doctor = o),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _reason(applied.reason).tr(),
                  style: context.type.body.copyWith(color: c.textSecondary),
                ),
              ),
              if (applied.price != null) AppMoney(applied.price!),
            ],
          ),
        ],
      ),
    );
  }
}
