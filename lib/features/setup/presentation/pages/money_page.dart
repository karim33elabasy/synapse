import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/receipts_section.dart';
import 'package:synapse/features/setup/presentation/widgets/money_fee_due_card.dart';
import 'package:synapse/features/setup/presentation/widgets/money_methods_card.dart';

/// Page 7 of the setup guide, "Payments and money" (specs/012 US7, ui-contract Page 7): how patients
/// pay (the country's usual methods, Cash always on), where each non-cash method's money goes, the
/// cash drawer line, when the patient pays, and the receipt basics. Self-contained: it makes its own
/// [MoneySettingsCubit], so every answer is saved exactly as Settings › Money and receipts saves it.
class MoneyPage extends StatelessWidget {
  const MoneyPage({super.key, this.reviewMode = false, this.recommendedFeeDue});

  /// After the guide is finished: the page shows what is saved, editable in place, with no
  /// recommendations.
  final bool reviewMode;

  /// `on_arrival` or `on_visit` from the clinic's recipe; pre-selected while nothing is saved.
  final String? recommendedFeeDue;

  static CurrentMember? _member(BuildContext context) {
    try {
      final SessionState s = context.read<SessionBloc>().state;
      return s is SessionUnlocked ? s.member : null;
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!getIt.isRegistered<SaveClinicRulesUsecase>()) {
      return const SizedBox.shrink();
    }
    return BlocProvider<MoneySettingsCubit>(
      create: (BuildContext c) => MoneySettingsCubit(
        member: _member(c),
        watchMoney: getIt(),
        watchRules: getIt(),
        watchMethods: getIt(),
        watchRoles: getIt(),
        saveRules: getIt(),
        saveMethod: getIt(),
        reorderMethods: getIt(),
        saveRole: getIt(),
        watchCash: getIt(),
        watchAccounts: getIt(),
        saveAccount: getIt(),
        uploadLogoUsecase: getIt(),
        setDestination: getIt(),
      ),
      child: _MoneyPageBody(reviewMode: reviewMode, recommendedFeeDue: recommendedFeeDue),
    );
  }
}

class _MoneyPageBody extends StatelessWidget {
  const _MoneyPageBody({required this.reviewMode, required this.recommendedFeeDue});

  final bool reviewMode;
  final String? recommendedFeeDue;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MoneySettingsCubit, MoneySettingsState>(
      listenWhen: (MoneySettingsState a, MoneySettingsState b) => a.saved != b.saved,
      listener: (BuildContext context, MoneySettingsState s) =>
          AppToast.show(context, message: MoneySettingsStrings.saved.tr()),
      builder: (BuildContext context, MoneySettingsState s) => OnlineScope(
        builder: (BuildContext context, bool online) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            if (!online)
              Text(
                MoneySettingsStrings.needsInternet.tr(),
                style: context.type.body.copyWith(color: context.colors.warning),
              ),
            if (s.failure != null)
              Text(
                s.failure!.messageKey.tr(),
                key: const ValueKey<String>('money_page_failure'),
                style: context.type.body.copyWith(color: context.colors.danger),
              ),
            MoneyMethodsCard(s: s, reviewMode: reviewMode),
            MoneyFeeDueCard(
              key: ValueKey<String>('money_page_fee_${s.money.feeDueSaved}'),
              s: s,
              online: online,
              reviewMode: reviewMode,
              recommendedFeeDue: recommendedFeeDue,
            ),
            ReceiptsSection(
              key: ValueKey<String>('money_page_receipts_${s.money.hashCode}'),
              s: s,
              online: online,
            ),
          ],
        ),
      ),
    );
  }
}
