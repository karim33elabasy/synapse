import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/presentation/cubit/roles_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/staff_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/add_member_sheet.dart';
import 'package:synapse/features/settings/presentation/widgets/member_sheet.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/staff_forms.dart';

/// The clinic's doctors, once (for the "Linked doctor" picker). Empty when the app has none.
Future<List<DoctorEntity>> _doctors() async {
  try {
    final r = await getIt<WatchDoctorsUsecase>()(params: const WatchDoctorsParams()).first;
    final List<DoctorEntity> doctors = r.fold(
      (_) => const <DoctorEntity>[],
      (List<DoctorEntity> d) => d,
    );
    return doctors;
  } catch (_) {
    return const <DoctorEntity>[];
  }
}

typedef StaffActionCubitFactory = StaffActionCubit Function();

/// Settings > Staff: the clinic's members, with add, reset, turn off and role change. The list
/// is readable offline; the actions need the internet.
class StaffScreen extends StatelessWidget {
  const StaffScreen({
    required this.createAction,
    this.withRoles = false,
    this.onOpenTasks,
    super.key,
  });

  /// Opens Tasks (jobs for the staff); null hides the link.
  final VoidCallback? onOpenTasks;

  final StaffActionCubitFactory createAction;

  /// When true (slice 007), a [RolesCubit] is provided above and the member sheet offers the
  /// clinic's roles, custom ones included, instead of the fixed Owner / Receptionist choice.
  final bool withRoles;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return OnlineScope(
      builder: (BuildContext context, bool online) {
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
              title: StaffStrings.title.tr(),
              subtitle: StaffStrings.intro.tr(),
              primaryAction: AppButton(
                key: const ValueKey<String>('staff_add'),
                label: StaffStrings.add.tr(),
                icon: AppIcons.add,
                onPressed: online
                    ? () => showAddMemberSheet(
                        context,
                        createCubit: createAction,
                        roles: withRoles ? context.read<RolesCubit>().state.roles : const [],
                        rolesStream: withRoles
                            ? context.read<RolesCubit>().stream.map((RolesState s) => s.roles)
                            : null,
                      )
                    : null,
              ),
            ),
            if (!online)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppStatusChip(
                    key: const ValueKey<String>('staff_offline_hint'),
                    label: StaffStrings.offlineHint.tr(),
                    tone: AppTone.info,
                    icon: AppIcons.syncOffline,
                  ),
                ),
              ),
            if (onOpenTasks != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                    child: AppCard(
                      padding: const EdgeInsets.all(AppSizes.s4),
                      child: AppListTile(
                        key: const ValueKey<String>('staff_open_tasks'),
                        leading: Icon(AppIcons.checkCircle, color: c.primary),
                        title: TaskStrings.staffLink.tr(),
                        subtitle: Text(
                          TaskStrings.staffLinkBody.tr(),
                          style: context.type.caption.copyWith(color: c.textMuted),
                        ),
                        trailing: Icon(AppIcons.chevronEnd(context), color: c.textMuted),
                        onPressed: onOpenTasks,
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: BlocBuilder<StaffListCubit, StreamState<List<MemberEntity>>>(
                builder: (BuildContext context, StreamState<List<MemberEntity>> state) {
                  if (state is FailureStreamState<List<MemberEntity>>) {
                    return AppErrorState(
                      message: state.failure.messageKey.tr(),
                      retryLabel: ErrorStrings.tryAgain.tr(),
                      onRetry: () => context.read<StaffListCubit>().watch(),
                    );
                  }
                  if (state is! SuccessStreamState<List<MemberEntity>>) {
                    return const AppSkeleton(rows: 3);
                  }
                  return Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSizes.s8),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: state.data.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s4),
                          itemBuilder: (BuildContext context, int i) {
                            final MemberEntity m = state.data[i];
                            return AppListTile(
                              key: ValueKey<String>('member_${m.id}'),
                              title: m.displayName,
                              leading: AppAvatar(name: m.displayName),
                              subtitle: Text(
                                <String>[
                                  memberRoleLabel(m),
                                  m.signInName,
                                  if (_differs(context, m) case final int n when n > 0)
                                    StaffStrings.ownPermsDiffers.counted(n),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.type.caption.copyWith(color: c.textMuted),
                              ),
                              trailing: _status(m),
                              onPressed: () async {
                                final List<DoctorEntity> doctors = await _doctors();
                                if (!context.mounted) {
                                  return;
                                }
                                await showMemberSheet(
                                  context,
                                  member: m,
                                  online: online,
                                  createCubit: createAction,
                                  roles: withRoles ? context.read<RolesCubit>().state.roles : null,
                                  doctors: doctors,
                                  canEditPermissions:
                                      _me(context)?.can(Permission.rolesEdit) ?? false,
                                  selfId: _me(context)?.memberId,
                                  takenDoctorIds: <String>{
                                    for (final MemberEntity o in state.data)
                                      if (o.id != m.id && o.doctorId != null) o.doctorId!,
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  static Widget _status(MemberEntity m) {
    if (!m.isActive) {
      return AppStatusChip(label: StaffStrings.statusOff.tr(), tone: AppTone.danger);
    }
    if (m.mustChangePassword) {
      return AppStatusChip(label: StaffStrings.statusMustChange.tr(), tone: AppTone.warning);
    }
    return AppStatusChip(label: StaffStrings.statusActive.tr(), tone: AppTone.success);
  }
}

/// The signed-in member, when a session is above (null in tests without one).
CurrentMember? _me(BuildContext context) {
  final SessionBloc? bloc = context.read<SessionBloc?>();
  final SessionState? s = bloc?.state;
  return s is SessionUnlocked ? s.member : null;
}

/// In how many permissions [m] differs from their role (specs/031 A); 0 without the roles list.
int _differs(BuildContext context, MemberEntity m) {
  if (m.permissionOverrides.isEmpty) {
    return 0;
  }
  final RolesCubit? roles = context.read<RolesCubit?>();
  final Role? role = roles?.state.roles.where((Role r) => r.id == m.roleId).firstOrNull;
  if (role == null) {
    return m.permissionOverrides.length;
  }
  return EffectivePermissions.differences(
    role: role.permissions,
    roleKey: role.key,
    overrides: m.permissionOverrides,
  );
}
