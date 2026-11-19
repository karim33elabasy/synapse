import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/presentation/cubit/roles_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/staff_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/add_member_sheet.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/preset_role_picker.dart';
import 'package:synapse/features/settings/presentation/widgets/staff_forms.dart';
import 'package:synapse/features/setup/domain/rules/clinic_recipes.dart';
import 'package:synapse/features/setup/domain/staff_readiness.dart';
import 'package:synapse/features/setup/domain/staff_readiness_usecases.dart';

/// Ready / Not signed in yet for every member, live while the page is open.
class StaffReadinessCubit extends StreamCubit<StaffReadiness> {
  StaffReadinessCubit({required this.watchUsecase});

  final WatchStaffReadinessUsecase watchUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));
}

/// Page 8 of the setup guide, "Who works at the front?" (specs/012 ui-contract Page 8): the
/// recipe's staff suggestion with "Add" per role, the team with "Ready" or "Not signed in yet", and
/// the warning when nobody but the owner can work the desk. It provides its own cubits.
class StaffPage extends StatelessWidget {
  const StaffPage({
    super.key,
    this.reviewMode = false,
    required this.suggestions,
    required this.deskMembers,
    required this.frontNoun,
  });

  /// After the guide is finished: the page shows the team, and only suggestions not met yet.
  final bool reviewMode;
  final List<StaffSuggestion> suggestions;

  /// Active members, other than the owner, who can work the desk; 0 shows the warning.
  final int deskMembers;

  /// Where the front work happens, already translated ("the reception", "the front desk").
  final String frontNoun;

  static StaffActionCubit _action() => StaffActionCubit(
    createUsecase: getIt(),
    resetUsecase: getIt(),
    setActiveUsecase: getIt(),
    setRoleUsecase: getIt(),
    setGenderUsecase: getIt(),
    setMemberRoleUsecase: getIt(),
    setDoctorUsecase: getIt(),
  );

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<StaffListCubit>(
          create: (_) => StaffListCubit(watchStaffUsecase: getIt())..watch(),
        ),
        BlocProvider<RolesCubit>(
          create: (_) => RolesCubit(watch: getIt(), copy: getIt(), delete: getIt()),
        ),
        BlocProvider<StaffReadinessCubit>(
          create: (_) => StaffReadinessCubit(watchUsecase: getIt())..watch(),
        ),
      ],
      child: OnlineScope(
        builder: (BuildContext context, bool online) => _Body(page: this, online: online),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.page, required this.online});

  final StaffPage page;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final List<Role> roles = context.watch<RolesCubit>().state.roles;
    final StreamState<List<MemberEntity>> list = context.watch<StaffListCubit>().state;
    final List<MemberEntity>? members = list is SuccessStreamState<List<MemberEntity>>
        ? list.data.where((MemberEntity m) => m.isActive).toList()
        : null;
    void add(String? key) =>
        showAddMemberSheet(context, createCubit: StaffPage._action, roles: roles, roleKey: key);
    final Map<String, String?> keyOfRole = <String, String?>{
      for (final Role r in roles) r.id: r.key,
    };
    int addedAs(String key) => (members ?? const <MemberEntity>[])
        .where((MemberEntity m) => keyOfRole[m.roleId] == key)
        .length;
    final List<StaffSuggestion> shown = <StaffSuggestion>[
      for (final StaffSuggestion s in page.suggestions)
        if (!page.reviewMode || addedAs(s.role) < s.count) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s20,
      children: <Widget>[
        Text(
          page.reviewMode
              ? StaffStrings.setupReviewTitle.tr()
              : StaffStrings.setupQuestion.tr(args: <String>[page.frontNoun]),
          style: context.type.title,
        ),
        if (page.deskMembers == 0)
          AppAlertStrip(
            key: const ValueKey<String>('staff_desk_warning'),
            message: StaffStrings.deskWarning.tr(),
            tone: AppAlertTone.warning,
          ),
        if (!online)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppStatusChip(
              label: StaffStrings.offlineHint.tr(),
              tone: AppTone.info,
              icon: AppIcons.syncOffline,
            ),
          ),
        if (shown.isNotEmpty && roles.isNotEmpty)
          AppCard(
            key: const ValueKey<String>('staff_suggestions'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s4,
              children: <Widget>[
                Text(StaffStrings.setupSuggest.tr(), style: context.type.bodyStrong),
                for (final StaffSuggestion s in shown)
                  _SuggestionTile(
                    suggestion: s,
                    label: presetLabelIn(roles, s.role),
                    added: addedAs(s.role),
                    onAdd: online && availablePresetKeys(roles).contains(s.role)
                        ? () => add(s.role)
                        : null,
                  ),
              ],
            ),
          ),
        if (members == null) const AppSkeleton(rows: 3) else _Team(members: members),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            key: const ValueKey<String>('staff_page_add'),
            label: StaffStrings.setupAddOther.tr(),
            icon: AppIcons.add,
            variant: AppButtonVariant.secondary,
            onPressed: online ? () => add(null) : null,
          ),
        ),
      ],
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.suggestion,
    required this.label,
    required this.added,
    required this.onAdd,
  });

  final StaffSuggestion suggestion;
  final String label;
  final int added;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final bool met = added >= suggestion.count;
    return AppListTile(
      key: ValueKey<String>('staff_suggestion_${suggestion.role}'),
      title: label,
      description: roleOneLiner(suggestion.role),
      leading: Icon(
        met ? AppIcons.checkCircle : AppIcons.user,
        color: met ? context.colors.success : context.colors.textMuted,
      ),
      subtitle: Text(
        StaffStrings.setupSuggestCount.tr(args: <String>['$added', '${suggestion.count}']),
        style: context.type.caption.copyWith(color: context.colors.textMuted),
      ),
      trailing: AppButton(
        key: ValueKey<String>('staff_suggestion_add_${suggestion.role}'),
        label: StaffStrings.setupAdd.tr(),
        icon: AppIcons.add,
        variant: met ? AppButtonVariant.secondary : AppButtonVariant.primary,
        onPressed: onAdd,
      ),
    );
  }
}

/// The active members with whether each can actually work yet.
class _Team extends StatelessWidget {
  const _Team({required this.members});

  final List<MemberEntity> members;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final StreamState<StaffReadiness> s = context.watch<StaffReadinessCubit>().state;
    final StaffReadiness r = s is SuccessStreamState<StaffReadiness>
        ? s.data
        : StaffReadiness.unknown;
    final bool loading = s is LoadingStreamState<StaffReadiness>;
    final DateTime? at = r.checkedAt;
    final String? note = r.live || loading
        ? null
        : at == null
        ? StaffStrings.readyNeedsInternet.tr()
        : StaffStrings.readyLastChecked.tr(args: <String>[_when(at, context.locale.languageCode)]);
    return AppCard(
      key: const ValueKey<String>('staff_team'),
      padding: const EdgeInsets.all(AppSizes.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s4,
        children: <Widget>[
          if (members.isEmpty) Text(StaffStrings.setupNoMembers.tr(), style: context.type.body),
          for (final MemberEntity m in members)
            AppListTile(
              key: ValueKey<String>('staff_page_member_${m.id}'),
              title: m.displayName,
              leading: AppAvatar(name: m.displayName),
              subtitle: Text(
                '${memberRoleLabel(m)} · ${m.signInName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
              trailing: loading ? null : _chip(m, r),
            ),
          if (note != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSizes.s12, top: AppSizes.s4),
              child: Text(
                note,
                key: const ValueKey<String>('staff_ready_note'),
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _chip(MemberEntity m, StaffReadiness r) {
    // A member who still has to choose a password cannot be ready, whatever the last check said.
    final bool? ready = m.mustChangePassword ? false : r.isReady(m.id);
    return switch (ready) {
      true => AppStatusChip(label: StaffStrings.readyYes.tr(), tone: AppTone.success),
      false => AppStatusChip(label: StaffStrings.readyNotYet.tr(), tone: AppTone.warning),
      null => AppStatusChip(label: StaffStrings.readyUnknown.tr(), tone: AppTone.neutral),
    };
  }

  /// "10:42" today, else the date and time.
  static String _when(DateTime at, String lang) {
    final DateTime now = DateTime.now();
    if (at.year == now.year && at.month == now.month && at.day == now.day) {
      return '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    }
    return AppFormat.dateTime(at.toUtc(), lang);
  }
}
