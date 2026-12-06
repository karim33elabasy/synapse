import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/family_role.dart';
import 'package:synapse/features/patients/domain/rules/family_rules.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';

/// The label key for a family role chip.
String familyRoleKey(FamilyRole role) => switch (role) {
  FamilyRole.mother => PatientsStrings.roleMother,
  FamilyRole.father => PatientsStrings.roleFather,
  FamilyRole.son || FamilyRole.daughter => PatientsStrings.roleChild,
  FamilyRole.husband || FamilyRole.wife => PatientsStrings.roleSpouse,
  FamilyRole.brother || FamilyRole.sister => PatientsStrings.roleSibling,
  FamilyRole.grandparent => PatientsStrings.roleGrandparent,
  FamilyRole.grandchild => PatientsStrings.roleGrandchild,
  FamilyRole.other => PatientsStrings.roleOther,
};

/// Everyone in the patient's family with role and balance, and what the family owes together.
/// `[+ Add]` opens [onAdd]; it hides while the licence is read-only or when [onAdd] is null
/// (no `patients.edit`).
class FamilyPanel extends StatelessWidget {
  const FamilyPanel({required this.patientId, this.onAdd, super.key});

  final String patientId;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final BillingFactory? billing = readBillingFactory(context);
    final bool canWrite = LicenceWriteScope.canWrite(context);
    return AppSection(
      title: PatientsStrings.familyTitle.tr(),
      icon: AppIcons.family,
      action: canWrite && onAdd != null
          ? AppButton(
              key: const ValueKey<String>('family_add'),
              label: PatientsStrings.familyAdd.tr(),
              icon: AppIcons.add,
              variant: AppButtonVariant.soft,
              onPressed: onAdd,
            )
          : null,
      child: BlocBuilder<WatchFamilyBalancesCubit, StreamState<List<FamilyMember>>>(
        builder: (BuildContext context, StreamState<List<FamilyMember>> state) {
          if (state is FailureStreamState<List<FamilyMember>>) {
            return Text(
              state.failure.messageKey.tr(),
              style: context.type.body.copyWith(color: c.danger),
            );
          }
          if (state is! SuccessStreamState<List<FamilyMember>>) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
          final List<FamilyMember> all = state.data;
          final List<FamilyMember> others = all
              .where((FamilyMember m) => m.patient.id != patientId)
              .toList(growable: false);
          if (others.isEmpty) {
            return Text(
              PatientsStrings.familyEmpty.tr(),
              style: context.type.body.copyWith(color: c.textMuted),
            );
          }
          final int owed = FamilyTotals.of(all).owedMinor;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final FamilyMember m in others) _MemberRow(member: m, billing: billing),
              // Readiness D1: payments reach only the PCs of roles that collect or review money.
              if (owed > 0 && (billing?.canCollect ?? false))
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
                  child: _Total(owedMinor: owed, billing: billing),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.owedMinor, required this.billing});

  final int owedMinor;
  final BillingFactory? billing;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final BillingFactory? f = billing;
    if (f == null) {
      return const SizedBox.shrink();
    }
    return _WithCurrency(
      billing: f,
      builder: (String currency) {
        final String amount = MoneyFormat.amount(Money(owedMinor, CurrencyCode.of(currency)));
        return Text(
          PatientsStrings.familyOwes.tr(args: <String>[amount]),
          key: const ValueKey<String>('family_total'),
          style: context.type.bodyStrong.copyWith(color: c.danger),
        );
      },
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.billing});

  final FamilyMember member;
  final BillingFactory? billing;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final FamilyRole? role = member.role;
    final BillingFactory? f = billing;
    return AppListTile(
      key: ValueKey<String>('family_${member.patient.id}'),
      leading: AppAvatar(name: member.patient.fullName, size: 32),
      title: member.patient.fullName,
      subtitle: Wrap(
        spacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (role != null) AppChip(label: familyRoleKey(role).tr()),
          if (member.balanceMinor > 0 && f != null && f.canCollect)
            _WithCurrency(
              billing: f,
              builder: (String currency) => AppMoney(
                Money(member.balanceMinor, CurrencyCode.of(currency)),
                style: context.type.caption.copyWith(color: c.danger),
              ),
            ),
        ],
      ),
      trailing: Icon(AppIcons.chevronEnd(context), size: 18, color: c.textMuted),
      onPressed: () => context.go(AppRoutes.patient(member.patient.id)),
    );
  }
}

/// Reads the clinic currency once per widget, not on every rebuild of the family list.
class _WithCurrency extends StatefulWidget {
  const _WithCurrency({required this.billing, required this.builder});

  final BillingFactory billing;
  final Widget Function(String currency) builder;

  @override
  State<_WithCurrency> createState() => _WithCurrencyState();
}

class _WithCurrencyState extends State<_WithCurrency> {
  late final Future<String> _currency = widget.billing.loadCurrency();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _currency,
      builder: (BuildContext context, AsyncSnapshot<String> snap) {
        final String? cur = snap.data;
        return cur == null ? const SizedBox.shrink() : widget.builder(cur);
      },
    );
  }
}
