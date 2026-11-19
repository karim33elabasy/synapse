import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/rules/template_due.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_settings_cubit.dart';
import 'package:synapse/features/expenses/presentation/settings/template_dialog.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';

/// Monthly bills (specs/014 US4): add, edit and pause. Each row shows its next due date. Nothing is
/// ever recorded by itself (FR-019).
class TemplatesSection extends StatelessWidget {
  const TemplatesSection({required this.canManage, required this.now, super.key});

  final bool canManage;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final ExpenseSettingsCubit cubit = context.read<ExpenseSettingsCubit>();
    return BlocBuilder<ExpenseSettingsCubit, ExpenseSettingsState>(
      builder: (BuildContext context, ExpenseSettingsState s) {
        final CurrencyCode cur = CurrencyCode.of(s.rules.currency);
        final bool canAdd =
            canManage &&
            s.categories.any((ExpenseCategory c) => c.isActive) &&
            s.accounts.isNotEmpty;
        return AppSection(
          title: ExpenseStrings.templatesTitle.tr(),
          help: ExpenseStrings.templatesHelp.tr(),
          description: ExpenseStrings.templatesDesc.tr(),
          action: canManage
              ? AppButton(
                  key: const ValueKey<String>('expense_template_add'),
                  label: ExpenseStrings.templatesAdd.tr(),
                  icon: AppIcons.add,
                  variant: AppButtonVariant.soft,
                  onPressed: canAdd ? () => unawaited(_edit(context, cubit, s, null)) : null,
                )
              : null,
          child: s.templates.isEmpty
              ? Text(
                  ExpenseStrings.templatesEmpty.tr(),
                  style: context.type.body.copyWith(color: context.colors.textMuted),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    for (final ExpenseTemplate t in s.templates)
                      _Row(
                        key: ValueKey<String>('expense_template_${t.id}'),
                        template: t,
                        s: s,
                        cur: cur,
                        today: now(),
                        canManage: canManage,
                        onEdit: () => unawaited(_edit(context, cubit, s, t)),
                      ),
                  ],
                ),
        );
      },
    );
  }

  static Future<void> _edit(
    BuildContext context,
    ExpenseSettingsCubit cubit,
    ExpenseSettingsState s,
    ExpenseTemplate? t,
  ) async {
    final ExpenseTemplate? out = await showTemplateDialog(
      context,
      template: t,
      categories: s.categories,
      accounts: s.accounts,
      currency: CurrencyCode.of(s.rules.currency),
      blank: () => cubit.newTemplate(
        categoryId: s.categories.firstWhere((ExpenseCategory c) => c.isActive).id,
        accountId:
            (s.accounts.where((ExpenseAccount a) => !a.isDrawer).firstOrNull ?? s.accounts.first)
                .id,
      ),
    );
    if (out != null) {
      await cubit.saveTemplate(out);
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.template,
    required this.s,
    required this.cur,
    required this.today,
    required this.canManage,
    required this.onEdit,
    super.key,
  });

  final ExpenseTemplate template;
  final ExpenseSettingsState s;
  final CurrencyCode cur;
  final DateTime today;
  final bool canManage;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final ExpenseSettingsCubit cubit = context.read<ExpenseSettingsCubit>();
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final ExpenseTemplate t = template;
    final ExpenseAccount? account = s.accounts
        .where((ExpenseAccount a) => a.id == t.accountId)
        .firstOrNull;
    final DateTime next = TemplateDue.nextDue(
      t,
      today,
      recordedThisMonth: s.recorded.contains(t.id),
    );
    final String details = <String>[
      ExpenseLabels.day(t.dayOfMonth),
      if (account != null) ExpenseLabels.account(account),
      if (t.isActive)
        ExpenseStrings.templatesNextDue.tr(args: <String>[AppFormat.date(next, lang)]),
    ].join(' · ');
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s12),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s4,
              children: <Widget>[
                Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        ExpenseLabels.template(t, s.categoryById, lang),
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodyStrong.copyWith(
                          color: t.isActive ? c.textPrimary : c.textMuted,
                        ),
                      ),
                    ),
                    if (!t.isActive)
                      AppStatusChip(
                        label: ExpenseStrings.templatesPaused.tr(),
                        tone: AppTone.neutral,
                      ),
                  ],
                ),
                Text(details, style: context.type.caption.copyWith(color: c.textMuted)),
              ],
            ),
          ),
          AppMoney(Money(t.amountMinor, cur), style: context.type.numeric(context.type.bodyStrong)),
          if (canManage) ...<Widget>[
            AppButton(
              key: ValueKey<String>('expense_template_edit_${t.id}'),
              label: ExpenseStrings.templatesEdit.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: onEdit,
            ),
            AppButton(
              key: ValueKey<String>('expense_template_pause_${t.id}'),
              label: (t.isActive ? ExpenseStrings.templatesPause : ExpenseStrings.templatesResume)
                  .tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => unawaited(cubit.setPaused(t, paused: t.isActive)),
            ),
          ],
        ],
      ),
    );
  }
}
