import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';
import 'package:synapse/features/catalog/presentation/manager/service_detail_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// One service: its clinic price (changed in place by the owner) and its price history.
Future<void> showServiceDetailSheet(
  BuildContext context, {
  required ServiceEntity service,
  required bool canManage,
  required ServiceDetailCubit Function(String itemId) createCubit,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<ServiceDetailCubit>(
        create: (_) => createCubit(service.id)..watch(),
        child: _DetailBody(
          service: service,
          canManage: canManage,
          onClose: () => Navigator.of(sheet).pop(),
        ),
      );
    },
  );
}

class _DetailBody extends StatefulWidget {
  const _DetailBody({required this.service, required this.canManage, required this.onClose});

  final ServiceEntity service;
  final bool canManage;
  final VoidCallback onClose;

  @override
  State<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends State<_DetailBody> {
  bool _editing = false;
  Money? _typed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final ServiceEntity s = widget.service;
    return BlocBuilder<ServiceDetailCubit, ServiceDetailState>(
      builder: (BuildContext context, ServiceDetailState state) {
        return AppSideSheet(
          title: s.displayName(lang),
          closeTooltip: CommonStrings.back.tr(),
          onCloseRequested: widget.onClose,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              Text(
                '${s.departmentName ?? ''} · ${CatalogStrings.minutes.tr(args: <String>['${s.durationMin}'])}',
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
              Row(
                children: <Widget>[
                  // Flexible: the description under the label wraps instead of pushing the price out.
                  Flexible(
                    child: AppInfoLabel(
                      label: CatalogStrings.detailPrice.tr(),
                      help: CatalogStrings.infoClinicPrice.tr(),
                      description: CatalogStrings.descClinicPrice.tr(),
                      style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                    ),
                  ),
                  const SizedBox(width: AppSizes.s12),
                  if (s.clinicPrice != null)
                    AppMoney(s.clinicPrice!)
                  else
                    AppStatusChip(label: CatalogStrings.priceNeeds.tr(), tone: AppTone.warning),
                ],
              ),
              if (widget.canManage && !_editing)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const ValueKey<String>('detail_edit'),
                    label: CatalogStrings.detailEdit.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => setState(() => _editing = true),
                  ),
                ),
              if (widget.canManage && _editing) ...<Widget>[
                if (state.currency != null)
                  AppMoneyField(
                    key: const ValueKey<String>('detail_price'),
                    currency: state.currency!,
                    initial: s.clinicPrice,
                    onChanged: (Money? m) => setState(() => _typed = m),
                    onSubmitted: (Money? m) => setState(() => _typed = m),
                    autofocus: true,
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppButton(
                    key: const ValueKey<String>('detail_save'),
                    label: CatalogStrings.detailEdit.tr(),
                    isLoading: state.busy,
                    onPressed: state.busy || state.currency == null || _typed == null
                        ? null
                        : () async {
                            final bool ok = await context.read<ServiceDetailCubit>().setPrice(
                              _typed,
                            );
                            if (ok && mounted) {
                              setState(() => _editing = false);
                            }
                          },
                  ),
                ),
              ],
              if (widget.canManage)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const ValueKey<String>('detail_active'),
                    label: (s.isActive ? CatalogStrings.turnOff : CatalogStrings.turnOn).tr(),
                    variant: AppButtonVariant.secondary,
                    isLoading: state.busy,
                    onPressed: state.busy
                        ? null
                        : () async {
                            final ServiceDetailCubit cubit = context.read<ServiceDetailCubit>();
                            await cubit.setActive(active: !s.isActive);
                            if (mounted && cubit.state.failure == null) {
                              widget.onClose();
                            }
                          },
                  ),
                ),
              // Phase 2: «بيتحسب تلقائي مع زيارات التخصص» (a checkbox, with "first visit only").
              if (context.read<ServiceDetailCubit>().setChargeRule != null &&
                  s.departmentId.isNotEmpty)
                _AutoCharge(
                  specialty: s.departmentName ?? '',
                  value: context.read<ServiceDetailCubit>().autoChargeIn(s.departmentId),
                  enabled: widget.canManage && !state.busy,
                  onChanged: (AutoCharge? on) =>
                      context.read<ServiceDetailCubit>().setAutoCharge(s.departmentId, on),
                ),
              if (state.branches.length > 1)
                _BranchPrices(
                  branches: state.branches,
                  overrides: state.overrides,
                  clinicPrice: s.clinicPrice,
                  currency: state.currency,
                  canManage: widget.canManage,
                  busy: state.busy,
                  onSet: (String branchId, Money? price) =>
                      context.read<ServiceDetailCubit>().setBranchPrice(branchId, price),
                ),
              _DoctorPrices(
                doctors: state.doctors,
                overrides: state.overrides,
                onOpen: (String doctorId) {
                  widget.onClose();
                  context.go(AppRoutes.doctorOf(doctorId));
                },
              ),
              Text(
                CatalogStrings.detailHistory.tr(),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              if (state.history.isEmpty && state.loaded)
                Text(
                  CatalogStrings.detailNoHistory.tr(),
                  style: context.type.body.copyWith(color: c.textMuted),
                )
              else
                for (final PriceChangeEntity h in state.history) _HistoryRow(change: h),
            ],
          ),
        );
      },
    );
  }
}

/// «بيتحسب تلقائي مع كل زيارة في {التخصص}» and «أول زيارة بس» (phase 2 visit charge rules).
class _AutoCharge extends StatelessWidget {
  const _AutoCharge({
    required this.specialty,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String specialty;
  final AutoCharge? value;
  final bool enabled;
  final ValueChanged<AutoCharge?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppCheckbox(
          key: const ValueKey<String>('detail_auto_charge'),
          value: value != null,
          label: CatalogStrings.autoCharge.tr(args: <String>[specialty]),
          help: CatalogStrings.infoAutoCharge.tr(),
          description: CatalogStrings.descAutoCharge.tr(),
          onChanged: enabled ? (bool v) => onChanged(v ? AutoCharge.everyVisit : null) : null,
        ),
        if (value != null)
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final (AutoCharge a, String label) in <(AutoCharge, String)>[
                (AutoCharge.everyVisit, CatalogStrings.autoEvery),
                (AutoCharge.newVisit, CatalogStrings.autoNew),
                (AutoCharge.firstVisit, CatalogStrings.autoFirst),
              ])
                AppChip(
                  key: ValueKey<String>('detail_auto_${a.wire}'),
                  label: label.tr(),
                  selected: value == a,
                  onPressed: enabled ? () => onChanged(a) : null,
                ),
            ],
          ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.change});

  final PriceChangeEntity change;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String when =
        '${AppFormat.date(change.changedAt.toLocal(), context.locale.languageCode)}, ${AppFormat.time(change.changedAt.toLocal(), context.locale.languageCode)}';
    final String who = memberNameLabel((change.changedByName ?? '').trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (change.oldPrice != null)
              AppMoney(change.oldPrice!)
            else
              Text(AppFormat.emptyValue, style: context.type.body),
            const SizedBox(width: AppSizes.s8),
            Icon(AppIcons.next(context), size: 16, color: c.textMuted),
            const SizedBox(width: AppSizes.s8),
            if (change.newPrice != null)
              AppMoney(change.newPrice!)
            else
              Text(AppFormat.emptyValue, style: context.type.body),
          ],
        ),
        Text(
          (who.isEmpty ? '' : CatalogStrings.detailBy.tr(args: <String>[who, when])).trim().isEmpty
              ? when
              : CatalogStrings.detailBy.tr(args: <String>[who, when]),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
        if (change.note != null)
          Text(change.note!, style: context.type.caption.copyWith(color: c.textSecondary)),
        const SizedBox(height: AppSizes.s8),
      ],
    );
  }
}

/// The branch prices of one service (specs/003 T113): shown with more than one branch; the owner sets,
/// changes or removes them.
class _BranchPrices extends StatelessWidget {
  const _BranchPrices({
    required this.branches,
    required this.overrides,
    required this.clinicPrice,
    required this.currency,
    required this.canManage,
    required this.busy,
    required this.onSet,
  });

  final List<DoctorBranchEntity> branches;
  final ItemPriceOverrides overrides;
  final Money? clinicPrice;
  final CurrencyCode? currency;
  final bool canManage;
  final bool busy;
  final Future<bool> Function(String branchId, Money? price) onSet;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppInfoLabel(
            label: CatalogStrings.branchPricesTitle.tr(),
            help: CatalogStrings.infoBranchPrices.tr(),
            description: CatalogStrings.descBranchPrices.tr(),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
        ),
        for (final DoctorBranchEntity b in branches)
          Row(
            children: <Widget>[
              Expanded(child: Text(b.name, style: context.type.body)),
              if (overrides.branchMinor[b.id] != null && currency != null)
                AppMoney(Money(overrides.branchMinor[b.id]!, currency!))
              else if (clinicPrice != null)
                Text(
                  CatalogStrings.branchPriceNone.tr(),
                  style: context.type.caption.copyWith(color: c.textMuted),
                ),
              if (canManage && currency != null) ...<Widget>[
                const SizedBox(width: AppSizes.s12),
                SizedBox(
                  width: AppSizes.s16 * 9,
                  child: AppMoneyField(
                    key: ValueKey<String>('branch_price_${b.id}'),
                    currency: currency!,
                    initial: overrides.branchMinor[b.id] == null
                        ? null
                        : Money(overrides.branchMinor[b.id]!, currency!),
                    onSubmitted: (Money? m) => onSet(b.id, m),
                  ),
                ),
                if (overrides.branchMinor[b.id] != null)
                  AppButton(
                    label: CatalogStrings.branchPriceRemove.tr(),
                    variant: AppButtonVariant.ghost,
                    isLoading: busy,
                    onPressed: busy ? null : () => onSet(b.id, null),
                  ),
              ],
            ],
          ),
      ],
    );
  }
}

/// The doctors with their own price of this service (specs/003 T113), read-only here; each links to the doctor.
class _DoctorPrices extends StatelessWidget {
  const _DoctorPrices({required this.doctors, required this.overrides, required this.onOpen});

  final List<DoctorEntity> doctors;
  final ItemPriceOverrides overrides;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<DoctorEntity> withPrice = <DoctorEntity>[
      for (final DoctorEntity d in doctors)
        if (overrides.doctorMinor[d.id] != null) d,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppInfoLabel(
            label: CatalogStrings.doctorPricesTitle.tr(),
            help: CatalogStrings.infoDoctorPrices.tr(),
            description: CatalogStrings.descDoctorPrices.tr(),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
        ),
        if (withPrice.isEmpty)
          Text(
            CatalogStrings.doctorPricesNone.tr(),
            style: context.type.body.copyWith(color: c.textMuted),
          )
        else
          for (final DoctorEntity d in withPrice)
            Row(
              children: <Widget>[
                Expanded(child: Text(d.displayName, style: context.type.body)),
                AppButton(
                  label: CatalogStrings.doctorPricesOpen.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => onOpen(d.id),
                ),
              ],
            ),
      ],
    );
  }
}
