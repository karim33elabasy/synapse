import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/policy_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_hint.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/apply_down_dialog.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_key_editor.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_tree.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/spread_dialog.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// Settings → Booking policies (`booking.settings`): the tree on one side, the selected node's keys on the other.
class BookingPoliciesScreen extends StatelessWidget {
  const BookingPoliciesScreen({this.canOnline = false, super.key});

  /// The member holds `booking.online_settings`: the online booking block can be changed.
  final bool canOnline;

  Future<void> _set(
    BuildContext context,
    BookingPoliciesState s,
    PolicyKey key,
    Object value,
  ) async {
    final BookingPoliciesCubit cubit = context.read<BookingPoliciesCubit>();
    final PolicyNode? node = s.selected;
    if (node == null) {
      return;
    }
    final List<PolicyNode> below = node.level == PolicyLevel.doctor
        ? const <PolicyNode>[]
        : s.overridingBelow(node, key);
    if (below.isEmpty) {
      await cubit.setValue(key, value);
      return;
    }
    final ApplyDownChoice? choice = await showApplyDownDialog(
      context,
      below: below,
      rowIdOf: (PolicyNode n) => s.rowIdFor(n, key),
    );
    if (choice == null) {
      return;
    }
    await cubit.setValue(key, value, applyDown: choice.mode, applyIds: choice.ids);
  }

  /// "Apply to other branches": the value in force on the selected branch goes to the chosen branches.
  Future<void> _spread(
    BuildContext context,
    BookingPoliciesState s,
    PolicyKey key,
    Object? value,
  ) async {
    final BookingPoliciesCubit cubit = context.read<BookingPoliciesCubit>();
    final PolicyNode? node = s.selected;
    if (node == null || node.level != PolicyLevel.branch) {
      return;
    }
    final List<String>? ids = await showSpreadDialog(
      context,
      keyLabel: policyKeyLabelKey(key).tr(),
      branches: s.branches,
      from: node,
    );
    if (ids == null || ids.isEmpty) {
      return;
    }
    await cubit.setForBranches(ids, key, value);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BookingPoliciesCubit, BookingPoliciesState>(
      listenWhen: (BookingPoliciesState a, BookingPoliciesState b) => a.saved != b.saved,
      listener: (BuildContext context, BookingPoliciesState s) => AppToast.show(
        context,
        message: s.lastSpread > 0
            ? BookingPolicyStrings.bpSpreadDone.counted(s.lastSpread)
            : BookingPolicyStrings.bpSaved.tr(),
      ),
      builder: (BuildContext context, BookingPoliciesState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('back_to_settings'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: () => context.go(AppRoutes.settings),
              ),
              title: BookingPolicyStrings.bpTitle.tr(),
              help: BookingPolicyStrings.bpInfoLevels.tr(),
            ),
            Expanded(child: _body(context, s)),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, BookingPoliciesState s) {
    if (s.loading) {
      return const AppSkeleton();
    }
    if (s.nodes.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.error,
        title: s.failure?.messageKey.tr() ?? PolicyStrings.policyError.tr(),
      );
    }
    final PolicyNode? sel = s.selected;
    return OnlineScope(
      builder: (BuildContext context, bool online) {
        final Widget tree = PolicyTree(
          state: s,
          onSelect: context.read<BookingPoliciesCubit>().select,
        );
        final Widget editor = sel == null
            ? const SizedBox.shrink()
            : AbsorbPointer(
                absorbing: !online,
                child: Opacity(
                  opacity: online ? 1 : 0.5,
                  child: PolicyKeyEditor(
                    key: ValueKey<String>('editor_${sel.key}'),
                    state: s,
                    node: sel,
                    onSet: (PolicyKey k, Object v) => _set(context, s, k, v),
                    onFollow: context.read<BookingPoliciesCubit>().follow,
                    onSpread: sel.level == PolicyLevel.branch && s.branches.length >= 2
                        ? (PolicyKey k, Object? v) => _spread(context, s, k, v)
                        : null,
                    canOnline: canOnline,
                    onPreset: context.read<BookingPoliciesCubit>().applyPreset,
                  ),
                ),
              );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!online)
              Padding(
                padding: const EdgeInsets.all(AppSizes.s12),
                child: AppBanner(
                  message: PolicyStrings.policyOfflineStale.tr(),
                  icon: AppIcons.error,
                  fg: context.colors.warning,
                  bg: context.colors.surfaceSunken,
                ),
              ),
            // The four levels and which one wins, always in view.
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSizes.s16,
                AppSizes.s12,
                AppSizes.s16,
                AppSizes.s8,
              ),
              child: Row(
                spacing: AppSizes.s8,
                children: <Widget>[
                  Icon(AppIcons.info, size: 16, color: context.colors.info),
                  Expanded(
                    child: Text(
                      BookingPolicyStrings.bpOrderLine.tr(),
                      key: const ValueKey<String>('policy_order_line'),
                      style: context.type.body.copyWith(color: context.colors.textPrimary),
                    ),
                  ),
                  AppHint(BookingPolicyStrings.bpOrderHelp.tr()),
                ],
              ),
            ),
            if (s.scoped)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSizes.s16,
                  top: AppSizes.s12,
                  end: AppSizes.s16,
                ),
                child: Text(
                  BookingPolicyStrings.bpScopedNote.tr(),
                  key: const ValueKey<String>('policy_scoped_note'),
                  style: context.type.body.copyWith(color: context.colors.textMuted),
                ),
              ),
            if (s.failure != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSizes.s16),
                child: Text(
                  s.failure!.messageKey.tr(),
                  style: context.type.body.copyWith(color: context.colors.danger),
                ),
              ),
            Expanded(
              // Row follows the reading direction: the tree is on the left in LTR, on the right in RTL.
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(width: 280, child: tree),
                  VerticalDivider(width: 1, color: context.colors.border),
                  Expanded(child: editor),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
