import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';
import 'package:synapse/features/audit/presentation/cubit/audit_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_back_button.dart';

/// The change history (`/settings/audit`): who did what, newest first.
class AuditScreen extends StatelessWidget {
  const AuditScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuditCubit, AuditState>(
      builder: (BuildContext context, AuditState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(leading: const SettingsBackButton(), title: AuditStrings.auditTitle.tr()),
            _Filters(state: s),
            const SizedBox(height: AppSizes.s12),
            Expanded(
              child: OnlineScope(
                builder: (BuildContext context, bool online) => _body(context, s, online),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, AuditState s, bool online) {
    switch (s.status) {
      case AuditStatus.loading:
        return const AppSkeleton();
      case AuditStatus.error:
        return _errorBody(context, s);
      case AuditStatus.ready:
        if (s.entries.isEmpty) {
          return _emptyBody(context, s);
        }
        final int extra = (online ? 0 : 1);
        return ListView.separated(
          itemCount: s.entries.length + extra + (s.mayHaveMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s8),
          itemBuilder: (BuildContext context, int i) {
            if (!online && i == 0) {
              return Text(
                AuditStrings.auditOfflineStale.tr(),
                key: const ValueKey<String>('audit_offline'),
                style: context.type.body.copyWith(color: context.colors.warning),
              );
            }
            final int idx = i - extra;
            if (idx >= s.entries.length) {
              return Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  key: const ValueKey<String>('audit_more'),
                  label: AuditStrings.auditLoadMore.tr(),
                  onPressed: context.read<AuditCubit>().loadMore,
                ),
              );
            }
            return _Row(entry: s.entries[idx]);
          },
        );
    }
  }
}

/// The real reason the log did not load (the failure's own words), with the retry.
Widget _errorBody(BuildContext context, AuditState s) {
  final Failure? f = s.failure;
  final String locale = context.locale.toString();
  return AppEmptyState(
    icon: AppIcons.error,
    title: AuditStrings.auditError.tr(),
    body: f == null
        ? null
        : <String>[
            f.messageKey.tr(),
            AuditStrings.auditErrorDetail.tr(args: <String>[f.errorMessage]),
            if (s.filter.from != null) _rangeText(s.filter, locale),
          ].join('\n'),
    action: AppButton(
      label: ErrorStrings.tryAgain.tr(),
      variant: AppButtonVariant.secondary,
      onPressed: context.read<AuditCubit>().start,
    ),
  );
}

/// "No activity from 1 Dec to 7 Dec" with the way out: a wider range.
Widget _emptyBody(BuildContext context, AuditState s) {
  final AuditFilter f = s.filter;
  final String locale = context.locale.toString();
  final bool narrowed = f.group != AuditGroup.all || f.memberId != null;
  return AppEmptyState(
    icon: Icons.history,
    title: f.from == null
        ? AuditStrings.auditEmpty.tr()
        : AuditStrings.auditEmptyRange.tr(
            args: <String>[AppFormat.date(f.from!, locale), AppFormat.date(_lastDay(f), locale)],
          ),
    body: narrowed ? AuditStrings.auditEmptyFiltered.tr() : null,
    action: s.preset == AuditRangePreset.days30
        ? null
        : AppButton(
            key: const ValueKey<String>('audit_empty_wider'),
            label: AuditStrings.auditShowMonth.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => context.read<AuditCubit>().setPreset(AuditRangePreset.days30),
          ),
  );
}

/// The last day inside the filter's range (its `to` is the start of the day after).
DateTime _lastDay(AuditFilter f) {
  final DateTime to = f.to ?? f.from!;
  return f.to == null ? to : DateTime(to.year, to.month, to.day - 1);
}

String _rangeText(AuditFilter f, String locale) {
  if (f.from == null) {
    return AuditStrings.auditAllDates.tr();
  }
  String d(DateTime x) => AppFormat.date(x, locale);
  final DateTime last = _lastDay(f);
  return f.from!.year == last.year && f.from!.month == last.month && f.from!.day == last.day
      ? d(f.from!)
      : AuditStrings.auditShowing.tr(args: <String>[d(f.from!), d(last)]);
}

class _Filters extends StatelessWidget {
  const _Filters({required this.state});

  final AuditState state;

  @override
  Widget build(BuildContext context) {
    final AuditCubit cubit = context.read<AuditCubit>();
    String groupLabel(AuditGroup g) {
      switch (g) {
        case AuditGroup.all:
          return AuditStrings.auditFilterAll.tr();
        case AuditGroup.roles:
          return AuditStrings.auditGroupRoles.tr();
        case AuditGroup.approvals:
          return AuditStrings.auditGroupApprovals.tr();
        case AuditGroup.money:
          return AuditStrings.auditGroupMoney.tr();
        case AuditGroup.security:
          return AuditStrings.auditGroupSecurity.tr();
      }
    }

    String presetLabel(AuditRangePreset p) {
      switch (p) {
        case AuditRangePreset.today:
          return AuditStrings.auditRangeToday.tr();
        case AuditRangePreset.days7:
          return AuditStrings.auditRange7.tr();
        case AuditRangePreset.days30:
          return AuditStrings.auditRange30.tr();
        case AuditRangePreset.thisMonth:
          return AuditStrings.auditRangeMonth.tr();
        case AuditRangePreset.custom:
          return AuditStrings.auditRangeCustom.tr();
      }
    }

    final String locale = context.locale.toString();
    final DateTime? from = state.filter.from;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final AuditGroup g in AuditGroup.values)
          AppChip(
            key: ValueKey<String>('audit_group_${g.name}'),
            label: groupLabel(g),
            selected: state.filter.group == g,
            onPressed: () => cubit.setGroup(g),
          ),
        SizedBox(
          width: 200,
          child: AppSelect<String?>(
            items: <String?>[null, ...state.members.map((({String id, String name}) m) => m.id)],
            labelOf: (String? id) => id == null
                ? AuditStrings.auditFilterAll.tr()
                : state.members.firstWhere((({String id, String name}) m) => m.id == id).name,
            value: state.filter.memberId,
            onChanged: cubit.setMember,
            placeholder: AuditStrings.auditFilterWho.tr(),
          ),
        ),
        for (final AuditRangePreset p in AuditRangePreset.values)
          AppChip(
            key: ValueKey<String>('audit_range_${p.name}'),
            label: p == AuditRangePreset.custom && state.preset == p && from != null
                ? _rangeText(state.filter, locale)
                : presetLabel(p),
            icon: p == AuditRangePreset.custom ? AppIcons.calendar : null,
            selected: state.preset == p,
            onPressed: p == AuditRangePreset.custom
                ? () => _pickRange(context, state, cubit)
                : () => cubit.setPreset(p),
          ),
        SizedBox(
          width: double.infinity,
          child: Text(
            _rangeText(state.filter, locale),
            key: const ValueKey<String>('audit_range_text'),
            style: context.type.caption.copyWith(color: context.colors.textSecondary),
          ),
        ),
      ],
    );
  }
}

Future<void> _pickRange(BuildContext context, AuditState state, AuditCubit cubit) async {
  final DateTime now = cubit.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final AuditFilter f = state.filter;
  // Opens on the range already shown, so the first tap is a normal "pick the first day" and not a
  // tap on an empty picker that seems to do nothing.
  final DateTimeRange? r = await showDateRangePicker(
    context: context,
    firstDate: DateTime(2020),
    lastDate: today.add(const Duration(days: 1)),
    initialDateRange: f.from == null
        ? null
        : DateTimeRange(start: f.from!, end: _lastDay(f).isAfter(today) ? today : _lastDay(f)),
    helpText: AuditStrings.auditPickHelp.tr(),
  );
  if (r == null) {
    return; // Cancelled: keep the range already picked.
  }
  cubit.setRange(r.start, DateTime(r.end.year, r.end.month, r.end.day + 1));
}

class _Row extends StatelessWidget {
  const _Row({required this.entry});

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String when =
        '${AppFormat.date(entry.at, context.locale.languageCode)}, ${AppFormat.time24(entry.at)}';
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s12),
      child: AppPressable(
        semanticLabel: auditActionText(entry),
        onPressed: entry.hasDetails ? () => _showDetails(context, entry) : null,
        builder: (BuildContext context, PressState _) => Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    auditActionText(entry),
                    style: context.type.body.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    <String>[
                      when,
                      if ((entry.memberName ?? '').isNotEmpty) memberNameLabel(entry.memberName!),
                    ].join('  ·  '),
                    style: context.type.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            if (entry.hasDetails)
              Icon(AppIcons.chevronEnd(context), size: AppSizes.iconDesktop, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

/// The sentence for one entry, in the current language.
String auditActionText(AuditEntry e) {
  final String n = e.name ?? '';
  switch (e.action) {
    case 'role_created':
      return AuditStrings.auditRoleCreated.tr(args: <String>[n]);
    case 'role_saved':
      return AuditStrings.auditRoleSaved.tr(args: <String>[n]);
    case 'role_copied':
      return AuditStrings.auditRoleCopied.tr(args: <String>[n]);
    case 'role_deleted':
      return AuditStrings.auditRoleDeleted.tr(args: <String>[n]);
    case 'member_role_reassigned':
      return AuditStrings.auditMemberRoleReassigned.tr(args: <String>[n]);
    case 'approval_requested':
      return AuditStrings.auditApprovalRequested.tr(args: <String>[n]);
    case 'approval_decided':
      return AuditStrings.auditApprovalDecided.tr(args: <String>[e.decision ?? '']);
    case 'approval_expired':
      return AuditStrings.auditApprovalExpired.tr();
    case 'approval_pin_locked':
      return AuditStrings.auditApprovalPinLocked.tr();
    case 'approval_policy_changed':
      return AuditStrings.auditApprovalPolicyChanged.tr();
    case 'queue_step_undone':
      return AuditStrings.auditQueueStepUndone.tr(args: <String>[n]);
    case 'branch_added':
      return AuditStrings.auditBranchAdded.tr(args: <String>[n]);
    case 'branch_changed':
      return AuditStrings.auditBranchChanged.tr(args: <String>[n]);
    case 'branch_turned_off':
      return AuditStrings.auditBranchTurnedOff.tr(args: <String>[n]);
    case 'payment_destination_changed':
      return AuditStrings.auditPaymentDestinationChanged.tr(args: <String>[n]);
    default:
      final String? key = AuditStrings.actionLabelKey(e.action);
      return key == null ? e.action.replaceAll('_', ' ') : key.tr();
  }
}

String _permissionTitle(String key) => 'permissions.$key.title'.tr();

String _limitLabel(String key) {
  switch (key) {
    case 'max_discount_pct':
      return RolesStrings.rolesLimitDiscount.tr();
    case 'edit_days_back':
      return RolesStrings.rolesLimitDaysBack.tr();
    case 'can_approve_up_to_pct':
      return RolesStrings.rolesLimitApprove.tr();
    default:
      return key.replaceAll('_', ' ');
  }
}

String _limitsText(Map<String, Object?> m) =>
    m.entries.map((MapEntry<String, Object?> e) => '${_limitLabel(e.key)}: ${e.value}').join('\n');

void _showDetails(BuildContext context, AuditEntry e) {
  showDialog<void>(
    context: context,
    builder: (BuildContext context) {
      final AppColors c = context.colors;
      Widget block(String title, String text) => Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: context.type.caption.copyWith(color: c.textSecondary)),
            Text(text, style: context.type.body.copyWith(color: c.textPrimary)),
          ],
        ),
      );
      return AppDialog(
        title: AuditStrings.auditDetails.tr(),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (e.added.isNotEmpty)
                block(AuditStrings.auditAdded.tr(), e.added.map(_permissionTitle).join('\n')),
              if (e.removed.isNotEmpty)
                block(AuditStrings.auditRemoved.tr(), e.removed.map(_permissionTitle).join('\n')),
              if (e.limitsBefore.isNotEmpty)
                block(AuditStrings.auditLimitsBefore.tr(), _limitsText(e.limitsBefore)),
              if (e.limitsAfter.isNotEmpty)
                block(AuditStrings.auditLimitsAfter.tr(), _limitsText(e.limitsAfter)),
              if ((e.reason ?? '').isNotEmpty) block('', e.reason!),
              if (!e.hasStructured && (e.rawDiff ?? '').isNotEmpty)
                block(AuditStrings.auditRaw.tr(), e.rawDiff!),
            ],
          ),
        ),
        actions: <Widget>[
          AppButton(label: CommonStrings.close.tr(), onPressed: () => Navigator.of(context).pop()),
        ],
      );
    },
  );
}
