import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/devices/domain/clinic_device.dart';
import 'package:synapse/features/devices/presentation/devices_cubit.dart';
import 'package:synapse/features/devices/presentation/web_access_card.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_back_button.dart';

/// Settings › Devices (review D item 19, permission devices.manage): one card per PC of the clinic, with who is
/// on it and when it was last seen, Rename, and Remove from clinic (stolen or being replaced). Needs the internet.
class DevicesScreen extends StatelessWidget {
  const DevicesScreen({required this.thisDeviceId, required this.now, super.key});

  /// This PC (it cannot remove itself).
  final String thisDeviceId;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: const SettingsBackButton(),
          title: DevicesStrings.manageTitle.tr(),
          subtitle: DevicesStrings.manageIntro.tr(),
        ),
        OnlineScope(
          builder: (BuildContext context, bool online) => Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: WebAccessCard(online: online),
          ),
        ),
        Expanded(
          child: OnlineScope(
            builder: (BuildContext context, bool online) => BlocBuilder<DevicesCubit, DevicesState>(
              builder: (BuildContext context, DevicesState s) => _body(context, s, online),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(BuildContext context, DevicesState s, bool online) {
    final DevicesCubit cubit = context.read<DevicesCubit>();
    if (!s.loaded) {
      return const AppSkeleton(rows: 4);
    }
    if (s.devices.isEmpty && s.failure != null) {
      return _loadError(context, s.failure!, cubit);
    }
    if (s.devices.isEmpty) {
      return AppEmptyState(icon: AppIcons.pc, title: DevicesStrings.empty.tr());
    }
    final DateTime at = now().toUtc();
    final String? newest = ClinicDevice.newestOf(s.devices.map((ClinicDevice d) => d.appVersion));
    return ListView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      children: <Widget>[
        for (final ClinicDevice d in s.devices) ...<Widget>[
          _DeviceCard(
            key: ValueKey<String>('device_${d.code}'),
            device: d,
            isThisPc: d.id == thisDeviceId,
            now: at,
            newest: newest,
            canAct: online && !s.busy,
          ),
          const SizedBox(height: AppSizes.s12),
        ],
      ],
    );
  }
}

/// Says WHY the list is missing: no permission, no internet, or a server problem. Never "need the
/// internet" for a refusal.
Widget _loadError(BuildContext context, Failure f, DevicesCubit cubit) {
  final bool refused = f is NotAllowedFailure;
  final bool offline = f is NeedsInternetFailure;
  return AppEmptyState(
    key: ValueKey<String>(refused ? 'devices_not_allowed' : 'devices_load_failed'),
    icon: refused ? AppIcons.lock : AppIcons.error,
    title: refused
        ? DevicesStrings.noPermission.tr()
        : (offline ? DevicesStrings.loadOffline.tr() : DevicesStrings.loadFailed.tr()),
    body: refused || offline ? null : DevicesStrings.loadDetail.tr(args: <String>[f.errorMessage]),
    action: AppButton(
      key: const ValueKey<String>('devices_retry'),
      label: DevicesStrings.retry.tr(),
      variant: AppButtonVariant.secondary,
      onPressed: cubit.load,
    ),
  );
}

String _ago(Duration d) {
  if (d.inMinutes < 60) {
    return DevicesStrings.agoMinutes.tr(args: <String>['${d.inMinutes < 1 ? 1 : d.inMinutes}']);
  }
  if (d.inHours < 48) {
    return DevicesStrings.agoHours.tr(args: <String>['${d.inHours}']);
  }
  return DevicesStrings.agoDays.counted(d.inDays);
}

String _os(ClinicDevice d) {
  final String name = switch (d.os) {
    'windows' => 'Windows',
    'macos' => 'macOS',
    'linux' => 'Linux',
    'android' => 'Android',
    'ios' => 'iOS',
    final String? o => o ?? '',
  };
  return <String>[name, ?d.osVersion].where((String s) => s.isNotEmpty).join(' ');
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.isThisPc,
    required this.now,
    required this.canAct,
    this.newest,
    super.key,
  });

  final ClinicDevice device;
  final bool isThisPc;
  final DateTime now;

  /// The newest app version in the clinic, to spot a PC far behind it.
  final String? newest;
  final bool canAct;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final ClinicDevice d = device;
    final String facts = <String>[
      ?d.branchName,
      _os(d),
      if (d.appVersion != null) DevicesStrings.version.tr(args: <String>[d.appVersion!]),
    ].where((String s) => s.isNotEmpty).join(' · ');
    final int? clockOff = d.clockOffMinutes;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.pc, size: 20, color: c.textMuted),
              Expanded(
                child: Text(
                  '${d.name} (${d.code})',
                  style: context.type.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (facts.isNotEmpty) Text(facts, style: context.type.body.copyWith(color: c.textMuted)),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (isThisPc) AppStatusChip(label: DevicesStrings.thisPc.tr(), tone: AppTone.primary),
              if (d.wipedAt != null)
                AppStatusChip(label: DevicesStrings.wiped.tr(), tone: AppTone.neutral)
              else if (d.leavingAt(now))
                AppStatusChip(label: DevicesStrings.leaving.tr(), tone: AppTone.warning)
              else if (d.removed)
                AppStatusChip(label: DevicesStrings.removed.tr(), tone: AppTone.danger)
              else if (d.onlineAt(now))
                AppStatusChip(label: DevicesStrings.onlineNow.tr(), tone: AppTone.success)
              else
                AppStatusChip(
                  label: d.lastSeenAt == null
                      ? DevicesStrings.neverSeen.tr()
                      : DevicesStrings.lastSeen.tr(
                          args: <String>[_ago(now.difference(d.lastSeenAt!))],
                        ),
                ),
              if (d.staleAt(now, newest: newest))
                AppStatusChip(
                  key: ValueKey<String>('device_stale_${d.code}'),
                  label: DevicesStrings.stale.tr(),
                  tone: AppTone.warning,
                  icon: AppIcons.warning,
                ),
              if (clockOff != null && !d.removed)
                AppStatusChip(
                  label: DevicesStrings.clockOff.counted(clockOff),
                  tone: AppTone.warning,
                ),
            ],
          ),
          if (!d.removed)
            Text(
              d.members.isEmpty
                  ? DevicesStrings.nobody.tr()
                  : DevicesStrings.signedIn.tr(args: <String>[d.members.join('، ')]),
              style: context.type.body,
            ),
          if (d.lastMemberName != null && !d.removed)
            Text(
              DevicesStrings.lastMember.tr(args: <String>[d.lastMemberName!]),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          if (d.staleAt(now, newest: newest))
            Text(_staleWhy(d), style: context.type.caption.copyWith(color: c.textMuted)),
          if (!d.removed)
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                AppButton(
                  key: ValueKey<String>('device_rename_${d.code}'),
                  label: DevicesStrings.rename.tr(),
                  icon: AppIcons.edit,
                  variant: AppButtonVariant.secondary,
                  onPressed: canAct ? () => _rename(context) : null,
                ),
                if (d.staleAt(now, newest: newest) && !isThisPc)
                  AppButton(
                    key: ValueKey<String>('device_wipe_${d.code}'),
                    label: DevicesStrings.signOutWipe.tr(),
                    variant: AppButtonVariant.danger,
                    onPressed: canAct ? () => _wipe(context) : null,
                  ),
                AppButton(
                  key: ValueKey<String>('device_remove_${d.code}'),
                  label: DevicesStrings.remove.tr(),
                  variant: AppButtonVariant.danger,
                  disabledReason: isThisPc ? DevicesStrings.notThisPc.tr() : null,
                  onPressed: canAct && !isThisPc ? () => _remove(context) : null,
                ),
              ],
            ),
        ],
      ),
    );
  }

  String _staleWhy(ClinicDevice d) {
    final int? days = d.daysSinceSeen(now);
    if (days != null && days > ClinicDevice.staleAfterDays) {
      return DevicesStrings.staleNotSeen.counted(days);
    }
    return DevicesStrings.staleOldVersion.tr(args: <String>[d.appVersion ?? '', newest ?? '']);
  }

  /// One step: sign everyone out and erase the clinic's data from this PC (the existing "lost or
  /// stolen" removal: cut off now, erased the next time it connects).
  Future<void> _wipe(BuildContext context) async {
    final DevicesCubit cubit = context.read<DevicesCubit>();
    final bool yes = await showAppConfirm(
      context,
      title: DevicesStrings.wipeTitle.tr(args: <String>[device.name]),
      body: DevicesStrings.wipeBody.tr(),
      confirmLabel: DevicesStrings.signOutWipe.tr(),
      cancelLabel: DevicesStrings.cancel.tr(),
      danger: true,
    );
    if (!yes || !context.mounted) {
      return;
    }
    final String reason = DevicesStrings.wipeReason.tr();
    if (await cubit.remove(device.id, reason, RevokeMode.stolen) && context.mounted) {
      AppToast.show(context, message: DevicesStrings.removedToast.tr());
    } else if (context.mounted) {
      _failed(context, cubit.state.failure);
    }
  }

  Future<void> _rename(BuildContext context) async {
    final DevicesCubit cubit = context.read<DevicesCubit>();
    final String? name = await showAppDialog<String>(
      context,
      builder: (BuildContext dialog) => _RenameDialog(device: device),
    );
    if (name == null || !context.mounted) {
      return;
    }
    if (await cubit.rename(device.id, name) && context.mounted) {
      AppToast.show(context, message: DevicesStrings.renamedToast.tr());
    } else if (context.mounted) {
      _failed(context, cubit.state.failure);
    }
  }

  Future<void> _remove(BuildContext context) async {
    final DevicesCubit cubit = context.read<DevicesCubit>();
    final ({String reason, RevokeMode mode})? r =
        await showAppDialog<({String reason, RevokeMode mode})>(
          context,
          builder: (BuildContext dialog) => _RemoveDialog(device: device),
        );
    if (r == null || !context.mounted) {
      return;
    }
    if (await cubit.remove(device.id, r.reason, r.mode) && context.mounted) {
      AppToast.show(context, message: DevicesStrings.removedToast.tr());
    } else if (context.mounted) {
      _failed(context, cubit.state.failure);
    }
  }

  static void _failed(BuildContext context, Failure? f) {
    if (f != null) {
      AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.warning);
    }
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.device});

  final ClinicDevice device;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.device.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ok => _name.text.trim().length >= 2 && _name.text.trim().length <= 40;

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: DevicesStrings.renameTitle.tr(args: <String>[widget.device.name]),
      body: AppTextField(
        key: const ValueKey<String>('device_rename_field'),
        controller: _name,
        autofocus: true,
        maxLength: 40,
        onChanged: (_) => setState(() {}),
      ),
      actions: <Widget>[
        AppButton(
          label: DevicesStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('device_rename_save'),
          label: DevicesStrings.save.tr(),
          onPressed: _ok ? () => Navigator.of(context).pop(_name.text.trim()) : null,
        ),
      ],
    );
  }
}

class _RemoveDialog extends StatefulWidget {
  const _RemoveDialog({required this.device});

  final ClinicDevice device;

  @override
  State<_RemoveDialog> createState() => _RemoveDialogState();
}

class _RemoveDialogState extends State<_RemoveDialog> {
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  RevokeMode _mode = RevokeMode.replaced;

  @override
  void dispose() {
    _reason.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _nameOk => _confirm.text.trim().toLowerCase() == widget.device.name.trim().toLowerCase();
  bool get _ok => _nameOk && _reason.text.trim().length >= 3;

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: DevicesStrings.removeTitle.tr(args: <String>[widget.device.name]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(DevicesStrings.removeBody.tr()),
          AppSegmented<RevokeMode>(
            value: _mode,
            onChanged: (RevokeMode m) => setState(() => _mode = m),
            segments: <AppSegment<RevokeMode>>[
              AppSegment<RevokeMode>(
                value: RevokeMode.replaced,
                label: DevicesStrings.modeReplaced.tr(),
              ),
              AppSegment<RevokeMode>(
                value: RevokeMode.stolen,
                label: DevicesStrings.modeStolen.tr(),
              ),
            ],
          ),
          AppTextField(
            key: const ValueKey<String>('device_remove_reason'),
            controller: _reason,
            placeholder: DevicesStrings.reasonHint.tr(),
            maxLength: 200,
            onChanged: (_) => setState(() {}),
          ),
          AppTextField(
            key: const ValueKey<String>('device_remove_confirm'),
            controller: _confirm,
            label: DevicesStrings.confirmName.tr(),
            errorText: _confirm.text.isNotEmpty && !_nameOk
                ? DevicesStrings.nameMismatch.tr()
                : null,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: DevicesStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('device_remove_confirm_button'),
          label: DevicesStrings.removeAction.tr(),
          variant: AppButtonVariant.danger,
          onPressed: _ok
              ? () => Navigator.of(context).pop((reason: _reason.text.trim(), mode: _mode))
              : null,
        ),
      ],
    );
  }
}
