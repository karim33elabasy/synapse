import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/domain/rules/template_due.dart';
import 'package:synapse/features/expenses/presentation/expense_form_sheet.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';

/// "Due" at the top of the expenses screen (specs/014 US4): the monthly bills whose day has come and
/// that were not recorded this month, with how late they are and "Record", which opens the full form
/// filled in. Shows nothing when none is due. Pass [canRecord] = false for members without
/// `expenses.record`.
class ExpenseDueStrip extends StatefulWidget {
  const ExpenseDueStrip({this.canRecord = true, this.photoField, super.key});

  final bool canRecord;

  /// Handed to the form's optional bill-photo slot.
  final Widget? photoField;

  @override
  State<ExpenseDueStrip> createState() => _ExpenseDueStripState();
}

class _ExpenseDueStripState extends State<ExpenseDueStrip> {
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  List<ExpenseTemplate> _templates = const <ExpenseTemplate>[];
  Map<String, ExpenseCategory> _categories = const <String, ExpenseCategory>{};
  Set<String> _recorded = const <String>{};
  StreamSubscription<Object?>? _recordedSub;
  String _month = '';

  DateTime _now() => getIt<ClockService>().now().toLocal();

  @override
  void initState() {
    super.initState();
    if (!getIt.isRegistered<WatchExpenseTemplatesUsecase>()) {
      return;
    }
    void on<T>(Stream<Either<Failure, T>> s, void Function(T v) set) => _subs.add(
      s.listen(
        (Either<Failure, T> e) => e.fold((_) {}, (T v) => mounted ? setState(() => set(v)) : null),
      ),
    );
    on<List<ExpenseTemplate>>(
      getIt<WatchExpenseTemplatesUsecase>()(params: const NoParams()),
      (List<ExpenseTemplate> v) => _templates = v,
    );
    on<List<ExpenseCategory>>(
      getIt<WatchExpenseCategoriesUsecase>()(params: const NoParams()),
      (List<ExpenseCategory> v) =>
          _categories = <String, ExpenseCategory>{for (final ExpenseCategory c in v) c.id: c},
    );
    _watchMonth();
  }

  /// Follows the month: a new month brings the bills back.
  void _watchMonth() {
    final String m = TemplateDue.monthKey(_now());
    if (m == _month) {
      return;
    }
    _month = m;
    unawaited(_recordedSub?.cancel());
    _recordedSub = getIt<WatchRecordedTemplatesUsecase>()(params: m).listen(
      (Either<Failure, Set<String>> e) => e.fold((_) {}, (Set<String> v) {
        if (mounted) {
          setState(() => _recorded = v);
        }
      }),
    );
  }

  @override
  void dispose() {
    unawaited(_recordedSub?.cancel());
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_month.isEmpty) {
      return const SizedBox.shrink();
    }
    _watchMonth();
    final DateTime today = _now();
    final List<ExpenseTemplate> due = TemplateDue.dueOf(_templates, _recorded, today);
    if (due.isEmpty) {
      return const SizedBox.shrink();
    }
    final CurrencyCode cur = CurrencyCode.of(getIt<ClinicRulesWatcher>().current.currency);
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    return AppSection(
      key: const ValueKey<String>('expense_due_strip'),
      title: ExpenseStrings.templatesDueTitle.tr(),
      help: ExpenseStrings.templatesDueHelp.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          for (final ExpenseTemplate t in due)
            Row(
              key: ValueKey<String>('expense_due_${t.id}'),
              spacing: AppSizes.s12,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        ExpenseLabels.template(t, _categories, lang),
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                      ),
                      Text(
                        TemplateDue.daysLate(t, today) == 0
                            ? ExpenseStrings.templatesDueToday.tr()
                            : ExpenseStrings.templatesDueSince.tr(
                                args: <String>['${TemplateDue.daysLate(t, today)}'],
                              ),
                        style: context.type.caption.copyWith(color: c.warning),
                      ),
                    ],
                  ),
                ),
                AppMoney(
                  Money(t.amountMinor, cur),
                  style: context.type.numeric(context.type.bodyStrong),
                ),
                if (widget.canRecord)
                  AppButton(
                    key: ValueKey<String>('expense_due_record_${t.id}'),
                    label: ExpenseStrings.templatesRecord.tr(),
                    variant: AppButtonVariant.soft,
                    onPressed: () => unawaited(
                      openExpenseForm(context, template: t, photoField: widget.photoField),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
