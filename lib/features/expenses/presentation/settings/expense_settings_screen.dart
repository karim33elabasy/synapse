import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_settings_cubit.dart';
import 'package:synapse/features/expenses/presentation/settings/categories_section.dart';
import 'package:synapse/features/expenses/presentation/settings/options_section.dart';
import 'package:synapse/features/expenses/presentation/settings/templates_section.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_back_button.dart';

/// Settings › Expenses (specs/014 ui-contract): the items, the monthly bills and the options. Items
/// and bills are saved on this PC at once and sync later; the options need the internet.
class ExpenseSettingsScreen extends StatelessWidget {
  const ExpenseSettingsScreen({
    required this.canManage,
    required this.canEditClinic,
    required this.now,
    this.canManageCategories,
    super.key,
  });

  /// `expenses.manage`: the monthly bills; read-only without it.
  final bool canManage;

  /// `expenses.categories`: the items (review D item 21); null follows [canManage].
  final bool? canManageCategories;

  /// `settings.clinic`: the options.
  final bool canEditClinic;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExpenseSettingsCubit, ExpenseSettingsState>(
      listenWhen: (ExpenseSettingsState a, ExpenseSettingsState b) => a.saved != b.saved,
      listener: (BuildContext context, ExpenseSettingsState s) =>
          AppToast.show(context, message: ExpenseStrings.settingsSaved.tr()),
      buildWhen: (ExpenseSettingsState a, ExpenseSettingsState b) =>
          a.loaded != b.loaded || a.failure != b.failure,
      builder: (BuildContext context, ExpenseSettingsState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            leading: const SettingsBackButton(),
            title: ExpenseStrings.settingsTitle.tr(),
            subtitle: ExpenseStrings.settingsIntro.tr(),
          ),
          Expanded(
            child: !s.loaded
                ? const AppSkeleton(rows: 4)
                : SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppSizes.textMax),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSizes.s24,
                          children: <Widget>[
                            if (!canManage && !(canManageCategories ?? false))
                              Text(
                                ExpenseStrings.settingsReadOnly.tr(),
                                style: context.type.body.copyWith(color: context.colors.textMuted),
                              ),
                            if (s.failure != null)
                              Text(
                                s.failure!.messageKey.tr(),
                                key: const ValueKey<String>('expense_settings_failure'),
                                style: context.type.body.copyWith(color: context.colors.danger),
                              ),
                            CategoriesSection(canManage: canManageCategories ?? canManage),
                            TemplatesSection(canManage: canManage, now: now),
                            OptionsSection(canEdit: canEditClinic),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
