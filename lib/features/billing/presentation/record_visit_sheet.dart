import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/visit_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';
import 'package:synapse/features/billing/presentation/widgets/discount_dialog.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// Opens the record-and-collect sheet. Returns what was saved, or null when closed.
Future<RecordVisitResult?> showRecordVisitSheet(
  BuildContext context, {
  required RecordVisitCubit Function() createCubit,
}) {
  return showAppSideSheet<RecordVisitResult>(
    context,
    width: 960,
    builder: (_) => BlocProvider<RecordVisitCubit>(
      create: (_) => createCubit(),
      child: const RecordVisitSheet(),
    ),
  );
}

/// Services on the start side, the bill on the end side, the money below (specs/005 ui-contract
/// "Record visit and collect"). Enter saves and prints; Esc closes.
class RecordVisitSheet extends StatelessWidget {
  const RecordVisitSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    return BlocConsumer<RecordVisitCubit, RecordVisitState>(
      listenWhen: (RecordVisitState a, RecordVisitState b) =>
          a.result != b.result && b.result != null,
      listener: (BuildContext context, RecordVisitState s) => Navigator.of(context).pop(s.result),
      builder: (BuildContext context, RecordVisitState s) {
        final CurrencyCode cur = CurrencyCode.of(cubit.args.currency);
        return AppSideSheet(
          title: '${BillingStrings.recordTitle.tr()} · ${cubit.args.patientName}',
          closeTooltip: BillingStrings.closeSheet.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: _Footer(cur: cur),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _ServicesPane(cur: cur)),
              const SizedBox(width: AppSizes.s24),
              Expanded(child: _BillPane(cur: cur)),
            ],
          ),
        );
      },
    );
  }
}

class _ServicesPane extends StatelessWidget {
  const _ServicesPane({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        final List<ServiceEntity> shown = cubit.filtered;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(BillingStrings.servicesTitle.tr(), style: context.type.subtitle),
            const SizedBox(height: AppSizes.s8),
            AppTextField(
              key: const ValueKey<String>('record_search'),
              autofocus: true,
              placeholder: BillingStrings.searchServices.tr(),
              prefixIcon: AppIcons.search,
              onChanged: cubit.search,
            ),
            const SizedBox(height: AppSizes.s12),
            if (s.servicesLoaded && shown.isEmpty)
              Text(
                BillingStrings.noServicesYet.tr(),
                style: context.type.body.copyWith(color: c.textMuted),
              )
            else ...<Widget>[
              for (final ServiceEntity svc in shown)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                  child: AppCheckbox(
                    key: ValueKey<String>('svc_${svc.id}'),
                    value: cubit.isPicked(svc.id),
                    label: svc.name,
                    onChanged: (bool _) => cubit.toggle(svc),
                  ),
                ),
              if (s.diagnoses.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                Text(VisitStrings.diagnosesTitle.tr(), style: context.type.subtitle),
                const SizedBox(height: AppSizes.s8),
                for (final ({String id, String name}) d in s.diagnoses)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                    child: AppCheckbox(
                      key: ValueKey<String>('dx_${d.id}'),
                      value: s.pickedDiagnoses.contains(d.id),
                      label: d.name,
                      onChanged: (bool _) => cubit.toggleDiagnosis(d.id),
                    ),
                  ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _BillPane extends StatelessWidget {
  const _BillPane({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(BillingStrings.billTitle.tr(), style: context.type.subtitle)),
                if (s.balance.oweMinor > 0)
                  AppStatusChip(
                    label: BillingStrings.patientOwes.tr(
                      args: <String>[_fmt(s.balance.oweMinor, cur)],
                    ),
                    tone: AppTone.danger,
                  )
                else if (s.balance.creditMinor > 0)
                  AppStatusChip(
                    label: BillingStrings.patientCredit.tr(
                      args: <String>[_fmt(s.balance.creditMinor, cur)],
                    ),
                    tone: AppTone.success,
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.s12),
            if (s.picked.isEmpty)
              Text(
                BillingStrings.emptyBill.tr(),
                style: context.type.body.copyWith(color: c.textMuted),
              )
            else
              for (final LineDraft l in s.picked)
                _LineRow(key: ValueKey<String>('line_${l.service.id}'), line: l, cur: cur),
            const SizedBox(height: AppSizes.s12),
            Divider(color: c.border),
            if (s.picked.isNotEmpty)
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppButton(
                      key: const ValueKey<String>('invoice_discount'),
                      label: s.invoiceDiscount == null
                          ? BillingStrings.invoiceDiscount.tr()
                          : '${BillingStrings.invoiceDiscount.tr()}: ${_discountText(s.invoiceDiscount!, cur)}',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => _askInvoiceDiscount(context),
                    ),
                  ),
                  if (s.discountMinor > 0)
                    Text(
                      BillingStrings.discountedBy.tr(args: <String>[_fmt(s.discountMinor, cur)]),
                      style: context.type.caption.copyWith(color: c.textMuted),
                    ),
                ],
              ),
            if (s.overLimit)
              Text(
                BillingStrings.aboveLimit.tr(args: <String>['${s.maxDiscountPct}']),
                style: context.type.body.copyWith(color: c.danger),
              ),
            Row(
              children: <Widget>[
                Expanded(child: Text(BillingStrings.total.tr(), style: context.type.subtitle)),
                AppMoney(
                  Money(s.subtotalMinor, cur),
                  style: context.type.numeric(context.type.title),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.cur, super.key});

  final LineDraft line;
  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    final String id = line.service.id;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(line.service.name, style: context.type.body)),
              AppIconButton(
                icon: AppIcons.minus,
                tooltip: BillingStrings.colQty.tr(),
                onPressed: line.qty > 1 ? () => cubit.setQty(id, line.qty - 1) : null,
              ),
              Text(line.qty.toString(), style: context.type.numeric(context.type.body)),
              AppIconButton(
                icon: AppIcons.add,
                tooltip: BillingStrings.colQty.tr(),
                onPressed: () => cubit.setQty(id, line.qty + 1),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.s4),
          Row(
            children: <Widget>[
              SizedBox(
                width: 160,
                child: AppMoneyField(
                  key: ValueKey<String>('price_$id'),
                  currency: cur,
                  label: BillingStrings.colPrice.tr(),
                  initial: line.unitMinor == null ? null : Money(line.unitMinor!, cur),
                  onChanged: (Money? m) => cubit.setUnitPrice(id, m?.minor),
                ),
              ),
              const Spacer(),
              AppMoney(Money(line.baseMinor, cur)),
            ],
          ),
          const SizedBox(height: AppSizes.s4),
          AppTextField(
            key: ValueKey<String>('site_$id'),
            label: VisitStrings.siteLabel.tr(),
            placeholder: VisitStrings.siteHint.tr(),
            maxLength: 40,
            onChanged: (String v) => cubit.setSite(id, v),
          ),
          const SizedBox(height: AppSizes.s4),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (line.needsPrice)
                AppStatusChip(label: BillingStrings.typePrice.tr(), tone: AppTone.warning)
              else if (line.listMinor == null && line.unitMinor != null)
                AppStatusChip(label: BillingStrings.typedBadge.tr(), tone: AppTone.info)
              else if (line.listMinor != null && line.unitMinor != line.listMinor)
                AppStatusChip(
                  label:
                      '${BillingStrings.editedBadge.tr()} · ${BillingStrings.listPriceHint.tr(args: <String>[_fmt(line.listMinor!, cur)])}',
                  tone: AppTone.info,
                ),
              AppButton(
                key: ValueKey<String>('discount_$id'),
                label: line.discount == null
                    ? BillingStrings.discountButton.tr()
                    : BillingStrings.discountedBy.tr(
                        args: <String>[_discountText(line.discount!, cur)],
                      ),
                variant: AppButtonVariant.ghost,
                onPressed: () => _askLineDiscount(context, line),
              ),
            ],
          ),
          Divider(color: c.border),
        ],
      ),
    );
  }
}

String _discountText(DiscountSpec d, CurrencyCode cur) => d.percentBp != null
    ? '${d.percentBp! / 100}%'
    : MoneyFormat.amount(Money(d.amountMinor ?? 0, cur));

Future<void> _askLineDiscount(BuildContext context, LineDraft line) async {
  final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
  final DiscountEntry? e = await showDiscountDialog(
    context,
    title: '${BillingStrings.discountTitle.tr()} · ${line.service.name}',
    currency: cubit.args.currency,
    reasons: cubit.state.rules.discountReasons,
    limitPct: cubit.state.maxDiscountPct,
    initial: line.discount,
    initialReasonCode: line.discountReasonCode,
  );
  if (e != null) {
    cubit.setLineDiscount(
      line.service.id,
      e.spec,
      reasonCode: e.reasonCode,
      reasonText: e.reasonText,
    );
  }
}

Future<void> _askInvoiceDiscount(BuildContext context) async {
  final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
  final RecordVisitState s = cubit.state;
  final DiscountEntry? e = await showDiscountDialog(
    context,
    title: BillingStrings.invoiceDiscount.tr(),
    currency: cubit.args.currency,
    reasons: s.rules.discountReasons,
    limitPct: s.maxDiscountPct,
    initial: s.invoiceDiscount,
    initialReasonCode: s.invoiceDiscountReasonCode,
  );
  if (e != null) {
    cubit.setInvoiceDiscount(e.spec, reasonCode: e.reasonCode, reasonText: e.reasonText);
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        final int owedAfter = s.dueMinor - s.payMinor;
        final PaymentMethodEntity? m = s.method;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (s.failure != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                child: Text(
                  s.failure!.messageKey.tr(),
                  style: context.type.body.copyWith(color: c.danger),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                SizedBox(
                  width: 180,
                  child: AppMoneyField(
                    key: ValueKey<String>('amount_${s.subtotalMinor}_${s.useCredit}'),
                    currency: cur,
                    label: BillingStrings.amount.tr(),
                    initial: Money(s.payMinor, cur),
                    onChanged: (Money? v) => cubit.setAmount(v?.minor),
                  ),
                ),
                const SizedBox(width: AppSizes.s12),
                if (s.methods.isNotEmpty)
                  Flexible(
                    child: AppSegmented<String>(
                      label: BillingStrings.method.tr(),
                      segments: <AppSegment<String>>[
                        for (final PaymentMethodEntity x in s.methods)
                          AppSegment<String>(value: x.id, label: methodLabel(x, lang)),
                      ],
                      value: s.methodId ?? s.methods.first.id,
                      onChanged: cubit.setMethod,
                    ),
                  ),
              ],
            ),
            if (m != null && m.needsReference) ...<Widget>[
              const SizedBox(height: AppSizes.s8),
              AppTextField(label: BillingStrings.reference.tr(), onChanged: cubit.setReference),
            ],
            const SizedBox(height: AppSizes.s8),
            Row(
              children: <Widget>[
                if (s.balance.creditMinor > 0)
                  AppCheckbox(
                    value: s.useCredit,
                    label: BillingStrings.useCredit.tr(
                      args: <String>[_fmt(s.balance.creditMinor, cur)],
                    ),
                    onChanged: cubit.setUseCredit,
                  ),
                const Spacer(),
                if (s.picked.isNotEmpty)
                  Text(
                    owedAfter > 0
                        ? BillingStrings.leavesOwed.tr(args: <String>[_fmt(owedAfter, cur)])
                        : owedAfter < 0
                        ? BillingStrings.goesToCredit.tr(args: <String>[_fmt(-owedAfter, cur)])
                        : BillingStrings.paidInFull.tr(),
                    style: context.type.body.copyWith(color: owedAfter > 0 ? c.warning : c.success),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.s12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                AppButton(
                  key: const ValueKey<String>('save_no_pay'),
                  label: BillingStrings.saveNoPay.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: cubit.canSave ? () => cubit.save(collect: false) : null,
                ),
                const SizedBox(width: AppSizes.s8),
                AppButton(
                  key: const ValueKey<String>('save_print'),
                  label: BillingStrings.saveAndPrint.tr(),
                  isLoading: s.saving,
                  onPressed: cubit.canSave ? () => cubit.save(collect: true) : null,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

String _fmt(int minor, CurrencyCode cur) => MoneyFormat.amount(Money(minor, cur));
