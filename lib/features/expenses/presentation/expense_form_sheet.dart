import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_form_cubit.dart';
import 'package:synapse/features/expenses/presentation/widgets/bill_photo_field.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_form_fields.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';
import 'package:synapse/features/expenses/presentation/widgets/linked_line_field.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';

/// Opens the full expense form ("Add expense", specs/014 US3), prefilled from [template] when given
/// (US4 "Record"). The bill photo (US6) shows when this PC keeps photos. [payVendor] opens it as a
/// payment to a vendor (what is owed prefilled; changing the amount pays part of it).
Future<void> openExpenseForm(
  BuildContext context, {
  ExpenseTemplate? template,
  ({String id, String name, int amountMinor, String? categoryId})? payVendor,
}) async {
  CurrentMember? member;
  try {
    final SessionState s = context.read<SessionBloc>().state;
    member = s is SessionUnlocked ? s.member : null;
  } on Object {
    member = null;
  }
  LicenceCubit? licence;
  try {
    licence = context.read<LicenceCubit>();
  } on Object {
    licence = null;
  }
  if (!ExpenseRules.canRecord(member) || (licence != null && !licence.state.canWrite)) {
    AppToast.show(context, message: ExpenseStrings.formNotAllowed.tr(), tone: AppTone.warning);
    return;
  }
  final CurrentIdentity who = getIt<CurrentIdentity>();
  final CurrencyCode cur = CurrencyCode.of(getIt<ClinicRulesWatcher>().current.currency);
  final DateTime now = getIt<ClockService>().now().toLocal();
  await showAppSideSheet<void>(
    context,
    width: AppSizes.sheetWide,
    builder: (BuildContext _) => BlocProvider<ExpenseFormCubit>(
      create: (_) => ExpenseFormCubit(
        member: member,
        branchId: who.branchId,
        deviceId: who.deviceId,
        today: DateTime(now.year, now.month, now.day),
        template: template,
        payVendor: payVendor,
        watchCategories: getIt(),
        watchAccounts: getIt(),
        watchOpenDay: getIt(),
        watchRecordVat: getIt(),
        watchDoctors: getIt(),
        recentPayees: getIt(),
        record: getIt(),
        saveTemplate: getIt(),
        watchVendors: getIt.isRegistered<WatchVendorsUsecase>()
            ? getIt<WatchVendorsUsecase>()
            : null,
        watchVendorTotals: getIt.isRegistered<WatchVendorTotalsUsecase>()
            ? getIt<WatchVendorTotalsUsecase>()
            : null,
        orgId: who.orgId,
        uploads: getIt.isRegistered<UploadQueue>() ? getIt<UploadQueue>() : null,
      )..start(),
      child: ExpenseFormSheet(
        currency: cur,
        approvals: getIt<ApprovalAsker>(),
        linkableLines: getIt.isRegistered<WatchLinkableLinesUsecase>()
            ? getIt<WatchLinkableLinesUsecase>()
            : null,
      ),
    ),
  );
}

/// The full form: the quick-sheet fields plus the account, date, reference, doctor and VAT.
class ExpenseFormSheet extends StatelessWidget {
  const ExpenseFormSheet({required this.currency, this.approvals, this.linkableLines, super.key});

  final CurrencyCode currency;

  /// The patients' services a Lab bill can be linked to (specs/015 T028); null hides the field.
  final WatchLinkableLinesUsecase? linkableLines;

  /// Turns an expense above the role's limit into a request (null: no approvals here).
  final ApprovalAsker? approvals;

  @override
  Widget build(BuildContext context) {
    final ExpenseFormCubit cubit = context.read<ExpenseFormCubit>();
    final String lang = context.locale.languageCode;
    return BlocConsumer<ExpenseFormCubit, ExpenseFormState>(
      listenWhen: (ExpenseFormState a, ExpenseFormState b) =>
          a.savedId != b.savedId && b.savedId != null,
      listener: (BuildContext context, ExpenseFormState s) {
        AppToast.show(context, message: ExpenseStrings.formSaved.tr());
        Navigator.of(context).pop();
      },
      builder: (BuildContext context, ExpenseFormState s) {
        final ExpenseTemplate? t = cubit.template;
        final String? payee = cubit.payVendor?.name;
        final String title = payee != null
            ? VendorStrings.formTitlePay.tr(args: <String>[payee])
            : t == null
            ? ExpenseStrings.formTitle.tr()
            : ExpenseStrings.formTitleTemplate.tr(
                args: <String>[
                  ExpenseLabels.template(t, <String, ExpenseCategory>{
                    for (final ExpenseCategory c in s.categories) c.id: c,
                  }, lang),
                ],
              );
        return AppSideSheet(
          title: title,
          closeTooltip: ExpenseStrings.formClose.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: _Footer(currency: currency, approvals: approvals),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              ExpenseCategoryChips(state: s, onPick: cubit.setCategory),
              ExpenseAmountField(
                currency: currency,
                initialMinor: s.draft.amountMinor,
                onChanged: cubit.setAmount,
              ),
              if (t != null && cubit.amountChanged)
                ExpenseUseAmountBox(
                  value: s.useAmountFromNow,
                  onChanged: cubit.setUseAmountFromNow,
                ),
              ExpenseAccountField(state: s, onPick: cubit.setAccount),
              if (cubit.daysBack > 0)
                ExpenseDateField(
                  today: cubit.today,
                  daysBack: cubit.daysBack,
                  onDate: cubit.setDate,
                ),
              if (linkableLines != null && cubit.isLab)
                LinkedLineField(
                  watch: linkableLines!,
                  today: cubit.today,
                  value: s.draft.invoiceLineId,
                  onChanged: cubit.setLinkedLine,
                ),
              ExpenseTextFields(state: s, cubit: cubit, currency: currency),
              if (s.recordVat) ExpenseVatFields(currency: currency, state: s, cubit: cubit),
              if (cubit.uploads != null)
                BillPhotoField(
                  localPath: s.draft.photoLocalPath,
                  onChanged: cubit.setPhoto,
                  keep: cubit.uploads!.keep,
                ),
              if (s.failure != null)
                Text(
                  s.failure!.messageKey.tr(),
                  key: const ValueKey<String>('expense_form_failure'),
                  style: context.type.body.copyWith(color: context.colors.danger),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.currency, required this.approvals});

  final CurrencyCode currency;
  final ApprovalAsker? approvals;

  String? _why(ExpenseFormCubit cubit) {
    if (!cubit.state.loaded) {
      return ExpenseStrings.formWhyLoading.tr();
    }
    return switch (cubit.problem) {
      null => null,
      ExpenseProblem.noCategory => ExpenseStrings.formWhyCategory.tr(),
      ExpenseProblem.noAmount => ExpenseStrings.formWhyAmount.tr(),
      ExpenseProblem.noAccount => ExpenseStrings.formWhyAccount.tr(),
      ExpenseProblem.noOpenDay => ExpenseStrings.errNoOpenDay.tr(),
      ExpenseProblem.badDate => ExpenseStrings.formWhyDate.tr(),
      ExpenseProblem.badVat => ExpenseStrings.formWhyVat.tr(),
      _ => ExpenseStrings.formWhyTooLong.tr(),
    };
  }

  /// Asks a manager, exactly like an over-limit discount (slice 007), then saves once approved.
  Future<void> _askApproval(BuildContext context, ExpenseFormCubit cubit) async {
    final ExpenseFormState s = cubit.state;
    final String amount = ExpenseLabels.money(s.draft.amountMinor, currency);
    final String? id = await approvals?.ask(
      context,
      kind: ApprovalKind.expense,
      entity: 'expenses',
      entityId: cubit.expenseId,
      branchId: s.account?.branchId ?? cubit.branchId,
      amountMinor: s.draft.amountMinor,
      reason: s.draft.note.trim().length > 200
          ? s.draft.note.trim().substring(0, 200)
          : s.draft.note.trim(),
      summary: ApprovalStrings.approvalsExpenseOver.tr(args: <String>[amount]),
    );
    // Only when the amount is still the one that was approved.
    if (id != null && cubit.state.draft.amountMinor == s.draft.amountMinor) {
      cubit.setApproval(id);
      await cubit.save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseFormCubit cubit = context.read<ExpenseFormCubit>();
    return BlocBuilder<ExpenseFormCubit, ExpenseFormState>(
      builder: (BuildContext context, ExpenseFormState s) {
        final String? why = _why(cubit);
        final bool ask = cubit.needsApproval;
        final int limit = cubit.limitMinor ?? 0;
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            AppButton(
              key: const ValueKey<String>('expense_form_save'),
              label: ask
                  ? ExpenseStrings.formAsk.tr(args: <String>[ExpenseLabels.money(limit, currency)])
                  : ExpenseStrings.formSave.tr(),
              isLoading: s.busy,
              disabledReason: why,
              onPressed: why != null || s.busy || (ask && approvals == null)
                  ? null
                  : () => unawaited(ask ? _askApproval(context, cubit) : cubit.save()),
            ),
          ],
        );
      },
    );
  }
}
