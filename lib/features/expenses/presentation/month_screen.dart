import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/manager/month_cubit.dart';
import 'package:synapse/features/expenses/presentation/widgets/month_category_bars.dart';

/// The month at a glance (specs/014 US5, contracts/ui-contract.md "Month page"): income, expenses
/// by category and the net, for the whole clinic or one branch, with last month beside each figure.
/// Shown to `cash.oversee` (the route checks it). Needs a [MonthCubit] above it.
class MonthScreen extends StatelessWidget {
  const MonthScreen({required this.currency, super.key});

  /// The clinic's currency code (`EGP`, `SAR`…).
  final String currency;

  @override
  Widget build(BuildContext context) {
    final CurrencyCode code = CurrencyCode.of(currency);
    return BlocBuilder<MonthCubit, MonthState>(
      builder: (BuildContext context, MonthState s) {
        final MonthCubit cubit = context.read<MonthCubit>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('month_back'),
                icon: AppIcons.chevronStart(context),
                tooltip: ExpenseStrings.monthBack.tr(),
                onPressed: () => context.go(AppRoutes.expenses),
              ),
              title: ExpenseStrings.monthPageTitle.tr(),
              help: ExpenseStrings.monthHelp.tr(),
            ),
            _Selectors(state: s, atThisMonth: cubit.atThisMonth),
            const _SyncNote(),
            const SizedBox(height: AppSizes.s16),
            Expanded(child: _body(context, s, cubit, code)),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, MonthState s, MonthCubit cubit, CurrencyCode code) {
    if (!s.loaded) {
      return const AppSkeleton(rows: 4);
    }
    if (s.failure != null && s.rows.isEmpty) {
      return AppErrorState(
        message: ExpenseStrings.monthFailed.tr(),
        retryLabel: ExpenseStrings.listRetry.tr(),
        onRetry: cubit.retry,
      );
    }
    final MonthSummary sum = s.summary;
    final MonthSummary? last = sum.previous;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s24,
        children: <Widget>[
          _Cards(
            children: <Widget>[
              _FigureCard(
                key: const ValueKey<String>('month_income'),
                label: ExpenseStrings.monthIncome.tr(),
                hint: ExpenseStrings.monthIncomeHint.tr(),
                minor: sum.incomeMinor,
                lastMinor: last?.incomeMinor ?? 0,
                currency: code,
              ),
              _FigureCard(
                key: const ValueKey<String>('month_expenses'),
                label: ExpenseStrings.monthExpenses.tr(),
                minor: sum.expensesMinor,
                lastMinor: last?.expensesMinor ?? 0,
                currency: code,
              ),
              _FigureCard(
                key: const ValueKey<String>('month_net'),
                label: ExpenseStrings.monthNet.tr(),
                hint: ExpenseStrings.monthNetHint.tr(),
                minor: sum.netMinor,
                lastMinor: last?.netMinor ?? 0,
                currency: code,
                signed: true,
              ),
              const _DoctorsCard(),
              if (s.recordVat)
                _FigureCard(
                  key: const ValueKey<String>('month_vat'),
                  label: ExpenseStrings.monthVat.tr(),
                  minor: sum.vatMinor,
                  lastMinor: last?.vatMinor ?? 0,
                  currency: code,
                ),
            ],
          ),
          MonthCategoryBars(
            summary: sum,
            categoryIds: s.categoryIds,
            categoryOf: s.category,
            currency: code,
            onOpen: (String categoryId) => context.go(
              AppRoutes.expensesOf(
                categoryId: categoryId,
                month: intl.DateFormat('yyyy-MM').format(s.month),
                branchId: s.branchId,
              ),
            ),
          ),
          const SizedBox(height: AppSizes.s8),
        ],
      ),
    );
  }
}

class _Selectors extends StatelessWidget {
  const _Selectors({required this.state, required this.atThisMonth});

  final MonthState state;
  final bool atThisMonth;

  @override
  Widget build(BuildContext context) {
    final MonthCubit cubit = context.read<MonthCubit>();
    final String name = intl.DateFormat.yMMMM(context.locale.languageCode).format(state.month);
    return Wrap(
      spacing: AppSizes.s24,
      runSpacing: AppSizes.s12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppIconButton(
              key: const ValueKey<String>('month_prev'),
              icon: AppIcons.chevronStart(context),
              tooltip: ExpenseStrings.monthPrev.tr(),
              onPressed: () => cubit.shiftMonth(-1),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 160),
              child: Text(
                name,
                key: const ValueKey<String>('month_name'),
                textAlign: TextAlign.center,
                style: context.type.title.copyWith(color: context.colors.textPrimary),
              ),
            ),
            AppIconButton(
              key: const ValueKey<String>('month_next'),
              icon: AppIcons.chevronEnd(context),
              tooltip: ExpenseStrings.monthNext.tr(),
              onPressed: atThisMonth ? null : () => cubit.shiftMonth(1),
            ),
          ],
        ),
        if (state.branches.length > 1)
          SizedBox(
            width: 240,
            child: AppSelect<DoctorBranchEntity?>(
              key: const ValueKey<String>('month_branch'),
              label: ExpenseStrings.listBranch.tr(),
              help: ExpenseStrings.monthBranchHelp.tr(),
              placeholder: ExpenseStrings.listAllBranches.tr(),
              items: <DoctorBranchEntity?>[null, ...state.branches],
              labelOf: (DoctorBranchEntity? b) => b?.name ?? ExpenseStrings.listAllBranches.tr(),
              value: _branch(state),
              onChanged: (DoctorBranchEntity? b) => cubit.setBranch(b?.id),
            ),
          ),
      ],
    );
  }

  static DoctorBranchEntity? _branch(MonthState s) {
    for (final DoctorBranchEntity b in s.branches) {
      if (b.id == s.branchId) {
        return b;
      }
    }
    return null;
  }
}

/// Two to four cards per row, by the width there is.
class _Cards extends StatelessWidget {
  const _Cards({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final int perRow = box.maxWidth >= 1100 ? 4 : (box.maxWidth >= 560 ? 2 : 1);
        final double w = (box.maxWidth - AppSizes.s16 * (perRow - 1)) / perRow;
        return Wrap(
          spacing: AppSizes.s16,
          runSpacing: AppSizes.s16,
          children: <Widget>[for (final Widget c in children) SizedBox(width: w, child: c)],
        );
      },
    );
  }
}

class _FigureCard extends StatelessWidget {
  const _FigureCard({
    required this.label,
    required this.minor,
    required this.lastMinor,
    required this.currency,
    this.hint,
    this.signed = false,
    super.key,
  });

  final String label;
  final String? hint;
  final int minor;
  final int lastMinor;
  final CurrencyCode currency;

  /// A negative figure is shown in the danger colour (the net).
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Text(label, style: t.label.copyWith(color: c.textSecondary)),
          AppMoney(
            Money(minor, currency),
            style: t
                .numeric(t.headline)
                .copyWith(color: signed && minor < 0 ? c.danger : c.textPrimary),
          ),
          if (hint != null) Text(hint!, style: t.caption.copyWith(color: c.textMuted)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(ExpenseStrings.monthLast.tr(), style: t.caption.copyWith(color: c.textMuted)),
              const SizedBox(width: AppSizes.s4),
              AppMoney(
                Money(lastMinor, currency),
                style: t.numeric(t.caption).copyWith(color: c.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Doctors' shares come with slice 015: said plainly, so the net is not read as profit after doctors.
class _DoctorsCard extends StatelessWidget {
  const _DoctorsCard();

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Container(
      key: const ValueKey<String>('month_doctors'),
      padding: const EdgeInsets.all(AppSizes.s20),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Text(ExpenseStrings.monthDoctors.tr(), style: t.label.copyWith(color: c.textMuted)),
          Text(
            ExpenseStrings.monthDoctorsSoon.tr(),
            style: t.subtitle.copyWith(color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

/// "Figures as of the last sync, 10:42" while this PC is offline; nothing when the route gives no
/// sync status (tests of one screen).
class _SyncNote extends StatelessWidget {
  const _SyncNote();

  @override
  Widget build(BuildContext context) {
    final SyncStatusCubit? sync = _read(context);
    if (sync == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<SyncStatusCubit, StreamState<SyncStatusEntity>>(
      bloc: sync,
      builder: (BuildContext context, StreamState<SyncStatusEntity> s) {
        if (s is! SuccessStreamState<SyncStatusEntity> || s.data.state != SyncState.offline) {
          return const SizedBox.shrink();
        }
        final DateTime? at = s.data.lastContactAt?.toLocal();
        final String lang = context.locale.languageCode;
        final String text = at == null
            ? ExpenseStrings.monthNeverSynced.tr()
            : ExpenseStrings.monthSyncNote.tr(
                args: <String>[
                  DateUtils.isSameDay(at, DateTime.now())
                      ? intl.DateFormat.jm(lang).format(at)
                      : intl.DateFormat.yMMMd(lang).add_jm().format(at),
                ],
              );
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
          child: Row(
            key: const ValueKey<String>('month_sync_note'),
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.syncOffline, size: 16, color: context.colors.warning),
              Expanded(
                child: Text(
                  text,
                  style: context.type.caption.copyWith(color: context.colors.textSecondary),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static SyncStatusCubit? _read(BuildContext context) {
    try {
      return BlocProvider.of<SyncStatusCubit>(context);
    } on FlutterError {
      return null;
    }
  }
}
